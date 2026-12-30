import Foundation

public struct Estado: Codable, Sendable, Equatable {
    public var perfil: Perfil?
    public var pesadas: [Pesada] = []
    public var rutina: [DiaEntreno] = []
    public var bloqueos: [Bloqueo] = []
    public var entrenos: [Entreno] = []
    public var enCurso: EnCurso?
    public var casa = Inventario()
    public var gimnasio = Inventario()
    public var lugar = Lugar.casa
    public var avisos = false
    /// `nil` hasta que se hace el test.
    public var condicion: Condicion?
    public var turno: Turno?
    /// Con horario, el plan se calcula solo y la rutina por días de la semana no se usa.
    public var horario: Horario?
    /// Con qué se conecta Peta en este teléfono.
    public var conexiones = Conexiones()

    /// Lo que los pesajes han cambiado en la rutina.
    public var ajuste = Ajuste()
    /// Los discos en libras ya cuentan como kilos cerrados en todo lo apuntado.
    public var librasCerradas = true
    /// Junta de dos en dos los ejercicios pequeños para ahorrar tiempo.
    public var parejas = false
    /// Cuándo se guardó la última copia fuera de la app.
    public var ultimaCopia: Date?

    public init() {}

    /// Las claves que faltan se quedan con su valor por defecto: así se leen los datos de versiones anteriores.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        perfil = try c.decodeIfPresent(Perfil.self, forKey: .perfil)
        pesadas = try c.decodeIfPresent([Pesada].self, forKey: .pesadas) ?? []
        rutina = try c.decodeIfPresent([DiaEntreno].self, forKey: .rutina) ?? []
        bloqueos = try c.decodeIfPresent([Bloqueo].self, forKey: .bloqueos) ?? []
        entrenos = try c.decodeIfPresent([Entreno].self, forKey: .entrenos) ?? []
        enCurso = try c.decodeIfPresent(EnCurso.self, forKey: .enCurso)
        casa = try c.decodeIfPresent(Inventario.self, forKey: .casa) ?? Inventario()
        gimnasio = try c.decodeIfPresent(Inventario.self, forKey: .gimnasio) ?? Inventario()
        lugar = try c.decodeIfPresent(Lugar.self, forKey: .lugar) ?? .casa
        avisos = try c.decodeIfPresent(Bool.self, forKey: .avisos) ?? false
        condicion = try c.decodeIfPresent(Condicion.self, forKey: .condicion)
        conexiones = try c.decodeIfPresent(Conexiones.self, forKey: .conexiones) ?? Conexiones()
        ajuste = try c.decodeIfPresent(Ajuste.self, forKey: .ajuste) ?? Ajuste()
        librasCerradas = try c.decodeIfPresent(Bool.self, forKey: .librasCerradas) ?? false
        parejas = try c.decodeIfPresent(Bool.self, forKey: .parejas) ?? false
        ultimaCopia = try c.decodeIfPresent(Date.self, forKey: .ultimaCopia)
        turno = try c.decodeIfPresent(Turno.self, forKey: .turno)
        horario = try c.decodeIfPresent(Horario.self, forKey: .horario)
        if horario == nil, let turno { horario = Horario(turno) }
        turno = nil
    }

    public subscript(inventario lugar: Lugar) -> Inventario {
        get { lugar == .casa ? casa : gimnasio }
        set { if lugar == .casa { casa = newValue } else { gimnasio = newValue } }
    }
}

/// Todo apagado hasta que se activa.
public struct Conexiones: Codable, Sendable, Equatable {
    public var calendario = false
    public var anotar = false
    public var alarmaDespertar = false
    public var alarmaEntreno = false
    public var salud = false
    public var reloj = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        calendario = try c.decodeIfPresent(Bool.self, forKey: .calendario) ?? false
        anotar = try c.decodeIfPresent(Bool.self, forKey: .anotar) ?? false
        alarmaDespertar = try c.decodeIfPresent(Bool.self, forKey: .alarmaDespertar) ?? false
        alarmaEntreno = try c.decodeIfPresent(Bool.self, forKey: .alarmaEntreno) ?? false
        salud = try c.decodeIfPresent(Bool.self, forKey: .salud) ?? false
        reloj = try c.decodeIfPresent(Bool.self, forKey: .reloj) ?? false
    }
}

public struct Almacen: Sendable {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// Sin fichero devuelve un estado vacío; con un fichero ilegible lanza, para no sobrescribirlo.
    public func cargar() throws -> Estado {
        guard FileManager.default.fileExists(atPath: url.path) else { return Estado() }
        let datos = try Data(contentsOf: url)
        var estado = try JSONDecoder().decode(Estado.self, from: datos)
        if !estado.librasCerradas {
            // Antes de tocar los pesos apuntados, se guarda el original al lado.
            try apartar("antes-de-cerrar-libras")
            estado.cerrarLibras()
        }
        return estado
    }

    /// Copia el fichero actual junto a él con otro nombre.
    public func apartar(_ nombre: String) throws {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try Data(contentsOf: url).write(
            to: url.deletingLastPathComponent().appending(path: "\(nombre).json"), options: .atomic)
    }

    /// Lo que se guarda fuera de la app.
    public static func copia(_ estado: Estado) throws -> Data {
        try JSONEncoder().encode(estado)
    }

    /// Lee una copia; lanza si no es de Peta.
    public static func leer(copia datos: Data) throws -> Estado {
        var estado = try JSONDecoder().decode(Estado.self, from: datos)
        guard estado.perfil != nil else { throw CocoaError(.fileReadCorruptFile) }
        estado.cerrarLibras()
        return estado
    }

    public func guardar(_ estado: Estado) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(estado).write(to: url, options: .atomic)
    }
}
