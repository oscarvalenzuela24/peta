import PetaCore
import SwiftUI
import UniformTypeIdentifiers

/// La copia como fichero, para la app Archivos.
nonisolated struct FicheroCopia: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let datos: Data

    init(datos: Data) { self.datos = datos }

    init(configuration: ReadConfiguration) throws {
        guard let datos = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.datos = datos
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: datos)
    }
}

struct BotonGuardarCopia: View {
    @Environment(Modelo.self) private var modelo
    @State private var fichero: FicheroCopia?
    @State private var guardando = false

    var body: some View {
        Button {
            fichero = modelo.copia().map(FicheroCopia.init(datos:))
            guardando = fichero != nil
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Label("Guardar copia", systemImage: "square.and.arrow.up")
                if let fecha = modelo.estado.ultimaCopia {
                    Text("Última: \(fecha.formatted(.dateTime.day().month(.wide)))")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .fileExporter(isPresented: $guardando, document: fichero, contentType: .json,
                      defaultFilename: "Peta \(Date.now.formatted(.iso8601.year().month().day()))") { resultado in
            switch resultado {
            case .success: modelo.cambiar { $0.ultimaCopia = .now }
            case .failure(let fallo): modelo.error = "No se pudo guardar la copia: \(fallo.localizedDescription)"
            }
        }
    }
}

struct BotonRestaurarCopia: View {
    @Environment(Modelo.self) private var modelo
    @State private var eligiendo = false
    @State private var leida: Estado?

    var body: some View {
        Button("Restaurar una copia", systemImage: "square.and.arrow.down") { eligiendo = true }
            .fileImporter(isPresented: $eligiendo, allowedContentTypes: [.json]) { resultado in
                guard case .success(let url) = resultado else { return }
                let permiso = url.startAccessingSecurityScopedResource()
                defer { if permiso { url.stopAccessingSecurityScopedResource() } }
                do {
                    leida = try Almacen.leer(copia: Data(contentsOf: url))
                } catch {
                    modelo.error = "Ese archivo no es una copia de Peta."
                }
            }
            .confirmationDialog("¿Cambiar todo por la copia?",
                                isPresented: Binding(get: { leida != nil }, set: { if !$0 { leida = nil } }),
                                titleVisibility: .visible, presenting: leida) { copia in
                Button("Restaurar", role: .destructive) { modelo.restaurar(copia) }
            } message: { copia in
                Text("Tiene \(copia.entrenos.count) entrenos y \(copia.pesadas.count) pesadas. Sustituye a lo que hay ahora.")
            }
    }
}
