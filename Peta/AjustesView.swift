import PetaCore
import SwiftUI

struct AjustesView: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        NavigationStack {
            Form {
                if let perfil = modelo.estado.perfil {
                    Section("Perfil") {
                        Picker("Sexo", selection: enlace(\.sexo, perfil)) {
                            ForEach(Sexo.allCases, id: \.self) { Text($0.texto) }
                        }
                        DatePicker("Nacimiento", selection: enlace(\.nacimiento, perfil), in: ...Date.now,
                                   displayedComponents: .date)
                        LabeledContent("Altura (cm)") {
                            TextField("cm", value: enlace(\.alturaCm, perfil), format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                        }
                        Picker("Actividad diaria", selection: enlace(\.actividad, perfil)) {
                            ForEach(Actividad.allCases, id: \.self) { Text($0.texto) }
                        }
                        Picker("Objetivo", selection: enlace(\.objetivo, perfil)) {
                            ForEach(Objetivo.allCases, id: \.self) { Text($0.texto) }
                        }
                    }
                }
                Section("Tu plan") {
                    Button("Horario, objetivo y test", systemImage: "wand.and.sparkles") { modelo.ajustando = true }
                    NavigationLink { ConexionesView() } label: {
                        Label("Calendario, alarmas y reloj", systemImage: "applewatch.radiowaves.left.and.right")
                    }
                }
                Section("Equipo") {
                    ForEach(Lugar.allCases, id: \.self) { lugar in
                        NavigationLink(lugar.texto) { EquipoView(lugar: lugar) }
                    }
                }
                Section {
                    Toggle("Avisos de entreno y descanso", isOn: Binding(
                        get: { modelo.estado.avisos },
                        set: { activar in
                            Task {
                                let permitido = activar ? await Avisos.pedirPermiso() : false
                                modelo.cambiar { $0.avisos = permitido }
                                if activar && !permitido { modelo.error = "Activa las notificaciones de Peta en Ajustes de iOS." }
                            }
                        }))
                }
            }
            .scrollContentBackground(.hidden)
            .fondoApp()
            .navigationTitle("Ajustes")
        }
    }

    private func enlace<T: Sendable>(_ campo: WritableKeyPath<Perfil, T> & Sendable, _ perfil: Perfil) -> Binding<T> {
        Binding(get: { perfil[keyPath: campo] }, set: { valor in
            modelo.cambiar { estado in
                guard var nuevo = estado.perfil else { return }
                nuevo[keyPath: campo] = valor
                if (100...250).contains(nuevo.alturaCm) { estado.perfil = nuevo }
            }
        })
    }
}

private struct EquipoView: View {
    @Environment(Modelo.self) private var modelo
    let lugar: Lugar
    @State private var mancuernas = ""
    @State private var barra = 20.0
    @State private var discos = ""

    var body: some View {
        Form {
            Section("Qué hay") {
                ForEach(Aparato.allCases, id: \.self) { aparato in
                    Toggle(aparato.texto, isOn: Binding(
                        get: { modelo.estado[inventario: lugar].aparatos.contains(aparato) },
                        set: { hay in
                            modelo.cambiar {
                                if hay {
                                    $0[inventario: lugar].aparatos.insert(aparato)
                                } else {
                                    $0[inventario: lugar].aparatos.remove(aparato)
                                }
                            }
                        }))
                }
            }
            Section("Pesos en kg, separados por espacios") {
                TextField("Mancuernas", text: $mancuernas)
                LabeledContent("Barra") {
                    TextField("kg", value: $barra, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                TextField("Discos", text: $discos)
            }
        }
        .keyboardType(.numbersAndPunctuation)
        .navigationTitle(lugar.texto)
        .onAppear {
            let inventario = modelo.estado[inventario: lugar]
            mancuernas = escribir(inventario.mancuernasKg)
            barra = inventario.barraKg
            discos = escribir(inventario.discosKg)
        }
        .onDisappear {
            modelo.cambiar {
                $0[inventario: lugar].mancuernasKg = leer(mancuernas)
                $0[inventario: lugar].barraKg = barra
                $0[inventario: lugar].discosKg = leer(discos)
            }
        }
    }

    private func escribir(_ pesos: [Double]) -> String {
        pesos.map { $0.formatted() }.joined(separator: " ")
    }

    private func leer(_ texto: String) -> [Double] {
        texto.split(separator: " ").compactMap { Double($0.replacingOccurrences(of: ",", with: ".")) }
            .filter { $0 > 0 }.sorted()
    }
}
