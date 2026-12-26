import PetaCore
import SwiftUI

struct HoyView: View {
    @Environment(Modelo.self) private var modelo
    @State private var pesando = false

    var body: some View {
        NavigationStack {
            List {
                Section("Próximo entreno") {
                    if modelo.estado.enCurso != nil {
                        Button("Seguir el entreno en curso") { modelo.pestaña = .entrenar }
                    } else if let sesion = modelo.pendientes.first {
                        FilaSesion(sesion: sesion)
                        Button("Entrenar") { modelo.pestaña = .entrenar }
                    } else {
                        Text("Sin entrenos programados").foregroundStyle(.secondary)
                        Button("Crear rutina") { modelo.pestaña = .rutina }
                    }
                }
                let semana = modelo.semana
                if semana.total > 0 {
                    Section("Esta semana") {
                        ProgressView(value: Double(semana.hechos), total: Double(semana.total)) {
                            Text("\(semana.hechos) de \(semana.total) entrenos")
                        }
                    }
                }
                if let pesada = modelo.ultimaPesada, let m = modelo.metricas {
                    Section("Cuerpo") {
                        fila("Peso", "\(pesada.pesoKg.formatted()) kg")
                        fila("IMC", m.imc.formatted(.number.precision(.fractionLength(1))))
                        fila(m.grasaEstimada ? "Grasa (estimada)" : "Grasa",
                             "\(m.grasaPct.formatted(.number.precision(.fractionLength(1)))) %")
                        fila("Calorías al día", "\(Int(m.caloriasObjetivo)) kcal")
                        fila("Proteína al día", "\(Int(m.proteinaG)) g")
                    }
                }
            }
            .navigationTitle("Hoy")
            .toolbar {
                Button("Pesarme", systemImage: "scalemass") { pesando = true }
            }
            .sheet(isPresented: $pesando) {
                PesadaView(peso: modelo.ultimaPesada?.pesoKg ?? 70)
            }
        }
    }

    private func fila(_ titulo: String, _ valor: String) -> some View {
        LabeledContent(titulo, value: valor)
    }
}

private struct PesadaView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State var peso: Double
    @State private var grasa: Double?

    var body: some View {
        NavigationStack {
            Form {
                LabeledContent("Peso (kg)") {
                    TextField("kg", value: $peso, format: .number).keyboardType(.decimalPad)
                }
                LabeledContent("Grasa (%)") {
                    TextField("opcional", value: $grasa, format: .number).keyboardType(.decimalPad)
                }
            }
            .multilineTextAlignment(.trailing)
            .navigationTitle("Nueva pesada")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        modelo.cambiar { $0.pesadas.append(Pesada(fecha: .now, pesoKg: peso, grasaPct: grasa)) }
                        cerrar()
                    }
                    .disabled(!(30...300).contains(peso) || !(3...70).contains(grasa ?? 20))
                }
            }
        }
        .presentationDetents([.medium])
    }
}
