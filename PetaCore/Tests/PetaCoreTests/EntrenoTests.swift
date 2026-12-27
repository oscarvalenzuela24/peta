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
    func series(_ kg: Double, _ segunda: Int = 12) -> [SerieHecha] {
        [SerieHecha(pesoKg: kg, reps: 12), SerieHecha(pesoKg: kg, reps: segunda)]
    }
    var rapido = Condicion()
    rapido.ritmo = .rapido
    func propuesta(_ id: String, _ series: [SerieHecha]) -> Progresion.Propuesta {
        Progresion.conPeso(Catalogo.ejercicio(id)!, repsMin: 8, repsMax: 12, inventario: Inventario(),
                           historial: [entreno(id, series)], condicion: rapido)
    }
    #expect(propuesta("press-mancuernas", series(17.5)).pesoKg == 20)
    #expect(propuesta("press-mancuernas", series(17.5, 9)).pesoKg == 17.5)
    #expect(propuesta("militar", series(40)).pesoKg == 42.5)
    // De 10 a 12,5 kg es un 25 % más: se suman repeticiones antes de subir.
    let salto = propuesta("press-mancuernas", series(10))
    #expect(salto.pesoKg == 10)
    #expect(salto.repsMin == 13)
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
