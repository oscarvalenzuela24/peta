import Foundation

public struct SerieHecha: Codable, Sendable, Equatable {
    /// `nil` en ejercicios sin peso. Con mancuernas es el peso de una.
    public var pesoKg: Double?
    /// Repeticiones, segundos o minutos según el ejercicio.
    public var reps: Int

    public init(pesoKg: Double?, reps: Int) {
        self.pesoKg = pesoKg
        self.reps = reps
    }

    /// 1RM estimado (Epley).
    public var unaRepMax: Double? {
        guard let pesoKg, pesoKg > 0, reps > 0 else { return nil }
        return reps == 1 ? pesoKg : pesoKg * (1 + Double(reps) / 30)
    }
}

public struct EjercicioPlan: Codable, Sendable, Equatable {
    public var ejercicioId: String
    public var series: Int
    public var repsMin: Int
    public var repsMax: Int
    public var pesoKg: Double?
    public var descansoSeg: Int
    /// Por qué se propone ese peso o esas repeticiones.
    public var motivo: String? = nil
    /// El músculo atrasado (`Musculo`) por el que se ha metido, si no es de su grupo.
    public var refuerza: String? = nil
    /// Los dos ejercicios con el mismo número se alternan.
    public var pareja: Int? = nil
}

public struct EjercicioHecho: Codable, Sendable, Equatable {
    public var ejercicioId: String
    public var series: [SerieHecha]
    public var sensacion: Sensacion?

    public init(ejercicioId: String, series: [SerieHecha], sensacion: Sensacion? = nil) {
        self.ejercicioId = ejercicioId
        self.series = series
        self.sensacion = sensacion
    }
}

public struct Entreno: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var fecha: Date
    public var grupo: Grupo
    public var lugar: Lugar
    public var ejercicios: [EjercicioHecho]

    public init(id: UUID = UUID(), fecha: Date, grupo: Grupo, lugar: Lugar, ejercicios: [EjercicioHecho]) {
        self.id = id
        self.fecha = fecha
        self.grupo = grupo
        self.lugar = lugar
        self.ejercicios = ejercicios
    }
}

/// El entreno a medias; se guarda para no perderlo si se cierra la app.
public struct EnCurso: Codable, Sendable, Equatable {
    public var inicio: Date
    public var grupo: Grupo
    public var lugar: Lugar
    public var plan: [EjercicioPlan]
    public var hechas: [[SerieHecha]]
    public var finDescanso: Date?
    public var sensaciones: [String: Sensacion]?

    public init(inicio: Date, grupo: Grupo, lugar: Lugar, plan: [EjercicioPlan]) {
        self.inicio = inicio
        self.grupo = grupo
        self.lugar = lugar
        self.plan = plan
        hechas = Array(repeating: [], count: plan.count)
    }

    private func quedan(_ indice: Int) -> Bool {
        hechas[indice].count < plan[indice].series
    }

    /// El otro ejercicio de la pareja.
    public func companero(_ indice: Int) -> Int? {
        guard let pareja = plan[indice].pareja else { return nil }
        return plan.indices.first { $0 != indice && plan[$0].pareja == pareja }
    }

    /// El primer ejercicio al que le quedan series; en pareja, el que lleve menos.
    public var actual: Int? {
        guard let primero = plan.indices.first(where: quedan) else { return nil }
        if let otro = companero(primero), quedan(otro), hechas[otro].count < hechas[primero].count { return otro }
        return primero
    }

    public mutating func marcar(_ indice: Int, serie: SerieHecha, ahora: Date) {
        guard plan.indices.contains(indice) else { return }
        hechas[indice].append(serie)
        var descanso = plan[indice].descansoSeg
        if let otro = companero(indice), descanso > 0, quedan(otro) {
            // Al pasar al compañero basta con cambiar de sitio; tras los dos, descanso entero.
            descanso = actual == otro && hechas[otro].count < hechas[indice].count
                ? 15 : max(descanso, plan[otro].descansoSeg)
        }
        finDescanso = actual == nil || descanso == 0 ? nil : ahora.addingTimeInterval(Double(descanso))
    }

    /// Cambia una serie ya apuntada, o la borra con `nil`.
    public mutating func corregir(_ indice: Int, serie numero: Int, por nueva: SerieHecha?) {
        guard plan.indices.contains(indice), hechas[indice].indices.contains(numero) else { return }
        if let nueva {
            hechas[indice][numero] = nueva
        } else {
            hechas[indice].remove(at: numero)
            finDescanso = nil
            if quedan(indice) { sensaciones?[plan[indice].ejercicioId] = nil }
        }
    }

    /// El primer ejercicio terminado del que aún no se ha dicho cómo se sintió.
    public var sinValorar: String? {
        zip(plan, hechas).first { paso, series in
            series.count >= paso.series && sensaciones?[paso.ejercicioId] == nil
                && Catalogo.ejercicio(paso.ejercicioId)?.medida != .minutos
        }?.0.ejercicioId
    }

    public mutating func valorar(_ ejercicioId: String, _ sensacion: Sensacion) {
        sensaciones = (sensaciones ?? [:]).merging([ejercicioId: sensacion]) { _, nueva in nueva }
    }

    /// La serie que se apunta si no se cambia nada: la anterior o lo planificado.
    public func propuesta(_ indice: Int) -> SerieHecha {
        hechas[indice].last ?? SerieHecha(pesoKg: plan[indice].pesoKg, reps: plan[indice].repsMin)
    }

    /// La siguiente serie según cómo ha salido la anterior: baja o sube el peso si se ha quedado lejos.
    public func sugerida(_ indice: Int, inventario: Inventario) -> (serie: SerieHecha, motivo: String?) {
        let paso = plan[indice]
        guard quedan(indice), let ultima = hechas[indice].last, let usado = ultima.pesoKg, usado > 0,
              let ejercicio = Catalogo.ejercicio(paso.ejercicioId), ejercicio.carga != .corporal
        else { return (propuesta(indice), nil) }
        let fuerza = usado * (1 + Double(ultima.reps) / 30)
        let meta = min(paso.repsMin, 10)
        func kilos(_ valor: Double) -> String { valor.formatted(.number.precision(.fractionLength(0...2))) }
        if ultima.reps <= meta - 2 {
            let nuevo = min(Progresion.redondear(fuerza / (1 + Double(meta) / 30), ejercicio: ejercicio, inventario: inventario),
                            Progresion.bajar(usado, ejercicio: ejercicio, inventario: inventario))
            if nuevo > 0, nuevo < usado {
                return (SerieHecha(pesoKg: nuevo, reps: meta), "Te quedaste en \(ultima.reps): baja a \(kilos(nuevo)) kg")
            }
        } else if ultima.reps >= paso.repsMax + 3 {
            let nuevo = Progresion.subir(usado, ejercicio: ejercicio, inventario: inventario)
            if nuevo > usado, 30 * (fuerza / nuevo - 1) >= Double(paso.repsMin) {
                return (SerieHecha(pesoKg: nuevo, reps: paso.repsMin), "Te sobró fuerza: sube a \(kilos(nuevo)) kg")
            }
        }
        return (propuesta(indice), nil)
    }

    /// `nil` si no se hizo ninguna serie.
    public func terminar(fecha: Date) -> Entreno? {
        let ejercicios = zip(plan, hechas)
            .filter { !$0.1.isEmpty }
            .map { EjercicioHecho(ejercicioId: $0.0.ejercicioId, series: $0.1,
                                  sensacion: sensaciones?[$0.0.ejercicioId]) }
        return ejercicios.isEmpty ? nil : Entreno(fecha: fecha, grupo: grupo, lugar: lugar, ejercicios: ejercicios)
    }
}

public enum Historial {
    public static func ultimaVez(_ ejercicioId: String, en entrenos: [Entreno]) -> [SerieHecha]? {
        entrenos.sorted { $0.fecha > $1.fecha }
            .lazy.compactMap { $0.ejercicios.first { $0.ejercicioId == ejercicioId }?.series }
            .first
    }

    public static func record(_ ejercicioId: String, en entrenos: [Entreno]) -> Double? {
        entrenos.flatMap(\.ejercicios)
            .filter { $0.ejercicioId == ejercicioId }
            .flatMap(\.series)
            .compactMap(\.unaRepMax)
            .max()
    }
}
