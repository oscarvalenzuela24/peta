import Foundation

/// Cómo se sintió un ejercicio al acabarlo.
public enum Sensacion: String, Codable, Sendable, CaseIterable {
    case facil, justo, duro, fallo
}

/// Cada cuánto subir: cuántas sesiones completas seguidas hacen falta.
public enum Ritmo: String, Codable, Sendable, CaseIterable {
    case rapido, normal, suave

    public var sesiones: Int {
        switch self {
        case .rapido: 1
        case .normal: 2
        case .suave: 3
        }
    }
}

/// Lo que se ha levantado en un ejercicio, dicho por la persona. Con mancuernas es el peso de una.
public struct Marca: Codable, Sendable, Equatable {
    public var pesoKg: Double
    public var reps: Int
    public var sensacion: Sensacion
    public var fecha: Date

    public init(pesoKg: Double, reps: Int, sensacion: Sensacion, fecha: Date) {
        self.pesoKg = pesoKg
        self.reps = reps
        self.sensacion = sensacion
        self.fecha = fecha
    }
}

/// El resultado del test inicial. `nil` en una prueba es «no lo sé».
public struct Condicion: Codable, Sendable, Equatable {
    /// Repeticiones seguidas bien hechas.
    public var flexiones: Int?
    public var sentadillas: Int?
    /// Segundos.
    public var plancha: Int?
    public var dominadas: Int?
    /// Ejercicios que no puede hacer o le molestan.
    public var excluidos: Set<String> = []
    public var marcas: [String: Marca] = [:]
    public var ritmo = Ritmo.normal
    /// Ejercicios cambiados por otro. Opcional para poder leer lo guardado antes.
    public var sustituciones: [String: String]?
    /// Cuándo se hizo el test.
    public var fecha: Date?

    public init() {}

    /// Ejercicios que según el test le quedan grandes: solo salen si no hay otro.
    var flojos: Set<String> {
        var lista: Set<String> = []
        if let flexiones {
            if flexiones < 5 { lista.insert("flexiones") }
            if flexiones < 8 { lista.insert("pica") }
            if flexiones < 10 { lista.insert("fondos") }
        }
        if let dominadas, dominadas < 3 { lista.insert("dominadas") }
        // Las versiones fáciles solo cuando hacen falta.
        if (flexiones ?? 100) >= 10 { lista.insert("flexiones-inclinadas") }
        if (flexiones ?? 100) < 10 { lista.insert("flexiones-diamante") }
        if (dominadas ?? 100) >= 8 { lista.insert("dominadas-negativas") }
        return lista
    }

    /// Cuántas repeticiones aguanta de un ejercicio sin peso, si el test lo dice.
    func maximo(_ ejercicioId: String) -> Int? {
        switch ejercicioId {
        case "flexiones": flexiones
        case "pica", "fondos": flexiones.map { Int(Double($0) * 0.6) }
        case "sentadilla", "sentadilla-trx", "puente": sentadillas
        case "zancada": sentadillas.map { Int(Double($0) * 0.6) }
        case "dominadas": dominadas
        case "flexiones-inclinadas": flexiones.map { Int(Double($0) * 1.5) + 2 }
        case "dominadas-negativas": 6
        case "flexiones-diamante": flexiones.map { max($0 / 2, 1) }
        case "plancha": plancha
        default: nil
        }
    }
}
