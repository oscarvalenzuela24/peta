import PetaCore
import SwiftUI

/// Apuntar una pesada con todo lo que enseña la báscula. Solo el peso es obligatorio.
struct PesadaView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let original: Pesada?
    let anterior: Pesada?
    @State private var fecha: Date
    @State private var peso: String
    @State private var textos: [Indicador: String]
    @State private var guardada = false
    @FocusState private var escribiendoPeso: Bool

    init(original: Pesada?, anterior: Pesada?) {
        self.original = original
        self.anterior = anterior
        _fecha = State(initialValue: original?.fecha ?? .now)
        _peso = State(initialValue: original.map { $0.pesoKg.formatted(.number.grouping(.never)) } ?? "")
        var textos: [Indicador: String] = [:]
        for indicador in Indicador.allCases {
            textos[indicador] = original?[keyPath: indicador.campo].map { $0.formatted(.number.grouping(.never)) } ?? ""
        }
        _textos = State(initialValue: textos)
    }

    private func numero(_ texto: String) -> Double? {
        Double(texto.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    private func valido(_ texto: String, en rango: ClosedRange<Double>) -> Bool {
        texto.isEmpty || numero(texto).map(rango.contains) == true
    }

    private var sePuedeGuardar: Bool {
        !peso.isEmpty && valido(peso, en: 20...300)
            && Indicador.allCases.allSatisfy { valido(textos[$0] ?? "", en: $0.rango) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            TextField(anterior?.pesoKg.corto ?? "0", text: $peso)
                                .keyboardType(.decimalPad)
                                .focused($escribiendoPeso)
                                .font(.system(size: 58, weight: .heavy, design: .rounded))
                                .multilineTextAlignment(.trailing)
                                .foregroundStyle(valido(peso, en: 20...300) ? Color.primary : Tema.coral)
                                .fixedSize()
                            Text("kg").font(.title2.bold()).foregroundStyle(.secondary)
                        }
                        if let imc = numero(peso).flatMap(modelo.imc), valido(peso, en: 20...300) {
                            Text("IMC \(imc.corto)").font(.subheadline.bold()).foregroundStyle(Tema.menta)
                                .contentTransition(.numericText())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    DatePicker("Fecha", selection: $fecha, in: ...Date.now)
                }
                seccion("Composición", [.grasa, .musculo, .esqueletico, .agua, .proteina, .hueso, .magra])
                seccion("Salud", [.visceral, .metabolismo, .edadCorporal, .pulso, .puntuacion])
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(original == nil ? "Nueva pesada" : "Editar pesada")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar", action: guardar).disabled(!sePuedeGuardar)
                }
            }
            .onAppear { escribiendoPeso = original == nil && modelo.demo == nil }
            .sensoryFeedback(.success, trigger: guardada)
        }
    }

    private func seccion(_ titulo: String, _ indicadores: [Indicador]) -> some View {
        Section(titulo) {
            ForEach(indicadores) { indicador in
                let texto = textos[indicador] ?? ""
                LabeledContent(indicador.nombre) {
                    HStack(spacing: 4) {
                        TextField(anterior?[keyPath: indicador.campo]?.corto ?? "–",
                                  text: Binding(get: { textos[indicador] ?? "" }, set: { textos[indicador] = $0 }))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(valido(texto, en: indicador.rango) ? Color.primary : Tema.coral)
                        Text(indicador.unidad).foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
                    }
                }
            }
        }
    }

    private func guardar() {
        guard let kilos = numero(peso) else { return }
        var pesada = original ?? Pesada(fecha: fecha, pesoKg: kilos)
        pesada.fecha = fecha
        pesada.pesoKg = kilos
        for indicador in Indicador.allCases {
            pesada[keyPath: indicador.campo] = numero(textos[indicador] ?? "")
        }
        modelo.guardar(pesada: pesada)
        guardada = true
        cerrar()
    }
}
