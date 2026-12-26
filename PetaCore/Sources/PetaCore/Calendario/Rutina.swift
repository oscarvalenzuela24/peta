import Foundation

public enum Grupo: String, Codable, Sendable, CaseIterable {
    case completo, torso, pierna, empuje, tiron, cardio

    /// Dos grupos chocan si no conviene entrenarlos en días seguidos.
    public func choca(con otro: Grupo) -> Bool {
        if self == .cardio || otro == .cardio { return false }
        if self == .completo || otro == .completo { return true }
        if self == otro { return true }
        let torsos: Set<Grupo> = [.torso, .empuje, .tiron]
        return (self == .torso && torsos.contains(otro)) || (otro == .torso && torsos.contains(self))
    }
}

public struct DiaEntreno: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    /// Como en `Calendar`: 1 = domingo … 7 = sábado.
    public var diaSemana: Int
    public var hora: Int
    public var minuto: Int
    public var duracionMin: Int
    public var grupo: Grupo

    public init(id: UUID = UUID(), diaSemana: Int, hora: Int, minuto: Int = 0, duracionMin: Int, grupo: Grupo) {
        self.id = id
        self.diaSemana = diaSemana
        self.hora = hora
        self.minuto = minuto
        self.duracionMin = duracionMin
        self.grupo = grupo
    }
}

public struct Bloqueo: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var desde: Date
    /// Inclusive.
    public var hasta: Date
    /// `nil`: no se puede entrenar. Con valor: se entrena como mucho esos minutos.
    public var maxMinutos: Int?

    public init(id: UUID = UUID(), desde: Date, hasta: Date, maxMinutos: Int? = nil) {
        self.id = id
        self.desde = desde
        self.hasta = hasta
        self.maxMinutos = maxMinutos
    }
}

public struct Sesion: Sendable, Equatable, Identifiable {
    public var id: String { "\(plan.id)-\(diaOriginal.timeIntervalSince1970)" }
    public let plan: DiaEntreno
    public let diaOriginal: Date
    /// Inicio del entreno; `nil` si no ha cabido en ningún sitio.
    public let inicio: Date?
    public let duracionMin: Int
    public let movida: Bool

    public var recortada: Bool { inicio != nil && duracionMin < plan.duracionMin }
}
