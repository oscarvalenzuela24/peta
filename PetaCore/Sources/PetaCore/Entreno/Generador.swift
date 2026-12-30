import Foundation

public enum Generador {
    /// Los huecos de cada sesión, de más a menos importante: con menos tiempo se caen los últimos.
    static func patrones(_ grupo: Grupo) -> [Patron] {
        switch grupo {
        case .completo: [.sentadilla, .empujeHorizontal, .tironHorizontal, .bisagra, .biceps, .triceps,
                         .empujeVertical, .core, .tironVertical, .zancada, .hombroLateral, .gemelos]
        case .torso: [.empujeHorizontal, .tironHorizontal, .empujeVertical, .biceps, .triceps, .tironVertical,
                      .hombroLateral, .core, .empujeHorizontal, .posterior, .tironHorizontal]
        case .pierna: [.sentadilla, .bisagra, .zancada, .gemelos, .core, .sentadilla, .bisagra, .core]
        case .empuje: [.empujeHorizontal, .empujeVertical, .triceps, .empujeHorizontal, .hombroLateral, .core,
                       .triceps, .empujeVertical]
        case .tiron: [.tironVertical, .tironHorizontal, .biceps, .tironHorizontal, .posterior, .core, .biceps,
                      .tironVertical]
        case .cardio: [.cardio]
        }
    }

    /// `suave` quita una serie a todo: semana de descarga o mala noche.
    /// `manana` es el grupo del día siguiente, para no cargarlo hoy.
    public static func generar(grupo: Grupo, minutos: Int, inventario: Inventario, historial: [Entreno],
                               condicion: Condicion = Condicion(), objetivo: Objetivo = .mantener,
                               suave: Bool = false, ajuste: Ajuste = Ajuste(), hoy: Date = .now,
                               manana: Grupo? = nil) -> [EjercicioPlan] {
        // Alterna entre las dos primeras opciones de cada hueco según las veces que se ha hecho el grupo.
        let vuelta = historial.filter { $0.grupo == grupo }.count
        let series = minutos < 25 ? 2 : 3
        let flojos = condicion.flojos

        let cardios = Catalogo.todos.filter {
            $0.patron == .cardio && $0.disponible(en: inventario) && !condicion.excluidos.contains($0.id)
        }
        if grupo == .cardio {
            return cardios.first.map {
                [plan($0, series: 1, minutos: minutos, inventario: inventario, historial: historial,
                      condicion: condicion, objetivo: objetivo)]
            } ?? []
        }
        // El cardio también cuenta aunque se quiera ganar músculo: el corazón lo necesita.
        var minutosCardio = switch objetivo {
        case .perderGrasa: minutos >= 30 ? min(20, minutos / 4) : 0
        case .mantener: minutos >= 40 ? 10 : 0
        case .ganarMusculo: minutos >= 45 ? 10 : 0
        }
        let cardio = cardios.first
        // Lo que añaden los pesajes alarga la sesión: no le quita sitio a la fuerza.
        let presupuesto = Double(minutos - (minutos >= 30 ? 5 : 3) - (cardio == nil ? 0 : minutosCardio)
                                 + 3 * ajuste.series)
        if minutos >= 30 { minutosCardio = max(minutosCardio + ajuste.cardio, 0) }
        if minutosCardio < 5 { minutosCardio = 0 }
        if cardio?.id == "jumping-jacks" { minutosCardio = min(minutosCardio, 6) }
        if cardio == nil { minutosCardio = 0 }

        // Tras los huecos principales, lo que va atrasado en la semana. En una sesión suave, no.
        let refuerzos = suave ? [] : Refuerzo.elegir(grupo: grupo, minutos: minutos, historial: historial, hoy: hoy,
                                                     manana: manana, objetivo: objetivo)
        let fijos = Refuerzo.fijos(grupo, minutos: minutos)
        var resto = Array(patrones(grupo).dropFirst(fijos.count))
        for refuerzo in refuerzos {
            if let repetido = resto.firstIndex(of: refuerzo.patron) { resto.remove(at: repetido) }
        }
        var huecos: [(patron: Patron, refuerza: Musculo?)] = []
        for patron in fijos { huecos.append((patron, nil)) }
        for refuerzo in refuerzos { huecos.append((refuerzo.patron, refuerzo.musculo)) }
        for patron in resto { huecos.append((patron, nil)) }

        var elegidos: [Ejercicio] = []
        var pasos: [EjercicioPlan] = []
        var usado = 0.0

        for (patron, refuerza) in huecos {
            let posibles = Catalogo.todos.filter { candidato in
                candidato.patron == patron && candidato.disponible(en: inventario)
                    && !condicion.excluidos.contains(candidato.id)
                    && !elegidos.contains { $0.id == candidato.id }
                    // Ni el que ya se cambió por uno que está puesto.
                    && !elegidos.contains { $0.id == condicion.sustituciones?[candidato.id] }
            }
            var holgados = posibles.filter { !flojos.contains($0.id) }
            // Con mancuernas que se quedan cortas, los ejercicios grandes van con barra.
            if Self.pesaPoco(inventario), [.bisagra, .tironHorizontal, .empujeHorizontal, .empujeVertical].contains(patron),
               holgados.contains(where: { $0.carga == .barra }) {
                holgados.removeAll { $0.carga == .mancuernas }
            }
            let libres = holgados.isEmpty ? posibles : holgados
            guard !libres.isEmpty else { continue }
            var elegido = libres[vuelta % min(2, libres.count)]
            // Si se pidió cambiarlo por otro, manda eso.
            if let otro = condicion.sustituciones?[elegido.id].flatMap(Catalogo.ejercicio),
               otro.disponible(en: inventario), !elegidos.contains(where: { $0.id == otro.id }) {
                elegido = otro
            }
            // Para ganar músculo, una serie más en los dos primeros ejercicios.
            var extra = objetivo == .ganarMusculo && grupo != .completo && pasos.count < 2 && minutos >= 45 ? 1 : 0
            // La serie de los pesajes va al primer refuerzo o, si no hay, al primer ejercicio.
            if refuerzos.isEmpty ? pasos.isEmpty : refuerza == refuerzos[0].musculo { extra += ajuste.series }
            var paso = plan(elegido, series: series + extra, minutos: minutos, inventario: inventario,
                            historial: historial, condicion: condicion, objetivo: objetivo)
            if let refuerza {
                // Dos series con poco descanso bastan para no perder el músculo y caben en la sesión.
                paso.refuerza = refuerza.rawValue
                // Las cinco series cortas para subir el máximo se respetan.
                if paso.series < 5 {
                    paso.series = 2 + (extra > 0 ? ajuste.series : 0)
                    paso.descansoSeg = min(paso.descansoSeg, elegido.carga == .barra ? 90 : 60)
                }
            }
            if suave { paso.series = max(2, paso.series - 1) }
            // Cada serie son unos 35 s más el descanso.
            let dura = Double(paso.series * (35 + paso.descansoSeg)) / 60 + 0.5
            let margen = refuerza == nil ? 2.0 : grupo == .completo ? 6 : 4
            if pasos.count >= 3 && usado + dura > presupuesto + margen { continue }
            usado += dura
            elegidos.append(elegido)
            pasos.append(paso)
        }

        // Primero los grandes, luego los pequeños y el core.
        func orden(_ paso: EjercicioPlan) -> Int {
            guard let patron = Catalogo.ejercicio(paso.ejercicioId)?.patron else { return 0 }
            return patron == .core ? 2 : patron.esAccesorio ? 1 : 0
        }
        pasos = [0, 1, 2].flatMap { n in pasos.filter { orden($0) == n } }

        if minutosCardio > 0, let cardio {
            pasos.append(plan(cardio, series: 1, minutos: minutosCardio, inventario: inventario,
                              historial: historial, condicion: condicion, objetivo: objetivo))
        }
        return pasos
    }

    /// Junta de dos en dos ejercicios pequeños de músculos distintos. Uno va sin peso: así no hay que cambiar discos.
    public static func emparejar(_ pasos: [EjercicioPlan]) -> [EjercicioPlan] {
        func pequeño(_ paso: EjercicioPlan) -> Ejercicio? {
            Catalogo.ejercicio(paso.ejercicioId).flatMap { $0.patron.esAccesorio || $0.patron == .core ? $0 : nil }
        }
        var resto = pasos
        var lista: [EjercicioPlan] = []
        var numero = 0
        while !resto.isEmpty {
            var paso = resto.removeFirst()
            if let uno = pequeño(paso), let i = resto.firstIndex(where: { otro in
                pequeño(otro).map { $0.patron != uno.patron && ($0.carga == .corporal || uno.carga == .corporal) } ?? false
            }) {
                numero += 1
                var otro = resto.remove(at: i)
                paso.pareja = numero
                otro.pareja = numero
                lista += [paso, otro]
            } else {
                lista.append(paso)
            }
        }
        return lista
    }

    /// Si con dos mancuernas armadas no se llega a 15 kg en cada una.
    static func pesaPoco(_ inventario: Inventario) -> Bool {
        guard inventario.discos != nil, let press = Catalogo.ejercicio("press-mancuernas") else { return false }
        return (inventario.pesos(para: press).last ?? 0) < 15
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
        if ejercicio.patron.esAccesorio { descanso = adelgazar ? 45 : 60 }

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
