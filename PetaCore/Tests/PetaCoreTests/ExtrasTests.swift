import Foundation
import Testing
@testable import PetaCore

private let calendario: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}()

private func dia(_ d: Int) -> Date {
    calendario.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 12))!
}

private func entreno(_ d: Int) -> Entreno {
    Entreno(fecha: dia(d), grupo: .completo, lugar: .casa, ejercicios: [
        EjercicioHecho(ejercicioId: "goblet", series: [SerieHecha(pesoKg: 10, reps: 10), SerieHecha(pesoKg: nil, reps: 5)]),
    ])
}

@Test func todosLosEjerciciosTienenFiguraYGuia() {
    for ejercicio in Catalogo.todos {
        let figura = Figura.de(ejercicio.id)
        #expect(figura != nil, "sin figura: \(ejercicio.id)")
        #expect(Guia.de(ejercicio.id) != nil, "sin guía: \(ejercicio.id)")
        if let figura {
            #expect(figura.a.count == figura.b.count && [7, 9, 11].contains(figura.a.count), "puntos: \(ejercicio.id)")
        }
    }
}

@Test func lasPlantillasNoJuntanGruposQueChocan() {
    for plantilla in Plantilla.todas {
        let porDia = Dictionary(uniqueKeysWithValues: plantilla.dias.map { ($0.diaSemana, $0.grupo) })
        for (dia, grupo) in porDia {
            let siguiente = dia % 7 + 1
            #expect(porDia[siguiente]?.choca(con: grupo) != true, "\(plantilla.id)")
        }
    }
}

@Test func rachaYVolumen() {
    // El 21 de diciembre de 2026 es lunes.
    let entrenos = [entreno(8), entreno(15), entreno(16)]
    #expect(Estadisticas.racha(entrenos, hoy: dia(22), calendario: calendario) == 2)
    #expect(Estadisticas.racha(entrenos, hoy: dia(30), calendario: calendario) == 0)
    #expect(Estadisticas.volumen(entrenos[0]) == 100)
    #expect(Estadisticas.porSemana(entrenos, cuantas: 3, hoy: dia(22), calendario: calendario).map(\.kg) == [100, 200, 0])
}

@Test func indicadoresDeLaBascula() {
    var pesada = Pesada(fecha: dia(21), pesoKg: 80)
    for indicador in Indicador.allCases {
        pesada[keyPath: indicador.campo] = indicador.rango.lowerBound
    }
    #expect(Indicador.allCases.allSatisfy { Tendencia.serie($0, [pesada]).count == 1 })
    let perfil = Perfil(sexo: .hombre, nacimiento: dia(1), alturaCm: 180, actividad: .sedentaria, objetivo: .mantener)
    #expect(MetricasCuerpo(perfil: perfil, pesada: pesada, calendario: calendario).tmb == 500)
}
