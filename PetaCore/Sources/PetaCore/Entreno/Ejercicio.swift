import Foundation

public enum Patron: String, Sendable {
    case sentadilla, zancada, bisagra, empujeHorizontal, empujeVertical, tironHorizontal, tironVertical, core, cardio
}

public enum Carga: Sendable {
    case mancuernas, barra, corporal
}

public enum Medida: Sendable {
    case repeticiones, segundos, minutos

    public var texto: String {
        switch self {
        case .repeticiones: "reps"
        case .segundos: "s"
        case .minutos: "min"
        }
    }
}

public struct Ejercicio: Sendable, Identifiable {
    public let id: String
    public let nombre: String
    public let patron: Patron
    public let requiere: Set<Aparato>
    public let carga: Carga
    public let medida: Medida

    init(_ id: String, _ nombre: String, _ patron: Patron, _ requiere: Set<Aparato> = [],
         _ carga: Carga = .corporal, _ medida: Medida = .repeticiones) {
        self.id = id
        self.nombre = nombre
        self.patron = patron
        self.requiere = requiere
        self.carga = carga
        self.medida = medida
    }

    public func disponible(en inventario: Inventario) -> Bool {
        requiere.isSubset(of: inventario.aparatos)
    }
}

/// El orden importa: dentro de cada patrón, los primeros son los preferidos.
/// Sin rack no hay sentadilla trasera ni press banca con barra (el press con barra es desde el suelo).
public enum Catalogo {
    public static let todos: [Ejercicio] = [
        Ejercicio("goblet", "Sentadilla goblet", .sentadilla, [.mancuernas], .mancuernas),
        Ejercicio("bulgara", "Sentadilla búlgara", .sentadilla, [.mancuernas, .bancoInclinable], .mancuernas),
        Ejercicio("sentadilla-trx", "Sentadilla con TRX", .sentadilla, [.trx]),
        Ejercicio("sentadilla", "Sentadilla sin peso", .sentadilla),
        Ejercicio("zancada-mancuernas", "Zancadas con mancuernas", .zancada, [.mancuernas], .mancuernas),
        Ejercicio("zancada", "Zancadas", .zancada),
        Ejercicio("rdl", "Peso muerto rumano con mancuernas", .bisagra, [.mancuernas], .mancuernas),
        Ejercicio("peso-muerto", "Peso muerto con barra", .bisagra, [.barra], .barra),
        Ejercicio("hip-thrust", "Hip thrust con barra", .bisagra, [.barra, .bancoInclinable], .barra),
        Ejercicio("puente", "Puente de glúteo", .bisagra),
        Ejercicio("press-mancuernas", "Press banca con mancuernas", .empujeHorizontal, [.mancuernas, .bancoInclinable], .mancuernas),
        Ejercicio("press-suelo", "Press en suelo con barra", .empujeHorizontal, [.barra], .barra),
        Ejercicio("press-inclinado", "Press inclinado con mancuernas", .empujeHorizontal, [.mancuernas, .bancoInclinable], .mancuernas),
        Ejercicio("fondos", "Fondos en paralelas", .empujeHorizontal, [.torre]),
        Ejercicio("flexiones", "Flexiones", .empujeHorizontal),
        Ejercicio("flexiones-inclinadas", "Flexiones inclinadas en banco", .empujeHorizontal, [.bancoInclinable]),
        Ejercicio("militar", "Press militar con barra", .empujeVertical, [.barra], .barra),
        Ejercicio("press-hombro", "Press de hombro con mancuernas", .empujeVertical, [.mancuernas], .mancuernas),
        Ejercicio("pica", "Flexiones en pica", .empujeVertical),
        Ejercicio("remo-barra", "Remo con barra", .tironHorizontal, [.barra], .barra),
        Ejercicio("remo-mancuerna", "Remo con mancuerna", .tironHorizontal, [.mancuernas], .mancuernas),
        Ejercicio("remo-trx", "Remo con TRX", .tironHorizontal, [.trx]),
        Ejercicio("superman", "Superman", .tironHorizontal),
        Ejercicio("dominadas", "Dominadas", .tironVertical, [.torre]),
        Ejercicio("dominadas-negativas", "Dominadas negativas", .tironVertical, [.torre]),
        Ejercicio("face-pull-trx", "Face pull con TRX", .tironVertical, [.trx]),
        Ejercicio("curl", "Curl con mancuernas", .tironVertical, [.mancuernas], .mancuernas),
        Ejercicio("y-tumbado", "Elevaciones en Y tumbado", .tironVertical),
        Ejercicio("rodillas", "Elevación de rodillas en torre", .core, [.torre]),
        Ejercicio("crunch", "Crunch en banco curvo", .core, [.bancoAbdominal]),
        Ejercicio("plancha", "Plancha", .core, [], .corporal, .segundos),
        Ejercicio("eliptica", "Elíptica", .cardio, [.eliptica], .corporal, .minutos),
        Ejercicio("caminadora", "Caminadora", .cardio, [.caminadora], .corporal, .minutos),
        Ejercicio("jumping-jacks", "Jumping jacks", .cardio, [], .corporal, .minutos),
    ]

    public static func ejercicio(_ id: String) -> Ejercicio? {
        todos.first { $0.id == id }
    }

    /// Ejercicios que trabajan lo mismo y se pueden hacer con lo que hay. Primero, los del mismo movimiento.
    public static func alternativas(a ejercicioId: String, inventario: Inventario, condicion: Condicion) -> [Ejercicio] {
        guard let original = ejercicio(ejercicioId) else { return [] }
        let familias: [[Patron]] = [[.sentadilla, .zancada, .bisagra], [.empujeHorizontal, .empujeVertical],
                                    [.tironVertical, .tironHorizontal], [.core], [.cardio]]
        let familia = familias.first { $0.contains(original.patron) } ?? [original.patron]
        // Primero el mismo movimiento; los accesorios, que no lo reemplazan del todo, al final.
        let accesorios: Set<String> = ["face-pull-trx", "curl", "y-tumbado"]
        func orden(_ e: Ejercicio) -> Int {
            accesorios.contains(e.id) ? 2 : e.patron == original.patron ? 0 : 1
        }
        return todos.filter {
            $0.id != ejercicioId && familia.contains($0.patron) && $0.disponible(en: inventario)
                && !condicion.excluidos.contains($0.id)
        }
        .sorted { orden($0) < orden($1) }
    }
}
