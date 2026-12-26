import ActivityKit
import Foundation
import UserNotifications

/// Notificaciones locales: no necesitan cuenta de pago.
enum Avisos {
    nonisolated static func pedirPermiso() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func programar(_ proximos: [Resumen.Proximo], activos: Bool) {
        let centro = UNUserNotificationCenter.current()
        centro.removePendingNotificationRequests(withIdentifiers: (0..<20).map { "sesion-\($0)" })
        guard activos else { return }
        for (i, proximo) in proximos.prefix(20).enumerated() {
            let cuando = proximo.fecha.addingTimeInterval(-30 * 60)
            guard cuando > .now else { continue }
            let contenido = UNMutableNotificationContent()
            contenido.title = "Entreno en 30 min"
            contenido.body = "\(proximo.grupo.texto) · \(proximo.minutos) min"
            contenido.sound = .default
            let fecha = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: cuando)
            centro.add(UNNotificationRequest(identifier: "sesion-\(i)", content: contenido,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: fecha, repeats: false)))
        }
    }

    static func descanso(hasta fin: Date?) {
        let centro = UNUserNotificationCenter.current()
        centro.removePendingNotificationRequests(withIdentifiers: ["descanso"])
        guard let fin, fin.timeIntervalSinceNow > 1 else { return }
        let contenido = UNMutableNotificationContent()
        contenido.title = "Descanso terminado"
        contenido.body = "A por la siguiente serie"
        contenido.sound = .default
        centro.add(UNNotificationRequest(
            identifier: "descanso", content: contenido,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: fin.timeIntervalSinceNow, repeats: false)))
    }
}

/// La Live Activity del entreno en curso.
@MainActor
enum Directo {
    /// La última actualización; se encadenan para que no se adelanten unas a otras.
    private(set) static var pendiente: Task<Void, Never>?

    static func mostrar(_ estado: DescansoAttributes.ContentState?) {
        let anterior = pendiente
        pendiente = Task {
            await anterior?.value
            await aplicar(estado)
        }
    }

    nonisolated private static func aplicar(_ estado: DescansoAttributes.ContentState?) async {
        let activas = Activity<DescansoAttributes>.activities
        guard let estado else {
            for actividad in activas { await actividad.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let contenido = ActivityContent(state: estado, staleDate: estado.finDescanso)
        if activas.isEmpty {
            // Solo se puede crear con la app delante; si falla, se reintenta al volver.
            _ = try? Activity.request(attributes: DescansoAttributes(), content: contenido)
        } else {
            for actividad in activas { await actividad.update(contenido) }
        }
    }
}
