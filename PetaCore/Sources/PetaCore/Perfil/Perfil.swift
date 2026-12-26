import Foundation

public enum Sexo: String, Codable, Sendable, CaseIterable {
    case hombre, mujer
}

public enum Actividad: String, Codable, Sendable, CaseIterable {
    case sedentaria, ligera, moderada, alta

    public var factor: Double {
        switch self {
        case .sedentaria: 1.2
        case .ligera: 1.375
        case .moderada: 1.55
        case .alta: 1.725
        }
    }
}

public enum Objetivo: String, Codable, Sendable, CaseIterable {
    case perderGrasa, mantener, ganarMusculo

    var ajusteCalorico: Double {
        switch self {
        case .perderGrasa: 0.8
        case .mantener: 1.0
        case .ganarMusculo: 1.1
        }
    }

    var proteinaPorKg: Double {
        switch self {
        case .perderGrasa: 2.0
        case .mantener: 1.6
        case .ganarMusculo: 1.8
        }
    }
}

public struct Perfil: Codable, Sendable, Equatable {
    public var sexo: Sexo
    public var nacimiento: Date
    public var alturaCm: Double
    public var actividad: Actividad
    public var objetivo: Objetivo

    public init(sexo: Sexo, nacimiento: Date, alturaCm: Double, actividad: Actividad, objetivo: Objetivo) {
        self.sexo = sexo
        self.nacimiento = nacimiento
        self.alturaCm = alturaCm
        self.actividad = actividad
        self.objetivo = objetivo
    }

    public func edad(en fecha: Date, calendario: Calendar) -> Int {
        calendario.dateComponents([.year], from: nacimiento, to: fecha).year ?? 0
    }
}
