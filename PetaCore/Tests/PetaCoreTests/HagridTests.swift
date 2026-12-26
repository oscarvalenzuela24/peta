import Foundation
import Testing
@testable import PetaCore

// Claves inventadas; los valores esperados se calcularon aparte con Python y OpenSSL.
private let c1 = Array(UInt8(0)...15)
private let c2 = Array(UInt8(16)...31)
private let cak = Array(UInt8(32)...47)

private func hex(_ texto: String) -> [UInt8] { Hagrid.bytes(hex: texto)! }

/// Lo que mandaría la báscula: tramas de notificación.
private func notificaciones(_ datos: [UInt8], cifradas: Bool = false) -> [[UInt8]] {
    Hagrid.tramas(datos, cifradas: cifradas).map { trama in
        var salida = Array(trama.dropLast(2))
        salida[0] = cifradas ? 0xCD : 0xBD
        let crc = Hagrid.crcNotificacion(salida)
        return salida + [UInt8(crc & 0xFF), UInt8(crc >> 8)]
    }
}

private func contenido(_ acciones: [SesionHagrid.Accion], _ destino: CaracteristicaHagrid) -> [UInt8] {
    acciones.flatMap { accion -> [UInt8] in
        guard case .escribir(destino, let tramas) = accion else { return [] }
        return tramas.flatMap { $0.dropFirst(3).dropLast(2) }
    }
}

private func descifrar(_ datos: [UInt8], _ clave: [UInt8]) -> [UInt8] {
    Hagrid.aesCTR(Array(datos.dropFirst(16)), clave: clave, iv: Array(datos.prefix(16)))
}

@Test func valoresDeControl() {
    let texto = Array("123456789".utf8)
    #expect(Hagrid.crcEscritura(texto) == 0x31C3)
    #expect(Hagrid.crcNotificacion(texto) == 0x4B37)
    #expect(Hagrid.claveRaiz(c1: c1, c2: c2, mac: "AABBCCDDEEFF") == hex("2d0e3ab464c24e1a441e7f280ad104ee"))
    #expect(Hagrid.token(randA: Array(48...63), randB: Array(64...79), cak: cak, sufijo: "1123")
        == hex("cb3fdd785a7b0818f7435df87da9f77e19b8b8d251f2a27b4c92dc69326c48f1"))
    #expect(Hagrid.aesCTR(Array("mensaje de prueba de la bascula".utf8), clave: Array(80...95), iv: Array(96...111))
        == hex("022075b6d68abe1631b225bae39a86619484008f72913b89c52e0c1a2076fe"))
}

@Test func lasTramasSeVuelvenAJuntar() {
    let datos = Array(UInt8(0)..<40)
    var ensamblador = Hagrid.Ensamblador()
    let salidas = notificaciones(datos).map { ensamblador.añadir($0)?.datos }
    #expect(salidas == [nil, nil, datos])
}

@Test func sesionCompletaContraUnaBasculaSimulada() {
    var calendario = Calendar(identifier: .gregorian)
    calendario.timeZone = TimeZone(identifier: "UTC")!
    let claves = ClavesBascula(cak: "202122232425262728292a2b2c2d2e2f", c1: "000102030405060708090a0b0c0d0e0f",
                               c2: "101112131415161718191a1b1c1d1e1f", mac: "aa:bb:cc:dd:ee:ff")!
    var sesion = SesionHagrid(claves: claves, usuario: UsuarioBascula(hombre: true, edad: 30, alturaCm: 180, pesoKg: 80),
                              calendario: calendario, aleatorio: { Array(repeating: 7, count: $0) })
    func enviar(_ origen: CaracteristicaHagrid, _ datos: [UInt8], cifradas: Bool = false) -> [SesionHagrid.Accion] {
        notificaciones(datos, cifradas: cifradas).flatMap { sesion.recibir(origen, $0, ahora: .now) }
    }

    #expect(!sesion.empezar().isEmpty)
    let randA = Array(UInt8(48)...63)
    let auth = contenido(enviar(.pedirAuth, randA), .tokenAuth)
    let randB = Array(auth.prefix(16))
    #expect(auth.count == 48)

    let envio = enviar(.tokenAuth, Hagrid.token(randA: randA, randB: randB, cak: cak, sufijo: "9856"))
    let raiz = Hagrid.claveRaiz(c1: c1, c2: c2, mac: "AABBCCDDEEFF")
    let trabajo = descifrar(contenido(envio, .claveTrabajo), raiz)
    #expect(trabajo == Array(repeating: 7, count: 16))

    #expect(!contenido(enviar(.claveTrabajo, [0]), .hora).isEmpty)
    let perfil = descifrar(contenido(sesion.continuar(), .usuario), trabajo)
    #expect(perfil.count == 69)
    #expect(perfil[62] == 1 && perfil[63] == 30 && perfil[64] == 180)
    _ = enviar(.usuario, [0])

    // 80,00 kg, sin grasa propia e impedancia 500,0 Ω.
    var medida = [UInt8](repeating: 0, count: 26)
    medida[0] = 0x40; medida[1] = 0x1F
    medida[12] = 0x88; medida[13] = 0x13
    let iv = Array(UInt8(1)...16)
    let paquete = iv + Hagrid.aesCTR(medida, clave: trabajo, iv: iv)
    let salida = enviar(.tiempoReal, paquete, cifradas: true)
    guard case .medicion(let m) = salida.first else {
        Issue.record("sin medición")
        return
    }
    #expect(m.pesoKg == 80)
    #expect(m.grasaPct != nil && m.musculoKg != nil)
    #expect(enviar(.tiempoReal, paquete, cifradas: true).isEmpty)
}

@Test func unaCakMalaSeRechaza() {
    let claves = ClavesBascula(cak: String(repeating: "0", count: 32), c1: String(repeating: "1", count: 32),
                               c2: String(repeating: "2", count: 32), mac: "AABBCCDDEEFF")!
    var sesion = SesionHagrid(claves: claves, usuario: UsuarioBascula(hombre: false, edad: 25, alturaCm: 165, pesoKg: 60),
                              calendario: .current)
    _ = sesion.recibir(.pedirAuth, notificaciones(Array(repeating: 1, count: 15))[0], ahora: .now)
    _ = sesion.recibir(.pedirAuth, Array(repeating: 1, count: 16), ahora: .now)
    let respuesta = sesion.recibir(.tokenAuth, Array(repeating: 0, count: 32), ahora: .now)
    #expect(respuesta == [.fallo("La báscula no acepta la CAK.")])
}
