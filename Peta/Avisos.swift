import ActivityKit
import Foundation
import PetaCore
import UserNotifications

/// Con la app delante iOS calla las notificaciones, y entonces tampoco llegan al reloj.
final class PresentadorAvisos: NSObject, UNUserNotificationCenterDelegate, Sendable {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        UserDefaults.standard.bool(forKey: Avisos.claveReloj) ? [.banner, .sound] : []
    }
}

/// Notificaciones locales: no necesitan cuenta de pago.
enum Avisos {
    nonisolated static let claveReloj = "avisarReloj"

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

    /// Levantarse los días sin clase con entreno por la mañana, y pesarse.
    static func programarDias(_ dias: [DiaPlan], activos: Bool, calendario: Calendar, conAlarma: Bool) {
        let centro = UNUserNotificationCenter.current()
        centro.removePendingNotificationRequests(withIdentifiers: (0..<14).flatMap { ["despertar-\($0)", "peso-\($0)"] })
        guard activos else { return }
        func programar(_ id: String, _ dia: DiaPlan, _ minuto: Int, _ titulo: String, _ texto: String) {
            guard let cuando = calendario.date(bySettingHour: minuto / 60, minute: minuto % 60, second: 0, of: dia.fecha),
                  cuando > .now else { return }
            let contenido = UNMutableNotificationContent()
            contenido.title = titulo
            contenido.body = texto
            contenido.sound = .default
            let fecha = calendario.dateComponents([.year, .month, .day, .hour, .minute], from: cuando)
            centro.add(UNNotificationRequest(identifier: id, content: contenido,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: fecha, repeats: false)))
        }
        for (i, dia) in dias.prefix(14).enumerated() {
            guard let despertar = dia.despertar else { continue }
            // Con la alarma puesta sobra la notificación.
            if !conAlarma, let grupo = dia.grupo, let hora = dia.hora, dia.tipo == .libre || dia.tipo == .vacaciones,
               hora < 12 * 60 {
                programar("despertar-\(i)", dia, despertar, "Arriba",
                          "Hoy toca \(grupo.texto.lowercased()) a las \(Planificador.reloj(hora))")
            }
            if dia.pesarse {
                programar("peso-\(i)", dia, despertar + 5, "Toca pesarte",
                          "Después de ir al baño y antes de desayunar")
            }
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
