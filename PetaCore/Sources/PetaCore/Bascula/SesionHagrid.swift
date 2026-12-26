// Diálogo con la báscula. Adaptado de openScale (GPL-3.0-or-later),
// https://github.com/oliexdev/openScale — HuaweiHagridWspHandler.kt. Ver LICENSE.
import Foundation

public enum CaracteristicaHagrid: String, CaseIterable, Sendable {
    case pedirAuth = "02B2A08E-F8B0-4047-B1FD-F4E0EFEEE679"
    case tokenAuth = "32330A04-15D9-421A-91C5-2A2D5C7525C9"
    case claveTrabajo = "A3D330F8-B84F-4F48-A78C-F8D1E33B597A"
    case usuario = "8CC61D7D-66C0-4802-89C3-38C5A163592E"
    case gestor = "4338C65E-ED8E-4085-BBEA-A25E33CA6B54"
    case hora = "2A2B"
    case estado = "BFC36F6E-4150-4A4B-9052-3D359E52962E"
    case resultadoEstado = "BA216311-1787-472B-BEF6-3EB29E62293E"
    case tiempoReal = "46797C17-D639-488D-9476-4789E8472878"
}

/// Claves de Huawei (no vienen con la app) y dirección Bluetooth de la báscula, que iOS no deja leer.
public struct ClavesBascula: Sendable {
    let cak, c1, c2: [UInt8]
    let mac: String

    public init?(cak: String, c1: String, c2: String, mac: String) {
        guard let cak = Hagrid.bytes(hex: cak), let c1 = Hagrid.bytes(hex: c1), let c2 = Hagrid.bytes(hex: c2),
              let direccion = Hagrid.bytes(hex: mac),
              cak.count == 16, c1.count == 16, c2.count == 16, direccion.count == 6 else { return nil }
        self.cak = cak
        self.c1 = c1
        self.c2 = c2
        self.mac = direccion.map { String(format: "%02X", $0) }.joined()
    }
}

/// Máquina de estados sin Bluetooth: recibe notificaciones y dice qué escribir.
public struct SesionHagrid {
    public enum Accion: Equatable {
        case escribir(CaracteristicaHagrid, [[UInt8]])
        case medicion(MedicionHagrid)
        case fallo(String)
    }

    private enum Fase {
        case reto, respuesta, confirmacionClave, gestor, confirmacionUsuario, midiendo, terminada
    }

    private let claves: ClavesBascula
    private let usuario: UsuarioBascula
    private let calendario: Calendar
    private let aleatorio: (Int) -> [UInt8]
    private var ensambladores: [CaracteristicaHagrid: Hagrid.Ensamblador] = [:]
    private var fase = Fase.reto
    private var randA: [UInt8] = []
    private var randB: [UInt8] = []
    private var claveDeTrabajo: [UInt8] = []
    private var huid: [UInt8]

    public init(claves: ClavesBascula, usuario: UsuarioBascula, calendario: Calendar,
                aleatorio: @escaping (Int) -> [UInt8] = { n in (0..<n).map { _ in UInt8.random(in: .min ... .max) } }) {
        self.claves = claves
        self.usuario = usuario
        self.calendario = calendario
        self.aleatorio = aleatorio
        huid = Array("peta:\(claves.mac)".utf8)
    }

    public func empezar() -> [Accion] {
        [plana(.pedirAuth)]
    }

    public mutating func recibir(_ origen: CaracteristicaHagrid, _ trama: [UInt8], ahora: Date) -> [Accion] {
        var datos = trama
        if let primero = trama.first, primero == 0xBD || primero == 0xCD {
            guard let junto = ensambladores[origen, default: .init()].añadir(trama) else { return [] }
            datos = junto.datos
            if junto.cifrada {
                guard !claveDeTrabajo.isEmpty, datos.count >= 16 else { return [] }
                datos = Hagrid.aesCTR(Array(datos.dropFirst(16)), clave: claveDeTrabajo, iv: Array(datos.prefix(16)))
            }
        }

        switch (origen, fase) {
        case (.pedirAuth, .reto) where datos.count >= 16:
            randA = Array(datos.prefix(16))
            randB = aleatorio(16)
            fase = .respuesta
            let token = Hagrid.token(randA: randA, randB: randB, cak: claves.cak, sufijo: "1123")
            return [plana(.tokenAuth, randB + token)]

        case (.tokenAuth, .respuesta):
            let esperado = Hagrid.token(randA: randA, randB: randB, cak: claves.cak, sufijo: "9856")
            guard datos.starts(with: esperado) else { return fallar("La báscula no acepta la CAK.") }
            let raiz = Hagrid.claveRaiz(c1: claves.c1, c2: claves.c2, mac: claves.mac)
            claveDeTrabajo = aleatorio(16)
            fase = .confirmacionClave
            return [cifrada(.claveTrabajo, claveDeTrabajo, con: raiz)]

        case (.claveTrabajo, .confirmacionClave):
            guard datos.first == 0 else { return fallar("Clave rechazada: revisa C1, C2 y la MAC.") }
            fase = .gestor
            return [plana(.hora, hora(ahora)), plana(.gestor)]

        case (.gestor, .gestor):
            // Se reutiliza el identificador que ya tenga la báscula, si lo tiene.
            let guardado = Array(datos.prefix(30).prefix { $0 != 0 })
            if datos.count > 30, !guardado.isEmpty { huid = guardado }
            return enviarUsuario()

        case (.usuario, .confirmacionUsuario):
            return medir()

        case (.tiempoReal, .midiendo):
            guard let medicion = MedicionHagrid(datos: datos, usuario: usuario) else { return [] }
            fase = .terminada
            return [.medicion(medicion)]

        case (.estado, .midiendo), (.resultadoEstado, .midiendo):
            return datos.first == 0 ? [plana(.tiempoReal)] : []

        default:
            return []
        }
    }

    /// Se llama tras un par de segundos de silencio: salta las respuestas opcionales y sondea la medida.
    public mutating func continuar() -> [Accion] {
        switch fase {
        case .gestor: enviarUsuario()
        case .confirmacionUsuario: medir()
        case .midiendo: [plana(.estado)]
        default: []
        }
    }

    private mutating func enviarUsuario() -> [Accion] {
        fase = .confirmacionUsuario
        func fijo(_ texto: [UInt8], _ largo: Int) -> [UInt8] {
            Array(texto.prefix(largo)) + Array(repeating: 0, count: max(0, largo - texto.count))
        }
        func u16(_ valor: Int) -> [UInt8] {
            let v = min(max(valor, 0), 0xFFFF)
            return [UInt8(v & 0xFF), UInt8(v >> 8)]
        }
        var datos = fijo(huid, 30) + fijo(Array("u:00000001".utf8), 32)
        // En la Scale 3 hombre es 1 y mujer 0.
        datos += [usuario.hombre ? 1 : 0, UInt8(min(max(usuario.edad, 0), 255))]
        datos += u16(usuario.alturaCm) + u16(Int((usuario.pesoKg * 100).rounded())) + [0]
        return [cifrada(.usuario, datos, con: claveDeTrabajo)]
    }

    private mutating func medir() -> [Accion] {
        fase = .midiendo
        return [plana(.tiempoReal), plana(.estado)]
    }

    private mutating func fallar(_ motivo: String) -> [Accion] {
        fase = .terminada
        return [.fallo(motivo)]
    }

    private func plana(_ destino: CaracteristicaHagrid, _ datos: [UInt8] = []) -> Accion {
        .escribir(destino, Hagrid.tramas(datos))
    }

    private func cifrada(_ destino: CaracteristicaHagrid, _ datos: [UInt8], con clave: [UInt8]) -> Accion {
        let iv = aleatorio(16)
        return .escribir(destino, Hagrid.tramas(iv + Hagrid.aesCTR(datos, clave: clave, iv: iv), cifradas: true))
    }

    private func hora(_ fecha: Date) -> [UInt8] {
        let c = calendario.dateComponents([.year, .month, .day, .hour, .minute, .second, .weekday], from: fecha)
        let año = c.year ?? 2000
        return [UInt8(año & 0xFF), UInt8(año >> 8), UInt8(c.month ?? 1), UInt8(c.day ?? 1), UInt8(c.hour ?? 0),
                UInt8(c.minute ?? 0), UInt8(c.second ?? 0), UInt8(((c.weekday ?? 1) + 5) % 7 + 1)]
    }
}
