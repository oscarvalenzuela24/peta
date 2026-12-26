import Foundation
import Testing
@testable import PetaCore

private let ayer = Date(timeIntervalSince1970: 1_800_000_000)

private func entreno(_ id: String, _ series: [SerieHecha], grupo: Grupo = .empuje) -> Entreno {
    Entreno(fecha: ayer, grupo: grupo, lugar: .casa, ejercicios: [EjercicioHecho(ejercicioId: id, series: series)])
}

@Test func elGeneradorSoloUsaElEquipoDisponible() {
    let sinNada = Inventario(aparatos: [])
    for grupo in Grupo.allCases {
        let plan = Generador.generar(grupo: grupo, minutos: 60, inventario: sinNada, historial: [])
        #expect(!plan.isEmpty)
        #expect(plan.allSatisfy { Catalogo.ejercicio($0.ejercicioId)?.requiere.isEmpty == true })
    }
}

@Test func laDuracionMandaEnElTamaño() {
    let corta = Generador.generar(grupo: .completo, minutos: 20, inventario: Inventario(), historial: [])
    let larga = Generador.generar(grupo: .completo, minutos: 60, inventario: Inventario(), historial: [])
    #expect(corta.count < larga.count)
    #expect(corta.allSatisfy { $0.series == 2 })
}

@Test func dobleProgresion() {
    let llenas = [SerieHecha(pesoKg: 10, reps: 12), SerieHecha(pesoKg: 10, reps: 12)]
    let cortas = [SerieHecha(pesoKg: 10, reps: 12), SerieHecha(pesoKg: 10, reps: 9)]
    let mancuernas = Catalogo.ejercicio("press-mancuernas")!
    let barra = Catalogo.ejercicio("militar")!
    let inv = Inventario()
    #expect(Generador.peso(mancuernas, repsMax: 12, inventario: inv, historial: [entreno("press-mancuernas", llenas)]) == 12.5)
    #expect(Generador.peso(mancuernas, repsMax: 12, inventario: inv, historial: [entreno("press-mancuernas", cortas)]) == 10)
    #expect(Generador.peso(barra, repsMax: 12, inventario: inv, historial: [entreno("militar", llenas)]) == 12.5)
}

@Test func recordYEntrenoEnCurso() {
    let historial = [entreno("goblet", [SerieHecha(pesoKg: 30, reps: 10)])]
    #expect(Historial.record("goblet", en: historial) == 40)

    let plan = Generador.generar(grupo: .pierna, minutos: 20, inventario: Inventario(), historial: [])
    var curso = EnCurso(inicio: ayer, grupo: .pierna, lugar: .casa, plan: plan)
    #expect(curso.terminar(fecha: ayer) == nil)
    curso.marcar(0, serie: curso.propuesta(0), ahora: ayer)
    #expect(curso.finDescanso == ayer.addingTimeInterval(90))
    #expect(curso.actual == 0)
    curso.marcar(0, serie: curso.propuesta(0), ahora: ayer)
    #expect(curso.actual == 1)
    #expect(curso.terminar(fecha: ayer)?.ejercicios.count == 1)
}

@Test func seLeenLosDatosDeLaPrimeraVersion() throws {
    let antiguo = #"{"pesadas":[{"id":"6F1C2B7E-0000-0000-0000-000000000001","fecha":0,"pesoKg":80,"fuente":"manual"}],"rutina":[],"bloqueos":[]}"#
    let estado = try JSONDecoder().decode(Estado.self, from: Data(antiguo.utf8))
    #expect(estado.pesadas.first?.pesoKg == 80)
    #expect(estado.entrenos.isEmpty)
    #expect(estado.casa == Inventario())
}
