import Foundation

/// Lo que la app cuenta a los widgets a través del App Group. La app escribe; el widget solo lee.
nonisolated struct Resumen: Codable, Sendable {
    struct Proximo: Codable, Sendable {
        var fecha: Date
        var nombre: String
        var minutos: Int
    }

    var proximos: [Proximo]
    var hechos: Int
    var total: Int
    var finSemana: Date
    var pesoKg: Double?
    var grasaPct: Double?

    private static let fichero: URL? = {
        let grupo = "group.ivors.Peta"
        // AltStore y SideStore firman con un grupo propio y lo anotan en `ALTAppGroups`.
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
