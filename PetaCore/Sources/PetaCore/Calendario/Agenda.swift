import Foundation

public enum TipoDia: String, Codable, Sendable, CaseIterable {
    case escuela, trabajo, libre, vacaciones
    /// Marcado a mano: ese día no se puede entrenar.
    case descanso
}

public enum PatronTrabajo: String, Codable, Sendable, CaseIterable {
    case aviso, ninguno, diasFijos, diaSiDiaNo, semanaSiSemanaNo
}

public struct Vacaciones: Codable, Sendable, Equatable, Identifiable {
    public var id: UUID
    public var desde: Date
    /// Inclusive.
    public var hasta: Date

    public init(id: UUID = UUID(), desde: Date, hasta: Date) {
        self.id = id
        self.desde = desde
        self.hasta = hasta
    }
}

/// Cómo son los días de la persona. Las horas van en minutos desde medianoche.
public struct Horario: Codable, Sendable, Equatable {
    public var diasEscuela: Set<Int> = [2, 3, 4, 5, 6]
    public var entrada = 7 * 60
    public var salida = 15 * 60
    /// Hora a la que ya ha comido después de clase.
    public var comido = 16 * 60

    public var trabajo = PatronTrabajo.aviso
    /// Días que trabaja (días fijos) o que trabaja en la semana de trabajo.
    public var diasTrabajo: Set<Int> = [2, 3, 4, 5, 6]
    /// Un día que trabaja (día sí, día no) o un día de una semana de trabajo.
    public var anclaTrabajo = Date.now
    public var entrenaTrabajando = false
    public var horaTrabajando = 20 * 60
    public var minutosTrabajando = 20

    /// En libres y vacaciones.
    public var porLaMañana = true
    public var despertar = 8 * 60

    public var sesiones = 4
    public var minutos = 45
    /// `nil`: según las sesiones por semana.
    public var reparto: Turno.Reparto?
    public var diasPesaje: Set<Int> = [2, 5]
    public var vacaciones: [Vacaciones] = []
    /// Días cambiados a mano, por «año-mes-día».
    public var marcados: [String: TipoDia] = [:]

    public init() {}

    public var repartoEfectivo: Turno.Reparto {
        reparto ?? (sesiones <= 3 ? .completo : sesiones == 4 ? .torsoPierna : .empujeTiron)
    }

    public static func clave(_ fecha: Date, _ calendario: Calendar) -> String {
        let c = calendario.dateComponents([.year, .month, .day], from: fecha)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    init(_ turno: Turno, calendario: Calendar = .current) {
        self.init()
        minutos = turno.minutosLibre
        reparto = turno.reparto
        switch turno.tipo {
        case .fijo:
            trabajo = .ninguno
            sesiones = min(max(turno.diasLibre.count, 2), 6)
        case .diaSiDiaNo:
            trabajo = .diaSiDiaNo
            anclaTrabajo = calendario.date(byAdding: .day, value: 1, to: turno.ancla) ?? turno.ancla
            entrenaTrabajando = turno.entrenaTrabajando
            minutosTrabajando = turno.minutosTrabajo
        case .semanaSiSemanaNo:
            trabajo = .semanaSiSemanaNo
            anclaTrabajo = calendario.date(byAdding: .day, value: 7, to: turno.ancla) ?? turno.ancla
            minutosTrabajando = turno.minutosTrabajo
        }
    }

    public func trabaja(_ fecha: Date, _ calendario: Calendar) -> Bool {
        let dia = calendario.startOfDay(for: fecha)
        let semana = calendario.component(.weekday, from: dia)
        switch trabajo {
        case .aviso, .ninguno:
            return false
        case .diasFijos:
            return diasTrabajo.contains(semana)
        case .diaSiDiaNo:
            let dias = calendario.dateComponents([.day], from: calendario.startOfDay(for: anclaTrabajo), to: dia).day ?? 0
            return dias % 2 == 0
        case .semanaSiSemanaNo:
            guard let base = calendario.dateInterval(of: .weekOfYear, for: anclaTrabajo)?.start,
                  let actual = calendario.dateInterval(of: .weekOfYear, for: dia)?.start else { return false }
            let dias = calendario.dateComponents([.day], from: base, to: actual).day ?? 0
            return (dias / 7) % 2 == 0 && diasTrabajo.contains(semana)
        }
    }

    public func estaDeVacaciones(_ fecha: Date, _ calendario: Calendar) -> Bool {
        let dia = calendario.startOfDay(for: fecha)
        return vacaciones.contains {
            calendario.startOfDay(for: $0.desde) <= dia && dia <= calendario.startOfDay(for: $0.hasta)
        }
    }

    /// El tipo de día sin contar lo marcado a mano.
    func tipoBase(_ fecha: Date, _ calendario: Calendar) -> TipoDia {
        if trabaja(fecha, calendario) { return .trabajo }
        if estaDeVacaciones(fecha, calendario) { return .vacaciones }
        return diasEscuela.contains(calendario.component(.weekday, from: fecha)) ? .escuela : .libre
    }

    public func tipo(_ fecha: Date, _ calendario: Calendar) -> TipoDia {
        marcados[Self.clave(fecha, calendario)] ?? tipoBase(fecha, calendario)
    }
}

public struct DiaPlan: Sendable, Equatable, Identifiable {
    public let fecha: Date
    public let tipo: TipoDia
    /// `nil`: descanso.
    public var grupo: Grupo?
    public var hecho: Bool
    public var hora: Int?
    public var minutos: Int
    public var despertar: Int?
    public var dormir: Int?
    public var pesarse: Bool
    public var motivo: String
    public var id: Date { fecha }

    /// La sesión que ven el resto de pantallas, widgets y avisos.
    public func sesion(_ calendario: Calendar) -> Sesion? {
        guard let grupo, let hora, !hecho else { return nil }
        let base = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1))
        let plan = DiaEntreno(id: base, diaSemana: calendario.component(.weekday, from: fecha), hora: hora / 60,
                              minuto: hora % 60, duracionMin: minutos, grupo: grupo)
        return Sesion(plan: plan, diaOriginal: fecha,
                      inicio: calendario.date(bySettingHour: hora / 60, minute: hora % 60, second: 0, of: fecha),
                      duracionMin: minutos, movida: false)
    }
}

/// Reparte las sesiones sobre los días que de verdad se puede. No hay fechas fijas: cada vez que
/// cambia algo, lo que toca es lo siguiente a lo último que se hizo, así no se pierde ningún entreno.
public enum Planificador {
    public static func plan(_ horario: Horario, entrenos: [Entreno], bloqueos: [Bloqueo], edad: Int,
                            hoy: Date, dias: Int = 14, calendario: Calendar) -> [DiaPlan] {
        let inicio = calendario.startOfDay(for: hoy)
        func sumar(_ n: Int, _ fecha: Date) -> Date {
            calendario.startOfDay(for: calendario.date(byAdding: .day, value: n, to: fecha)!)
        }
        func semana(_ fecha: Date) -> Date {
            calendario.dateInterval(of: .weekOfYear, for: fecha)?.start ?? fecha
        }
        func activos(_ fecha: Date) -> [Bloqueo] {
            bloqueos.filter {
                calendario.startOfDay(for: $0.desde) <= fecha && fecha <= calendario.startOfDay(for: $0.hasta)
            }
        }
        func puede(_ fecha: Date) -> Bool {
            let tipo = horario.tipo(fecha, calendario)
            return tipo != .descanso && (tipo != .trabajo || horario.entrenaTrabajando)
                && !activos(fecha).contains { $0.maxMinutos == nil }
        }

        let reparto = horario.repartoEfectivo
        let grupos = reparto.grupos
        let hechos = Dictionary(grouping: entrenos) { calendario.startOfDay(for: $0.fecha) }
        var turno = entrenos.sorted { $0.fecha > $1.fecha }
            .lazy.compactMap { grupos.firstIndex(of: $0.grupo) }.first.map { $0 + 1 } ?? 0

        var seguidos = 0
        while hechos[sumar(-(seguidos + 1), inicio)] != nil { seguidos += 1 }
        var porSemana: [Date: Int] = [:]
        for (fecha, lista) in hechos where fecha < inicio { porSemana[semana(fecha), default: 0] += lista.count }

        var plan: [DiaPlan] = (0..<dias).map { n -> DiaPlan in
            let fecha = sumar(n, inicio)
            let tipo = horario.tipo(fecha, calendario)
            let lunes = semana(fecha)
            var dia = DiaPlan(fecha: fecha, tipo: tipo, grupo: nil, hecho: false, hora: nil, minutos: horario.minutos,
                              despertar: nil, dormir: nil,
                              pesarse: horario.diasPesaje.contains(calendario.component(.weekday, from: fecha)),
                              motivo: "")
            // Las horas salen del tipo de día; en «no puedo» valen las del día que habría sido.
            switch tipo == .descanso ? horario.tipoBase(fecha, calendario) : tipo {
            case .escuela:
                dia.despertar = horario.entrada - 60
                dia.hora = max(horario.salida, horario.comido) + 60
            case .libre, .vacaciones:
                dia.despertar = horario.despertar
                dia.hora = horario.porLaMañana ? horario.despertar + 60 : 17 * 60
            case .trabajo:
                dia.hora = horario.horaTrabajando
                dia.minutos = horario.minutosTrabajando
            case .descanso:
                break
            }
            if let limite = activos(fecha).compactMap(\.maxMinutos).min() { dia.minutos = min(dia.minutos, limite) }

            if let lista = hechos[fecha] {
                dia.grupo = lista.last?.grupo
                dia.hecho = true
                dia.motivo = "Hecho. Buen trabajo."
                porSemana[lunes, default: 0] += lista.count
                seguidos += 1
                if let grupo = lista.last?.grupo, let i = grupos.firstIndex(of: grupo) { turno = i + 1 }
                return dia
            }
            let llevo = porSemana[lunes, default: 0]
            let quedan = (0..<7).map { sumar($0, lunes) }.filter { $0 >= fecha && puede($0) }.count
            // Si la semana se queda sin días se permite uno seguido de más.
            let limite = reparto.seguidos + (quedan <= horario.sesiones - llevo ? 1 : 0)

            if !puede(fecha) {
                dia.motivo = tipo == .trabajo ? "Trabajas. El plan sigue donde iba." : "No puedes. El plan se recorre."
            } else if llevo >= horario.sesiones {
                dia.motivo = "Ya tienes tus \(horario.sesiones) sesiones de la semana."
            } else if seguidos >= limite {
                dia.motivo = "Descanso para recuperar."
            } else {
                dia.grupo = grupos[turno % grupos.count]
                turno += 1
                seguidos += 1
                porSemana[lunes] = llevo + 1
                dia.motivo = switch tipo {
                case .escuela:
                    "Sales a las \(reloj(horario.salida)) y a las \(reloj(horario.comido)) ya has comido: una hora después, a entrenar."
                case .trabajo: "Día de trabajo: sesión corta."
                case .vacaciones: horario.porLaMañana ? "Vacaciones: entrenas al empezar el día." : "Vacaciones: entrenas por la tarde."
                default: horario.porLaMañana ? "Día libre: entrenas al empezar el día." : "Día libre: entrenas por la tarde."
                }
                return dia
            }
            seguidos = 0
            return dia
        }

        // La hora de acostarse depende de cuándo hay que levantarse al día siguiente.
        let sueño = (edad < 18 ? 9 : 8) * 60
        for i in plan.indices.dropLast() {
            if let mañana = plan[i + 1].despertar { plan[i].dormir = (mañana - sueño + 1440) % 1440 }
        }
        return plan
    }

    public static func reloj(_ minutos: Int) -> String {
        "\(minutos / 60):\(minutos % 60 < 10 ? "0" : "")\(minutos % 60)"
    }
}
