import Foundation
import Observation
import PetaCore

@MainActor @Observable
final class Modelo {
    private(set) var estado = Estado()
    var error: String?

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
    }

    var sesiones: [Sesion] {
        Motor(calendario: calendario).planificar(estado.rutina, bloqueos: estado.bloqueos, hoy: .now)
    }

    var ultimaPesada: Pesada? {
        estado.pesadas.max { $0.fecha < $1.fecha }
    }

    var metricas: MetricasCuerpo? {
        guard let perfil = estado.perfil, let pesada = ultimaPesada else { return nil }
        return MetricasCuerpo(perfil: perfil, pesada: pesada, calendario: calendario)
    }
}
