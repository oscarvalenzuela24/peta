import ActivityKit
import AlarmKit
import SwiftUI

/// Alarmas de verdad (AlarmKit): suenan aunque el iPhone esté en silencio o en un modo de concentración.
enum Alarmas {
    struct Alarma: Sendable {
        let fecha: Date
        let titulo: String
    }

    private struct Datos: AlarmMetadata {}

    nonisolated static func pedirPermiso() async -> Bool {
        (try? await AlarmManager.shared.requestAuthorization()) == .authorized
    }

    /// Borra las que hubiera y pone estas.
    nonisolated static func programar(_ alarmas: [Alarma]) async throws {
        for alarma in (try? AlarmManager.shared.alarms) ?? [] {
            try? AlarmManager.shared.cancel(id: alarma.id)
        }
        guard !alarmas.isEmpty, AlarmManager.shared.authorizationState == .authorized else { return }
        for alarma in alarmas where alarma.fecha > .now {
            let aviso = AlarmPresentation.Alert(
                title: "\(alarma.titulo)",
                stopButton: AlarmButton(text: "Parar", textColor: .white, systemImageName: "stop.fill"))
            let atributos = AlarmAttributes<Datos>(presentation: AlarmPresentation(alert: aviso), metadata: Datos(),
                                                   tintColor: Tema.menta)
            _ = try await AlarmManager.shared.schedule(
                id: UUID(),
                configuration: .alarm(schedule: .fixed(alarma.fecha), attributes: atributos, stopIntent: nil,
                                      secondaryIntent: nil, sound: .default))
        }
    }
}
