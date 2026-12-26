import Foundation
import PetaCore

/// Lo que la app cuenta a los widgets a través del App Group. La app escribe; el widget solo lee.
nonisolated struct Resumen: Codable, Sendable {
    struct Proximo: Codable, Sendable, Identifiable {
        var fecha: Date
        var grupo: Grupo
        var minutos: Int
        var ejercicios: [String]
        var id: Date { fecha }
    }

    struct Dia: Codable, Sendable, Identifiable {
        var fecha: Date
        var hecho: Bool
        var planeado: Grupo?
        var id: Date { fecha }
    }

    var proximos: [Proximo]
    var semana: [Dia]
    var racha: Int
    var pesos: [Double]
    var pesoKg: Double?
    var grasaPct: Double?
    var musculoKg: Double?

    var hechos: Int { semana.filter(\.hecho).count }
    var total: Int { semana.filter { $0.hecho || $0.planeado != nil }.count }

    var cambioPeso: Double? {
        guard pesos.count > 1, let primero = pesos.first, let ultimo = pesos.last else { return nil }
        return ultimo - primero
    }

    /// Para la galería de widgets y la vista previa.
    static var ejemplo: Resumen {
        let hoy = Calendar.current.startOfDay(for: .now)
        let dias = (0..<7).map { n in
            Dia(fecha: hoy.addingTimeInterval(Double(n - 2) * 86_400), hecho: n == 0 || n == 1,
                planeado: n == 2 || n == 4 ? .completo : nil)
        }
        return Resumen(
            proximos: [
                Proximo(fecha: .now.addingTimeInterval(5_400), grupo: .torso, minutos: 45,
                        ejercicios: ["press-mancuernas", "remo-barra", "militar"]),
                Proximo(fecha: .now.addingTimeInterval(93_000), grupo: .pierna, minutos: 50, ejercicios: ["goblet"]),
                Proximo(fecha: .now.addingTimeInterval(266_000), grupo: .completo, minutos: 45, ejercicios: ["rdl"]),
            ],
            semana: dias, racha: 4, pesos: [79.8, 79.5, 79.6, 79.0, 78.7, 78.9, 78.2],
            pesoKg: 78.2, grasaPct: 18.4, musculoKg: 58.1)
    }

    private static let fichero: URL? = {
        let grupo = "group.ivors.Peta"
        // Quien firma la app crea un grupo propio y lo anota en `ALTAppGroups`.
        let renombrados = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        for nombre in renombrados.filter({ $0.hasPrefix(grupo) }) + [grupo] {
            if let carpeta = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: nombre) {
                return carpeta.appending(path: "resumen.json")
            }
        }
        return nil
    }()

    func guardar() {
        guard let fichero = Self.fichero, let datos = try? JSONEncoder().encode(self) else { return }
        try? datos.write(to: fichero, options: .atomic)
    }

    static func leer() -> Resumen? {
        guard let fichero, let datos = try? Data(contentsOf: fichero) else { return nil }
        return try? JSONDecoder().decode(Resumen.self, from: datos)
    }
}
