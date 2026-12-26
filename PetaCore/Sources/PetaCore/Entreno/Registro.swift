import Foundation

public struct SerieHecha: Codable, Sendable, Equatable {
    /// `nil` en ejercicios sin peso. Con mancuernas es el peso de una.
    public var pesoKg: Double?
    /// Repeticiones, segundos o minutos según el ejercicio.
    public var reps: Int

    public init(pesoKg: Double?, reps: Int) {
        self.pesoKg = pesoKg
        self.reps = reps
    }

    /// 1RM estimado (Epley).
    public var unaRepMax: Double? {
        guard let pesoKg, pesoKg > 0, reps > 0 else { return nil }
        return reps == 1 ? pesoKg : pesoKg * (1 + Double(reps) / 30)
    }
}

public struct EjercicioPlan: Codable, Sendable, Equatable {
    public var ejercicioId: String
    public var series: Int
    public var repsMin: Int
    public var repsMax: Int
    public var pesoKg: Double?
    public var descansoSeg: Int
}

public struct EjercicioHecho: Codable, Sendable, Equatable {
    public var ejercicioId: String
    public var series: [SerieHecha]

    public init(ejercicioId: String, series: [SerieHecha]) {
        self.ejercicioId = ejercicioId
        self.series = series
    }
}

public struct Entreno: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var fecha: Date
    public var grupo: Grupo
    public var lugar: Lugar
    public var ejercicios: [EjercicioHecho]

    public init(id: UUID = UUID(), fecha: Date, grupo: Grupo, lugar: Lugar, ejercicios: [EjercicioHecho]) {
        self.id = id
        self.fecha = fecha
        self.grupo = grupo
        self.lugar = lugar
        self.ejercicios = ejercicios
    }
}

/// El entreno a medias; se guarda para no perderlo si se cierra la app.
public struct EnCurso: Codable, Sendable, Equatable {
    public var inicio: Date
    public var grupo: Grupo
    public var lugar: Lugar
    public var plan: [EjercicioPlan]
    public var hechas: [[SerieHecha]]
    public var finDescanso: Date?

    public init(inicio: Date, grupo: Grupo, lugar: Lugar, plan: [EjercicioPlan]) {
        self.inicio = inicio
        self.grupo = grupo
        self.lugar = lugar
        self.plan = plan
        hechas = Array(repeating: [], count: plan.count)
    }

    /// El primer ejercicio al que le quedan series.
    public var actual: Int? {
        plan.indices.first { hechas[$0].count < plan[$0].series }
    }

    public mutating func marcar(_ indice: Int, serie: SerieHecha, ahora: Date) {
        guard plan.indices.contains(indice) else { return }
        hechas[indice].append(serie)
        finDescanso = actual == nil || plan[indice].descansoSeg == 0
            ? nil : ahora.addingTimeInterval(Double(plan[indice].descansoSeg))
    }

    /// La serie que se apunta si no se cambia nada: la anterior o lo planificado.
    public func propuesta(_ indice: Int) -> SerieHecha {
        hechas[indice].last ?? SerieHecha(pesoKg: plan[indice].pesoKg, reps: plan[indice].repsMin)
    }

    /// `nil` si no se hizo ninguna serie.
    public func terminar(fecha: Date) -> Entreno? {
        let ejercicios = zip(plan, hechas)
            .filter { !$0.1.isEmpty }
            .map { EjercicioHecho(ejercicioId: $0.0.ejercicioId, series: $0.1) }
        return ejercicios.isEmpty ? nil : Entreno(fecha: fecha, grupo: grupo, lugar: lugar, ejercicios: ejercicios)
    }
}

public enum Historial {
    public static func ultimaVez(_ ejercicioId: String, en entrenos: [Entreno]) -> [SerieHecha]? {
        entrenos.sorted { $0.fecha > $1.fecha }
            .lazy.compactMap { $0.ejercicios.first { $0.ejercicioId == ejercicioId }?.series }
            .first
    }

    public static func record(_ ejercicioId: String, en entrenos: [Entreno]) -> Double? {
        entrenos.flatMap(\.ejercicios)
            .filter { $0.ejercicioId == ejercicioId }
            .flatMap(\.series)
            .compactMap(\.unaRepMax)
            .max()
    }
}
