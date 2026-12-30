import Foundation
import Testing
@testable import PetaCore

// Cifras inventadas.

private let hoy = Date(timeIntervalSinceReferenceDate: 820_000_000)
private func hace(_ dias: Double) -> Date { hoy.addingTimeInterval(-dias * 86_400) }
private var calendario: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "UTC")!
    c.firstWeekday = 2
    return c
}

private let equipo = Inventario(barraKg: 10, discos: Discos(
    barra: [Disco(peso: 10, libras: true, cantidad: 8)],
    mancuerna: [Disco(peso: 2.5, cantidad: 8), Disco(peso: 1.25, cantidad: 8)], mangoKg: 2))

@Test func lasLibrasSeCierranAKilos() {
    let pares: [(Double, Double)] = [(2.5, 1.25), (5, 2.5), (10, 5), (25, 12.5), (35, 15), (45, 20)]
    for (lb, kg) in pares { #expect(Disco(peso: lb, libras: true, cantidad: 2).kg == kg) }
    #expect(Disco(peso: 1.25, cantidad: 2).kg == 1.25)
    let militar = Catalogo.ejercicio("militar")!
    #expect(equipo.pesos(para: militar).allSatisfy { ($0 / 2.5).rounded() * 2.5 == $0 })
    #expect(equipo.montaje(20, para: militar) == "Por lado: 1 de 5 kg")
}

@Test func loApuntadoConLibrasExactasSeConvierteUnaVez() throws {
    func entreno(_ kilos: Double) -> Entreno {
        Entreno(fecha: hace(3), grupo: .torso, lugar: .casa, ejercicios: [
            EjercicioHecho(ejercicioId: "militar", series: [SerieHecha(pesoKg: kilos, reps: 10)]),
        ])
    }
    var viejo = Estado()
    viejo.perfil = Perfil(sexo: .hombre, nacimiento: hace(11_000), alturaCm: 175, actividad: .moderada, objetivo: .mantener)
    viejo.casa = equipo
    viejo.librasCerradas = false
    // Una de 10 lb por lado, dos por lado con 2,5, solo kilos y un peso que no se puede montar.
    viejo.entrenos = [entreno(19.07), entreno(33.14), entreno(15), entreno(21.3)]
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "estado.json")
    let almacen = Almacen(url: url)
    try almacen.guardar(viejo)
    let leido = try almacen.cargar()
    #expect(leido.entrenos.map { $0.ejercicios[0].series[0].pesoKg } == [20, 35, 15, 21.3])
    #expect(leido.librasCerradas)
    #expect(FileManager.default.fileExists(
        atPath: url.deletingLastPathComponent().appending(path: "antes-de-cerrar-libras.json").path))
    try almacen.guardar(leido)
    #expect(try almacen.cargar() == leido)

    #expect(try Almacen.leer(copia: Almacen.copia(viejo)).entrenos == leido.entrenos)
    #expect(throws: (any Error).self) { try Almacen.leer(copia: Data("{}".utf8)) }
}

@Test func elPesoCambiaEntreSeries() {
    let paso = EjercicioPlan(ejercicioId: "militar", series: 3, repsMin: 8, repsMax: 12, pesoKg: 40, descansoSeg: 90)
    func tras(_ reps: Int) -> (serie: SerieHecha, motivo: String?) {
        var curso = EnCurso(inicio: hoy, grupo: .torso, lugar: .casa, plan: [paso])
        curso.marcar(0, serie: SerieHecha(pesoKg: 40, reps: reps), ahora: hoy)
        return curso.sugerida(0, inventario: equipo)
    }
    #expect(tras(10).serie == SerieHecha(pesoKg: 40, reps: 10))
    #expect(tras(7).motivo == nil)
    #expect(tras(4).serie.pesoKg! < 40)
    #expect(tras(4).serie.reps == 8)
    #expect(tras(16).serie.pesoKg == 42.5)

    // La próxima vez se empieza por el peso que salió bien.
    let hecho = Entreno(fecha: hace(3), grupo: .torso, lugar: .casa, ejercicios: [
        EjercicioHecho(ejercicioId: "militar", series: [(40.0, 4), (35, 9), (35, 8)].map { SerieHecha(pesoKg: $0.0, reps: $0.1) }),
    ])
    #expect(Progresion.conPeso(Catalogo.ejercicio("militar")!, repsMin: 8, repsMax: 12, inventario: equipo,
                               historial: [hecho], condicion: Condicion()).pesoKg == 35)
}

@Test func lasParejasSeAlternan() {
    func paso(_ id: String, _ series: Int, _ descanso: Int = 60) -> EjercicioPlan {
        EjercicioPlan(ejercicioId: id, series: series, repsMin: 10, repsMax: 15, pesoKg: nil, descansoSeg: descanso)
    }
    let plan = Generador.emparejar([paso("militar", 3), paso("curl", 3), paso("elevacion-lateral", 2), paso("plancha", 2),
                                    paso("caminata", 1, 0)])
    // Dos con mancuernas no: habría que cambiar discos.
    #expect(plan.map(\.ejercicioId) == ["militar", "curl", "plancha", "elevacion-lateral", "caminata"])
    #expect(plan.map(\.pareja) == [nil, 1, 1, nil, nil])

    var curso = EnCurso(inicio: hoy, grupo: .torso, lugar: .casa, plan: plan)
    var orden: [Int] = []
    var descansos: [Double] = []
    while let i = curso.actual {
        orden.append(i)
        curso.marcar(i, serie: SerieHecha(pesoKg: nil, reps: 10), ahora: hoy)
        descansos.append(curso.finDescanso?.timeIntervalSince(hoy) ?? 0)
    }
    #expect(orden == [0, 0, 0, 1, 2, 1, 2, 1, 3, 3, 4])
    #expect(Array(descansos[3...5]) == [15, 60, 15])
}

@Test func unaSerieSePuedeCorregirYBorrar() {
    let plan = [EjercicioPlan(ejercicioId: "plancha", series: 2, repsMin: 30, repsMax: 60, pesoKg: nil, descansoSeg: 60)]
    var curso = EnCurso(inicio: hoy, grupo: .torso, lugar: .casa, plan: plan)
    for _ in 0..<2 { curso.marcar(0, serie: SerieHecha(pesoKg: nil, reps: 300), ahora: hoy) }
    curso.valorar("plancha", .facil)
    curso.corregir(0, serie: 0, por: SerieHecha(pesoKg: nil, reps: 30))
    #expect(curso.hechas[0].map(\.reps) == [30, 300])
    curso.corregir(0, serie: 1, por: nil)
    #expect(curso.hechas[0].map(\.reps) == [30])
    #expect(curso.actual == 0)
    #expect(curso.sensaciones?["plancha"] == nil)
    curso.corregir(0, serie: 7, por: nil)
    #expect(curso.hechas[0].count == 1)
}

@Test func laFuerzaYLaCinturaCorrigenALaBascula() {
    func estado(_ kgSemana: Double, musculoSemana: Double, fuerza: Double) -> Estado {
        var estado = Estado()
        estado.perfil = Perfil(sexo: .hombre, nacimiento: hace(11_000), alturaCm: 175, actividad: .moderada,
                               objetivo: .perderGrasa)
        estado.pesadas = [24.0, 20, 17, 13, 10, 6, 3, 0].map { dias in
            let semanas = (24 - dias) / 7
            var pesada = Pesada(fecha: hace(dias), pesoKg: 80 + kgSemana * semanas)
            pesada.esqueleticoKg = 34 + musculoSemana * semanas
            return pesada
        }
        estado.entrenos = [(20.0, 1.0), (5, fuerza)].map { dias, factor in
            Entreno(fecha: hace(dias), grupo: .torso, lugar: .casa, ejercicios: ["militar", "curl"].map {
                EjercicioHecho(ejercicioId: $0, series: [SerieHecha(pesoKg: 20 * factor, reps: 10)])
            })
        }
        return estado
    }
    func caso(_ estado: Estado) -> Caso? { Ajustador.analizar(estado, hoy: hoy, calendario: calendario)?.caso }
    #expect(caso(estado(-0.4, musculoSemana: -0.5, fuerza: 1.05)) == .bien)
    #expect(caso(estado(-0.4, musculoSemana: -0.5, fuerza: 0.85)) == .pierdeMusculo)

    var parado = estado(0, musculoSemana: 0, fuerza: 1)
    #expect(caso(parado) == .noBaja)
    parado.pesadas[0].cinturaCm = 90
    parado.pesadas[7].cinturaCm = 88
    #expect(caso(parado) == .recomposicion)
    #expect(Revision.consejos(parado, hoy: hoy, calendario: calendario).contains { $0.titulo == "Vigila la cintura" })
}

@Test func unPesoRaroPregunta() {
    let anterior = [Pesada(fecha: hace(3), pesoKg: 80)]
    #expect(Tendencia.sospecha(81, fecha: hoy, pesadas: anterior) == nil)
    #expect(Tendencia.sospecha(88, fecha: hoy, pesadas: anterior) != nil)
    #expect(Tendencia.sospecha(88, fecha: hoy, pesadas: []) == nil)
}
