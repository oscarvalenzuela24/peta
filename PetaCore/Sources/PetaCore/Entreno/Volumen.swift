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
        seguidas(entrenos, hoy: hoy, calendario: calendario) % largo + 1
    }

    /// Semanas con entreno, una tras otra, antes de la actual.
    static func seguidas(_ entrenos: [Entreno], hoy: Date, calendario: Calendar) -> Int {
        guard let actual = calendario.dateInterval(of: .weekOfYear, for: hoy)?.start else { return 0 }
        let semanas = Set(entrenos.compactMap { calendario.dateInterval(of: .weekOfYear, for: $0.fecha)?.start })
        var seguidas = 0
        while let anterior = calendario.date(byAdding: .weekOfYear, value: -(seguidas + 1), to: actual),
              semanas.contains(anterior) {
            seguidas += 1
        }
        return seguidas
    }
}

/// Cuándo bajar el trabajo una semana: toca la sexta, pero manda cómo está rindiendo.
public enum Descarga {
    public struct Aviso: Sendable, Equatable {
        /// Con la descarga activa se quita una serie.
        public let activa: Bool
        public let motivo: String
    }

    /// Mejor 1RM estimado de cada ejercicio en un tramo de días antes de `fin`.
    private static func mejores(_ entrenos: [Entreno], desde: Double, hasta: Double, fin: Date) -> [String: Double] {
        var mejores: [String: Double] = [:]
        for entreno in entrenos {
            let dias = fin.timeIntervalSince(entreno.fecha) / 86_400
            guard dias >= desde, dias < hasta else { continue }
            for ejercicio in entreno.ejercicios {
                if let maximo = ejercicio.series.compactMap(\.unaRepMax).max() {
                    mejores[ejercicio.ejercicioId] = max(maximo, mejores[ejercicio.ejercicioId] ?? 0)
                }
            }
        }
        return mejores
    }

    /// Cuánto ha cambiado la fuerza (1 es igual) de las seis semanas anteriores a las dos últimas.
    /// `nil` con menos de dos ejercicios que comparar.
    static func fuerza(_ entrenos: [Entreno], hoy: Date) -> Double? {
        let ahora = mejores(entrenos, desde: 0, hasta: 14, fin: hoy)
        let antes = mejores(entrenos, desde: 14, hasta: 56, fin: hoy)
        let cambios = ahora.compactMap { id, valor in antes[id].map { valor / $0 } }.sorted()
        return cambios.count >= 2 ? cambios[cambios.count / 2] : nil
    }

    static func mejorando(_ entrenos: [Entreno], hasta fin: Date) -> Bool {
        let ahora = mejores(entrenos, desde: 0, hasta: 14, fin: fin)
        let antes = mejores(entrenos, desde: 14, hasta: 28, fin: fin)
        let cambios = ahora.compactMap { id, valor in antes[id].map { valor / $0 } }
        return cambios.filter { $0 > 1.005 }.count >= 2 && !cambios.contains { $0 < 0.98 }
    }

    static func empeorando(_ entrenos: [Entreno], hoy: Date) -> Bool {
        let ahora = mejores(entrenos, desde: 0, hasta: 7, fin: hoy)
        let antes = mejores(entrenos, desde: 7, hasta: 21, fin: hoy)
        let caidas = ahora.filter { id, valor in antes[id].map { valor < $0 * 0.95 } ?? false }.count
        let pesados = entrenos.filter { hoy.timeIntervalSince($0.fecha) <= 7 * 86_400 }
            .flatMap(\.ejercicios).filter { $0.sensacion == .duro || $0.sensacion == .fallo }.count
        return caidas >= 2 || pesados >= 4
    }

    public static func aviso(_ entrenos: [Entreno], hoy: Date, calendario: Calendar) -> Aviso? {
        if empeorando(entrenos, hoy: hoy) {
            return Aviso(activa: true, motivo: "Vienes rindiendo menos: semana suave, una serie menos.")
        }
        let seguidas = Ciclo.seguidas(entrenos, hoy: hoy, calendario: calendario)
        guard let lunes = calendario.dateInterval(of: .weekOfYear, for: hoy)?.start,
              let anterior = calendario.date(byAdding: .weekOfYear, value: -1, to: lunes) else { return nil }
        let descarga = Aviso(activa: true, motivo: "Semana de descarga: una serie menos para recuperar y seguir subiendo.")
        // Toca la sexta. Si al empezarla iba mejorando, pasa a la semana siguiente.
        if seguidas % Ciclo.largo == Ciclo.largo - 1 {
            return mejorando(entrenos, hasta: lunes)
                ? Aviso(activa: false, motivo: "Tocaba descarga, pero sigues mejorando: la dejo para la semana que viene.")
                : descarga
        }
        if seguidas >= Ciclo.largo, seguidas % Ciclo.largo == 0, mejorando(entrenos, hasta: anterior) {
            return descarga
        }
        return nil
    }
}

public enum Calentamiento {
    /// Series de subida antes del primer ejercicio pesado. No cuentan como trabajo.
    public static func aproximacion(_ trabajo: Double, pesos: [Double]) -> [(kg: Double, reps: Int)] {
        var series: [(kg: Double, reps: Int)] = []
        for (parte, reps) in [(0.4, 8), (0.6, 5), (0.8, 3)] {
            guard let kg = pesos.last(where: { $0 <= trabajo * parte + 0.01 }) ?? pesos.first,
                  kg < trabajo - 0.01, series.last?.kg != kg else { continue }
            series.append((kg, reps))
        }
        return series
    }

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
