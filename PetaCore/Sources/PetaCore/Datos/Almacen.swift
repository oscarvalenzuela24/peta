import Foundation

public struct Estado: Codable, Sendable, Equatable {
    public var perfil: Perfil?
    public var pesadas: [Pesada] = []
    public var rutina: [DiaEntreno] = []
    public var bloqueos: [Bloqueo] = []

    public init() {}
}

public struct Almacen: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// Sin fichero devuelve un estado vacío; con un fichero ilegible lanza, para no sobrescribirlo.
    public func cargar() throws -> Estado {
        guard FileManager.default.fileExists(atPath: url.path) else { return Estado() }
        return try JSONDecoder().decode(Estado.self, from: Data(contentsOf: url))
    }

    public func guardar(_ estado: Estado) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(estado).write(to: url, options: .atomic)
    }
}
