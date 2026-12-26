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
                               condicion: Condicion = Condicion(), objetivo: Objetivo = .mantener) -> [EjercicioPlan] {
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
                    // Ni el que ya se cambió por uno que está puesto.
                    && !elegidos.contains { $0.id == condicion.sustituciones?[candidato.id] }
            }
            let holgados = posibles.filter { !flojos.contains($0.id) }
            let libres = holgados.isEmpty ? posibles : holgados
            guard !libres.isEmpty else { continue }
            var elegido = libres[vuelta % min(2, libres.count)]
            // Si se pidió cambiarlo por otro, manda eso.
            if let otro = condicion.sustituciones?[elegido.id].flatMap(Catalogo.ejercicio),
               otro.disponible(en: inventario), !elegidos.contains(where: { $0.id == otro.id }) {
                elegido = otro
            }
            elegidos.append(elegido)
        }

        var pasos = elegidos.enumerated().map { indice, ejercicio in
            // Para ganar músculo, una serie más en los dos primeros ejercicios.
            let extra = objetivo == .ganarMusculo && indice < 2 && minutos >= 45 ? 1 : 0
            return plan(ejercicio, series: series + extra, minutos: minutos, inventario: inventario,
                        historial: historial, condicion: condicion, objetivo: objetivo)
        }

        // Para perder grasa, se cambia el último accesorio por un rato de cardio.
        if objetivo == .perderGrasa, grupo != .cardio, minutos >= 30,
           let cardio = Catalogo.todos.first(where: {
               $0.patron == .cardio && $0.disponible(en: inventario) && !condicion.excluidos.contains($0.id)
           }) {
            if pasos.count > 3 { pasos.removeLast() }
            pasos.append(plan(cardio, series: 1, minutos: min(15, minutos / 4), inventario: inventario,
                              historial: historial, condicion: condicion, objetivo: objetivo))
        }
        return pasos
    }

    /// Un ejercicio suelto, con las series y pesos que tocarían hoy.
    public static func paso(_ ejercicioId: String, series: Int, minutos: Int, inventario: Inventario,
                            historial: [Entreno], condicion: Condicion, objetivo: Objetivo) -> EjercicioPlan? {
        Catalogo.ejercicio(ejercicioId).map {
            plan($0, series: series, minutos: minutos, inventario: inventario, historial: historial,
                 condicion: condicion, objetivo: objetivo)
        }
    }

    static func plan(_ ejercicio: Ejercicio, series: Int, minutos: Int, inventario: Inventario,
                     historial: [Entreno], condicion: Condicion, objetivo: Objetivo) -> EjercicioPlan {
        if ejercicio.medida == .minutos {
            return EjercicioPlan(ejercicioId: ejercicio.id, series: 1, repsMin: minutos, repsMax: minutos,
                                 pesoKg: nil, descansoSeg: 0)
        }
        // Más repeticiones y menos descanso para perder grasa.
        let adelgazar = objetivo == .perderGrasa
        var propuesta = ejercicio.carga == .corporal
            ? Progresion.sinPeso(ejercicio, historial: historial, condicion: condicion)
            : Progresion.conPeso(ejercicio, repsMin: adelgazar ? 10 : 8, repsMax: adelgazar ? 15 : 12,
                                 inventario: inventario, historial: historial, condicion: condicion)
        var series = series
        var descanso = ejercicio.medida == .segundos ? 60 : ejercicio.carga == .barra ? 120 : 90
        if adelgazar { descanso = ejercicio.carga == .barra ? 90 : 60 }

        // Con pocas repeticiones, muchas series cortas suben el máximo antes que pocas al límite.
        if let maximo = condicion.maximo(ejercicio.id), (1...7).contains(maximo),
           ejercicio.id == "dominadas" || ejercicio.id == "flexiones" {
            series = 5
            descanso = 120
            propuesta.motivo = "Haces \(maximo): 5 series cortas, sin llegar al fallo, para subir tu máximo"
        }
        return EjercicioPlan(ejercicioId: ejercicio.id, series: series, repsMin: propuesta.repsMin,
                             repsMax: propuesta.repsMax, pesoKg: propuesta.pesoKg, descansoSeg: descanso,
                             motivo: propuesta.motivo)
    }
}
