import Foundation

public enum Lugar: String, Codable, Sendable, CaseIterable {
    case casa, gimnasio
}

public enum Aparato: String, Codable, Sendable, CaseIterable {
    case mancuernas, barra, bancoInclinable, bancoAbdominal, torre, trx, eliptica, caminadora
}

public struct Inventario: Codable, Sendable, Equatable {
    public var aparatos: Set<Aparato>
    /// Peso de cada mancuerna disponible.
    public var mancuernasKg: [Double]
    public var barraKg: Double
    public var discosKg: [Double]

    public init(aparatos: Set<Aparato> = Set(Aparato.allCases),
                mancuernasKg: [Double] = [2.5, 5, 7.5, 10, 12.5, 15, 17.5, 20],
                barraKg: Double = 20,
                discosKg: [Double] = [1.25, 2.5, 5, 10, 15, 20]) {
        self.aparatos = aparatos
        self.mancuernasKg = mancuernasKg
        self.barraKg = barraKg
        self.discosKg = discosKg
    }
}
