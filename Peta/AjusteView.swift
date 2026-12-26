import PetaCore
import SwiftUI

private enum Horario: Hashable, CaseIterable {
    case actual, fijo, diaSiDiaNo, semanaSiSemanaNo

    var texto: String {
        switch self {
        case .actual: "Dejar mi rutina como está"
        case .fijo: "Los mismos días cada semana"
        case .diaSiDiaNo: "Un día trabajo y otro descanso"
        case .semanaSiSemanaNo: "Una semana libre y otra trabajando"
        }
    }
}

private struct Levantado {
    var kg = ""
    var reps = ""
    var sensacion = Sensacion.justo
}

/// El test que adapta el plan: horario, resistencia, lo que no se puede hacer, pesos y ritmo de subida.
struct AjusteView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State private var paso: Int
    @State private var horario: Horario
    @State private var turno: Turno
    @State private var libre: Bool
    @State private var hora: Date
    @State private var condicion: Condicion
    @State private var resistencia: [String: String]
    @State private var levantado: [String: Levantado] = [:]
    private let original: Condicion

    private static let pasos = ["Tu horario", "Tu resistencia", "Lo que no puedes", "Tus pesos", "Cuándo subir"]
    private static let pruebas: [(id: String, texto: String, unidad: String)] = [
        ("flexiones", "Flexiones seguidas bien hechas", "reps"),
        ("sentadilla", "Sentadillas sin peso seguidas", "reps"),
        ("plancha", "Aguantando la plancha", "s"),
        ("dominadas", "Dominadas seguidas", "reps"),
    ]

    init(estado: Estado, paso: Int = 0, demo: Bool = false) {
        let guardado = estado.turno
        var turno = guardado ?? Turno()
        let horario: Horario = switch guardado?.tipo {
        case .fijo?: .fijo
        case .diaSiDiaNo?: .diaSiDiaNo
        case .semanaSiSemanaNo?: .semanaSiSemanaNo
        case nil: demo ? .diaSiDiaNo : estado.rutina.isEmpty ? .fijo : .actual
        }
        var libre = true
        let calendario = Calendar.current
        if let guardado {
            if guardado.tipo == .diaSiDiaNo {
                libre = guardado.toca(.now, calendario: calendario)?.grupo != .cardio
                    && guardado.toca(.now, calendario: calendario) != nil
            } else if guardado.tipo == .semanaSiSemanaNo {
                libre = guardado.libre(.now, calendario)
            }
        } else if let dia = estado.rutina.first {
            turno.hora = dia.hora
            turno.minuto = dia.minuto
            turno.minutosLibre = dia.duracionMin
            turno.diasLibre = Set(estado.rutina.map(\.diaSemana))
        }
        let condicion = estado.condicion ?? Condicion()
        original = condicion
        _paso = State(initialValue: paso)
        _horario = State(initialValue: horario)
        _turno = State(initialValue: turno)
        _libre = State(initialValue: libre)
        _hora = State(initialValue: calendario.date(bySettingHour: turno.hora, minute: turno.minuto,
                                                    second: 0, of: .now) ?? .now)
        _condicion = State(initialValue: condicion)
        _resistencia = State(initialValue: [
            "flexiones": condicion.flexiones.map(String.init) ?? "",
            "sentadilla": condicion.sentadillas.map(String.init) ?? "",
            "plancha": condicion.plancha.map(String.init) ?? "",
            "dominadas": condicion.dominadas.map(String.init) ?? "",
        ])
        _levantado = State(initialValue: condicion.marcas.mapValues {
            Levantado(kg: $0.pesoKg.formatted(.number.grouping(.never)), reps: "\($0.reps)", sensacion: $0.sensacion)
        })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ProgressView(value: Double(paso + 1), total: Double(Self.pasos.count))
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                switch paso {
                case 0: pasoHorario
                case 1: pasoResistencia
                case 2: pasoMolestias
                case 3: pasoPesos
                default: pasoRitmo
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Self.pasos[paso])
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 10) {
                    if paso > 0 {
                        Button("Atrás") { withAnimation { paso -= 1 } }
                            .buttonStyle(.glass)
                            .controlSize(.large)
                    }
                    BotonGrande(texto: paso == Self.pasos.count - 1 ? "Guardar mi plan" : "Siguiente",
                                simbolo: paso == Self.pasos.count - 1 ? "checkmark" : "arrow.right") {
                        if paso == Self.pasos.count - 1 { guardar() } else { withAnimation { paso += 1 } }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .sensoryFeedback(.selection, trigger: paso)
        }
        .interactiveDismissDisabled()
    }

    // MARK: Pasos

    @ViewBuilder private var pasoHorario: some View {
        Section("¿Cómo son tus días?") {
            Picker("Horario", selection: $horario.animation()) {
                ForEach(Horario.allCases.filter { $0 != .actual || !modelo.estado.rutina.isEmpty }, id: \.self) {
                    Text($0.texto)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        if horario != .actual {
            Section {
                switch horario {
                case .diaSiDiaNo:
                    Toggle("Hoy descanso del trabajo", isOn: $libre)
                    Toggle("Cardio corto los días que trabajo", isOn: $turno.entrenaTrabajando.animation())
                case .semanaSiSemanaNo:
                    Toggle("Esta semana es la libre", isOn: $libre)
                    dias("Entreno en la semana libre", $turno.diasLibre)
                    dias("Entreno en la semana de trabajo", $turno.diasTrabajo)
                default:
                    dias("Entreno estos días", $turno.diasLibre)
                }
            }
            Section("Sesiones") {
                DatePicker("Hora", selection: $hora, displayedComponents: .hourAndMinute)
                Stepper("\(turno.minutosLibre) min", value: $turno.minutosLibre, in: 15...120, step: 5)
                if horario == .semanaSiSemanaNo || (horario == .diaSiDiaNo && turno.entrenaTrabajando) {
                    Stepper("Trabajando: \(turno.minutosTrabajo) min", value: $turno.minutosTrabajo, in: 10...90, step: 5)
                }
                Picker("Reparto", selection: $turno.reparto) {
                    ForEach(Turno.Reparto.allCases, id: \.self) { Text($0.texto) }
                }
            }
        }
    }

    private func dias(_ titulo: String, _ elegidos: Binding<Set<Int>>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(titulo)
            HStack(spacing: 6) {
                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { dia in
                    let marcado = elegidos.wrappedValue.contains(dia)
                    Button {
                        if marcado { _ = elegidos.wrappedValue.remove(dia) } else { _ = elegidos.wrappedValue.insert(dia) }
                    } label: {
                        Text(modelo.calendario.veryShortStandaloneWeekdaySymbols[dia - 1].uppercased())
                            .font(.subheadline.bold())
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .foregroundStyle(marcado ? Tema.tinta : .primary)
                            .background(marcado ? Tema.menta : Color.primary.opacity(0.1), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(modelo.calendario.weekdaySymbols[dia - 1])
                    .accessibilityAddTraits(marcado ? .isSelected : [])
                }
            }
        }
    }

    @ViewBuilder private var pasoResistencia: some View {
        Section {
            ForEach(Self.pruebas, id: \.id) { prueba in
                HStack(spacing: 12) {
                    Muneco(ejercicioId: prueba.id).frame(width: 46, height: 46)
                    Text(prueba.texto)
                    Spacer()
                    TextField("–", text: texto(prueba.id))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(.title3.bold())
                        .frame(width: 52)
                    Text(prueba.unidad).foregroundStyle(.secondary).frame(width: 36, alignment: .leading)
                }
            }
        } footer: {
            Text("Con buena técnica, sin llegar a romperte. Lo que no sepas, déjalo vacío.")
        }
    }

    @ViewBuilder private var pasoMolestias: some View {
        Section {
            ForEach(disponibles) { ejercicio in
                Toggle(isOn: Binding(
                    get: { condicion.excluidos.contains(ejercicio.id) },
                    set: { if $0 { _ = condicion.excluidos.insert(ejercicio.id) } else { _ = condicion.excluidos.remove(ejercicio.id) } })) {
                    HStack(spacing: 12) {
                        Muneco(ejercicioId: ejercicio.id, color: ejercicio.patron.color).frame(width: 42, height: 42)
                        Text(ejercicio.nombre)
                    }
                }
                .tint(Tema.coral)
            }
        } header: {
            Text("Marca lo que no puedas hacer o te moleste")
        } footer: {
            Text("No saldrá en tus rutinas.")
        }
    }

    @ViewBuilder private var pasoPesos: some View {
        Section {
            Text("Apunta lo más que hayas levantado bien y cuántas veces. Solo los que conozcas.")
                .foregroundStyle(.secondary)
        }
        ForEach(disponibles.filter { $0.carga != .corporal && !condicion.excluidos.contains($0.id) }) { ejercicio in
            Section {
                HStack(spacing: 12) {
                    Muneco(ejercicioId: ejercicio.id, color: ejercicio.patron.color).frame(width: 46, height: 46)
                    Text(ejercicio.nombre).font(.headline)
                }
                CamposMarca(kg: marca(ejercicio.id).kg, reps: marca(ejercicio.id).reps,
                            sensacion: marca(ejercicio.id).sensacion, porMancuerna: ejercicio.carga == .mancuernas)
            }
        }
    }

    @ViewBuilder private var pasoRitmo: some View {
        Section {
            Picker("Ritmo", selection: $condicion.ritmo) {
                ForEach(Ritmo.allCases, id: \.self) { ritmo in
                    VStack(alignment: .leading) {
                        Text(ritmo.texto).font(.headline)
                        Text(ritmo.detalle).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } header: {
            Text("¿Cada cuánto quieres subir?")
        } footer: {
            Text("Al acabar cada ejercicio te pregunto cómo te sentiste: si fue fácil subes antes, y si no te salió bajas.")
        }
    }

    // MARK: Datos

    private var disponibles: [Ejercicio] {
        let inventario = modelo.estado[inventario: modelo.estado.lugar]
        return Catalogo.todos.filter { $0.disponible(en: inventario) && $0.patron != .cardio }
    }

    private func texto(_ id: String) -> Binding<String> {
        Binding(get: { resistencia[id] ?? "" }, set: { resistencia[id] = $0 })
    }

    private func marca(_ id: String) -> Binding<Levantado> {
        Binding(get: { levantado[id] ?? Levantado() }, set: { levantado[id] = $0 })
    }

    private func guardar() {
        condicion.flexiones = Int(resistencia["flexiones"] ?? "")
        condicion.sentadillas = Int(resistencia["sentadilla"] ?? "")
        condicion.plancha = Int(resistencia["plancha"] ?? "")
        condicion.dominadas = Int(resistencia["dominadas"] ?? "")
        for (id, dato) in levantado {
            guard let kg = Double(dato.kg.replacingOccurrences(of: ",", with: ".")), (0.5...500).contains(kg),
                  let reps = Int(dato.reps), (1...50).contains(reps) else {
                if dato.kg.isEmpty { condicion.marcas[id] = nil }
                continue
            }
            // Si no ha cambiado se conserva su fecha, para que no pise lo entrenado desde entonces.
            let anterior = original.marcas[id]
            if anterior?.pesoKg != kg || anterior?.reps != reps || anterior?.sensacion != dato.sensacion {
                condicion.marcas[id] = Marca(pesoKg: kg, reps: reps, sensacion: dato.sensacion, fecha: .now)
            }
        }
        var nuevo: Turno?
        if horario != .actual {
            let c = modelo.calendario.dateComponents([.hour, .minute], from: hora)
            turno.hora = c.hour ?? 18
            turno.minuto = c.minute ?? 0
            turno.tipo = horario == .fijo ? .fijo : horario == .diaSiDiaNo ? .diaSiDiaNo : .semanaSiSemanaNo
            let salto = horario == .diaSiDiaNo ? 1 : 7
            turno.ancla = modelo.calendario.date(byAdding: .day, value: libre ? 0 : salto, to: .now) ?? .now
            nuevo = turno
        }
        modelo.ajustar(condicion, turno: horario == .actual ? modelo.estado.turno : nuevo)
        cerrar()
    }
}

/// Peso, repeticiones y cómo se sintió.
struct CamposMarca: View {
    @Binding var kg: String
    @Binding var reps: String
    @Binding var sensacion: Sensacion
    let porMancuerna: Bool

    var body: some View {
        LabeledContent(porMancuerna ? "Kg por mancuerna" : "Kg totales") {
            TextField("–", text: $kg).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
        LabeledContent("Repeticiones") {
            TextField("–", text: $reps).keyboardType(.numberPad).multilineTextAlignment(.trailing)
        }
        Picker("Se sintió", selection: $sensacion) {
            ForEach(Sensacion.allCases, id: \.self) { Text($0.texto) }
        }
    }
}

/// Apuntar lo que se levanta en un ejercicio suelto.
struct MarcaView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let ejercicio: Ejercicio
    @State private var kg: String
    @State private var reps: String
    @State private var sensacion: Sensacion

    init(ejercicio: Ejercicio, marca: Marca?) {
        self.ejercicio = ejercicio
        _kg = State(initialValue: marca.map { $0.pesoKg.formatted(.number.grouping(.never)) } ?? "")
        _reps = State(initialValue: marca.map { "\($0.reps)" } ?? "")
        _sensacion = State(initialValue: marca?.sensacion ?? .justo)
    }

    var body: some View {
        let peso = Double(kg.replacingOccurrences(of: ",", with: "."))
        let veces = Int(reps)
        NavigationStack {
            Form {
                Section {
                    CamposMarca(kg: $kg, reps: $reps, sensacion: $sensacion, porMancuerna: ejercicio.carga == .mancuernas)
                } footer: {
                    Text("Lo más que hayas levantado bien. Con esto calculo tu peso de trabajo.")
                }
            }
            .navigationTitle(ejercicio.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        guard let peso, let veces else { return }
                        modelo.guardar(marca: Marca(pesoKg: peso, reps: veces, sensacion: sensacion, fecha: .now),
                                       de: ejercicio.id)
                        cerrar()
                    }
                    .disabled(!(peso.map { (0.5...500).contains($0) } ?? false)
                              || !(veces.map { (1...50).contains($0) } ?? false))
                }
            }
        }
        .presentationDetents([.medium])
    }
}
