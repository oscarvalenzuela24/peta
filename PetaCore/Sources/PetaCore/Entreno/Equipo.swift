import Foundation

public enum Lugar: String, Codable, Sendable, CaseIterable {
    case casa, gimnasio
}

public enum Aparato: String, Codable, Sendable, CaseIterable {
    case mancuernas, barra, bancoInclinable, bancoAbdominal, torre, trx, eliptica, caminadora
}

/// Un tipo de disco y cuántos hay en total.
public struct Disco: Codable, Sendable, Equatable {
    public var peso: Double
    public var libras: Bool
    public var cantidad: Int

    public init(peso: Double, libras: Bool = false, cantidad: Int) {
        self.peso = peso
        self.libras = libras
        self.cantidad = cantidad
    }

    public var kg: Double { libras ? peso * 0.45359237 : peso }

    public var texto: String {
        "\(peso.formatted(.number.precision(.fractionLength(0...2)))) \(libras ? "lb" : "kg")"
    }
}

/// Barra y mancuernas que se arman con discos.
public struct Discos: Codable, Sendable, Equatable {
    /// Solo entran en la barra.
    public var barra: [Disco]
    /// Entran en las mancuernas y también en la barra.
    public var mancuerna: [Disco]
    /// Lo que pesa una mancuerna sin discos.
    public var mangoKg: Double

    public init(barra: [Disco] = [], mancuerna: [Disco] = [], mangoKg: Double = 2) {
        self.barra = barra
        self.mancuerna = mancuerna
        self.mangoKg = mangoKg
    }
}

public struct Inventario: Codable, Sendable, Equatable {
    public var aparatos: Set<Aparato>
    /// Peso de cada mancuerna disponible.
    public var mancuernasKg: [Double]
    public var barraKg: Double
    public var discosKg: [Double]
    /// Con discos contados, mandan sobre las dos listas anteriores.
    public var discos: Discos?

    public init(aparatos: Set<Aparato> = Set(Aparato.allCases),
                mancuernasKg: [Double] = [2.5, 5, 7.5, 10, 12.5, 15, 17.5, 20],
                barraKg: Double = 20,
                discosKg: [Double] = [1.25, 2.5, 5, 10, 15, 20], discos: Discos? = nil) {
        self.aparatos = aparatos
        self.mancuernasKg = mancuernasKg
        self.barraKg = barraKg
        self.discosKg = discosKg
        self.discos = discos
    }

    /// Qué se puede poner a cada lado: gramos y los discos que hacen falta, los menos posibles.
    private func lados(_ ejercicio: Ejercicio) -> [Int: [Disco]]? {
        guard let discos, ejercicio.carga != .corporal else { return nil }
        // En la barra va todo; con dos mancuernas, cada disco se reparte entre cuatro extremos.
        let disponibles = ejercicio.carga == .barra ? discos.barra + discos.mancuerna : discos.mancuerna
        let extremos = ejercicio.carga == .mancuernas && !ejercicio.unaMancuerna ? 4 : 2
        var lados: [Int: [Disco]] = [0: []]
        for disco in disponibles.sorted(by: { $0.kg > $1.kg }) {
            let gramos = Int((disco.kg * 1000).rounded())
            for (suma, usados) in lados {
                for n in stride(from: 1, through: disco.cantidad / extremos, by: 1) {
                    let total = suma + n * gramos
                    if total > 0, (lados[total]?.count ?? .max) > usados.count + n {
                        lados[total] = usados + Array(repeating: disco, count: n)
                    }
                }
            }
        }
        return lados
    }

    private func vacio(_ ejercicio: Ejercicio) -> Double {
        ejercicio.carga == .barra ? barraKg : discos?.mangoKg ?? 0
    }

    private func total(_ gramos: Int, _ ejercicio: Ejercicio) -> Double {
        ((vacio(ejercicio) + 2 * Double(gramos) / 1000) * 100).rounded() / 100
    }

    /// Los pesos que de verdad se pueden montar para un ejercicio, de menor a mayor.
    public func pesos(para ejercicio: Ejercicio) -> [Double] {
        if let lados = lados(ejercicio) { return lados.keys.map { total($0, ejercicio) }.sorted() }
        switch ejercicio.carga {
        case .corporal: return []
        case .mancuernas: return mancuernasKg.sorted()
        case .barra:
            let paso = 2 * (discosKg.min() ?? 1.25)
            return (0...80).map { barraKg + Double($0) * paso }
        }
    }

    /// Los discos de cada lado para un peso; `nil` si no hay discos contados o no sale justo.
    public func montaje(_ kilos: Double, para ejercicio: Ejercicio) -> String? {
        guard let usados = lados(ejercicio)?.first(where: { abs(total($0.key, ejercicio) - kilos) < 0.01 })?.value
        else { return nil }
        if usados.isEmpty { return ejercicio.carga == .barra ? "La barra sola" : "La mancuerna sola" }
        var cuenta: [(disco: Disco, n: Int)] = []
        for disco in usados {
            if let i = cuenta.firstIndex(where: { $0.disco == disco }) {
                cuenta[i].n += 1
            } else {
                cuenta.append((disco, 1))
            }
        }
        return "Por lado: " + cuenta.map { "\($0.n) de \($0.disco.texto)" }.joined(separator: " + ")
    }
}

extension Ejercicio {
    /// Se hace con una sola mancuerna, así que admite todos sus discos.
    public var unaMancuerna: Bool {
        ["goblet", "remo-mancuerna", "triceps-frances", "patada-triceps"].contains(id)
    }
}
