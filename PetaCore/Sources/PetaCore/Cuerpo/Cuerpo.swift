import Foundation

public enum FuentePesada: String, Codable, Sendable {
    case manual, bascula
}

public struct Pesada: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var fecha: Date
    public var pesoKg: Double
    public var grasaPct: Double?
    public var fuente: FuentePesada
    public var aguaPct: Double?
    public var musculoKg: Double?
    public var esqueleticoKg: Double?
    public var proteinaPct: Double?
    public var huesoKg: Double?
    public var grasaVisceral: Double?
    public var metabolismoBasal: Double?
    public var magraKg: Double?
    public var edadCorporal: Double?
    public var pulso: Double?
    public var puntuacion: Double?
    /// Con cinta métrica, a la altura del ombligo.
    public var cinturaCm: Double?

    public init(id: UUID = UUID(), fecha: Date, pesoKg: Double, grasaPct: Double? = nil,
                fuente: FuentePesada = .manual, aguaPct: Double? = nil, musculoKg: Double? = nil) {
        self.id = id
        self.fecha = fecha
        self.pesoKg = pesoKg
        self.grasaPct = grasaPct
        self.fuente = fuente
        self.aguaPct = aguaPct
        self.musculoKg = musculoKg
    }
}

/// Los datos que la báscula enseña en Huawei Salud, además del peso y el IMC (que se calcula), y la cintura.
public enum Indicador: String, Sendable, CaseIterable, Identifiable {
    case grasa, esqueletico, musculo, agua, proteina, hueso, visceral, metabolismo, magra, edadCorporal, pulso, puntuacion, cintura

    public var id: String { rawValue }

    public var nombre: String {
        switch self {
        case .grasa: "Grasa corporal"
        case .esqueletico: "Músculo esquelético"
        case .musculo: "Masa muscular"
        case .agua: "Agua corporal"
        case .proteina: "Proteína"
        case .hueso: "Masa ósea"
        case .visceral: "Grasa visceral"
        case .metabolismo: "Metabolismo basal"
        case .magra: "Masa libre de grasa"
        case .edadCorporal: "Edad corporal"
        case .pulso: "Frecuencia cardíaca"
        case .puntuacion: "Puntuación"
        case .cintura: "Cintura"
        }
    }

    public var unidad: String {
        switch self {
        case .grasa, .agua, .proteina: "%"
        case .esqueletico, .musculo, .hueso, .magra: "kg"
        case .visceral: "nivel"
        case .metabolismo: "kcal"
        case .edadCorporal: "años"
        case .pulso: "lpm"
        case .puntuacion: "pts"
        case .cintura: "cm"
        }
    }

    /// Valores que se aceptan al apuntarlo.
    public var rango: ClosedRange<Double> {
        switch self {
        case .grasa: 3...70
        case .esqueletico: 5...80
        case .musculo: 10...120
        case .agua: 20...80
        case .proteina: 5...35
        case .hueso: 0.5...8
        case .visceral: 1...60
        case .metabolismo: 500...5000
        case .magra: 20...150
        case .edadCorporal: 10...100
        case .pulso: 30...220
        case .puntuacion: 0...100
        case .cintura: 40...200
        }
    }

    /// `true` si mejorar es bajar.
    public var mejorBajar: Bool {
        switch self {
        case .grasa, .visceral, .edadCorporal, .pulso, .cintura: true
        default: false
        }
    }

    public var campo: WritableKeyPath<Pesada, Double?> {
        switch self {
        case .grasa: \.grasaPct
        case .esqueletico: \.esqueleticoKg
        case .musculo: \.musculoKg
        case .agua: \.aguaPct
        case .proteina: \.proteinaPct
        case .hueso: \.huesoKg
        case .visceral: \.grasaVisceral
        case .metabolismo: \.metabolismoBasal
        case .magra: \.magraKg
        case .edadCorporal: \.edadCorporal
        case .pulso: \.pulso
        case .puntuacion: \.puntuacion
        case .cintura: \.cinturaCm
        }
    }
}

public struct Punto: Sendable, Equatable, Identifiable {
    public let fecha: Date
    public let valor: Double
    public var id: Date { fecha }

    public init(fecha: Date, valor: Double) {
        self.fecha = fecha
        self.valor = valor
    }
}

public struct MetricasCuerpo: Sendable, Equatable {
    public let imc: Double
    public let grasaPct: Double
    /// `true` si la grasa sale de la fórmula de Deurenberg y no de la báscula.
    public let grasaEstimada: Bool
    public let masaMagraKg: Double
    public let tmb: Double
    public let gastoDiario: Double
    public let caloriasObjetivo: Double
    public let proteinaG: Double

    public init(perfil: Perfil, pesada: Pesada, calendario: Calendar) {
        let edad = Double(perfil.edad(en: pesada.fecha, calendario: calendario))
        let metros = perfil.alturaCm / 100
        let peso = pesada.pesoKg
        imc = peso / (metros * metros)

        let hombre = perfil.sexo == .hombre
        let deurenberg = 1.2 * imc + 0.23 * edad - (hombre ? 10.8 : 0) - 5.4
        grasaEstimada = pesada.grasaPct == nil
        grasaPct = pesada.grasaPct ?? max(deurenberg, 3)
        masaMagraKg = peso * (1 - grasaPct / 100)

        // El de la báscula manda; si no, Katch-McArdle con grasa medida o Mifflin-St Jeor.
        tmb = pesada.metabolismoBasal ?? (pesada.grasaPct != nil
            ? 370 + 21.6 * masaMagraKg
            : 10 * peso + 6.25 * perfil.alturaCm - 5 * edad + (hombre ? 5 : -161))
        gastoDiario = tmb * perfil.actividad.factor
        // Nunca por debajo del metabolismo basal.
        // A un menor no se le pone déficit.
        let ajuste = edad < 18 ? max(perfil.objetivo.ajusteCalorico, 1) : perfil.objetivo.ajusteCalorico
        caloriasObjetivo = max(gastoDiario * ajuste, tmb)
        proteinaG = peso * perfil.objetivo.proteinaPorKg
    }
}

public enum Tendencia {
    /// Lo que ha cambiado la cintura en unos dos meses; `nil` sin dos medidas separadas al menos dos semanas.
    public static func cintura(_ pesadas: [Pesada], hoy: Date) -> Double? {
        let puntos = serie(.cintura, pesadas).filter { hoy.timeIntervalSince($0.fecha) <= 60 * 86_400 }
        guard let primera = puntos.first, let ultima = puntos.last,
              ultima.fecha.timeIntervalSince(primera.fecha) >= 14 * 86_400 else { return nil }
        return ultima.valor - primera.valor
    }

    /// Una pregunta si el peso se aleja mucho del anterior: casi siempre es un error al apuntarlo.
    public static func sospecha(_ kilos: Double, fecha: Date, pesadas: [Pesada]) -> String? {
        guard let anterior = pesadas.filter({ $0.fecha < fecha }).max(by: { $0.fecha < $1.fecha }) else { return nil }
        let dias = max(fecha.timeIntervalSince(anterior.fecha) / 86_400, 1)
        let cambio = kilos - anterior.pesoKg
        guard abs(cambio) > anterior.pesoKg * min(0.03 + dias * 0.002, 0.15) else { return nil }
        let cuanto = abs(cambio).formatted(.number.precision(.fractionLength(0...1)))
        return "Son \(cuanto) kg \(cambio > 0 ? "más" : "menos") que la última vez. ¿Está bien escrito?"
    }

    /// Los valores apuntados de un indicador, del más antiguo al más reciente.
    public static func serie(_ indicador: Indicador, _ pesadas: [Pesada]) -> [Punto] {
        pesadas.sorted { $0.fecha < $1.fecha }.compactMap { pesada in
            pesada[keyPath: indicador.campo].map { Punto(fecha: pesada.fecha, valor: $0) }
        }
    }

    /// Media de las pesadas de los 7 días naturales que acaban en el día de cada pesada.
    public static func mediaMovil(_ pesadas: [Pesada], calendario: Calendar) -> [(fecha: Date, pesoKg: Double)] {
        let orden = pesadas.sorted { $0.fecha < $1.fecha }
        return orden.map { actual in
            let dia = calendario.startOfDay(for: actual.fecha)
            let desde = calendario.date(byAdding: .day, value: -6, to: dia)!
            let ventana = orden.filter { $0.fecha >= desde && $0.fecha <= actual.fecha }
            return (actual.fecha, ventana.reduce(0) { $0 + $1.pesoKg } / Double(ventana.count))
        }
    }
}
