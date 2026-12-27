@preconcurrency import EventKit
import PetaCore

/// El calendario del iPhone: se leen los huecos y se apuntan los entrenos en uno propio, «Peta».
@MainActor
enum CalendarioiPhone {
    private static let almacen = EKEventStore()
    private static let nombre = "Peta"

    static var permitido: Bool {
        EKEventStore.authorizationStatus(for: .event) == .fullAccess
    }

    nonisolated static func pedirPermiso() async -> Bool {
        (try? await EKEventStore().requestFullAccessToEvents()) ?? false
    }

    static func ocupado(desde: Date, hasta: Date) -> [Ocupado] {
        guard permitido else { return [] }
        let predicado = almacen.predicateForEvents(withStart: desde, end: hasta, calendars: nil)
        return almacen.events(matching: predicado)
            .filter { $0.calendar.title != nombre && $0.availability != .free }
            .map { Ocupado(titulo: $0.title ?? "Evento", inicio: $0.startDate, fin: $0.endDate, todoElDia: $0.isAllDay) }
    }

    /// Los eventos de todo el día suelen estar como «libre» y aun así dicen qué día es.
    static func diasEnteros(desde: Date, hasta: Date) -> [Ocupado] {
        guard permitido else { return [] }
        let predicado = almacen.predicateForEvents(withStart: desde, end: hasta, calendars: nil)
        return almacen.events(matching: predicado)
            .filter { $0.isAllDay && $0.availability == .free && $0.calendar.title != nombre }
            .map { Ocupado(titulo: $0.title ?? "", inicio: $0.startDate, fin: $0.endDate, todoElDia: true) }
    }

    /// Sustituye lo que Peta tuviera apuntado de aquí en adelante.
    static func anotar(_ entrenos: [(titulo: String, inicio: Date, minutos: Int)]) throws {
        guard permitido else { return }
        let calendario: EKCalendar
        if let existente = almacen.calendars(for: .event).first(where: { $0.title == nombre }) {
            calendario = existente
        } else {
            guard !entrenos.isEmpty else { return }
            calendario = try crear()
        }
        let ahora = Date.now
        let predicado = almacen.predicateForEvents(withStart: ahora, end: ahora.addingTimeInterval(60 * 86_400),
                                                   calendars: [calendario])
        for evento in almacen.events(matching: predicado) where evento.startDate > ahora {
            try almacen.remove(evento, span: .thisEvent, commit: false)
        }
        for entreno in entrenos where entreno.inicio > ahora {
            let evento = EKEvent(eventStore: almacen)
            evento.calendar = calendario
            evento.title = entreno.titulo
            evento.startDate = entreno.inicio
            evento.endDate = entreno.inicio.addingTimeInterval(Double(entreno.minutos) * 60)
            try almacen.save(evento, span: .thisEvent, commit: false)
        }
        try almacen.commit()
    }

    /// No todas las cuentas dejan crear calendarios: se prueba la predeterminada y después las demás.
    private static func crear() throws -> EKCalendar {
        let fuentes = [almacen.defaultCalendarForNewEvents?.source].compactMap { $0 }
            + almacen.sources.filter { $0.sourceType == .local || $0.sourceType == .calDAV }
        var fallo: (any Error)?
        for fuente in fuentes {
            let nuevo = EKCalendar(for: .event, eventStore: almacen)
            nuevo.title = nombre
            nuevo.source = fuente
            do {
                try almacen.saveCalendar(nuevo, commit: true)
                return nuevo
            } catch {
                fallo = error
            }
        }
        throw fallo ?? CocoaError(.featureUnsupported)
    }

    static func refrescar() {
        almacen.reset()
    }
}
