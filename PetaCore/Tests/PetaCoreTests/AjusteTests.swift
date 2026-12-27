import Foundation
import Testing
@testable import PetaCore

// Cifras inventadas.

private let calendario: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}()

private let hoy = calendario.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
private func hace(_ dias: Int) -> Date { hoy.addingTimeInterval(-Double(dias) * 86_400) }

/// Pesajes cada pocos días con un cambio constante por semana.
private func estado(_ objetivo: Objetivo, kgSemana: Double, grasaSemana: Double = 0, musculoSemana: Double = 0,
                    edad: Int = 30, entrenos: Int = 6) -> Estado {
    var estado = Estado()
    estado.perfil = Perfil(sexo: .hombre, nacimiento: hace(edad * 366), alturaCm: 175, actividad: .moderada,
                           objetivo: objetivo)
    estado.pesadas = [24, 20, 17, 13, 10, 6, 3, 0].map { dias in
        let semanas = Double(24 - dias) / 7
        let peso = 80 + kgSemana * semanas
        var pesada = Pesada(fecha: hace(dias), pesoKg: peso, grasaPct: (16 + grasaSemana * semanas) / peso * 100)
        pesada.esqueleticoKg = 34 + musculoSemana * semanas
        return pesada
    }
    var horario = Horario()
    horario.sesiones = 4
    estado.horario = horario
    estado.entrenos = (0..<entrenos).map { Entreno(fecha: hace($0 * 2 + 1), grupo: .torso, lugar: .casa, ejercicios: []) }
    return estado
}

private func revisar(_ estado: Estado, _ fecha: Date = hoy) -> ResultadoPesaje {
    Ajustador.revisar(estado, hoy: fecha, calendario: calendario)!
}

@Test func losPesajesMuevenLaRutina() {
    let parado = revisar(estado(.perderGrasa, kgSemana: 0))
    #expect(parado.analisis.caso == .noBaja)
    #expect(parado.ajuste.cardio == 5)
    #expect(revisar(estado(.perderGrasa, kgSemana: -1.2)).ajuste.cardio == -5)
    #expect(revisar(estado(.perderGrasa, kgSemana: -0.4)).cambio == nil)
    #expect(revisar(estado(.perderGrasa, kgSemana: 0, grasaSemana: -0.3, musculoSemana: 0.1)).analisis.caso == .recomposicion)
    #expect(revisar(estado(.perderGrasa, kgSemana: -0.4, musculoSemana: -0.5)).analisis.caso == .pierdeMusculo)
    #expect(revisar(estado(.ganarMusculo, kgSemana: 0)).ajuste.series == 1)
    #expect(revisar(estado(.ganarMusculo, kgSemana: 0.3, grasaSemana: 0.3)).analisis.caso == .subeGrasa)
    #expect(revisar(estado(.mantener, kgSemana: 0.1)).analisis.caso == .bien)
}

@Test func noSeAjustaSinDatosNiSinCumplirNiDosVecesSeguidas() {
    var pocos = estado(.perderGrasa, kgSemana: 0)
    pocos.pesadas = Array(pocos.pesadas.suffix(2))
    #expect(revisar(pocos).analisis.caso == .sinDatos)

    var vago = estado(.perderGrasa, kgSemana: 0, entrenos: 0)
    vago.entrenos = [Entreno(fecha: hace(13), grupo: .torso, lugar: .casa, ejercicios: [])]
    #expect(revisar(vago).cambio == nil)
    #expect(revisar(vago).nota != nil)

    var ajustado = estado(.perderGrasa, kgSemana: 0)
    ajustado.ajuste = revisar(ajustado).ajuste
    #expect(revisar(ajustado).cambio == nil)
    #expect(revisar(ajustado).ajuste.cardio == 5)
    ajustado.ajuste.fecha = hace(14)
    #expect(revisar(ajustado).ajuste.cardio == 10)
    // Con otro objetivo se empieza de cero.
    ajustado.perfil?.objetivo = .mantener
    #expect(ajustado.ajusteVigente == Ajuste())
}

@Test func unDatoAbsurdoNoCuentaYElPesoBajoMandaMas() {
    var raro = estado(.mantener, kgSemana: 0)
    raro.pesadas[7].pesoKg = 120
    #expect(revisar(raro).analisis.caso == .bien)
    var delgado = estado(.perderGrasa, kgSemana: 0)
    for i in delgado.pesadas.indices { delgado.pesadas[i].pesoKg = 52 }
    #expect(revisar(delgado).analisis.caso == .pesoBajo)
    #expect(revisar(delgado).ajuste.cardio == -5)
}

@Test func elAjusteSeGuardaYLlegaALaSesion() throws {
    var guardado = estado(.perderGrasa, kgSemana: 0)
    guardado.ajuste = revisar(guardado).ajuste
    let leido = try JSONDecoder().decode(Estado.self, from: JSONEncoder().encode(guardado))
    #expect(leido.ajuste == guardado.ajuste)

    func sesion(_ ajuste: Ajuste) -> [EjercicioPlan] {
        Generador.generar(grupo: .empuje, minutos: 45, inventario: Inventario(), historial: [], ajuste: ajuste, hoy: hoy)
    }
    var mas = Ajuste()
    mas.cardio = 5
    #expect(sesion(mas).last!.repsMin == sesion(Ajuste()).last!.repsMin + 5)
    // El cardio de más no quita fuerza.
    #expect(sesion(mas).dropLast() == sesion(Ajuste()).dropLast())
}

@Test func elDiaDeEmpujeTambienTrabajaLoAtrasado() {
    let plan = Generador.generar(grupo: .empuje, minutos: 45, inventario: Inventario(), historial: [], hoy: hoy,
                                 manana: .tiron)
    let refuerzos = plan.compactMap(\.refuerza)
    #expect(refuerzos == ["cuadriceps", "core"])
    // Si mañana toca pierna, hoy no se carga.
    let antesDePierna = Generador.generar(grupo: .empuje, minutos: 45, inventario: Inventario(), historial: [], hoy: hoy,
                                          manana: .pierna)
    #expect(antesDePierna.compactMap(\.refuerza) == ["espalda", "core"])
    #expect(Generador.generar(grupo: .empuje, minutos: 45, inventario: Inventario(), historial: [], suave: true, hoy: hoy)
        .allSatisfy { $0.refuerza == nil })
}

@Test func cadaSemanaSeTrabajaTodoElCuerpo() {
    let casos: [(grupos: [Grupo], dias: [Int])] = [
        ([.empuje, .tiron, .pierna], [0, 1, 2, 4, 5]), ([.torso, .pierna], [0, 1, 3, 4]),
    ]
    for objetivo in Objetivo.allCases {
        for caso in casos {
            var agenda: [Int: Grupo] = [:]
            for (n, dia) in (0..<6).flatMap({ semana in caso.dias.map { semana * 7 + $0 } }).enumerated() {
                agenda[dia] = caso.grupos[n % caso.grupos.count]
            }
            var hechos: [Entreno] = []
            for dia in agenda.keys.sorted() {
                let fecha = hoy.addingTimeInterval(Double(dia) * 86_400)
                let plan = Generador.generar(grupo: agenda[dia]!, minutos: 45, inventario: Inventario(), historial: hechos,
                                             objetivo: objetivo, hoy: fecha, manana: agenda[dia + 1])
                hechos.append(Entreno(fecha: fecha, grupo: agenda[dia]!, lugar: .casa, ejercicios: plan.map {
                    EjercicioHecho(ejercicioId: $0.ejercicioId,
                                   series: Array(repeating: SerieHecha(pesoKg: nil, reps: 10), count: $0.series))
                }))
            }
            // La media de las tres últimas semanas.
            var total: [Musculo: Double] = [:]
            for semana in 3..<6 {
                let fin = hoy.addingTimeInterval(Double(semana * 7 + 6) * 86_400)
                let hasta = hechos.filter { $0.fecha <= fin && $0.fecha > fin.addingTimeInterval(-7 * 86_400) }
                for (musculo, series) in VolumenMuscular.semana(hasta, hoy: fin) { total[musculo, default: 0] += series / 3 }
            }
            for musculo in Musculo.allCases {
                #expect((total[musculo] ?? 0) >= 3.5, "\(objetivo) \(caso.grupos) \(musculo): \(total[musculo] ?? 0)")
            }
        }
    }
}
