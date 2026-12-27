import Foundation

/// Qué músculos van atrasados y conviene meter en la sesión de hoy, aunque no sean de su grupo.
public enum Refuerzo {
    private static func patron(_ musculo: Musculo) -> Patron {
        switch musculo {
        case .pecho: .empujeHorizontal
        case .espalda: .tironHorizontal
        case .hombro: .empujeVertical
        case .biceps: .biceps
        case .triceps: .triceps
        case .cuadriceps: .sentadilla
        case .isquios: .bisagra
        case .gluteos: .zancada
        case .gemelos: .gemelos
        case .core: .core
        }
    }

    /// Un refuerzo por zona como mucho.
    private static func zona(_ musculo: Musculo) -> Int {
        switch musculo {
        case .cuadriceps, .isquios, .gluteos: 0
        case .espalda, .biceps: 1
        case .pecho, .hombro, .triceps: 2
        case .gemelos: 3
        case .core: 4
        }
    }

    /// A igual atraso, primero los grandes.
    private static let prioridad: [Musculo] = [.cuadriceps, .espalda, .isquios, .pecho, .gluteos, .hombro, .core,
                                               .gemelos, .biceps, .triceps]

    static func principales(_ patrones: [Patron]) -> Set<Musculo> {
        Set(patrones.flatMap(\.reparto).filter { $0.1 >= 1 }.map(\.0))
    }

    /// Los huecos que definen la sesión; los demás ceden el sitio a lo atrasado.
    static func fijos(_ grupo: Grupo, minutos: Int) -> [Patron] {
        Array(Generador.patrones(grupo).prefix(grupo == .completo && minutos >= 45 ? 4 : 3))
    }

    /// `manana` es lo que toca al día siguiente: eso no se carga hoy, y lo trabajado ayer tampoco.
    static func elegir(grupo: Grupo, minutos: Int, historial: [Entreno], hoy: Date, manana: Grupo?,
                       objetivo: Objetivo) -> [(musculo: Musculo, patron: Patron)] {
        guard grupo != .cardio, minutos >= 30 else { return [] }
        let meta = VolumenMuscular.meta(objetivo)
        func series(_ horas: Double) -> [Musculo: Double] {
            VolumenMuscular.semana(historial.filter { hoy.timeIntervalSince($0.fecha) < horas * 3600 }, hoy: hoy)
        }
        let (ayer, tresDias, semana) = (series(40), series(64), series(168))
        let cubiertos = principales(fijos(grupo, minutos: minutos))
        let luego = manana.map { principales(Generador.patrones($0)).subtracting([.core]) } ?? []

        // Va atrasado si no llega al mínimo de la semana o si lleva tres días sin tocarse.
        func olvidado(_ musculo: Musculo) -> Bool { (tresDias[musculo] ?? 0) < 2 }
        let candidatos = prioridad.filter { musculo in
            let hechas = semana[musculo] ?? 0
            return !cubiertos.contains(musculo) && !luego.contains(musculo) && (ayer[musculo] ?? 0) < 2
                && (hechas < meta.lowerBound || olvidado(musculo) && hechas < meta.upperBound)
        }
        // Los pequeños ya ayudan en los ejercicios grandes: esperan un poco más.
        func turno(_ musculo: Musculo) -> Double {
            let pequeño = [.core, .gemelos, .biceps, .triceps].contains(musculo)
            return (olvidado(musculo) ? 0 : 100) + (semana[musculo] ?? 0) + (pequeño ? 3 : 0)
        }
        let atrasados = candidatos.enumerated().sorted { a, b in
            let (deA, deB) = (turno(a.element), turno(b.element))
            return deA == deB ? a.offset < b.offset : deA < deB
        }.map(\.element)

        var elegidos: [(musculo: Musculo, patron: Patron)] = []
        for musculo in atrasados where elegidos.count < (minutos >= 45 ? 2 : 1) {
            if elegidos.contains(where: { zona($0.musculo) == zona(musculo) }) { continue }
            elegidos.append((musculo, patron(musculo)))
        }
        return elegidos
    }
}
