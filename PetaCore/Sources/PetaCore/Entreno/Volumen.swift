import Foundation

public enum Musculo: String, CaseIterable, Sendable {
    case pecho, espalda, hombro, biceps, triceps, cuadriceps, isquios, gluteos, gemelos, core
}

extension Patron {
    /// Cuánto cuenta una serie para cada músculo: 1 si es el principal, 0,5 si ayuda.
    var reparto: [(Musculo, Double)] {
        switch self {
        case .sentadilla, .zancada: [(.cuadriceps, 1), (.gluteos, 1)]
        case .bisagra: [(.isquios, 1), (.gluteos, 1)]
        case .empujeHorizontal: [(.pecho, 1), (.triceps, 0.5), (.hombro, 0.5)]
        case .empujeVertical: [(.hombro, 1), (.triceps, 0.5)]
        case .tironHorizontal, .tironVertical: [(.espalda, 1), (.biceps, 0.5)]
        case .biceps: [(.biceps, 1)]
        case .triceps: [(.triceps, 1)]
        case .hombroLateral: [(.hombro, 1)]
        case .posterior: [(.hombro, 1), (.espalda, 0.5)]
        case .gemelos: [(.gemelos, 1)]
        case .core: [(.core, 1)]
        case .cardio: []
        }
    }
}

public enum VolumenMuscular {
    /// Series de los últimos siete días.
    public static func semana(_ entrenos: [Entreno], hoy: Date) -> [Musculo: Double] {
        var total: [Musculo: Double] = [:]
        for entreno in entrenos where hoy.timeIntervalSince(entreno.fecha) <= 7 * 86_400 {
            for ejercicio in entreno.ejercicios {
                guard let patron = Catalogo.ejercicio(ejercicio.ejercicioId)?.patron else { continue }
                for (musculo, parte) in patron.reparto {
                    total[musculo, default: 0] += parte * Double(ejercicio.series.count)
                }
            }
        }
        return total
    }

    /// Series por músculo y semana que conviene hacer.
    public static func meta(_ objetivo: Objetivo) -> ClosedRange<Double> {
        objetivo == .ganarMusculo ? 10...18 : 6...12
    }
}

/// Cinco semanas cargando y una suave; se reinicia si se para una semana entera.
public enum Ciclo {
    public static let largo = 6

    public static func semana(_ entrenos: [Entreno], hoy: Date, calendario: Calendar) -> Int {
        guard let actual = calendario.dateInterval(of: .weekOfYear, for: hoy)?.start else { return 1 }
        let semanas = Set(entrenos.compactMap { calendario.dateInterval(of: .weekOfYear, for: $0.fecha)?.start })
        var seguidas = 0
        while let anterior = calendario.date(byAdding: .weekOfYear, value: -(seguidas + 1), to: actual),
              semanas.contains(anterior) {
            seguidas += 1
        }
        return seguidas % largo + 1
    }
}

public enum Calentamiento {
    public static func de(_ grupo: Grupo) -> [String] {
        let pulso = "3 min de cardio suave hasta entrar en calor"
        let ligera = "Una serie con poco peso del primer ejercicio"
        return switch grupo {
        case .completo: [pulso, "10 sentadillas sin peso y 10 círculos de brazos", ligera]
        case .torso, .empuje: [pulso, "10 círculos de hombros en cada sentido y 8 flexiones apoyando las rodillas", ligera]
        case .tiron: [pulso, "10 círculos de hombros y 10 juntando las escápulas", ligera]
        case .pierna: [pulso, "10 sentadillas y 10 balanceos de cada pierna", ligera]
        case .cardio: ["Empieza suave los primeros 3 minutos"]
        }
    }
}

/// Zonas según el pulso máximo estimado (208 − 0,7 × edad).
public enum ZonaPulso {
    public static func de(_ pulso: Int, edad: Int) -> (zona: Int, nombre: String) {
        let parte = Double(pulso) / (208 - 0.7 * Double(edad))
        return switch parte {
        case ..<0.6: (1, "Suave")
        case ..<0.7: (2, "Quema y resistencia")
        case ..<0.8: (3, "Aeróbica")
        case ..<0.9: (4, "Intensa")
        default: (5, "Máxima")
        }
    }
}
