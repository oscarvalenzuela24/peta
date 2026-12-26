import Foundation

/// El turno que se guardaba en la 0.4. Solo se lee para convertirlo en `Horario`.
public struct Turno: Codable, Sendable, Equatable {
    public enum Tipo: String, Codable, Sendable {
        case fijo, diaSiDiaNo, semanaSiSemanaNo
    }

    public enum Reparto: String, Codable, Sendable, CaseIterable {
        case completo, torsoPierna, empujeTiron

        public var grupos: [Grupo] {
            switch self {
            case .completo: [.completo]
            case .torsoPierna: [.torso, .pierna]
            case .empujeTiron: [.empuje, .tiron, .pierna]
            }
        }

        /// Días seguidos de entreno antes de pedir descanso.
        var seguidos: Int {
            switch self {
            case .completo: 1
            case .torsoPierna: 2
            case .empujeTiron: 3
            }
        }
    }

    public var tipo = Tipo.diaSiDiaNo
    public var ancla = Date.now
    public var diasLibre: Set<Int> = [2, 4, 6]
    public var diasTrabajo: Set<Int> = [3, 5]
    public var entrenaTrabajando = false
    public var hora = 18
    public var minuto = 0
    public var minutosLibre = 45
    public var minutosTrabajo = 20
    public var reparto = Reparto.completo

    public init() {}
}
