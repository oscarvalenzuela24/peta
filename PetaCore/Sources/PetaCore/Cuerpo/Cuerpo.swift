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

        // Katch-McArdle con grasa medida; si no, Mifflin-St Jeor.
        tmb = pesada.grasaPct != nil
            ? 370 + 21.6 * masaMagraKg
            : 10 * peso + 6.25 * perfil.alturaCm - 5 * edad + (hombre ? 5 : -161)
        gastoDiario = tmb * perfil.actividad.factor
        // Nunca por debajo del metabolismo basal.
        caloriasObjetivo = max(gastoDiario * perfil.objetivo.ajusteCalorico, tmb)
        proteinaG = peso * perfil.objetivo.proteinaPorKg
    }
}

public enum Tendencia {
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
