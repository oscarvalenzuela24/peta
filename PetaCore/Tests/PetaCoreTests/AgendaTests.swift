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

private func alas(_ d: Int, _ hora: Int, _ minuto: Int = 0) -> Date {
    calendario.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hora, minute: minuto))!
}

@Test func siLaHoraYaPasoSeBuscaOtraOQuedaParaMañana() {
    // Sábado 26 a las 19:16: la sesión de las 9 pasa a las 19:45.
    let tarde = Planificador.plan(horario(), entrenos: [], bloqueos: [], edad: 25, hoy: alas(26, 19, 16), dias: 3,
                                  calendario: calendario)
    #expect(tarde[0].hora == 19 * 60 + 45)
    #expect(tarde[0].movida)
    // A las 23 ya no queda hueco y lo de hoy pasa a mañana.
    let noche = Planificador.plan(horario(), entrenos: [], bloqueos: [], edad: 25, hoy: alas(26, 23), dias: 3,
                                  calendario: calendario)
    #expect(noche[0].grupo == nil)
    #expect(noche[1].grupo == .empuje)
}

@Test func elCalendarioOcupaHorasYDiceQueDiaEs() {
    let cita = Ocupado(titulo: "Dentista", inicio: alas(21, 16, 30), fin: alas(21, 18))
    let turno = Ocupado(titulo: "Turno tienda", inicio: alas(22, 9), fin: alas(22, 17))
    let tarea = Ocupado(titulo: "Trabajo de historia", inicio: alas(23, 16), fin: alas(23, 17))
    let plan = Planificador.plan(horario(), entrenos: [], bloqueos: [], edad: 25, ocupado: [cita, turno, tarea],
                                 hoy: alas(21, 7), dias: 4, calendario: calendario)
    #expect(plan[0].hora == 18 * 60 + 15)
    #expect(plan[1].tipo == .trabajo)
    #expect(plan[1].grupo == nil)
    #expect(plan[2].tipo == .escuela)
}

@Test func unaHoraSeHaceDeTodoIncluidosBrazosYCardio() {
    for objetivo in Objetivo.allCases {
        let patrones = Generador.generar(grupo: .torso, minutos: 60, inventario: Inventario(), historial: [],
                                         objetivo: objetivo)
            .compactMap { Catalogo.ejercicio($0.ejercicioId)?.patron }
        #expect(patrones.contains(.biceps), "\(objetivo)")
        #expect(patrones.contains(.triceps), "\(objetivo)")
        #expect(patrones.last == .cardio, "\(objetivo)")
    }
}

@Test func laSextaSemanaSeguidaEsSuave() {
    let entrenos = (1...5).map { hecho(21 - $0 * 7, .torso) }
    #expect(Ciclo.semana(entrenos, hoy: dia(22), calendario: calendario) == 6)
    #expect(Ciclo.semana([], hoy: dia(22), calendario: calendario) == 1)
}

private let misDiscos = Inventario(barraKg: 10, discos: Discos(
    barra: [Disco(peso: 10, libras: true, cantidad: 8)],
    mancuerna: [Disco(peso: 2.5, cantidad: 6), Disco(peso: 1.25, cantidad: 6)], mangoKg: 2))

@Test func losPesosSalenDeLosDiscosContados() {
    let press = Catalogo.ejercicio("press-mancuernas")!
    let goblet = Catalogo.ejercicio("goblet")!
    let militar = Catalogo.ejercicio("militar")!
    // Con dos mancuernas, un disco de cada tamaño por extremo; con una, tres.
    #expect(misDiscos.pesos(para: press) == [2, 4.5, 7, 9.5])
    #expect(misDiscos.pesos(para: goblet).last == 24.5)
    // En la barra van los suyos y los de las mancuernas: 4 de 10 lb (5 kg), 3 de 2,5 y 3 de 1,25 por lado.
    #expect(misDiscos.pesos(para: militar).last == 72.5)
    #expect(misDiscos.montaje(9.5, para: press) == "Por lado: 1 de 2,5 kg + 1 de 1,25 kg"
            || misDiscos.montaje(9.5, para: press) == "Por lado: 1 de 2.5 kg + 1 de 1.25 kg")
    #expect(misDiscos.montaje(8, para: press) == nil)
    let pierna = Generador.generar(grupo: .pierna, minutos: 45, inventario: misDiscos, historial: [])
    #expect(pierna.contains { $0.ejercicioId == "peso-muerto" || $0.ejercicioId == "hip-thrust" })
}

@Test func noSeRepiteUnPesoQueNoSePuedeMontar() {
    let goblet = Catalogo.ejercicio("goblet")!
    let anterior = Entreno(fecha: dia(20), grupo: .pierna, lugar: .casa, ejercicios: [
        EjercicioHecho(ejercicioId: "goblet", series: [SerieHecha(pesoKg: 22.5, reps: 9), SerieHecha(pesoKg: 22.5, reps: 9)]),
    ])
    let propuesta = Progresion.conPeso(goblet, repsMin: 8, repsMax: 12, inventario: misDiscos,
                                       historial: [anterior], condicion: Condicion())
    #expect(propuesta.pesoKg == 22)
}

@Test func lasSeriesDeAproximacionSubenHastaElPesoDeTrabajo() {
    let series = Calentamiento.aproximacion(9.5, pesos: [2, 4.5, 7, 9.5])
    #expect(series.map(\.kg) == [2, 4.5, 7])
    #expect(Calentamiento.aproximacion(2, pesos: [2, 4.5]).isEmpty)
}

@Test func laDescargaSePosponeSiSigueMejorando() {
    func con(_ d: Int, _ kg: Double) -> Entreno {
        Entreno(fecha: dia(d), grupo: .torso, lugar: .casa, ejercicios: ["press-mancuernas", "curl"].map {
            EjercicioHecho(ejercicioId: $0, series: [SerieHecha(pesoKg: kg, reps: 10)])
        })
    }
    let igual = (1...5).map { con(21 - $0 * 7, 10) }
    #expect(Descarga.aviso(igual, hoy: dia(22), calendario: calendario)?.activa == true)
    let subiendo = (1...5).map { con(21 - $0 * 7, 20 - Double($0)) }
    #expect(Descarga.aviso(subiendo, hoy: dia(22), calendario: calendario)?.activa == false)
}
