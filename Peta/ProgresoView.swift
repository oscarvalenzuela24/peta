import Charts
import PetaCore
import SwiftUI

struct ProgresoView: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let pesadas = modelo.estado.pesadas.sorted { $0.fecha > $1.fecha }
        let media = Tendencia.mediaMovil(pesadas, calendario: modelo.calendario)
        let entrenos = modelo.estado.entrenos.sorted { $0.fecha > $1.fecha }
        let records = Catalogo.todos.compactMap { ejercicio in
            Historial.record(ejercicio.id, en: entrenos).map { (ejercicio: ejercicio, kg: $0) }
        }

        NavigationStack {
            List {
                Section("Peso (media de 7 días)") {
                    Chart {
                        ForEach(pesadas) { pesada in
                            PointMark(x: .value("Día", pesada.fecha), y: .value("kg", pesada.pesoKg))
                                .foregroundStyle(.secondary)
                        }
                        ForEach(Array(media.enumerated()), id: \.offset) { _, punto in
                            LineMark(x: .value("Día", punto.fecha), y: .value("kg", punto.pesoKg))
                        }
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 200)
                }
                if !records.isEmpty {
                    Section("Récords (1RM estimado)") {
                        ForEach(records, id: \.ejercicio.id) { record in
                            LabeledContent(record.ejercicio.nombre,
                                           value: "\(record.kg.formatted(.number.precision(.fractionLength(1)))) kg")
                        }
                    }
                }
                if !entrenos.isEmpty {
                    Section("Entrenos") {
                        ForEach(entrenos) { entreno in
                            LabeledContent(
                                "\(entreno.fecha.formatted(.dateTime.day().month())) · \(entreno.grupo.texto)",
                                value: "\(entreno.ejercicios.reduce(0) { $0 + $1.series.count }) series")
                        }
                        .onDelete { indices in
                            let ids = Set(indices.map { entrenos[$0].id })
                            modelo.cambiar { $0.entrenos.removeAll { ids.contains($0.id) } }
                        }
                    }
                }
                Section("Pesadas") {
                    ForEach(pesadas) { pesada in
                        LabeledContent(pesada.fecha.formatted(.dateTime.day().month().hour().minute()),
                                       value: detalle(pesada))
                    }
                    .onDelete { indices in
                        let ids = Set(indices.map { pesadas[$0].id })
                        modelo.cambiar { $0.pesadas.removeAll { ids.contains($0.id) } }
                    }
                }
            }
            .navigationTitle("Progreso")
        }
    }

    private func detalle(_ pesada: Pesada) -> String {
        let grasa = pesada.grasaPct.map { " · \($0.formatted(.number.precision(.fractionLength(1)))) %" } ?? ""
        let musculo = pesada.musculoKg.map { " · \($0.formatted(.number.precision(.fractionLength(1)))) kg músculo" } ?? ""
        return "\(pesada.pesoKg.formatted()) kg\(grasa)\(musculo)"
    }
}
