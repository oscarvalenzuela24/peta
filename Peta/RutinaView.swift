import PetaCore
import SwiftUI

private enum Destino: Hashable {
    case plantilla(String), catalogo, ejercicio(String)
}

struct RutinaView: View {
    @Environment(Modelo.self) private var modelo
    @State private var ruta: [Destino] = []
    @State private var elegido = Calendar.current.startOfDay(for: .now)
    @State private var editando: DiaEntreno?
    @State private var creando = false
    @State private var bloqueando = false

    var body: some View {
        let sesiones = modelo.sesiones
        NavigationStack(path: $ruta) {
            ScrollView {
                VStack(spacing: 16) {
                    tira(sesiones).aparecer(0)
                    delDia(sesiones).aparecer(1)
                    Titulo("Rutinas listas")
                    plantillas.aparecer(2)
                    NavigationLink(value: Destino.catalogo) { enlaceCatalogo }
                        .buttonStyle(.plain)
                        .aparecer(3)
                    if let turno = modelo.estado.turno {
                        Titulo("Tu turno")
                        tarjeta(turno)
                    } else {
                        Titulo("Tu semana")
                        semana
                    }
                    Titulo("Bloqueos")
                    bloqueos
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .fondoApp(Tema.azul)
            .navigationTitle("Rutina")
            .toolbar {
                Menu("Añadir", systemImage: "plus") {
                    if modelo.estado.turno == nil {
                        Button("Día de entreno", systemImage: "calendar.badge.plus") { creando = true }
                    }
                    Button("Turno y horario", systemImage: "arrow.triangle.2.circlepath") { modelo.ajustando = true }
                    Button("Bloqueo", systemImage: "nosign") { bloqueando = true }
                }
            }
            .navigationDestination(for: Destino.self) { destino in
                switch destino {
                case .plantilla(let id):
                    if let plantilla = Plantilla.todas.first(where: { $0.id == id }) {
                        PlantillaView(plantilla: plantilla) { ruta.append(.ejercicio($0)) }
                    }
                case .catalogo:
                    CatalogoView { ruta.append(.ejercicio($0)) }
                case .ejercicio(let id):
                    EjercicioView(ejercicioId: id)
                }
            }
            .sheet(isPresented: $creando) { DiaView(original: nil) }
            .sheet(item: $editando) { DiaView(original: $0) }
            .sheet(isPresented: $bloqueando) { BloqueoView() }
            .onAppear {
                switch modelo.demo {
                case "plantilla": ruta = [.plantilla("torso-pierna")]
                case "ejercicios": ruta = [.catalogo]
                case "detalle": ruta = [.ejercicio("press-mancuernas")]
                default: break
                }
            }
        }
    }

    private func tira(_ sesiones: [Sesion]) -> some View {
        let hoy = modelo.calendario.startOfDay(for: .now)
        let dias = (0..<14).compactMap { modelo.calendario.date(byAdding: .day, value: $0, to: hoy) }
        return ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(dias, id: \.self) { dia in
                    let sesion = sesiones.first { $0.inicio.map { modelo.calendario.isDate($0, inSameDayAs: dia) } ?? false }
                    let marcado = dia == elegido
                    Button {
                        withAnimation(.snappy) { elegido = dia }
                    } label: {
                        VStack(spacing: 6) {
                            Text(dia.formatted(.dateTime.weekday(.abbreviated)).uppercased()).font(.caption2.bold())
                            Text(dia.formatted(.dateTime.day())).font(.system(.title3, design: .rounded, weight: .bold))
                            if modelo.entrenado(el: dia) {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(marcado ? Tema.tinta : Tema.menta)
                            } else {
                                Circle().fill(sesion?.plan.grupo.color ?? Color.primary.opacity(0.12))
                                    .frame(width: 8, height: 8).frame(height: 17)
                            }
                        }
                        .foregroundStyle(marcado ? Tema.tinta : .primary)
                        .frame(width: 52, height: 86)
                        .background(marcado ? (sesion?.plan.grupo.color ?? Tema.menta) : Color(.secondarySystemGroupedBackground),
                                    in: .rect(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .sensoryFeedback(.selection, trigger: elegido)
    }

    @ViewBuilder private func delDia(_ sesiones: [Sesion]) -> some View {
        if let sesion = sesiones.first(where: { $0.inicio.map { modelo.calendario.isDate($0, inSameDayAs: elegido) } ?? false }),
           let inicio = sesion.inicio {
            let plan = modelo.plan(sesion.plan.grupo, minutos: sesion.duracionMin)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(sesion.plan.grupo.texto).font(.title2.bold())
                        Text("\(inicio.formatted(.dateTime.hour().minute())) · \(sesion.duracionMin) min")
                            .foregroundStyle(.secondary)
                        if sesion.movida {
                            Text("Movido desde el \(sesion.diaOriginal.formatted(.dateTime.weekday(.wide).day()))")
                                .font(.caption.bold()).foregroundStyle(Tema.naranja)
                        }
                    }
                    Spacer()
                    Button("Entrenar") { modelo.preparar(sesion.plan.grupo, minutos: sesion.duracionMin) }
                        .buttonStyle(.glassProminent)
                }
                FilaMunecos(plan: plan, color: sesion.plan.grupo.color) { ruta.append(.ejercicio($0)) }
            }
            .tarjeta()
            .id(elegido)
            .transition(.blurReplace)
        } else {
            let bloqueado = modelo.estado.bloqueos.contains {
                modelo.calendario.startOfDay(for: $0.desde) <= elegido && elegido <= $0.hasta && $0.maxMinutos == nil
            }
            Label(bloqueado ? "Día bloqueado" : "Descanso", systemImage: bloqueado ? "nosign" : "bed.double.fill")
                .font(.headline)
                .foregroundStyle(.secondary)
                .tarjeta()
        }
    }

    private var plantillas: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(Plantilla.todas) { plantilla in
                    let principal = plantilla.dias.first?.grupo ?? .completo
                    let color = plantilla.id == "expres" ? Tema.coral : plantilla.id == "cardio" ? Tema.ambar : principal.color
                    NavigationLink(value: Destino.plantilla(plantilla.id)) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(plantilla.nivel.uppercased()).font(.caption2.weight(.heavy)).foregroundStyle(color)
                            Text(plantilla.nombre).font(.title3.bold()).lineLimit(2, reservesSpace: true)
                            Text(plantilla.resumen).font(.caption).foregroundStyle(.white.opacity(0.7))
                                .lineLimit(2, reservesSpace: true)
                            Label("\(plantilla.dias.count) días · \(plantilla.minutos) min", systemImage: "clock")
                                .font(.caption.bold())
                        }
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(.white)
                        .padding(16)
                        .frame(width: 210, alignment: .leading)
                        .background(LinearGradient(colors: [color.mix(with: Tema.tinta, by: 0.3), color.mix(with: Tema.tinta, by: 0.75)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: .rect(cornerRadius: 24))
                    }
                    .buttonStyle(.plain)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private var enlaceCatalogo: some View {
        HStack(spacing: 14) {
            Muneco(ejercicioId: "goblet", animado: true).frame(width: 56, height: 56)
            VStack(alignment: .leading) {
                Text("Todos los ejercicios").font(.headline)
                Text("Cómo se hace cada uno, con animación").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
        }
        .tarjeta()
    }

    private func tarjeta(_ turno: Turno) -> some View {
        let nombres = { (dias: Set<Int>) in
            [2, 3, 4, 5, 6, 7, 1].filter(dias.contains)
                .map { modelo.calendario.shortWeekdaySymbols[$0 - 1] }.joined(separator: ", ")
        }
        let texto: String = switch turno.tipo {
        case .fijo: "Entrenas \(nombres(turno.diasLibre))"
        case .diaSiDiaNo:
            turno.entrenaTrabajando ? "Fuerza los días libres y cardio los de trabajo" : "Entrenas los días que descansas"
        case .semanaSiSemanaNo:
            "\(turno.libre(.now, modelo.calendario) ? "Semana libre" : "Semana de trabajo"): " +
            nombres(turno.libre(.now, modelo.calendario) ? turno.diasLibre : turno.diasTrabajo)
        }
        return VStack(alignment: .leading, spacing: 10) {
            Label(texto, systemImage: "arrow.triangle.2.circlepath").font(.headline)
            Text("\(turno.hora):\(String(format: "%02d", turno.minuto)) · \(turno.minutosLibre) min · \(turno.reparto.texto)")
                .font(.subheadline).foregroundStyle(.secondary)
            HStack {
                Button("Cambiar") { modelo.ajustando = true }.buttonStyle(.glassProminent)
                Button("Usar días sueltos") {
                    withAnimation { modelo.cambiar { $0.turno = nil } }
                }
                .buttonStyle(.glass)
            }
        }
        .tarjeta()
    }

    @ViewBuilder private var semana: some View {
        let orden = modelo.estado.rutina.sorted { ($0.diaSemana + 5) % 7 < ($1.diaSemana + 5) % 7 }
        if orden.isEmpty {
            Text("Elige una rutina lista o añade tus días con +.").foregroundStyle(.secondary).tarjeta()
        }
        ForEach(orden) { plan in
            Button {
                editando = plan
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: plan.grupo.simbolo)
                        .font(.title3)
                        .foregroundStyle(plan.grupo.color)
                        .frame(width: 44, height: 44)
                        .background(plan.grupo.color.opacity(0.16), in: .circle)
                    VStack(alignment: .leading) {
                        Text(modelo.calendario.weekdaySymbols[plan.diaSemana - 1].capitalized).font(.headline)
                        Text(plan.grupo.texto).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(plan.hora):\(String(format: "%02d", plan.minuto))\n\(plan.duracionMin) min")
                        .font(.caption.bold().monospacedDigit()).multilineTextAlignment(.trailing)
                        .foregroundStyle(.secondary)
                }
                .tarjeta()
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button("Borrar", systemImage: "trash", role: .destructive) {
                    modelo.cambiar { $0.rutina.removeAll { $0.id == plan.id } }
                }
            }
        }
    }

    @ViewBuilder private var bloqueos: some View {
        if modelo.estado.bloqueos.isEmpty {
            Text("Si un día no puedes, bloquéalo y el entreno se recoloca solo.")
                .foregroundStyle(.secondary).tarjeta()
        }
        ForEach(modelo.estado.bloqueos) { bloqueo in
            HStack {
                Image(systemName: "nosign").foregroundStyle(Tema.coral)
                Text("\(bloqueo.desde.formatted(.dateTime.day().month())) – \(bloqueo.hasta.formatted(.dateTime.day().month()))")
                Spacer()
                Text(bloqueo.maxMinutos.map { "máx. \($0) min" } ?? "sin entreno").foregroundStyle(.secondary)
                Button("Borrar", systemImage: "xmark.circle.fill") {
                    withAnimation { modelo.cambiar { $0.bloqueos.removeAll { $0.id == bloqueo.id } } }
                }
                .labelStyle(.iconOnly)
                .foregroundStyle(.tertiary)
            }
            .tarjeta()
        }
    }
}

/// Los ejercicios de un plan en fila, cada uno con su figura.
struct FilaMunecos: View {
    let plan: [EjercicioPlan]
    var color: Color = Tema.menta
    let abrir: (String) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(plan, id: \.ejercicioId) { paso in
                    Button {
                        abrir(paso.ejercicioId)
                    } label: {
                        VStack(spacing: 4) {
                            Muneco(ejercicioId: paso.ejercicioId, color: color)
                                .frame(width: 76, height: 76)
                                .background(color.opacity(0.14), in: .rect(cornerRadius: 16))
                            Text(Catalogo.ejercicio(paso.ejercicioId)?.nombre ?? "")
                                .font(.caption2).lineLimit(2, reservesSpace: true).multilineTextAlignment(.center)
                        }
                        .frame(width: 80)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

private struct DiaView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let original: DiaEntreno?
    @State private var diaSemana: Int
    @State private var hora: Date
    @State private var duracion: Int
    @State private var grupo: Grupo

    init(original: DiaEntreno?) {
        self.original = original
        _diaSemana = State(initialValue: original?.diaSemana ?? 2)
        _hora = State(initialValue: Calendar.current.date(bySettingHour: original?.hora ?? 18,
                                                          minute: original?.minuto ?? 0, second: 0, of: .now) ?? .now)
        _duracion = State(initialValue: original?.duracionMin ?? 45)
        _grupo = State(initialValue: original?.grupo ?? .completo)
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Día", selection: $diaSemana) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) {
                        Text(modelo.calendario.weekdaySymbols[$0 - 1].capitalized)
                    }
                }
                DatePicker("Hora", selection: $hora, displayedComponents: .hourAndMinute)
                Stepper("\(duracion) min", value: $duracion, in: 10...180, step: 5)
                Picker("Grupo", selection: $grupo) {
                    ForEach(Grupo.allCases, id: \.self) { Label($0.texto, systemImage: $0.simbolo) }
                }
                if let original {
                    Button("Borrar día", role: .destructive) {
                        modelo.cambiar { $0.rutina.removeAll { $0.id == original.id } }
                        cerrar()
                    }
                }
            }
            .navigationTitle(original == nil ? "Nuevo día" : "Editar día")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        let c = modelo.calendario.dateComponents([.hour, .minute], from: hora)
                        var plan = DiaEntreno(diaSemana: diaSemana, hora: c.hour ?? 18, minuto: c.minute ?? 0,
                                              duracionMin: duracion, grupo: grupo)
                        if let original { plan.id = original.id }
                        modelo.guardar(dia: plan)
                        cerrar()
                    }
                }
            }
        }
    }
}

private struct BloqueoView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State private var desde = Date.now
    @State private var hasta = Date.now
    @State private var soloRecortar = false
    @State private var minutos = 20

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Desde", selection: $desde, displayedComponents: .date)
                DatePicker("Hasta", selection: $hasta, in: desde..., displayedComponents: .date)
                Toggle("Puedo, pero menos tiempo", isOn: $soloRecortar)
                if soloRecortar {
                    Stepper("Máximo \(minutos) min", value: $minutos, in: 10...120, step: 5)
                }
            }
            .navigationTitle("Bloqueo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        modelo.cambiar {
                            $0.bloqueos.append(Bloqueo(desde: desde, hasta: max(desde, hasta),
                                                       maxMinutos: soloRecortar ? minutos : nil))
                        }
                        cerrar()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
