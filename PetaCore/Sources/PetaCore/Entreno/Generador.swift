import Foundation

public enum Generador {
    static func patrones(_ grupo: Grupo) -> [Patron] {
        switch grupo {
        case .completo: [.sentadilla, .empujeHorizontal, .tironHorizontal, .bisagra, .empujeVertical, .tironVertical, .core]
        case .torso: [.empujeHorizontal, .tironHorizontal, .empujeVertical, .tironVertical, .core, .empujeHorizontal, .tironHorizontal]
        case .pierna: [.sentadilla, .bisagra, .zancada, .core, .sentadilla, .bisagra]
        case .empuje: [.empujeHorizontal, .empujeVertical, .empujeHorizontal, .core, .empujeVertical]
        case .tiron: [.tironHorizontal, .tironVertical, .tironHorizontal, .core, .tironVertical]
        case .cardio: [.cardio]
        }
    }

    public static func generar(grupo: Grupo, minutos: Int, inventario: Inventario, historial: [Entreno]) -> [EjercicioPlan] {
        // Alterna entre las dos primeras opciones de cada patrón según las veces que se ha hecho el grupo.
        let vuelta = historial.filter { $0.grupo == grupo }.count
        let cuantos = max(2, minutos / 8)
        let series = minutos < 25 ? 2 : 3
        var elegidos: [Ejercicio] = []

        for patron in patrones(grupo).prefix(cuantos) {
            let libres = Catalogo.todos.filter { candidato in
                candidato.patron == patron && candidato.disponible(en: inventario)
                    && !elegidos.contains { $0.id == candidato.id }
            }
            guard !libres.isEmpty else { continue }
            elegidos.append(libres[vuelta % min(2, libres.count)])
        }

        return elegidos.map { plan($0, series: series, minutos: minutos, inventario: inventario, historial: historial) }
    }

    static func plan(_ ejercicio: Ejercicio, series: Int, minutos: Int,
                     inventario: Inventario, historial: [Entreno]) -> EjercicioPlan {
        switch ejercicio.medida {
        case .minutos:
            return EjercicioPlan(ejercicioId: ejercicio.id, series: 1, repsMin: minutos, repsMax: minutos,
                                 pesoKg: nil, descansoSeg: 0)
        case .segundos:
            return EjercicioPlan(ejercicioId: ejercicio.id, series: series, repsMin: 30, repsMax: 60,
                                 pesoKg: nil, descansoSeg: 60)
        case .repeticiones:
            return EjercicioPlan(ejercicioId: ejercicio.id, series: series, repsMin: 8, repsMax: 12,
                                 pesoKg: peso(ejercicio, repsMax: 12, inventario: inventario, historial: historial),
                                 descansoSeg: ejercicio.carga == .barra ? 120 : 90)
        }
    }

    /// Doble progresión: se sube de peso cuando todas las series llegan al máximo de repeticiones.
    static func peso(_ ejercicio: Ejercicio, repsMax: Int, inventario: Inventario, historial: [Entreno]) -> Double? {
        guard ejercicio.carga != .corporal,
              let series = Historial.ultimaVez(ejercicio.id, en: historial),
              let usado = series.compactMap(\.pesoKg).max() else { return nil }
        guard series.count >= 2, series.allSatisfy({ $0.reps >= repsMax }) else { return usado }
        if ejercicio.carga == .barra {
            return usado + 2 * (inventario.discosKg.min() ?? 1.25)
        }
        return inventario.mancuernasKg.filter { $0 > usado }.min() ?? usado
    }
}
