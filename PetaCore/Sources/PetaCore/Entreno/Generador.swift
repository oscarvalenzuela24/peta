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

    public static func generar(grupo: Grupo, minutos: Int, inventario: Inventario, historial: [Entreno],
                               condicion: Condicion = Condicion()) -> [EjercicioPlan] {
        // Alterna entre las dos primeras opciones de cada patrón según las veces que se ha hecho el grupo.
        let vuelta = historial.filter { $0.grupo == grupo }.count
        let cuantos = max(2, minutos / 8)
        let series = minutos < 25 ? 2 : 3
        var elegidos: [Ejercicio] = []

        let flojos = condicion.flojos
        for patron in patrones(grupo).prefix(cuantos) {
            let posibles = Catalogo.todos.filter { candidato in
                candidato.patron == patron && candidato.disponible(en: inventario)
                    && !condicion.excluidos.contains(candidato.id)
                    && !elegidos.contains { $0.id == candidato.id }
            }
            let holgados = posibles.filter { !flojos.contains($0.id) }
            let libres = holgados.isEmpty ? posibles : holgados
            guard !libres.isEmpty else { continue }
            elegidos.append(libres[vuelta % min(2, libres.count)])
        }

        return elegidos.map {
            plan($0, series: series, minutos: minutos, inventario: inventario, historial: historial, condicion: condicion)
        }
    }

    static func plan(_ ejercicio: Ejercicio, series: Int, minutos: Int, inventario: Inventario,
                     historial: [Entreno], condicion: Condicion) -> EjercicioPlan {
        if ejercicio.medida == .minutos {
            return EjercicioPlan(ejercicioId: ejercicio.id, series: 1, repsMin: minutos, repsMax: minutos,
                                 pesoKg: nil, descansoSeg: 0)
        }
        let propuesta = ejercicio.carga == .corporal
            ? Progresion.sinPeso(ejercicio, historial: historial, condicion: condicion)
            : Progresion.conPeso(ejercicio, repsMin: 8, repsMax: 12, inventario: inventario,
                                 historial: historial, condicion: condicion)
        let descanso = ejercicio.medida == .segundos ? 60 : ejercicio.carga == .barra ? 120 : 90
        return EjercicioPlan(ejercicioId: ejercicio.id, series: series, repsMin: propuesta.repsMin,
                             repsMax: propuesta.repsMax, pesoKg: propuesta.pesoKg, descansoSeg: descanso,
                             motivo: propuesta.motivo)
    }
}
