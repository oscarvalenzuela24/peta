import PetaCore
import PhotosUI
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
    @State private var fotos: [PhotosPickerItem] = []
    @State private var leyendo = false
    @State private var aviso: String?
    @State private var resultado: ResultadoPesaje?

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

    private var sospecha: String? {
        guard let kilos = numero(peso), valido(peso, en: 20...300) else { return nil }
        return Tendencia.sospecha(kilos, fecha: fecha, pesadas: modelo.pesadas.filter { $0.id != original?.id })
    }

    private var sePuedeGuardar: Bool {
        !peso.isEmpty && valido(peso, en: 20...300)
            && Indicador.allCases.allSatisfy { valido(textos[$0] ?? "", en: $0.rango) }
    }

    var body: some View {
        if let resultado {
            ResultadoPesajeView(resultado: resultado)
        } else {
            formulario
        }
    }

    private var formulario: some View {
        NavigationStack {
            Form {
                Section {
                    PhotosPicker(selection: $fotos, maxSelectionCount: 3, matching: .images) {
                        HStack {
                            Label("Leer de una captura", systemImage: "text.viewfinder").font(.headline)
                            Spacer()
                            if leyendo { ProgressView() }
                        }
                    }
                } footer: {
                    Text(aviso ?? "Elige la captura de la báscula en Huawei Salud. Se lee en tu iPhone.")
                }
                Section {
                    VStack(spacing: 8) {
                        TextField(anterior?.pesoKg.corto ?? "0", text: $peso)
                            .keyboardType(.decimalPad)
                            .focused($escribiendoPeso)
                            .font(.system(size: 58, weight: .heavy, design: .rounded))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(valido(peso, en: 20...300) ? Color.primary : Tema.coral)
                        Text("kg").font(.headline).foregroundStyle(.secondary)
                        if let imc = numero(peso).flatMap(modelo.imc), valido(peso, en: 20...300) {
                            Text("IMC \(imc.corto)").font(.subheadline.bold()).foregroundStyle(Tema.menta)
                                .contentTransition(.numericText())
                        }
                        if let sospecha {
                            Label(sospecha, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption.bold()).foregroundStyle(Tema.ambar).multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    DatePicker("Fecha", selection: $fecha, in: ...Date.now)
                }
                seccion("Composición", [.grasa, .musculo, .esqueletico, .agua, .proteina, .hueso, .magra])
                seccion("Cinta métrica", [.cintura])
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
            .onChange(of: fotos) { Task { await leer() } }
            #if targetEnvironment(simulator)
            .task {
                if modelo.demo == "analisis" {
                    resultado = Ajustador.revisar(modelo.estado, hoy: .now, calendario: modelo.calendario)
                }
                guard modelo.demo == "captura", let datos = Demo.captura() else { return }
                aplicar(await Self.reconocer(datos))
            }
            #endif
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

    private func leer() async {
        guard !fotos.isEmpty else { return }
        leyendo = true
        defer {
            leyendo = false
            fotos = []
        }
        var total = LecturaBascula()
        for foto in fotos {
            guard let datos = try? await foto.loadTransferable(type: Data.self) else { continue }
            total.fundir(await Self.reconocer(datos))
        }
        aplicar(total)
    }

    private func aplicar(_ total: LecturaBascula) {
        guard total.cuantos > 0 else {
            aviso = "No encontré datos. Usa una captura de la pantalla «Peso» de Huawei Salud."
            return
        }
        escribiendoPeso = false
        withAnimation {
            if let kilos = total.pesoKg { peso = kilos.formatted(.number.grouping(.never)) }
            for (indicador, valor) in total.valores {
                textos[indicador] = valor.formatted(.number.grouping(.never).precision(.fractionLength(0...2)))
            }
        }
        aviso = total.pesoKg == nil
            ? "Leídos \(total.cuantos) datos, pero no el peso. Escríbelo y revisa el resto."
            : "Leídos \(total.cuantos) datos. Revísalos antes de guardar."
    }

    @concurrent nonisolated private static func reconocer(_ datos: Data) async -> LecturaBascula {
        guard let imagen = UIImage(data: datos)?.cgImage else { return LecturaBascula() }
        return (try? LectorCaptura.leer(imagen)) ?? LecturaBascula()
    }

    private func guardar() {
        guard let kilos = numero(peso) else { return }
        var pesada = original ?? Pesada(fecha: fecha, pesoKg: kilos)
        pesada.fecha = fecha
        pesada.pesoKg = kilos
        for indicador in Indicador.allCases {
            pesada[keyPath: indicador.campo] = numero(textos[indicador] ?? "")
        }
        let analizado = modelo.guardar(pesada: pesada)
        guardada = true
        // Al corregir uno antiguo no hace falta el resumen.
        if original == nil, let analizado {
            withAnimation { resultado = analizado }
        } else {
            cerrar()
        }
    }
}

/// Qué dicen los pesajes y qué cambia en la rutina.
private struct ResultadoPesajeView: View {
    @Environment(\.dismiss) private var cerrar
    let resultado: ResultadoPesaje

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    TarjetaRevision(titulo: "Lo que veo", consejos: [resultado.analisis.consejo])
                    TarjetaTendencias(analisis: resultado.analisis)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tu rutina").font(.headline)
                        Label(resultado.cambio ?? resultado.nota ?? "Sigue igual: no hace falta cambiar nada.",
                              systemImage: resultado.cambio == nil ? "equal.circle.fill" : "slider.horizontal.3")
                            .font(.subheadline)
                        if let texto = resultado.ajuste.texto {
                            Text("Ajuste actual: \(texto)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .tarjeta()
                }
                .padding(.horizontal)
            }
            .fondoApp()
            .navigationTitle("Pesaje guardado")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                BotonGrande(texto: "Listo", simbolo: "checkmark") { cerrar() }.padding()
            }
        }
    }
}

/// Peso, grasa y músculo en kilos por semana. No sale sin datos bastantes.
struct TarjetaTendencias: View {
    let analisis: Analisis

    var body: some View {
        if analisis.peso != nil {
            VStack(alignment: .leading, spacing: 12) {
                Text("Cambio por semana").font(.headline)
                HStack {
                    cifra("Peso", analisis.peso, "scalemass.fill", Tema.menta)
                    cifra("Grasa", analisis.grasa, "drop.fill", Tema.ambar)
                    cifra("Músculo", analisis.musculo, "bolt.fill", Tema.coral)
                }
            }
            .tarjeta()
        }
    }

    private func cifra(_ nombre: String, _ kg: Double?, _ simbolo: String, _ color: Color) -> some View {
        Cifra(nombre: nombre,
              valor: kg?.formatted(.number.precision(.fractionLength(0...2)).sign(strategy: .always(includingZero: false))) ?? "–",
              unidad: "kg", simbolo: simbolo, color: color)
    }
}
