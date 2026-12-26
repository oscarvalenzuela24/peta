import Foundation

public struct Motor: Sendable {
    public var calendario: Calendar

    public init(calendario: Calendar) {
        self.calendario = calendario
    }

    /// Sesiones desde el día de `hoy` en las próximas `semanas` semanas (contando la actual).
    public func planificar(_ rutina: [DiaEntreno], bloqueos: [Bloqueo], hoy: Date, semanas: Int = 2) -> [Sesion] {
        let primerDia = calendario.startOfDay(for: hoy)
        guard let semana = calendario.dateInterval(of: .weekOfYear, for: hoy) else { return [] }

        var ocupados: [Date: Grupo] = [:]
        var sesiones: [Sesion] = []
        var pendientes: [(plan: DiaEntreno, dia: Date)] = []

        // Primero se fijan las que no hay que mover.
        for n in 0..<semanas {
            for desplazamiento in 0..<7 {
                let dia = sumar(n * 7 + desplazamiento, a: semana.start)
                guard dia >= primerDia else { continue }
                let diaSemana = calendario.component(.weekday, from: dia)
                for plan in rutina where plan.diaSemana == diaSemana {
                    if bloqueado(dia, bloqueos) || ocupados[dia] != nil {
                        pendientes.append((plan, dia))
                    } else {
                        ocupados[dia] = plan.grupo
                        sesiones.append(sesion(plan, original: dia, en: dia, bloqueos: bloqueos))
                    }
                }
            }
        }

        for pendiente in pendientes {
            let destino = hueco(para: pendiente.plan.grupo, desde: pendiente.dia, primerDia: primerDia,
                                ocupados: ocupados, bloqueos: bloqueos)
            if let destino { ocupados[destino] = pendiente.plan.grupo }
            sesiones.append(sesion(pendiente.plan, original: pendiente.dia, en: destino, bloqueos: bloqueos))
        }

        return sesiones.sorted { ($0.inicio ?? $0.diaOriginal) < ($1.inicio ?? $1.diaOriginal) }
    }

    /// Las sesiones de un turno. Un día bloqueado se pierde: el turno no tiene huecos a los que moverlo.
    public func planificar(_ turno: Turno, bloqueos: [Bloqueo], hoy: Date, semanas: Int = 2) -> [Sesion] {
        let primerDia = calendario.startOfDay(for: hoy)
        guard let semana = calendario.dateInterval(of: .weekOfYear, for: hoy) else { return [] }
        let base = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))
        return (0..<semanas * 7).compactMap { n in
            let dia = sumar(n, a: semana.start)
            guard dia >= primerDia, !bloqueado(dia, bloqueos),
                  let toca = turno.toca(dia, calendario: calendario) else { return nil }
            let plan = DiaEntreno(id: base, diaSemana: calendario.component(.weekday, from: dia), hora: turno.hora,
                                  minuto: turno.minuto, duracionMin: toca.minutos, grupo: toca.grupo)
            return sesion(plan, original: dia, en: dia, bloqueos: bloqueos)
        }
    }

    /// El día libre más cercano de la misma semana; si no hay, de la siguiente.
    private func hueco(para grupo: Grupo, desde dia: Date, primerDia: Date,
                       ocupados: [Date: Grupo], bloqueos: [Bloqueo]) -> Date? {
        guard let semana = calendario.dateInterval(of: .weekOfYear, for: dia) else { return nil }
        let cercanos = (1...6).flatMap { [sumar($0, a: dia), sumar(-$0, a: dia)] }
            .filter { $0 >= semana.start && $0 < semana.end }
        let siguiente = (0..<7).map { sumar($0, a: semana.end) }

        return (cercanos + siguiente).first { candidato in
            candidato >= primerDia
                && ocupados[candidato] == nil
                && !bloqueado(candidato, bloqueos)
                && [-1, 1].allSatisfy { ocupados[sumar($0, a: candidato)]?.choca(con: grupo) != true }
        }
    }

    private func sumar(_ dias: Int, a fecha: Date) -> Date {
        calendario.startOfDay(for: calendario.date(byAdding: .day, value: dias, to: fecha)!)
    }

    private func activos(_ dia: Date, _ bloqueos: [Bloqueo]) -> [Bloqueo] {
        bloqueos.filter {
            calendario.startOfDay(for: $0.desde) <= dia && dia <= calendario.startOfDay(for: $0.hasta)
        }
    }

    private func bloqueado(_ dia: Date, _ bloqueos: [Bloqueo]) -> Bool {
        activos(dia, bloqueos).contains { $0.maxMinutos == nil }
    }

    private func sesion(_ plan: DiaEntreno, original: Date, en dia: Date?, bloqueos: [Bloqueo]) -> Sesion {
        let inicio = dia.flatMap { calendario.date(bySettingHour: plan.hora, minute: plan.minuto, second: 0, of: $0) }
        let limite = dia.flatMap { activos($0, bloqueos).compactMap(\.maxMinutos).min() }
        return Sesion(plan: plan, diaOriginal: original, inicio: inicio,
                      duracionMin: min(plan.duracionMin, limite ?? plan.duracionMin),
                      movida: dia != nil && dia != original)
    }
}
