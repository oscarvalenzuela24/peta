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

private func planear(_ horario: Horario, _ entrenos: [Entreno] = [], hoy: Int = 21) -> [DiaPlan] {
    Planificador.plan(horario, entrenos: entrenos, bloqueos: [], edad: 25, hoy: dia(hoy), dias: 7,
                      calendario: calendario)
}

private func hecho(_ d: Int, _ grupo: Grupo) -> Entreno {
    Entreno(fecha: dia(d), grupo: grupo, lugar: .casa, ejercicios: [])
}

private func horario() -> Horario {
    var h = Horario()
    h.sesiones = 5
    return h
}

@Test func elDiaDeEscuelaSeEntrenaDespuesDeComer() {
    let plan = planear(horario())
    #expect(plan[0].tipo == .escuela)
    #expect(plan[0].hora == 17 * 60)
    #expect(plan[0].despertar == 6 * 60)
    #expect(plan[0].dormir == 22 * 60)
    #expect(plan[5].tipo == .libre)
}

@Test func elPlanRotaYDescansa() {
    #expect(planear(horario()).map(\.grupo) == [.empuje, .tiron, .pierna, nil, .empuje, .tiron, nil])
}

@Test func unDiaDeTrabajoRecorreElPlanSinDescansarDeMas() {
    var h = horario()
    h.marcados[Horario.clave(dia(22), calendario)] = .trabajo
    let plan = planear(h)
    #expect(plan[1].grupo == nil)
    // Al día siguiente toca lo que quedó pendiente, no un descanso.
    #expect(plan[2].grupo == .tiron)
    #expect(plan[3].grupo == .pierna)
}

@Test func seSigueDesdeLoUltimoHecho() {
    let plan = planear(horario(), [hecho(20, .tiron)])
    #expect(plan[0].grupo == .pierna)
    let hoyHecho = planear(horario(), [hecho(21, .empuje)])
    #expect(hoyHecho[0].hecho)
    #expect(hoyHecho[1].grupo == .tiron)
    #expect(hoyHecho[0].sesion(calendario) == nil)
}

@Test func trabajoUnDiaSiYOtroNoYVacaciones() {
    var h = horario()
    h.trabajo = .diaSiDiaNo
    h.anclaTrabajo = dia(22)
    h.vacaciones = [Vacaciones(desde: dia(23), hasta: dia(31))]
    h.despertar = 9 * 60
    let plan = planear(h)
    #expect(plan.map { $0.tipo == .trabajo } == [false, true, false, true, false, true, false])
    #expect(plan[2].tipo == .vacaciones)
    #expect(plan[2].hora == 10 * 60)
    #expect(plan[2].grupo == .tiron)
}

@Test func seLeeElTurnoDeLaVersionAnterior() throws {
    var antiguo = Estado()
    antiguo.turno = Turno()
    antiguo.condicion = Condicion()
    let estado = try JSONDecoder().decode(Estado.self, from: JSONEncoder().encode(antiguo))
    #expect(estado.turno == nil)
    #expect(estado.horario?.trabajo == .diaSiDiaNo)

    let condicion = try JSONDecoder().decode(Condicion.self,
                                             from: Data(#"{"excluidos":[],"marcas":{},"ritmo":"normal"}"#.utf8))
    #expect(condicion.sustituciones == nil)
}

@Test func elObjetivoCambiaElPlan() {
    func plan(_ objetivo: Objetivo) -> [EjercicioPlan] {
        Generador.generar(grupo: .torso, minutos: 45, inventario: Inventario(), historial: [], objetivo: objetivo)
    }
    #expect(plan(.ganarMusculo).first?.series == 4)
    #expect(plan(.perderGrasa).first?.repsMax == 15)
    #expect(Catalogo.ejercicio(plan(.perderGrasa).last!.ejercicioId)?.patron == .cardio)
}

@Test func seSustituyeUnEjercicioYSeAyudaConLasDominadas() {
    var condicion = Condicion()
    condicion.dominadas = 3
    let torre = Inventario(aparatos: [.torre])
    func tiron() -> [EjercicioPlan] {
        Generador.generar(grupo: .tiron, minutos: 40, inventario: torre, historial: [], condicion: condicion)
    }
    let dominadas = tiron().first { $0.ejercicioId == "dominadas" }
    #expect(dominadas?.series == 5)
    #expect(Catalogo.alternativas(a: "dominadas", inventario: torre, condicion: condicion).map(\.id)
        .contains("dominadas-negativas"))
    condicion.sustituciones = ["dominadas": "dominadas-negativas"]
    #expect(!tiron().contains { $0.ejercicioId == "dominadas" })
    #expect(tiron().contains { $0.ejercicioId == "dominadas-negativas" })
}

@Test func laRevisionMiraElPesoYAUnMenorNoLePoneDeficit() {
    var estado = Estado()
    estado.perfil = Perfil(sexo: .hombre, nacimiento: dia(1).addingTimeInterval(-16 * 365 * 86_400), alturaCm: 170,
                           actividad: .moderada, objetivo: .perderGrasa)
    estado.pesadas = [2, 9, 16, 21].map { Pesada(fecha: dia($0), pesoKg: 70) }
    let consejos = Revision.consejos(estado, hoy: dia(22), calendario: calendario)
    #expect(consejos.first?.titulo == "El peso no baja")
    #expect(consejos.first?.texto.contains("raciones") == false)
    let m = MetricasCuerpo(perfil: estado.perfil!, pesada: estado.pesadas[0], calendario: calendario)
    #expect(m.caloriasObjetivo == m.gastoDiario)
}
