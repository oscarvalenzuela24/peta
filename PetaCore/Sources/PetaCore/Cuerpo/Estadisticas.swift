import Foundation

public struct SemanaVolumen: Sendable, Equatable, Identifiable {
    public let inicio: Date
    public let kg: Double
    public let entrenos: Int
    public var id: Date { inicio }
}

public enum Estadisticas {
    /// Kilos movidos: peso por repeticiones de cada serie con peso.
    public static func volumen(_ entreno: Entreno) -> Double {
        entreno.ejercicios.flatMap(\.series).reduce(0) { $0 + ($1.pesoKg ?? 0) * Double($1.reps) }
    }

    public static func series(_ entreno: Entreno) -> Int {
        entreno.ejercicios.reduce(0) { $0 + $1.series.count }
    }

    /// Semanas seguidas con algún entreno. La actual no rompe la racha mientras no haya acabado.
    public static func racha(_ entrenos: [Entreno], hoy: Date, calendario: Calendar) -> Int {
        let activas = Set(entrenos.compactMap { calendario.dateInterval(of: .weekOfYear, for: $0.fecha)?.start })
        guard var semana = calendario.dateInterval(of: .weekOfYear, for: hoy)?.start else { return 0 }
        func anterior(_ fecha: Date) -> Date {
            let antes = calendario.date(byAdding: .day, value: -7, to: fecha)!
            return calendario.dateInterval(of: .weekOfYear, for: antes)?.start ?? antes
        }
        if !activas.contains(semana) { semana = anterior(semana) }
        var cuenta = 0
        while activas.contains(semana) {
            cuenta += 1
            semana = anterior(semana)
        }
        return cuenta
    }

    /// Las últimas `cuantas` semanas, de la más antigua a la actual.
    public static func porSemana(_ entrenos: [Entreno], cuantas: Int, hoy: Date, calendario: Calendar) -> [SemanaVolumen] {
        guard let actual = calendario.dateInterval(of: .weekOfYear, for: hoy)?.start else { return [] }
        return (0..<cuantas).reversed().compactMap { atras in
            guard let dia = calendario.date(byAdding: .day, value: -7 * atras, to: actual),
                  let intervalo = calendario.dateInterval(of: .weekOfYear, for: dia) else { return nil }
            let dentro = entrenos.filter { $0.fecha >= intervalo.start && $0.fecha < intervalo.end }
            return SemanaVolumen(inicio: intervalo.start, kg: dentro.reduce(0) { $0 + volumen($1) },
                                 entrenos: dentro.count)
        }
    }
}
