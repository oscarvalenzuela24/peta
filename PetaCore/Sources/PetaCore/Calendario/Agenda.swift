import Foundation

public enum TipoDia: String, Codable, Sendable, CaseIterable {
    case escuela, trabajo, libre, vacaciones
    /// Marcado a mano: ese día no se puede entrenar.
    case descanso
}

public enum PatronTrabajo: String, Codable, Sendable, CaseIterable {
    case aviso, ninguno, diasFijos, diaSiDiaNo, semanaSiSemanaNo
}

/// Un evento del calendario del teléfono.
public struct Ocupado: Sendable, Equatable {
    public var titulo: String
    public var inicio: Date
    public var fin: Date
    public var todoElDia: Bool

    public init(titulo: String, inicio: Date, fin: Date, todoElDia: Bool = false) {
        self.titulo = titulo
        self.inicio = inicio
        self.fin = fin
        self.todoElDia = todoElDia
    }

    /// Si el evento dice qué clase de día es. Un «trabajo» corto no cuenta: puede ser una tarea de clase.
    public var clase: TipoDia? {
        let texto = titulo.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespaces)
        let palabras = texto.split(separator: " ").map(String.init)
        let largo = todoElDia || fin.timeIntervalSince(inicio) >= 3 * 3600
        if largo, palabras.contains(where: { ["vacaciones", "vacation", "vacas"].contains($0) }) { return .vacaciones }
        let trabajo = ["trabajo", "turno", "chamba", "jale", "work", "shift"]
        if todoElDia { return trabajo.contains(texto) || palabras.first == "turno" ? .trabajo : nil }
        return largo && palabras.contains(where: { trabajo.contains($0) }) ? .trabajo : nil
    }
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
    /// No se entrena más tarde de esta hora. Opcionales: no existían en la 0.5.
    public var ultimaHora: Int?
    /// Horas fijadas para un día concreto.
    public var horas: [String: Int]?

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
    /// La hora de hoy no es la habitual porque ya había pasado o estaba ocupada.
    public var movida = false
    /// Lo que dice el calendario ese día.
    public var eventos: [Ocupado] = []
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
    private struct Hueco {
        let hora: Int
        let minutos: Int
        let preferida: Int
        let fija: Bool
        /// El evento que impide la hora habitual.
        let choque: String?
    }

    public static func plan(_ horario: Horario, entrenos: [Entreno], bloqueos: [Bloqueo], edad: Int,
                            ocupado: [Ocupado] = [], hoy: Date, dias: Int = 14,
                            calendario: Calendar) -> [DiaPlan] {
        let inicio = calendario.startOfDay(for: hoy)
        let reloj0 = calendario.dateComponents([.hour, .minute], from: hoy)
        let ahora = (reloj0.hour ?? 0) * 60 + (reloj0.minute ?? 0)
        let sueño = (edad < 18 ? 9 : 8) * 60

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
        func eventos(_ fecha: Date) -> [Ocupado] {
            let fin = sumar(1, fecha)
            return ocupado.filter { $0.inicio < fin && $0.fin > fecha }
        }
        /// Lo marcado a mano manda; después el calendario y por último el horario.
        func tipo(_ fecha: Date) -> TipoDia {
            if let marcado = horario.marcados[Horario.clave(fecha, calendario)] { return marcado }
            let clases = eventos(fecha).compactMap(\.clase)
            if clases.contains(.trabajo) { return .trabajo }
            if clases.contains(.vacaciones) { return .vacaciones }
            return horario.tipoBase(fecha, calendario)
        }
        /// En «no puedo», las horas son las del día que habría sido.
        func base(_ fecha: Date) -> TipoDia {
            let t = tipo(fecha)
            return t == .descanso ? horario.tipoBase(fecha, calendario) : t
        }
        func despertar(_ fecha: Date) -> Int? {
            switch base(fecha) {
            case .escuela: horario.entrada - 60
            case .libre, .vacaciones: horario.despertar
            // También se madruga si ese día de trabajo hay clase.
            case .trabajo:
                horario.diasEscuela.contains(calendario.component(.weekday, from: fecha))
                    && !horario.estaDeVacaciones(fecha, calendario) ? horario.entrada - 60 : horario.despertar
            case .descanso: nil
            }
        }
        /// Minutos desde medianoche de `fecha`, recortados al propio día.
        func minuto(_ instante: Date, _ fecha: Date) -> Int {
            let segundos = instante.timeIntervalSince(fecha)
            return min(max(Int(segundos / 60), 0), 1440)
        }

        func hueco(_ fecha: Date) -> Hueco? {
            var duracion = tipo(fecha) == .trabajo ? horario.minutosTrabajando : horario.minutos
            if let limite = activos(fecha).compactMap(\.maxMinutos).min() { duracion = min(duracion, limite) }

            var desde: Int
            let preferida: Int
            switch base(fecha) {
            case .escuela:
                desde = max(horario.salida, horario.comido)
                preferida = desde + 60
            case .libre, .vacaciones, .descanso:
                desde = horario.despertar + 30
                preferida = horario.porLaMañana ? horario.despertar + 60 : 17 * 60
            case .trabajo:
                desde = horario.horaTrabajando
                preferida = desde
            }
            let esHoy = fecha == inicio
            if let fija = horario.horas?[Horario.clave(fecha, calendario)], !esHoy || fija >= ahora - 30 {
                return Hueco(hora: fija, minutos: duracion, preferida: preferida, fija: true, choque: nil)
            }

            var hasta = horario.ultimaHora ?? 22 * 60
            if let mañana = despertar(sumar(1, fecha)) {
                let dormir = mañana - sueño + 1440
                if (18 * 60..<1440).contains(dormir) { hasta = min(hasta, dormir - 30) }
            }
            if esHoy { desde = max(desde, (ahora + 29) / 15 * 15) }

            // Quince minutos de margen antes y después de cada evento.
            let citas = eventos(fecha).filter { !$0.todoElDia }
            let ocupados = citas.map { (minuto($0.inicio, fecha) - 15, minuto($0.fin, fecha) + 15, $0.titulo) }
            func libre(_ hora: Int, _ dura: Int) -> Bool {
                hora >= desde && hora + dura <= hasta && !ocupados.contains { hora < $0.1 && hora + dura > $0.0 }
            }
            let candidatas = Array(stride(from: 0, to: 1440, by: 15)) + [preferida]
            // Si no cabe entera, una corta.
            for dura in [duracion, min(duracion, 20)] {
                let elegida = candidatas.filter { libre($0, dura) }.min {
                    (abs($0 - preferida), $0 < preferida ? 1 : 0) < (abs($1 - preferida), $1 < preferida ? 1 : 0)
                }
                if let elegida {
                    let choque = elegida == preferida ? nil
                        : ocupados.first { preferida < $0.1 && preferida + dura > $0.0 }?.2
                    return Hueco(hora: elegida, minutos: dura, preferida: preferida, fija: false, choque: choque)
                }
            }
            return nil
        }

        func permitido(_ fecha: Date) -> Bool {
            let t = tipo(fecha)
            return t != .descanso && (t != .trabajo || horario.entrenaTrabajando)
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
            let t = tipo(fecha)
            let lunes = semana(fecha)
            var dia = DiaPlan(fecha: fecha, tipo: t, grupo: nil, hecho: false, hora: nil, minutos: horario.minutos,
                              despertar: despertar(fecha), dormir: nil,
                              pesarse: horario.diasPesaje.contains(calendario.component(.weekday, from: fecha)),
                              motivo: "")
            dia.eventos = eventos(fecha)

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
            let quedan = (0..<7).map { sumar($0, lunes) }
                .filter { $0 >= fecha && permitido($0) && hueco($0) != nil }.count
            // Si la semana se queda sin días se permite uno seguido de más.
            let limite = reparto.seguidos + (quedan <= horario.sesiones - llevo ? 1 : 0)
            let libre = permitido(fecha) ? hueco(fecha) : nil

            if !permitido(fecha) {
                dia.motivo = t == .trabajo ? "Trabajas. El plan sigue donde iba." : "No puedes. El plan se recorre."
            } else if llevo >= horario.sesiones {
                dia.motivo = "Ya tienes tus \(horario.sesiones) sesiones de la semana."
            } else if seguidos >= limite {
                dia.motivo = "Descanso para recuperar."
            } else if let libre {
                dia.grupo = grupos[turno % grupos.count]
                dia.hora = libre.hora
                dia.minutos = libre.minutos
                turno += 1
                seguidos += 1
                porSemana[lunes] = llevo + 1
                dia.movida = n == 0 && !libre.fija && libre.hora != libre.preferida
                if libre.fija {
                    dia.motivo = "A la hora que elegiste."
                } else if let choque = libre.choque {
                    dia.motivo = "Tienes «\(choque)» en el calendario: entrenas a las \(reloj(libre.hora))."
                } else if dia.movida && libre.hora > libre.preferida {
                    dia.motivo = "Ya pasaron las \(reloj(libre.preferida)): te lo dejo a las \(reloj(libre.hora))."
                } else {
                    dia.motivo = switch base(fecha) {
                    case .escuela:
                        "Sales a las \(reloj(horario.salida)) y a las \(reloj(horario.comido)) ya has comido."
                    case .trabajo: "Día de trabajo: sesión corta."
                    case .vacaciones: "Vacaciones."
                    default: "Día libre."
                    }
                }
                return dia
            } else {
                dia.motivo = n == 0 ? "Hoy ya no queda hueco. El plan sigue mañana."
                    : "No queda hueco ese día. El plan se recorre."
            }
            seguidos = 0
            return dia
        }

        // La hora de acostarse depende de cuándo hay que levantarse al día siguiente.
        for i in plan.indices.dropLast() {
            if let mañana = plan[i + 1].despertar { plan[i].dormir = (mañana - sueño + 1440) % 1440 }
        }
        return plan
    }

    public static func reloj(_ minutos: Int) -> String {
        "\(minutos / 60):\(minutos % 60 < 10 ? "0" : "")\(minutos % 60)"
    }
}
