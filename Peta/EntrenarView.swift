import PetaCore
import SwiftUI

struct EntrenarView: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        NavigationStack {
            if let curso = modelo.estado.enCurso {
                EnCursoView(curso: curso)
            } else {
                PrepararView()
            }
        }
    }
}

private struct PrepararView: View {
    @Environment(Modelo.self) private var modelo
    @State private var grupo = Grupo.completo
    @State private var minutos = 45

    private var hoy: Sesion? {
        modelo.pendientes.first { $0.inicio.map(modelo.calendario.isDateInToday) ?? false }
    }

    var body: some View {
        let plan = Generador.generar(grupo: grupo, minutos: minutos,
                                     inventario: modelo.estado[inventario: modelo.estado.lugar],
                                     historial: modelo.estado.entrenos)
        List {
            Section {
                Picker("Lugar", selection: Binding(get: { modelo.estado.lugar },
                                                   set: { nuevo in modelo.cambiar { $0.lugar = nuevo } })) {
                    ForEach(Lugar.allCases, id: \.self) { Text($0.texto) }
                }
                .pickerStyle(.segmented)
                Picker("Grupo", selection: $grupo) {
                    ForEach(Grupo.allCases, id: \.self) { Text($0.texto) }
                }
                Stepper("\(minutos) min", value: $minutos, in: 10...120, step: 5)
            }
            Section("Plan") {
                ForEach(plan, id: \.ejercicioId) { paso in
                    let ejercicio = Catalogo.ejercicio(paso.ejercicioId)
                    let peso = paso.pesoKg.map { " · \($0.formatted()) kg" } ?? ""
                    let rango = paso.repsMin == paso.repsMax ? "\(paso.repsMin)" : "\(paso.repsMin)–\(paso.repsMax)"
                    LabeledContent(ejercicio?.nombre ?? paso.ejercicioId,
                                   value: "\(paso.series) × \(rango) \(ejercicio?.medida.texto ?? "")\(peso)")
                }
            }
            Button("Empezar") { modelo.empezar(grupo: grupo, minutos: minutos) }
                .buttonStyle(.glassProminent)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
        }
        .navigationTitle("Entrenar")
        .onAppear {
            if let hoy {
                grupo = hoy.plan.grupo
                minutos = hoy.duracionMin
            }
        }
    }
}

private struct EnCursoView: View {
    @Environment(Modelo.self) private var modelo
    let curso: EnCurso
    @State private var elegido: Int?
    @State private var record: String?
    @State private var descartando = false

    var body: some View {
        let activo = elegido ?? curso.actual
        List {
            if let fin = curso.finDescanso, fin > .now {
                Section("Descanso") {
                    HStack {
                        Text(timerInterval: min(Date.now, fin)...fin, countsDown: true)
                            .font(.largeTitle.monospacedDigit())
                        Spacer()
                        Button("Saltar") { modelo.saltarDescanso() }.buttonStyle(.glass)
                    }
                }
            }
            if let record {
                Label(record, systemImage: "trophy.fill").foregroundStyle(.yellow)
            }
            ForEach(curso.plan.indices, id: \.self) { indice in
                let paso = curso.plan[indice]
                let ejercicio = Catalogo.ejercicio(paso.ejercicioId)
                Section {
                    Button {
                        elegido = indice
                    } label: {
                        LabeledContent(ejercicio?.nombre ?? paso.ejercicioId,
                                       value: "\(curso.hechas[indice].count)/\(paso.series)")
                    }
                    .foregroundStyle(.primary)
                    ForEach(Array(curso.hechas[indice].enumerated()), id: \.offset) { numero, serie in
                        LabeledContent("Serie \(numero + 1)", value: texto(serie, ejercicio))
                            .foregroundStyle(.secondary)
                    }
                    if activo == indice {
                        if let ultima = Historial.ultimaVez(paso.ejercicioId, en: modelo.estado.entrenos) {
                            Text("Última vez: \(ultima.map { texto($0, ejercicio) }.joined(separator: ", "))")
                                .font(.caption)
                        }
                        SerieEditor(inicial: curso.propuesta(indice), ejercicio: ejercicio) { serie in
                            let esRecord = modelo.marcar(indice, serie: serie)
                            record = esRecord ? "¡Récord en \(ejercicio?.nombre ?? "este ejercicio")!" : nil
                            if curso.hechas[indice].count + 1 >= paso.series { elegido = nil }
                        }
                        .id("\(indice)-\(curso.hechas[indice].count)")
                    }
                }
            }
            Section {
                Button(curso.actual == nil ? "Terminar entreno" : "Terminar ya") { modelo.terminar() }
                Button("Descartar", role: .destructive) { descartando = true }
                    .confirmationDialog("¿Descartar este entreno?", isPresented: $descartando, titleVisibility: .visible) {
                        Button("Descartar", role: .destructive) { modelo.descartar() }
                    }
            }
        }
        .navigationTitle(curso.grupo.texto)
        // Al acabar el descanso hay que redibujar para quitar la cuenta atrás.
        .task(id: curso.finDescanso) {
            guard let fin = curso.finDescanso, fin > .now else { return }
            try? await Task.sleep(for: .seconds(fin.timeIntervalSinceNow))
            if !Task.isCancelled { modelo.saltarDescanso() }
        }
    }

    private func texto(_ serie: SerieHecha, _ ejercicio: Ejercicio?) -> String {
        let peso = serie.pesoKg.map { "\($0.formatted()) kg × " } ?? ""
        return "\(peso)\(serie.reps) \(ejercicio?.medida.texto ?? "")"
    }
}

private struct SerieEditor: View {
    let ejercicio: Ejercicio?
    let hecha: (SerieHecha) -> Void
    @State private var peso: Double?
    @State private var reps: Int

    init(inicial: SerieHecha, ejercicio: Ejercicio?, hecha: @escaping (SerieHecha) -> Void) {
        self.ejercicio = ejercicio
        self.hecha = hecha
        _peso = State(initialValue: inicial.pesoKg)
        _reps = State(initialValue: inicial.reps)
    }

    var body: some View {
        if let carga = ejercicio?.carga, carga != .corporal {
            LabeledContent(carga == .mancuernas ? "Kg por mancuerna" : "Kg totales") {
                TextField("kg", value: $peso, format: .number)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
            }
        }
        Stepper("\(reps) \(ejercicio?.medida.texto ?? "")", value: $reps, in: 1...300)
        Button("Serie hecha") { hecha(SerieHecha(pesoKg: peso, reps: reps)) }
            .buttonStyle(.glassProminent)
            .frame(maxWidth: .infinity)
    }
}
