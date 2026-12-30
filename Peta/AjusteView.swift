import PetaCore
import SwiftUI

private struct Levantado {
    var kg = ""
    var reps = ""
    var sensacion = Sensacion.justo
}

/// El test que adapta el plan: objetivo, horario, resistencia, lo que no se puede, pesos y ritmo de subida.
struct AjusteView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State private var paso: Int
    @State private var objetivo: Objetivo
    @State private var horario: Horario
    /// Si hoy (o esta semana) toca trabajar, para los turnos alternos.
    @State private var trabajaAhora: Bool
    @State private var condicion: Condicion
    @State private var resistencia: [String: String]
    @State private var levantado: [String: Levantado] = [:]
    private let original: Condicion

    private static let pasos = ["Tu objetivo", "Tus días", "Tu resistencia", "Lo que no puedes", "Tus pesos",
                                "Cuándo subir"]
    private static let pruebas: [(id: String, texto: String, unidad: String)] = [
        ("flexiones", "Flexiones seguidas bien hechas", "reps"),
        ("sentadilla", "Sentadillas sin peso seguidas", "reps"),
        ("plancha", "Aguantando la plancha", "s"),
        ("dominadas", "Dominadas seguidas", "reps"),
    ]

    init(estado: Estado, paso: Int = 0) {
        var horario = estado.horario ?? Horario()
        if estado.horario == nil, !estado.rutina.isEmpty {
            horario.sesiones = min(max(estado.rutina.count, 2), 6)
            horario.minutos = estado.rutina[0].duracionMin
        }
        // Las semanas empiezan en lunes, como en el resto de la app.
        var calendario = Calendar.current
        calendario.firstWeekday = 2
        var ahora = true
        if horario.trabajo == .diaSiDiaNo {
            ahora = horario.trabaja(.now, calendario)
        } else if horario.trabajo == .semanaSiSemanaNo,
                  let base = calendario.dateInterval(of: .weekOfYear, for: horario.anclaTrabajo)?.start,
                  let semana = calendario.dateInterval(of: .weekOfYear, for: .now)?.start {
            ahora = (calendario.dateComponents([.day], from: base, to: semana).day ?? 0) / 7 % 2 == 0
        }
        let condicion = estado.condicion ?? Condicion()
        original = condicion
        _paso = State(initialValue: paso)
        _objetivo = State(initialValue: estado.perfil?.objetivo ?? .mantener)
        _horario = State(initialValue: horario)
        _trabajaAhora = State(initialValue: ahora)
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
                case 0: pasoObjetivo
                case 1: pasoDias
                case 2: pasoResistencia
                case 3: pasoMolestias
                case 4: pasoPesos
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

    @ViewBuilder private var pasoObjetivo: some View {
        Section("¿Qué buscas?") {
            Picker("Objetivo", selection: $objetivo) {
                ForEach(Objetivo.allCases, id: \.self) { opcion in
                    VStack(alignment: .leading) {
                        Text(opcion.texto).font(.headline)
                        Text(opcion.rutina).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        }
        Section {
            Stepper("\(horario.sesiones) entrenos por semana", value: $horario.sesiones, in: 2...6)
            Stepper("\(horario.minutos) min cada uno", value: $horario.minutos, in: 15...90, step: 5)
            Picker("Reparto", selection: $horario.reparto) {
                Text("Automático").tag(Turno.Reparto?.none)
                ForEach(Turno.Reparto.allCases, id: \.self) { Text($0.texto).tag(Turno.Reparto?.some($0)) }
            }
        } footer: {
            Text("Con esas sesiones: \(horario.repartoEfectivo.texto.lowercased()).")
        }
    }

    @ViewBuilder private var pasoDias: some View {
        Section("Escuela") {
            dias("Voy a clase", $horario.diasEscuela)
            if !horario.diasEscuela.isEmpty {
                hora("Entro a las", $horario.entrada)
                hora("Salgo a las", $horario.salida)
                hora("Ya he comido a las", $horario.comido)
            }
        }
        Section {
            Picker("Trabajo", selection: $horario.trabajo.animation()) {
                ForEach(PatronTrabajo.allCases, id: \.self) { Text($0.texto) }
            }
            switch horario.trabajo {
            case .diasFijos:
                dias("Trabajo", $horario.diasTrabajo)
            case .diaSiDiaNo:
                Toggle("Hoy trabajo", isOn: $trabajaAhora)
            case .semanaSiSemanaNo:
                Toggle("Esta semana trabajo", isOn: $trabajaAhora)
                dias("Días que trabajo esa semana", $horario.diasTrabajo)
            case .aviso, .ninguno:
                EmptyView()
            }
            if horario.trabajo != .ninguno {
                Toggle("Puedo entrenar los días que trabajo", isOn: $horario.entrenaTrabajando.animation())
                if horario.entrenaTrabajando {
                    hora("A las", $horario.horaTrabajando)
                    Stepper("\(horario.minutosTrabajando) min", value: $horario.minutosTrabajando, in: 10...60, step: 5)
                }
            }
        } header: {
            Text("Trabajo")
        } footer: {
            if horario.trabajo == .aviso {
                Text("En cuanto lo sepas, toca «Mañana trabajo» en la pantalla de inicio y el plan se recoloca.")
            }
        }
        Section("Días libres y vacaciones") {
            Picker("Prefiero entrenar", selection: $horario.porLaMañana) {
                Text("Por la mañana").tag(true)
                Text("Por la tarde").tag(false)
            }
            hora("Me levanto a las", $horario.despertar)
        }
        Section {
            ForEach($horario.vacaciones) { $periodo in
                DatePicker("Desde", selection: $periodo.desde, displayedComponents: .date)
                DatePicker("Hasta", selection: $periodo.hasta, in: periodo.desde..., displayedComponents: .date)
                Button("Quitar estas vacaciones", role: .destructive) {
                    horario.vacaciones.removeAll { $0.id == periodo.id }
                }
            }
            Button("Añadir vacaciones", systemImage: "sun.max") {
                horario.vacaciones.append(Vacaciones(desde: .now, hasta: .now.addingTimeInterval(7 * 86_400)))
            }
        } header: {
            Text("Vacaciones")
        }
        Section {
            dias("Me peso", $horario.diasPesaje)
        } footer: {
            Text("Dos veces por semana basta para ver la tendencia: al levantarte, después del baño y sin desayunar.")
        }
    }

    private func hora(_ titulo: String, _ minutos: Binding<Int>) -> some View {
        DatePicker(titulo, selection: Binding(
            get: {
                modelo.calendario.date(bySettingHour: minutos.wrappedValue / 60, minute: minutos.wrappedValue % 60,
                                       second: 0, of: .now) ?? .now
            },
            set: {
                let c = modelo.calendario.dateComponents([.hour, .minute], from: $0)
                minutos.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            }), displayedComponents: .hourAndMinute)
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
        condicion.fecha = .now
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
        let calendario = modelo.calendario
        if horario.trabajo == .diaSiDiaNo {
            horario.anclaTrabajo = calendario.date(byAdding: .day, value: trabajaAhora ? 0 : 1, to: .now) ?? .now
        } else if horario.trabajo == .semanaSiSemanaNo {
            horario.anclaTrabajo = calendario.date(byAdding: .day, value: trabajaAhora ? 0 : 7, to: .now) ?? .now
        }
        modelo.ajustar(condicion, horario: horario, objetivo: objetivo)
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

/// Elegir otro ejercicio que trabaje lo mismo.
struct CambiarView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let ejercicioId: String

    var body: some View {
        let alternativas = Catalogo.alternativas(a: ejercicioId,
                                                 inventario: modelo.estado[inventario: modelo.estado.lugar],
                                                 condicion: modelo.estado.condicion ?? Condicion())
        NavigationStack {
            List {
                Section {
                    ForEach(alternativas) { otro in
                        Button {
                            modelo.sustituir(ejercicioId, por: otro.id)
                            cerrar()
                        } label: {
                            HStack(spacing: 12) {
                                Muneco(ejercicioId: otro.id, animado: true, color: otro.patron.color)
                                    .frame(width: 60, height: 60)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(otro.nombre).font(.headline)
                                    Text(Guia.de(otro.id)?.musculos.joined(separator: " · ") ?? "")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                } header: {
                    Text("En lugar de \(Catalogo.ejercicio(ejercicioId)?.nombre.lowercased() ?? "este")")
                } footer: {
                    Text(alternativas.isEmpty ? "No hay otro con tu equipo." : "Se usará también en tus próximas rutinas.")
                }
            }
            .navigationTitle("Cambiar ejercicio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
