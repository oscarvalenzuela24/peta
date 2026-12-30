import Foundation
import Observation
import PetaCore
import WidgetKit

enum Pestaña: Hashable {
    case hoy, rutina, entrenar, progreso, ajustes
}

/// Lo que se enseña al acabar un entreno.
struct FinEntreno: Identifiable {
    let id = UUID()
    let entreno: Entreno
    let duracion: TimeInterval
    let records: [String]
}

@MainActor @Observable
final class Modelo {
    private(set) var estado = Estado()
    var error: String?
    var pestaña = Pestaña.hoy
    var apuntandoPeso = false
    var ajustando = false
    var fin: FinEntreno?
    /// Lo que se ha pedido entrenar desde otra pantalla.
    var grupoElegido: Grupo?
    var minutosElegidos: Int?
    /// Pantalla de muestra para las capturas del simulador; `nil` en el iPhone.
    let demo: String?

    let calendario: Calendar = {
        var c = Calendar.current
        c.firstWeekday = 2
        return c
    }()

    private let almacen = Almacen(url: URL.applicationSupportDirectory.appending(path: "estado.json"))
    private var puedeGuardar = true
    private var records: [String] = []
    /// Los eventos del calendario de las próximas dos semanas.
    private(set) var ocupado: [Ocupado] = []
    private(set) var salud: DatosSalud?
    let pulsometro = Pulsometro()
    @ObservationIgnored private var tareaAlarmas: Task<Void, Never>?

    init(demo: String? = nil) {
        self.demo = demo
        #if targetEnvironment(simulator)
        if let demo {
            estado = Demo.estado(para: demo)
            puedeGuardar = false
            ocupado = Demo.ocupado()
            salud = Demo.salud
            if demo == "encurso" { pulsometro.simular(138) }
            if demo == "entrenar" {
                grupoElegido = .torso
                minutosElegidos = 60
            }
            return
        }
        #endif
        do {
            estado = try almacen.cargar()
        } catch {
            puedeGuardar = false
            self.error = "No se pudieron leer tus datos; no se guardará nada para no pisarlos."
        }
    }

    func cambiar(_ cambio: (inout Estado) -> Void) {
        cambio(&estado)
        guard puedeGuardar else { return }
        do {
            try almacen.guardar(estado)
        } catch {
            self.error = "No se pudo guardar: \(error.localizedDescription)"
        }
        publicar()
    }

    // MARK: Copias

    func copia() -> Data? {
        do {
            return try Almacen.copia(estado)
        } catch {
            self.error = "No se pudo preparar la copia: \(error.localizedDescription)"
            return nil
        }
    }

    /// Lo que había se aparta en otro fichero antes de cambiarlo.
    func restaurar(_ copia: Estado) {
        if demo == nil {
            do {
                try almacen.apartar("antes-de-restaurar")
            } catch {
                self.error = "No se restauró: no pude apartar lo que tienes ahora."
                return
            }
            puedeGuardar = true
        }
        cambiar { $0 = copia }
    }

    /// Cambia una serie de un entreno pasado o la borra; sin series, el entreno desaparece.
    func corregir(entreno id: UUID, ejercicio: Int, serie: Int, por nueva: SerieHecha?) {
        cambiar { estado in
            guard let i = estado.entrenos.firstIndex(where: { $0.id == id }),
                  estado.entrenos[i].ejercicios.indices.contains(ejercicio),
                  estado.entrenos[i].ejercicios[ejercicio].series.indices.contains(serie) else { return }
            if let nueva {
                estado.entrenos[i].ejercicios[ejercicio].series[serie] = nueva
                return
            }
            estado.entrenos[i].ejercicios[ejercicio].series.remove(at: serie)
            if estado.entrenos[i].ejercicios[ejercicio].series.isEmpty {
                estado.entrenos[i].ejercicios.remove(at: ejercicio)
            }
            if estado.entrenos[i].ejercicios.isEmpty { estado.entrenos.remove(at: i) }
        }
    }

    // MARK: Calendario

    var edad: Int {
        estado.perfil?.edad(en: .now, calendario: calendario) ?? 30
    }

    var objetivo: Objetivo {
        estado.perfil?.objetivo ?? .mantener
    }

    /// Las próximas dos semanas; vacío sin horario.
    var planDias: [DiaPlan] {
        guard let horario = estado.horario else { return [] }
        return Planificador.plan(horario, entrenos: estado.entrenos, bloqueos: estado.bloqueos, edad: edad,
                                 ocupado: ocupado, hoy: .now, calendario: calendario)
    }

    var sesiones: [Sesion] {
        if estado.horario != nil { return planDias.compactMap { $0.sesion(calendario) } }
        return Motor(calendario: calendario).planificar(estado.rutina, bloqueos: estado.bloqueos, hoy: .now)
    }

    var consejos: [Consejo] {
        Revision.consejos(estado, hoy: .now, calendario: calendario, sueño: salud?.sueño)
    }

    /// Semana del ciclo de carga, de 1 a `Ciclo.largo`.
    var semanaCiclo: Int {
        Ciclo.semana(estado.entrenos, hoy: .now, calendario: calendario)
    }

    var descarga: Descarga.Aviso? {
        Descarga.aviso(estado.entrenos, hoy: .now, calendario: calendario)
    }

    /// Por qué hoy va una serie menos; `nil` si va normal.
    var motivoSuave: String? {
        if let descarga, descarga.activa { return descarga.motivo }
        if let sueño = salud?.sueño, sueño < 6 { return "Has dormido poco: hoy una serie menos." }
        return nil
    }

    /// Hay barra o mancuernas en casa y todavía no se han contado los discos.
    var faltanDiscos: Bool {
        let inventario = estado[inventario: estado.lugar]
        return estado.lugar == .casa && inventario.discos == nil
            && !inventario.aparatos.isDisjoint(with: [.barra, .mancuernas])
    }

    // MARK: Conexiones

    func conectar(_ campo: WritableKeyPath<Conexiones, Bool>, _ activo: Bool) {
        cambiar { $0.conexiones[keyPath: campo] = activo }
        Task { await refrescar() }
    }

    func conectarSalud(_ activar: Bool) async {
        if activar {
            do {
                try await Salud.pedirPermiso()
            } catch {
                self.error = "Esta instalación de Peta no tiene permiso para Apple Salud. Díselo a quien la preparó."
                return
            }
        }
        conectar(\.salud, activar)
    }

    /// Las notificaciones del iPhone son las que llegan al reloj.
    func conectarReloj(_ activar: Bool) async {
        let permitido = activar ? await Avisos.pedirPermiso() : false
        if activar && !permitido { error = "Activa las notificaciones de Peta en Ajustes de iOS." }
        UserDefaults.standard.set(permitido, forKey: Avisos.claveReloj)
        cambiar {
            $0.conexiones.reloj = permitido
            if permitido { $0.avisos = true }
        }
    }

    /// Al volver a la app: calendario, salud y la hora de hoy.
    func refrescar() async {
        guard demo == nil else { return }
        if estado.conexiones.calendario {
            CalendarioiPhone.refrescar()
            let desde = calendario.startOfDay(for: .now)
            let hasta = calendario.date(byAdding: .day, value: 14, to: desde) ?? desde
            ocupado = CalendarioiPhone.ocupado(desde: desde, hasta: hasta)
                + CalendarioiPhone.diasEnteros(desde: desde, hasta: hasta)
        } else {
            ocupado = []
        }
        salud = estado.conexiones.salud ? await Salud.leer(calendario: calendario) : nil
        // Si hoy hubo que mover la hora, se fija para que no cambie cada vez que se abre.
        if let hoy = planDias.first, hoy.movida, let hora = hoy.hora {
            fijar(hora: hora, dia: hoy.fecha)
        } else {
            publicar()
        }
    }

    /// `nil` vuelve a la hora que elija Peta.
    func fijar(hora: Int?, dia: Date) {
        cambiar {
            var horas = $0.horario?.horas ?? [:]
            horas[Horario.clave(dia, calendario)] = hora
            $0.horario?.horas = horas
        }
    }

    private func sincronizar() {
        let dias = planDias
        var alarmas: [Alarmas.Alarma] = []
        for dia in dias.prefix(7) {
            func fecha(_ minuto: Int) -> Date? {
                calendario.date(bySettingHour: minuto / 60, minute: minuto % 60, second: 0, of: dia.fecha)
            }
            if estado.conexiones.alarmaDespertar, let minuto = dia.despertar, let cuando = fecha(minuto) {
                let que = dia.grupo.map { "Arriba · hoy toca \($0.texto.lowercased())" } ?? "Arriba"
                alarmas.append(Alarmas.Alarma(fecha: cuando, titulo: que))
            }
            if estado.conexiones.alarmaEntreno, !dia.hecho, let grupo = dia.grupo, let minuto = dia.hora,
               let cuando = fecha(minuto) {
                alarmas.append(Alarmas.Alarma(fecha: cuando, titulo: "A entrenar: \(grupo.texto.lowercased())"))
            }
        }
        alarmas.removeAll { $0.fecha <= .now }

        // Solo se toca el sistema cuando algo cambia.
        let firma = alarmas.map { "\($0.fecha.timeIntervalSince1970)\($0.titulo)" }.joined()
        if firma != UserDefaults.standard.string(forKey: "firmaAlarmas") ?? "" {
            UserDefaults.standard.set(firma, forKey: "firmaAlarmas")
            let anterior = tareaAlarmas
            let lista = alarmas
            tareaAlarmas = Task {
                await anterior?.value
                do {
                    try await Alarmas.programar(lista)
                } catch {
                    self.error = "No se pudieron poner las alarmas: \(error.localizedDescription)"
                }
            }
        }

        var entrenos: [(titulo: String, inicio: Date, minutos: Int)] = []
        if estado.conexiones.anotar {
            for sesion in sesiones {
                guard let inicio = sesion.inicio else { continue }
                entrenos.append(("Peta: \(sesion.plan.grupo.texto)", inicio, sesion.duracionMin))
            }
        }
        let apuntado = entrenos.map { "\($0.inicio.timeIntervalSince1970)\($0.titulo)\($0.minutos)" }.joined()
        if apuntado != UserDefaults.standard.string(forKey: "firmaCalendario") ?? "", CalendarioiPhone.permitido {
            // Se guarda aunque falle, para no repetir el aviso a cada toque.
            UserDefaults.standard.set(apuntado, forKey: "firmaCalendario")
            do {
                try CalendarioiPhone.anotar(entrenos)
            } catch {
                self.error = "No se pudo escribir en el calendario: \(error.localizedDescription)"
            }
        }
    }



    /// Cambia el tipo de un día a mano; `nil` vuelve a lo que diga el horario.
    func marcar(dia: Date, como tipo: TipoDia?) {
        cambiar { $0.horario?.marcados[Horario.clave(dia, calendario)] = tipo }
    }

    func entrenado(el dia: Date) -> Bool {
        estado.entrenos.contains { calendario.isDate($0.fecha, inSameDayAs: dia) }
    }

    /// Sesiones desde hoy que aún no se han hecho.
    var pendientes: [Sesion] {
        sesiones.filter { sesion in sesion.inicio.map { !entrenado(el: $0) } ?? false }
    }

    var diasSemana: [Resumen.Dia] {
        guard let semana = calendario.dateInterval(of: .weekOfYear, for: .now) else { return [] }
        let quedan = pendientes
        return (0..<7).compactMap { n in
            guard let dia = calendario.date(byAdding: .day, value: n, to: semana.start) else { return nil }
            let hecho = entrenado(el: dia)
            let sesion = quedan.first { $0.inicio.map { calendario.isDate($0, inSameDayAs: dia) } ?? false }
            return Resumen.Dia(fecha: dia, hecho: hecho, planeado: hecho ? nil : sesion?.plan.grupo)
        }
    }

    var racha: Int {
        Estadisticas.racha(estado.entrenos, hoy: .now, calendario: calendario)
    }

    func aplicar(_ plantilla: Plantilla, hora: Int, minuto: Int, duracion: Int) {
        cambiar {
            $0.rutina = plantilla.rutina(hora: hora, minuto: minuto, duracionMin: duracion)
        }
    }

    // MARK: Adaptación

    func ajustar(_ condicion: Condicion, horario: Horario, objetivo: Objetivo) {
        cambiar {
            $0.condicion = condicion
            $0.horario = horario
            $0.perfil?.objetivo = objetivo
        }
    }

    /// Usar siempre `nuevo` donde tocaría `original`; si el entreno en curso aún no lo ha empezado, también ahí.
    func sustituir(_ original: String, por nuevo: String) {
        cambiar { estado in
            var condicion = estado.condicion ?? Condicion()
            var cambios = condicion.sustituciones ?? [:]
            // Deshacer un cambio anterior en vez de encadenarlos.
            if let previo = cambios.first(where: { $0.value == original })?.key {
                cambios[previo] = previo == nuevo ? nil : nuevo
            } else {
                cambios[original] = nuevo
            }
            condicion.sustituciones = cambios
            estado.condicion = condicion
            guard let curso = estado.enCurso,
                  let i = curso.plan.firstIndex(where: { $0.ejercicioId == original }), curso.hechas[i].isEmpty,
                  !curso.plan.contains(where: { $0.ejercicioId == nuevo }),
                  let paso = Generador.paso(nuevo, series: curso.plan[i].series, minutos: 45,
                                            inventario: estado[inventario: curso.lugar], historial: estado.entrenos,
                                            condicion: condicion, objetivo: estado.perfil?.objetivo ?? .mantener)
            else { return }
            estado.enCurso?.plan[i] = paso
        }
    }

    func guardar(marca: Marca, de ejercicioId: String) {
        cambiar {
            var condicion = $0.condicion ?? Condicion()
            condicion.marcas[ejercicioId] = marca
            $0.condicion = condicion
        }
    }

    func excluir(_ ejercicioId: String, _ excluido: Bool) {
        cambiar {
            var condicion = $0.condicion ?? Condicion()
            if excluido { condicion.excluidos.insert(ejercicioId) } else { condicion.excluidos.remove(ejercicioId) }
            $0.condicion = condicion
        }
    }

    func valorar(_ ejercicioId: String, _ sensacion: Sensacion) {
        cambiar { $0.enCurso?.valorar(ejercicioId, sensacion) }
    }

    func guardar(dia: DiaEntreno) {
        cambiar {
            if let i = $0.rutina.firstIndex(where: { $0.id == dia.id }) {
                $0.rutina[i] = dia
            } else {
                $0.rutina.append(dia)
            }
        }
    }

    // MARK: Cuerpo

    var pesadas: [Pesada] {
        estado.pesadas.sorted { $0.fecha < $1.fecha }
    }

    var ultimaPesada: Pesada? {
        estado.pesadas.max { $0.fecha < $1.fecha }
    }

    var metricas: MetricasCuerpo? {
        guard let perfil = estado.perfil, let pesada = ultimaPesada else { return nil }
        return MetricasCuerpo(perfil: perfil, pesada: pesada, calendario: calendario)
    }

    func imc(_ peso: Double) -> Double? {
        guard let altura = estado.perfil?.alturaCm else { return nil }
        return peso / ((altura / 100) * (altura / 100))
    }

    /// Guarda el pesaje y, con la tendencia, ajusta la rutina.
    @discardableResult
    func guardar(pesada: Pesada) -> ResultadoPesaje? {
        cambiar {
            if let i = $0.pesadas.firstIndex(where: { $0.id == pesada.id }) {
                $0.pesadas[i] = pesada
            } else {
                $0.pesadas.append(pesada)
            }
        }
        let resultado = Ajustador.revisar(estado, hoy: .now, calendario: calendario)
        if let resultado, resultado.cambio != nil { cambiar { $0.ajuste = resultado.ajuste } }
        return resultado
    }

    func borrar(pesada id: UUID) {
        cambiar { $0.pesadas.removeAll { $0.id == id } }
    }

    // MARK: Entreno

    /// `sesiones` evita recalcular el calendario cuando ya se tiene.
    func plan(_ grupo: Grupo, minutos: Int, dia: Date = .now, sesiones lista: [Sesion]? = nil) -> [EjercicioPlan] {
        let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) ?? dia
        let manana = (lista ?? sesiones).first { sesion in
            sesion.inicio.map { calendario.isDate($0, inSameDayAs: siguiente) } ?? false
        }?.plan.grupo
        let esHoy = calendario.isDateInToday(dia)
        // Siempre a la misma hora, para que «ayer» no dependa de cuándo se mire.
        let tarde = calendario.date(bySettingHour: 18, minute: 0, second: 0, of: dia) ?? dia
        let pasos = Generador.generar(grupo: grupo, minutos: minutos,
                          inventario: estado[inventario: estado.lugar], historial: estado.entrenos,
                          condicion: estado.condicion ?? Condicion(), objetivo: objetivo, suave: esHoy && motivoSuave != nil,
                          ajuste: estado.ajusteVigente, hoy: tarde, manana: manana)
        return estado.parejas ? Generador.emparejar(pasos) : pasos
    }

    func preparar(_ grupo: Grupo, minutos: Int) {
        grupoElegido = grupo
        minutosElegidos = minutos
        pestaña = .entrenar
    }

    func empezar(grupo: Grupo, minutos: Int) {
        let pasos = plan(grupo, minutos: minutos)
        records = []
        cambiar { $0.enCurso = EnCurso(inicio: .now, grupo: grupo, lugar: $0.lugar, plan: pasos) }
    }

    /// Devuelve `true` si la serie es un récord.
    @discardableResult
    func marcar(_ indice: Int, serie: SerieHecha) -> Bool {
        guard let curso = estado.enCurso, curso.plan.indices.contains(indice) else { return false }
        let id = curso.plan[indice].ejercicioId
        let anterior = [Historial.record(id, en: estado.entrenos),
                        curso.hechas[indice].compactMap(\.unaRepMax).max()].compactMap { $0 }.max()
        cambiar { $0.enCurso?.marcar(indice, serie: serie, ahora: .now) }
        guard let anterior, let nuevo = serie.unaRepMax, nuevo > anterior else { return false }
        let nombre = Catalogo.ejercicio(id)?.nombre ?? id
        if !records.contains(nombre) { records.append(nombre) }
        return true
    }

    func accionDirecto(_ accion: AccionDirecto) async {
        switch accion {
        case .serieHecha:
            guard let curso = estado.enCurso, let indice = curso.actual else { return }
            marcar(indice, serie: curso.sugerida(indice, inventario: estado[inventario: curso.lugar]).serie)
        case .saltarDescanso:
            saltarDescanso()
        case .masDescanso:
            masDescanso()
        }
        await Directo.pendiente?.value
    }

    func saltarDescanso() {
        cambiar { $0.enCurso?.finDescanso = nil }
    }

    func masDescanso() {
        cambiar {
            if let fin = $0.enCurso?.finDescanso { $0.enCurso?.finDescanso = max(fin, .now).addingTimeInterval(15) }
        }
    }

    func terminar() {
        let curso = estado.enCurso
        let entreno = curso?.terminar(fecha: .now)
        cambiar {
            if let entreno { $0.entrenos.append(entreno) }
            $0.enCurso = nil
        }
        if let curso, let entreno {
            fin = FinEntreno(entreno: entreno, duracion: Date.now.timeIntervalSince(curso.inicio), records: records)
        }
    }

    func descartar() {
        cambiar { $0.enCurso = nil }
    }

    // MARK: Widgets, avisos y Live Activity

    var resumen: Resumen {
        let todas = sesiones
        let proximos = pendientes.prefix(6).compactMap { sesion -> Resumen.Proximo? in
            guard let inicio = sesion.inicio else { return nil }
            return Resumen.Proximo(fecha: inicio, grupo: sesion.plan.grupo, minutos: sesion.duracionMin,
                                   ejercicios: plan(sesion.plan.grupo, minutos: sesion.duracionMin, dia: inicio,
                                                    sesiones: todas).map(\.ejercicioId))
        }
        let ultima = ultimaPesada
        return Resumen(proximos: proximos, semana: diasSemana, racha: racha,
                       pesos: pesadas.suffix(14).map(\.pesoKg), pesoKg: ultima?.pesoKg,
                       grasaPct: ultima?.grasaPct, musculoKg: ultima?.musculoKg)
    }

    func publicar() {
        guard demo == nil else { return }
        let actual = resumen
        actual.guardar()
        WidgetCenter.shared.reloadAllTimelines()

        Avisos.programar(actual.proximos, activos: estado.avisos)
        Avisos.programarDias(planDias, activos: estado.avisos, calendario: calendario,
                             conAlarma: estado.conexiones.alarmaDespertar)
        sincronizar()
        Avisos.descanso(hasta: estado.avisos ? estado.enCurso?.finDescanso : nil)
        Directo.mostrar(contenidoDirecto)
    }

    var contenidoDirecto: DescansoAttributes.ContentState? {
        guard let curso = estado.enCurso else { return nil }
        let hechas = curso.hechas.reduce(0) { $0 + $1.count }
        let total = curso.plan.reduce(0) { $0 + $1.series }
        guard let indice = curso.actual else {
            return DescansoAttributes.ContentState(
                ejercicio: "¡Entreno completo!", ejercicioId: "jumping-jacks", grupo: curso.grupo.rawValue,
                detalle: "Ábrelo para terminar", serie: 0, series: 0, hechas: hechas, total: total,
                inicioEntreno: curso.inicio, inicioDescanso: nil, finDescanso: nil, terminado: true)
        }
        let paso = curso.plan[indice]
        let ejercicio = Catalogo.ejercicio(paso.ejercicioId)
        let serie = curso.sugerida(indice, inventario: estado[inventario: curso.lugar]).serie
        let numero = curso.hechas[indice].count + 1
        let peso = serie.pesoKg.map { " · \($0.corto) kg" } ?? ""
        let descansando = curso.finDescanso.map { $0 > .now } ?? false
        return DescansoAttributes.ContentState(
            ejercicio: ejercicio?.nombre ?? paso.ejercicioId, ejercicioId: paso.ejercicioId,
            grupo: curso.grupo.rawValue,
            detalle: "Serie \(numero)/\(paso.series) · \(serie.reps) \(ejercicio?.medida.texto ?? "")\(peso)",
            serie: numero, series: paso.series, hechas: hechas, total: total, inicioEntreno: curso.inicio,
            inicioDescanso: descansando ? .now : nil, finDescanso: descansando ? curso.finDescanso : nil,
            terminado: false)
    }
}
