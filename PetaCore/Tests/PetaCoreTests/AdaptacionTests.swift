import Foundation
import Testing
@testable import PetaCore

private let calendario: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}()

/// Diciembre de 2026; el 21 es lunes.
private func dia(_ d: Int) -> Date {
    calendario.date(from: DateComponents(year: 2026, month: 12, day: d, hour: 12))!
}

private func sesion(_ d: Int, _ reps: Int, _ sensacion: Sensacion?) -> Entreno {
    let series = [SerieHecha(pesoKg: 10, reps: reps), SerieHecha(pesoKg: 10, reps: reps)]
    return Entreno(fecha: dia(d), grupo: .torso, lugar: .casa,
                   ejercicios: [EjercicioHecho(ejercicioId: "press-mancuernas", series: series, sensacion: sensacion)])
}

private func propuesta(_ historial: [Entreno], _ condicion: Condicion = Condicion()) -> Progresion.Propuesta {
    Progresion.conPeso(Catalogo.ejercicio("press-mancuernas")!, repsMin: 8, repsMax: 12,
                       inventario: Inventario(), historial: historial, condicion: condicion)
}

@Test func seSubeSegunElRitmoYLaSensacion() {
    #expect(propuesta([sesion(1, 12, .justo)]).pesoKg == 10)
    #expect(propuesta([sesion(1, 12, .justo), sesion(3, 12, .justo)]).pesoKg == 12.5)
    #expect(propuesta([sesion(1, 12, .facil)]).pesoKg == 12.5)
    #expect(propuesta([sesion(1, 12, .justo), sesion(3, 12, .duro)]).pesoKg == 10)
    #expect(propuesta([sesion(1, 6, .fallo)]).pesoKg == 7.5)
    #expect(propuesta([]).pesoKg == nil)
}

@Test func laMarcaDaElPrimerPeso() {
    var condicion = Condicion()
    condicion.marcas["press-mancuernas"] = Marca(pesoKg: 20, reps: 10, sensacion: .justo, fecha: dia(10))
    // 1RM 26,7 → 19 de trabajo → la mancuerna que no se pasa.
    #expect(propuesta([], condicion).pesoKg == 17.5)
    // Un entreno posterior pesa más que la marca.
    #expect(propuesta([sesion(12, 9, .justo)], condicion).pesoKg == 10)
    #expect(propuesta([sesion(8, 9, .justo)], condicion).pesoKg == 17.5)
}

@Test func elTestAdaptaElPlan() {
    var condicion = Condicion()
    condicion.flexiones = 3
    condicion.dominadas = 0
    condicion.excluidos = ["goblet"]
    let torso = Generador.generar(grupo: .torso, minutos: 60, inventario: Inventario(), historial: [],
                                  condicion: condicion)
    #expect(!torso.map(\.ejercicioId).contains { ["flexiones", "dominadas", "fondos"].contains($0) })
    let pierna = Generador.generar(grupo: .pierna, minutos: 60, inventario: Inventario(), historial: [],
                                   condicion: condicion)
    #expect(!pierna.map(\.ejercicioId).contains("goblet"))

    // Sin equipo no queda otra que flexiones, con menos repeticiones.
    let sinNada = Generador.generar(grupo: .empuje, minutos: 40, inventario: Inventario(aparatos: []),
                                    historial: [], condicion: condicion)
    let flexiones = sinNada.first { $0.ejercicioId == "flexiones" }
    #expect(flexiones?.repsMin == 2)
    #expect(flexiones?.repsMax == 4)
}

@Test func turnoDiaSiDiaNo() {
    var turno = Turno()
    turno.ancla = dia(21)
    turno.reparto = .torsoPierna
    let motor = Motor(calendario: calendario)
    let sesiones = motor.planificar(turno, bloqueos: [], hoy: dia(21), semanas: 1)
    #expect(sesiones.map { calendario.component(.day, from: $0.inicio!) } == [21, 23, 25, 27])
    #expect(sesiones[0].plan.grupo != sesiones[1].plan.grupo)
    #expect(sesiones[0].plan.grupo == sesiones[2].plan.grupo)
    #expect(Set(sesiones.map(\.id)).count == 4)

    turno.entrenaTrabajando = true
    #expect(turno.toca(dia(22), calendario: calendario)?.grupo == .cardio)
    #expect(turno.toca(dia(20), calendario: calendario)?.grupo == .cardio)
}

@Test func turnoSemanaSiSemanaNo() {
    var turno = Turno()
    turno.tipo = .semanaSiSemanaNo
    turno.ancla = dia(21)
    #expect(turno.toca(dia(21), calendario: calendario)?.minutos == 45)
    #expect(turno.toca(dia(22), calendario: calendario) == nil)
    #expect(turno.toca(dia(29), calendario: calendario)?.minutos == 20)
    #expect(turno.toca(dia(28), calendario: calendario) == nil)
    #expect(turno.toca(dia(14), calendario: calendario) == nil)
    #expect(turno.toca(dia(15), calendario: calendario)?.minutos == 20)
}

@Test func laSensacionSeGuardaConElEntreno() {
    let plan = Generador.generar(grupo: .pierna, minutos: 20, inventario: Inventario(), historial: [])
    var curso = EnCurso(inicio: dia(21), grupo: .pierna, lugar: .casa, plan: plan)
    for _ in 0..<plan[0].series { curso.marcar(0, serie: curso.propuesta(0), ahora: dia(21)) }
    #expect(curso.sinValorar == plan[0].ejercicioId)
    curso.valorar(plan[0].ejercicioId, .facil)
    #expect(curso.sinValorar == nil)
    #expect(curso.terminar(fecha: dia(21))?.ejercicios.first?.sensacion == .facil)
}
