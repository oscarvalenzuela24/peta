import Foundation
import Observation
import PetaCore
import WidgetKit

enum Pestaña: Hashable {
    case hoy, rutina, entrenar, progreso, ajustes
}

@MainActor @Observable
final class Modelo {
    private(set) var estado = Estado()
    var error: String?
    var pestaña = Pestaña.hoy

    let calendario: Calendar = {
        var c = Calendar.current
        c.firstWeekday = 2
        return c
    }()

    private let almacen = Almacen(url: URL.applicationSupportDirectory.appending(path: "estado.json"))
    private var puedeGuardar = true

    init() {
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

    // MARK: Calendario

    var sesiones: [Sesion] {
        Motor(calendario: calendario).planificar(estado.rutina, bloqueos: estado.bloqueos, hoy: .now)
    }

    func entrenado(el dia: Date) -> Bool {
        estado.entrenos.contains { calendario.isDate($0.fecha, inSameDayAs: dia) }
    }

    /// Sesiones desde hoy que aún no se han hecho.
    var pendientes: [Sesion] {
        sesiones.filter { sesion in sesion.inicio.map { !entrenado(el: $0) } ?? false }
    }

    var semana: (hechos: Int, total: Int, fin: Date) {
        guard let intervalo = calendario.dateInterval(of: .weekOfYear, for: .now) else { return (0, 0, .now) }
        let dias = Set(estado.entrenos.filter { intervalo.contains($0.fecha) }.map { calendario.startOfDay(for: $0.fecha) })
        let quedan = pendientes.filter { ($0.inicio ?? intervalo.end) < intervalo.end }.count
        return (dias.count, dias.count + quedan, intervalo.end)
    }

    // MARK: Cuerpo

    var ultimaPesada: Pesada? {
        estado.pesadas.max { $0.fecha < $1.fecha }
    }

    var metricas: MetricasCuerpo? {
        guard let perfil = estado.perfil, let pesada = ultimaPesada else { return nil }
        return MetricasCuerpo(perfil: perfil, pesada: pesada, calendario: calendario)
    }

    // MARK: Entreno

    func empezar(grupo: Grupo, minutos: Int) {
        let plan = Generador.generar(grupo: grupo, minutos: minutos,
                                     inventario: estado[inventario: estado.lugar], historial: estado.entrenos)
        cambiar { $0.enCurso = EnCurso(inicio: .now, grupo: grupo, lugar: $0.lugar, plan: plan) }
    }

    /// Devuelve `true` si la serie es un récord.
    @discardableResult
    func marcar(_ indice: Int, serie: SerieHecha) -> Bool {
        guard let curso = estado.enCurso, curso.plan.indices.contains(indice) else { return false }
        let id = curso.plan[indice].ejercicioId
        let anterior = [Historial.record(id, en: estado.entrenos),
                        curso.hechas[indice].compactMap(\.unaRepMax).max()].compactMap { $0 }.max()
        cambiar { $0.enCurso?.marcar(indice, serie: serie, ahora: .now) }
        guard let anterior, let nuevo = serie.unaRepMax else { return false }
        return nuevo > anterior
    }

    /// El «Serie hecha» de la Live Activity: apunta la serie propuesta del ejercicio actual.
    func marcarSiguiente() async {
        guard let curso = estado.enCurso, let indice = curso.actual else { return }
        marcar(indice, serie: curso.propuesta(indice))
        await Directo.pendiente?.value
    }

    func saltarDescanso() {
        cambiar { $0.enCurso?.finDescanso = nil }
    }

    func terminar() {
        cambiar {
            if let entreno = $0.enCurso?.terminar(fecha: .now) { $0.entrenos.append(entreno) }
            $0.enCurso = nil
        }
    }

    func descartar() {
        cambiar { $0.enCurso = nil }
    }

    // MARK: Widgets, avisos y Live Activity

    func publicar() {
        let proximos = pendientes.compactMap { sesion in
            sesion.inicio.map { Resumen.Proximo(fecha: $0, nombre: sesion.plan.grupo.texto, minutos: sesion.duracionMin) }
        }
        let resumen = self.semana
        Resumen(proximos: proximos, hechos: resumen.hechos, total: resumen.total, finSemana: resumen.fin,
                pesoKg: ultimaPesada?.pesoKg, grasaPct: metricas?.grasaPct).guardar()
        WidgetCenter.shared.reloadAllTimelines()

        Avisos.programar(proximos, activos: estado.avisos)
        Avisos.descanso(hasta: estado.avisos ? estado.enCurso?.finDescanso : nil)
        Directo.mostrar(contenidoDirecto)
    }

    private var contenidoDirecto: DescansoAttributes.ContentState? {
        guard let curso = estado.enCurso else { return nil }
        guard let indice = curso.actual else {
            return DescansoAttributes.ContentState(ejercicio: "Entreno completo", detalle: "Ábrelo para terminar", inicio: .now,
                         finDescanso: nil, terminado: true)
        }
        let plan = curso.plan[indice]
        let ejercicio = Catalogo.ejercicio(plan.ejercicioId)
        let serie = curso.propuesta(indice)
        let peso = serie.pesoKg.map { " · \($0.formatted()) kg" } ?? ""
        return DescansoAttributes.ContentState(ejercicio: ejercicio?.nombre ?? plan.ejercicioId,
                     detalle: "Serie \(curso.hechas[indice].count + 1)/\(plan.series) · \(serie.reps) \(ejercicio?.medida.texto ?? "")\(peso)",
                     inicio: .now, finDescanso: curso.finDescanso.flatMap { $0 > .now ? $0 : nil }, terminado: false)
    }
}
