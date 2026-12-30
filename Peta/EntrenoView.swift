import PetaCore
import SwiftUI

/// Qué serie se está corrigiendo.
struct SerieElegida: Identifiable {
    let ejercicio: Int
    let numero: Int
    var id: String { "\(ejercicio)-\(numero)" }
}

/// Las series hechas; al tocar una se corrige.
struct SeriesHechas: View {
    let series: [SerieHecha]
    let ejercicio: Ejercicio?
    let color: Color
    let elegir: (Int) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Array(series.enumerated()), id: \.offset) { numero, serie in
                    Button { elegir(numero) } label: {
                        HStack(spacing: 5) {
                            Text(texto(serie)).monospacedDigit()
                            Image(systemName: "pencil").font(.caption2)
                        }
                        .font(.subheadline.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(color.opacity(0.16), in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Corregir serie \(numero + 1): \(texto(serie))")
                    .transition(.scale.combined(with: .opacity))
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func texto(_ serie: SerieHecha) -> String {
        (serie.pesoKg.map { "\($0.corto) kg × " } ?? "") + "\(serie.reps) \(ejercicio?.medida.texto ?? "")"
    }
}

/// Cambiar o borrar una serie ya apuntada.
struct CorregirSerieView: View {
    @Environment(\.dismiss) private var cerrar
    let numero: Int
    let serie: SerieHecha
    let ejercicio: Ejercicio?
    let inventario: Inventario
    let color: Color
    /// `nil` para borrarla.
    let guardar: (SerieHecha?) -> Void

    var body: some View {
        VStack(spacing: 16) {
            Text("Serie \(numero + 1)").font(.title3.bold())
            Text(ejercicio?.nombre ?? "").font(.subheadline).foregroundStyle(.secondary)
            SerieEditor(inicial: serie, ejercicio: ejercicio, inventario: inventario, color: color,
                        boton: "Guardar") { nueva in
                guardar(nueva)
                cerrar()
            }
            Button("Borrar serie", systemImage: "trash", role: .destructive) {
                guardar(nil)
                cerrar()
            }
            .font(.subheadline.bold())
        }
        .padding(20)
        .presentationDetents([.height(430)])
        .presentationDragIndicator(.visible)
    }
}

/// Un entreno ya hecho, con todo lo que se apuntó.
struct EntrenoView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let id: UUID
    @State private var corrigiendo: SerieElegida?

    var body: some View {
        let entreno = modelo.estado.entrenos.first { $0.id == id }
        ScrollView {
            if let entreno {
                VStack(spacing: 14) {
                    HStack {
                        Cifra(nombre: "Series", valor: "\(Estadisticas.series(entreno))", simbolo: "repeat",
                              color: entreno.grupo.color)
                        Cifra(nombre: "Volumen", valor: Estadisticas.volumen(entreno).corto, unidad: "kg",
                              simbolo: "scalemass.fill", color: entreno.grupo.color)
                    }
                    .tarjeta()
                    ForEach(Array(entreno.ejercicios.enumerated()), id: \.element.ejercicioId) { i, hecho in
                        tarjeta(i, hecho, entreno.grupo.color).aparecer(i)
                    }
                    Text("Toca una serie para corregirla. Los récords y los próximos pesos se recalculan.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
        }
        .fondoApp(entreno?.grupo.color ?? Tema.menta)
        .navigationTitle(entreno?.fecha.formatted(.dateTime.weekday(.wide).day().month()) ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $corrigiendo) { elegida in
            if let entreno, entreno.ejercicios.indices.contains(elegida.ejercicio),
               entreno.ejercicios[elegida.ejercicio].series.indices.contains(elegida.numero) {
                let hecho = entreno.ejercicios[elegida.ejercicio]
                CorregirSerieView(numero: elegida.numero, serie: hecho.series[elegida.numero],
                                  ejercicio: Catalogo.ejercicio(hecho.ejercicioId),
                                  inventario: modelo.estado[inventario: entreno.lugar], color: entreno.grupo.color) {
                    modelo.corregir(entreno: id, ejercicio: elegida.ejercicio, serie: elegida.numero, por: $0)
                }
            }
        }
        .onChange(of: entreno == nil) { _, borrado in
            if borrado { cerrar() }
        }
    }

    private func tarjeta(_ i: Int, _ hecho: EjercicioHecho, _ color: Color) -> some View {
        let ejercicio = Catalogo.ejercicio(hecho.ejercicioId)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Muneco(ejercicioId: hecho.ejercicioId, color: color).frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ejercicio?.nombre ?? hecho.ejercicioId).font(.headline)
                    if let sensacion = hecho.sensacion {
                        Text(sensacion.texto).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            SeriesHechas(series: hecho.series, ejercicio: ejercicio, color: color) {
                corrigiendo = SerieElegida(ejercicio: i, numero: $0)
            }
        }
        .tarjeta()
    }
}
