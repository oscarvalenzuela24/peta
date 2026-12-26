import ActivityKit
import AppIntents
import Foundation
import PetaCore

nonisolated struct DescansoAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        var ejercicio: String
        var ejercicioId: String
        var grupo: String
        var detalle: String
        var serie: Int
        var series: Int
        var hechas: Int
        var total: Int
        var inicioEntreno: Date
        var inicioDescanso: Date?
        var finDescanso: Date?
        var terminado: Bool
    }
}

nonisolated enum AccionDirecto: Sendable {
    case serieHecha, saltarDescanso, masDescanso
}

/// Los botones de la Live Activity se ejecutan en el proceso de la app, que es quien pone el manejador.
@MainActor enum BotonesDirecto {
    static var manejador: (@MainActor (AccionDirecto) async -> Void)?
}

struct SerieHechaIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Serie hecha"

    @MainActor func perform() async throws -> some IntentResult {
        await BotonesDirecto.manejador?(.serieHecha)
        return .result()
    }
}

struct SaltarDescansoIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Saltar descanso"

    @MainActor func perform() async throws -> some IntentResult {
        await BotonesDirecto.manejador?(.saltarDescanso)
        return .result()
    }
}

struct MasDescansoIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Más descanso"

    @MainActor func perform() async throws -> some IntentResult {
        await BotonesDirecto.manejador?(.masDescanso)
        return .result()
    }
}
