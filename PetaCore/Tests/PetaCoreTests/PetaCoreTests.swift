import Foundation
import Testing
@testable import PetaCore

private let calendario: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Madrid")!
    c.firstWeekday = 2
    return c
}()

/// Diciembre de 2026: el 21 es lunes.
private func dia(_ d: Int, mes: Int = 12, año: Int = 2026) -> Date {
    calendario.date(from: DateComponents(year: año, month: mes, day: d))!
}

private func numero(_ sesion: Sesion) -> Int? {
    sesion.inicio.map { calendario.component(.day, from: $0) }
}

private let motor = Motor(calendario: calendario)
private let lunes = DiaEntreno(diaSemana: 2, hora: 18, duracionMin: 60, grupo: .completo)
private let miercoles = DiaEntreno(diaSemana: 4, hora: 18, duracionMin: 60, grupo: .completo)

@Test func sinBloqueosRespetaElPatron() {
    let s = motor.planificar([lunes, miercoles], bloqueos: [], hoy: dia(21), semanas: 1)
    #expect(s.map(numero) == [21, 23])
    #expect(s.allSatisfy { !$0.movida && !$0.recortada })
}

@Test func unDiaBloqueadoSeMueveSinJuntarEntrenos() {
    // Bloqueado el miércoles 23: el 22 toca el lunes, así que va al 24.
    let s = motor.planificar([lunes, miercoles], bloqueos: [Bloqueo(desde: dia(23), hasta: dia(23))],
                             hoy: dia(21), semanas: 1)
    #expect(s.map(numero) == [21, 24])
    #expect(s.last?.movida == true)
}

@Test func semanaEnteraBloqueadaPasaALaSiguiente() {
    let s = motor.planificar([lunes], bloqueos: [Bloqueo(desde: dia(21), hasta: dia(27))],
                             hoy: dia(21), semanas: 1)
    #expect(s.map(numero) == [28])
}

@Test func limiteDeMinutosRecorta() {
    let s = motor.planificar([lunes], bloqueos: [Bloqueo(desde: dia(21), hasta: dia(27), maxMinutos: 20)],
                             hoy: dia(21), semanas: 1)
    #expect(s.first?.duracionMin == 20)
    #expect(s.first?.recortada == true)
}

@Test func nuncaRecolocaEnElPasado() {
    let s = motor.planificar([miercoles], bloqueos: [Bloqueo(desde: dia(23), hasta: dia(23))],
                             hoy: dia(23), semanas: 1)
    #expect(s.map(numero) == [24])
}

@Test func metricas() {
    let perfil = Perfil(sexo: .hombre, nacimiento: dia(1, mes: 1, año: 1996), alturaCm: 180,
                        actividad: .moderada, objetivo: .mantener)
    let m = MetricasCuerpo(perfil: perfil, pesada: Pesada(fecha: dia(21), pesoKg: 81), calendario: calendario)
    #expect(abs(m.imc - 25) < 0.001)
    #expect(m.grasaEstimada)
    #expect(abs(m.tmb - 1790) < 0.001)
}

@Test func mediaMovilDeSieteDias() {
    let p = [Pesada(fecha: dia(1), pesoKg: 90), Pesada(fecha: dia(10), pesoKg: 80), Pesada(fecha: dia(12), pesoKg: 82)]
    #expect(Tendencia.mediaMovil(p, calendario: calendario).map(\.pesoKg) == [90, 80, 81])
}

@Test func almacenIdaYVuelta() throws {
    let almacen = Almacen(url: FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json"))
    #expect(try almacen.cargar() == Estado())
    var estado = Estado()
    estado.rutina = [lunes]
    try almacen.guardar(estado)
    #expect(try almacen.cargar() == estado)
}
