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
                    BotonGuardarCopia()
                    BotonRestaurarCopia()
                } header: {
                    Text("Tus datos")
                } footer: {
                    Text("Todo está solo en este iPhone. Guarda una copia en Archivos antes de borrar o cambiar la app.")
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

struct EquipoView: View {
    @Environment(Modelo.self) private var modelo
    let lugar: Lugar
    @State private var mancuernas = ""
    @State private var barra = 20.0
    @State private var discos = ""
    @State private var contados: Discos?

    var body: some View {
        Form {
            Section {
                Toggle("Armo los pesos con discos", isOn: Binding(
                    get: { contados != nil },
                    set: { contados = $0 ? Self.habituales : nil }))
                LabeledContent("Barra sola (kg)") {
                    TextField("kg", value: $barra, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                if contados != nil {
                    LabeledContent("Mango sin discos (kg)") {
                        TextField("kg", value: Binding(get: { contados?.mangoKg ?? 0 },
                                                       set: { contados?.mangoKg = max($0, 0) }), format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
            } footer: {
                Text("Pesa la barra y el mango sin discos ni topes: cambian todos los cálculos.")
            }
            if contados != nil {
                seccion("Discos que solo entran en la barra", \.barra)
                seccion("Discos de mancuerna (total para las dos)", \.mancuerna)
            } else {
                Section("Pesos en kg, separados por espacios") {
                    TextField("Mancuernas", text: $mancuernas)
                    TextField("Discos", text: $discos)
                }
            }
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
        }
        .keyboardType(.numbersAndPunctuation)
        .navigationTitle(lugar.texto)
        .onAppear {
            let inventario = modelo.estado[inventario: lugar]
            mancuernas = escribir(inventario.mancuernasKg)
            barra = inventario.barraKg
            discos = escribir(inventario.discosKg)
            contados = inventario.discos
        }
        .onDisappear {
            modelo.cambiar {
                $0[inventario: lugar].mancuernasKg = leer(mancuernas)
                $0[inventario: lugar].barraKg = barra
                $0[inventario: lugar].discosKg = leer(discos)
                $0[inventario: lugar].discos = contados
            }
        }
    }

    /// Punto de partida: se corrige con los botones.
    private static let habituales = Discos(
        barra: [Disco(peso: 10, libras: true, cantidad: 8)],
        mancuerna: [Disco(peso: 2.5, cantidad: 6), Disco(peso: 1.25, cantidad: 6)])

    private static let medidas = [0.5, 1, 1.25, 2, 2.5, 5, 10, 15, 20].map { Disco(peso: $0, cantidad: 4) }
        + [2.5, 5, 10, 25, 35, 45].map { Disco(peso: $0, libras: true, cantidad: 4) }

    private func seccion(_ titulo: String, _ campo: WritableKeyPath<Discos, [Disco]> & Sendable) -> some View {
        let lista = contados?[keyPath: campo] ?? []
        return Section(titulo) {
            ForEach(lista, id: \.texto) { disco in
                Stepper("\(disco.cantidad) de \(nombre(disco))", value: Binding(
                    get: { disco.cantidad },
                    set: { cantidad in
                        guard let i = contados?[keyPath: campo].firstIndex(where: { $0.texto == disco.texto }) else {
                            return
                        }
                        if cantidad > 0 {
                            contados?[keyPath: campo][i].cantidad = cantidad
                        } else {
                            contados?[keyPath: campo].remove(at: i)
                        }
                    }), in: 0...40)
            }
            Menu("Añadir otro disco", systemImage: "plus") {
                ForEach(Self.medidas.filter { medida in !lista.contains { $0.texto == medida.texto } }, id: \.texto) {
                    medida in
                    Button(nombre(medida)) { contados?[keyPath: campo].append(medida) }
                }
            }
        }
    }

    /// Con libras se ve también en cuántos kilos se cierra.
    private func nombre(_ disco: Disco) -> String {
        disco.libras ? "\(disco.texto) = \(disco.textoKg)" : disco.texto
    }

    private func escribir(_ pesos: [Double]) -> String {
        pesos.map { $0.formatted() }.joined(separator: " ")
    }

    private func leer(_ texto: String) -> [Double] {
        texto.split(separator: " ").compactMap { Double($0.replacingOccurrences(of: ",", with: ".")) }
            .filter { $0 > 0 }.sorted()
    }
}
