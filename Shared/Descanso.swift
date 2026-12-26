import ActivityKit
import AppIntents
import Foundation

nonisolated struct DescansoAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var ejercicio: String
        var detalle: String
        var inicio: Date
        var finDescanso: Date?
        var terminado: Bool
    }
}

/// Se ejecuta en el proceso de la app, que es quien pone el manejador.
struct SerieHechaIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Serie hecha"
    @MainActor static var manejador: (@MainActor () async -> Void)?

    @MainActor func perform() async throws -> some IntentResult {
        await Self.manejador?()
        return .result()
    }
}
