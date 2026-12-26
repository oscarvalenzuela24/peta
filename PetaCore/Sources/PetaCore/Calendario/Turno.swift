import Foundation

/// Cuándo se puede entrenar cuando no son siempre los mismos días de la semana.
public struct Turno: Codable, Sendable, Equatable {
    public enum Tipo: String, Codable, Sendable, CaseIterable {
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
    }

    public var tipo = Tipo.diaSiDiaNo
    /// Un día libre (día sí, día no) o un día de una semana libre (semana sí, semana no).
    public var ancla = Date.now
    /// Como en `Calendar`. Días fijos: cuándo se entrena. Semanas alternas: cuándo en la semana libre.
    public var diasLibre: Set<Int> = [2, 4, 6]
    /// Cuándo se entrena en la semana de trabajo.
    public var diasTrabajo: Set<Int> = [3, 5]
    /// Día sí, día no: hacer algo corto de cardio también los días de trabajo.
    public var entrenaTrabajando = false
    public var hora = 18
    public var minuto = 0
    public var minutosLibre = 45
    public var minutosTrabajo = 20
    public var reparto = Reparto.completo

    public init() {}

    /// Un día de entreno normal o el cardio corto de los días de trabajo.
    private enum Clase { case fuerza(minutos: Int), cardio }

    private func clase(_ dia: Date, _ calendario: Calendar) -> Clase? {
        let semana = calendario.component(.weekday, from: dia)
        switch tipo {
        case .fijo:
            return diasLibre.contains(semana) ? .fuerza(minutos: minutosLibre) : nil
        case .diaSiDiaNo:
            let dias = calendario.dateComponents([.day], from: calendario.startOfDay(for: ancla), to: dia).day ?? 0
            if dias % 2 == 0 { return .fuerza(minutos: minutosLibre) }
            return entrenaTrabajando ? .cardio : nil
        case .semanaSiSemanaNo:
            if libre(dia, calendario) {
                return diasLibre.contains(semana) ? .fuerza(minutos: minutosLibre) : nil
            }
            return diasTrabajo.contains(semana) ? .fuerza(minutos: minutosTrabajo) : nil
        }
    }

    /// Semanas alternas: si la de `dia` es de las libres.
    public func libre(_ dia: Date, _ calendario: Calendar) -> Bool {
        guard let base = calendario.dateInterval(of: .weekOfYear, for: ancla)?.start,
              let semana = calendario.dateInterval(of: .weekOfYear, for: dia)?.start else { return true }
        let dias = calendario.dateComponents([.day], from: base, to: semana).day ?? 0
        return (dias / 7) % 2 == 0
    }

    /// Lo que toca un día, o `nil` si no se entrena.
    public func toca(_ fecha: Date, calendario: Calendar) -> (grupo: Grupo, minutos: Int)? {
        let dia = calendario.startOfDay(for: fecha)
        switch clase(dia, calendario) {
        case nil:
            return nil
        case .cardio?:
            return (.cardio, minutosTrabajo)
        case .fuerza(let minutos)?:
            // El reparto rota contando las sesiones de fuerza desde dos semanas antes del ancla.
            guard var cursor = calendario.date(byAdding: .day, value: -14,
                                               to: calendario.startOfDay(for: ancla)) else { return nil }
            var cuenta = 0
            while cursor < dia {
                if case .fuerza? = clase(cursor, calendario) { cuenta += 1 }
                guard let siguiente = calendario.date(byAdding: .day, value: 1, to: cursor) else { break }
                cursor = siguiente
            }
            return (reparto.grupos[cuenta % reparto.grupos.count], minutos)
        }
    }
}
