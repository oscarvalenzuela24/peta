import PetaCore
import SwiftUI

struct EntrenarView: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        NavigationStack {
            Group {
                if let curso = modelo.estado.enCurso {
                    EnCursoView(curso: curso)
                } else {
                    PrepararView()
                }
            }
            .navigationDestination(for: String.self) { EjercicioView(ejercicioId: $0) }
        }
    }
}

private func descripcion(_ paso: EjercicioPlan) -> String {
    let medida = Catalogo.ejercicio(paso.ejercicioId)?.medida.texto ?? ""
    let rango = paso.repsMin == paso.repsMax ? "\(paso.repsMin)" : "\(paso.repsMin)–\(paso.repsMax)"
    let peso = paso.pesoKg.map { " · \($0.corto) kg" } ?? ""
    return "\(paso.series) × \(rango) \(medida)\(peso)"
}

private func textoRefuerzo(_ paso: EjercicioPlan) -> String? {
    paso.refuerza.flatMap { Musculo(rawValue: $0) }.map { "Refuerzo: \($0.texto.lowercased()), lo más atrasado" }
}

private struct PrepararView: View {
    @Environment(Modelo.self) private var modelo
    @State private var grupo = Grupo.completo
    @State private var minutos = 45
    @State private var cambiando: Pendiente?

    var body: some View {
        let plan = modelo.plan(grupo, minutos: minutos)
        ScrollView {
            VStack(spacing: 14) {
                Picker("Lugar", selection: Binding(get: { modelo.estado.lugar },
                                                   set: { nuevo in modelo.cambiar { $0.lugar = nuevo } })) {
                    ForEach(Lugar.allCases, id: \.self) { Text($0.texto) }
                }
                .pickerStyle(.segmented)
                chips {
                    ForEach(Grupo.allCases, id: \.self) { opcion in
                        Chip(texto: opcion.texto, simbolo: opcion.simbolo, elegido: grupo == opcion, color: opcion.color) {
                            grupo = opcion
                        }
                    }
                }
                chips {
                    ForEach([20, 30, 45, 60, 75, 90], id: \.self) { opcion in
                        Chip(texto: "\(opcion) min", elegido: minutos == opcion, color: grupo.color) { minutos = opcion }
                    }
                }
                Titulo("\(plan.count) ejercicios · \(plan.reduce(0) { $0 + $1.series }) series")
                if let motivo = modelo.motivoSuave {
                    Label(motivo, systemImage: "leaf.fill")
                        .font(.caption.bold()).foregroundStyle(Tema.menta)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .tarjeta()
                }
                if let descarga = modelo.descarga, !descarga.activa {
                    Label(descarga.motivo, systemImage: "chart.line.uptrend.xyaxis")
                        .font(.caption.bold()).foregroundStyle(Tema.menta)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .tarjeta()
                }
                if let ajuste = modelo.estado.ajusteVigente.texto {
                    Label("Por tus pesajes: \(ajuste)", systemImage: "scalemass.fill")
                        .font(.caption.bold()).foregroundStyle(Tema.menta)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .tarjeta()
                }
                if modelo.faltanDiscos {
                    NavigationLink { EquipoView(lugar: modelo.estado.lugar) } label: {
                        Label("¿Cuántos discos tienes? Apúntalos y solo te propondré pesos que puedas montar.",
                              systemImage: "circle.circle")
                            .font(.subheadline.bold()).multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .tarjeta()
                    }
                    .buttonStyle(.plain)
                }
                Toggle(isOn: Binding(get: { modelo.estado.parejas },
                                     set: { activar in modelo.cambiar { $0.parejas = activar } })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label("Ejercicios en pareja", systemImage: "arrow.left.arrow.right").font(.subheadline.bold())
                        Text("Alterna los pequeños para acabar antes").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .tint(grupo.color)
                .tarjeta()
                TarjetaCalentamiento(grupo: grupo)
                ForEach(Array(plan.enumerated()), id: \.element.ejercicioId) { indice, paso in
                    HStack(spacing: 6) {
                    NavigationLink(value: paso.ejercicioId) {
                        HStack(spacing: 14) {
                            Muneco(ejercicioId: paso.ejercicioId, color: grupo.color)
                                .frame(width: 68, height: 68)
                                .background(grupo.color.opacity(0.14), in: .rect(cornerRadius: 16))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Catalogo.ejercicio(paso.ejercicioId)?.nombre ?? paso.ejercicioId).font(.headline)
                                Text(descripcion(paso)).font(.subheadline).foregroundStyle(.secondary)
                                if let refuerzo = textoRefuerzo(paso) {
                                    Label(refuerzo, systemImage: "plus.circle.fill")
                                        .font(.caption.bold()).foregroundStyle(Tema.menta)
                                }
                                if let pareja = paso.pareja {
                                    Label("Pareja \(pareja)", systemImage: "arrow.left.arrow.right")
                                        .font(.caption.bold()).foregroundStyle(Tema.azul)
                                }
                                if let motivo = paso.motivo {
                                    Text(motivo).font(.caption.bold()).foregroundStyle(grupo.color)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            Spacer(minLength: 0)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    Button("Cambiar ejercicio", systemImage: "arrow.triangle.2.circlepath") {
                        cambiando = Pendiente(id: paso.ejercicioId)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    }
                    .tarjeta()
                    .id("\(grupo.rawValue)-\(paso.ejercicioId)")
                    .aparecer(indice)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 16)
        }
        .fondoApp(grupo.color)
        .navigationTitle("Entrenar")
        .safeAreaInset(edge: .bottom) {
            BotonGrande(texto: "Empezar", color: grupo.color) { modelo.empezar(grupo: grupo, minutos: minutos) }
                .padding(.horizontal)
                .padding(.bottom, 8)
                .disabled(plan.isEmpty)
        }
        .sheet(item: $cambiando) { CambiarView(ejercicioId: $0.id) }
        .onAppear(perform: cargar)
        .onChange(of: modelo.grupoElegido) { cargar() }
    }

    /// Lo pedido desde otra pantalla o, si no, lo que toca hoy.
    private func cargar() {
        if let pedido = modelo.grupoElegido {
            grupo = pedido
            minutos = modelo.minutosElegidos ?? minutos
            modelo.grupoElegido = nil
        } else if let hoy = modelo.pendientes.first(where: { $0.inicio.map(modelo.calendario.isDateInToday) ?? false }) {
            grupo = hoy.plan.grupo
            minutos = hoy.duracionMin
        }
    }

    private func chips(@ViewBuilder _ contenido: () -> some View) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8, content: contenido)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

private struct EnCursoView: View {
    @Environment(Modelo.self) private var modelo
    let curso: EnCurso
    @State private var elegido: Int?
    @State private var record: String?
    @State private var records = 0
    @State private var descartando = false
    @State private var totalDescanso = 60.0
    @State private var cambiando: Pendiente?
    @State private var corrigiendo: SerieElegida?
    @State private var descansos = 0

    var body: some View {
        let activo = elegido ?? curso.actual
        let hechas = curso.hechas.reduce(0) { $0 + $1.count }
        let total = curso.plan.reduce(0) { $0 + $1.series }
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 8) {
                    BarraSeries(hechas: hechas, total: total, color: curso.grupo.color)
                        .padding(3)
                        .background(Tema.tinta.opacity(0.85), in: .capsule)
                    HStack {
                        Text("\(hechas) de \(total) series")
                        Spacer()
                        Text(curso.inicio, style: .timer).monospacedDigit().multilineTextAlignment(.trailing)
                    }
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                }
                if modelo.pulsometro.activo {
                    pulso
                }
                if hechas == 0 {
                    TarjetaCalentamiento(grupo: curso.grupo)
                }
                if let record {
                    Label(record, systemImage: "trophy.fill")
                        .font(.headline)
                        .foregroundStyle(Tema.ambar)
                        .tarjeta()
                        .transition(.scale.combined(with: .opacity))
                }
                if let indice = activo, curso.plan.indices.contains(indice) {
                    actual(indice)
                        .id(indice)
                        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                removal: .opacity))
                } else {
                    VStack(spacing: 12) {
                        Muneco(ejercicioId: "jumping-jacks", animado: true, color: curso.grupo.color).frame(height: 150)
                        Text("¡Entreno completo!").font(.title2.bold())
                        BotonGrande(texto: "Terminar", simbolo: "flag.checkered", color: curso.grupo.color) {
                            modelo.terminar()
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .tarjeta()
                }
                Titulo("Plan")
                ForEach(curso.plan.indices, id: \.self) { fila($0, activo: activo) }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
            .animation(.spring(duration: 0.4), value: activo)
            .animation(.spring(duration: 0.4), value: curso.finDescanso)
            .animation(.spring(duration: 0.4), value: record)
        }
        .fondoApp(curso.grupo.color)
        .navigationTitle(curso.grupo.texto)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if let fin = curso.finDescanso, fin > .now {
                descanso(fin)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.4), value: curso.finDescanso)
        .toolbar {
            if !modelo.pulsometro.activo {
                Button("Ver pulso", systemImage: "heart") { modelo.pulsometro.conectar() }
            }
            Menu("Opciones", systemImage: "ellipsis") {
                Button("Terminar ya", systemImage: "flag.checkered") { modelo.terminar() }
                Button("Descartar", systemImage: "trash", role: .destructive) { descartando = true }
            }
        }
        .sheet(item: $cambiando) { CambiarView(ejercicioId: $0.id) }
        .sheet(item: $corrigiendo) { elegida in
            if curso.hechas.indices.contains(elegida.ejercicio),
               curso.hechas[elegida.ejercicio].indices.contains(elegida.numero) {
                CorregirSerieView(numero: elegida.numero, serie: curso.hechas[elegida.ejercicio][elegida.numero],
                                  ejercicio: Catalogo.ejercicio(curso.plan[elegida.ejercicio].ejercicioId),
                                  inventario: modelo.estado[inventario: curso.lugar], color: curso.grupo.color) { nueva in
                    record = nil
                    modelo.cambiar { $0.enCurso?.corregir(elegida.ejercicio, serie: elegida.numero, por: nueva) }
                }
            }
        }
        // Cerrar la hoja sin contestar cuenta como «justo».
        .sheet(item: Binding(get: { curso.sinValorar.map(Pendiente.init) }, set: { nuevo in
            if nuevo == nil, let id = modelo.estado.enCurso?.sinValorar { modelo.valorar(id, .justo) }
        })) { pendiente in
            ValoracionView(ejercicioId: pendiente.id, color: curso.grupo.color) { modelo.valorar(pendiente.id, $0) }
        }
        .confirmationDialog("¿Descartar este entreno?", isPresented: $descartando, titleVisibility: .visible) {
            Button("Descartar", role: .destructive) { modelo.descartar() }
        }
        .overlay {
            if records > 0 { Confeti().id(records) }
        }
        .sensoryFeedback(.success, trigger: records)
        .sensoryFeedback(.impact(weight: .heavy), trigger: hechas)
        .sensoryFeedback(.start, trigger: descansos)
        // Al acabar el descanso hay que redibujar para quitar la cuenta atrás.
        .task(id: curso.finDescanso) {
            guard let fin = curso.finDescanso, fin > .now else { return }
            totalDescanso = max(fin.timeIntervalSinceNow, 1)
            try? await Task.sleep(for: .seconds(max(fin.timeIntervalSinceNow, 0)))
            guard !Task.isCancelled else { return }
            descansos += 1
            // Guardar borra el aviso pendiente: se espera a que haya salido.
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { modelo.saltarDescanso() }
        }
    }

    private var pulso: some View {
        HStack(spacing: 12) {
            Image(systemName: "heart.fill").foregroundStyle(Tema.coral).symbolEffect(.pulse)
            if let valor = modelo.pulsometro.pulso {
                let zona = ZonaPulso.de(valor, edad: modelo.edad)
                Text("\(valor) ppm").font(.system(.title2, design: .rounded, weight: .bold).monospacedDigit())
                    .contentTransition(.numericText())
                Spacer()
                Text("Zona \(zona.zona) · \(zona.nombre)").font(.caption.bold()).foregroundStyle(.secondary)
            } else {
                Text(modelo.pulsometro.texto).font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .tarjeta()
    }

    private func descanso(_ fin: Date) -> some View {
        HStack(spacing: 14) {
            ZStack {
                TimelineView(.animation(minimumInterval: 0.1)) { contexto in
                    Anillo(progreso: fin.timeIntervalSince(contexto.date) / totalDescanso,
                           color: curso.grupo.color, grosor: 7)
                }
                Text(timerInterval: min(Date.now, fin)...fin, countsDown: true)
                    .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .frame(width: 50)
            }
            .frame(width: 68, height: 68)
            Text(cambiaDeEjercicio ? "Cambia de ejercicio" : "Descansa").font(.headline)
                .minimumScaleFactor(0.7)
            Spacer()
            Button("+15 s") { modelo.masDescanso() }.buttonStyle(.glass)
            Button("Saltar") { modelo.saltarDescanso() }.buttonStyle(.glassProminent)
        }
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 26))
    }

    /// En pareja, entre un ejercicio y el otro.
    private var cambiaDeEjercicio: Bool {
        guard let actual = curso.actual, let otro = curso.companero(actual) else { return false }
        return curso.hechas[actual].count < curso.hechas[otro].count
    }

    /// El primer ejercicio grande con peso: el que pide series de subida.
    private var primeroPesado: Int? {
        curso.plan.firstIndex { paso in
            Catalogo.ejercicio(paso.ejercicioId).map { $0.carga != .corporal && !$0.patron.esAccesorio } ?? false
        }
    }

    @ViewBuilder private func actual(_ indice: Int) -> some View {
        let paso = curso.plan[indice]
        let ejercicio = Catalogo.ejercicio(paso.ejercicioId)
        let numero = curso.hechas[indice].count
        let sugerida = curso.sugerida(indice, inventario: modelo.estado[inventario: curso.lugar])
        VStack(spacing: 14) {
            NavigationLink(value: paso.ejercicioId) {
                VStack(spacing: 8) {
                    Muneco(ejercicioId: paso.ejercicioId, animado: true, color: curso.grupo.color)
                        .frame(height: 120)
                    HStack {
                        Text(ejercicio?.nombre ?? paso.ejercicioId).font(.title2.bold()).multilineTextAlignment(.center)
                        Image(systemName: "info.circle").foregroundStyle(.secondary)
                    }
                    Text(numero < paso.series ? "Serie \(numero + 1) de \(paso.series)" : "Series completas")
                        .font(.subheadline.bold()).foregroundStyle(curso.grupo.color)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            if let refuerzo = textoRefuerzo(paso) {
                Label(refuerzo, systemImage: "plus.circle.fill").font(.caption.bold()).foregroundStyle(Tema.menta)
            }
            if let otro = curso.companero(indice) {
                Label("En pareja con \(Catalogo.ejercicio(curso.plan[otro].ejercicioId)?.nombre.lowercased() ?? "")",
                      systemImage: "arrow.left.arrow.right")
                    .font(.caption.bold()).foregroundStyle(Tema.azul).multilineTextAlignment(.center)
            }
            if let motivo = sugerida.motivo ?? paso.motivo {
                Label(motivo, systemImage: "lightbulb.fill").font(.caption.bold()).foregroundStyle(Tema.ambar)
                    .multilineTextAlignment(.center)
            }
            if let ultima = Historial.ultimaVez(paso.ejercicioId, en: modelo.estado.entrenos) {
                Text("Última vez: \(ultima.map { texto($0, ejercicio) }.joined(separator: " · "))")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if numero == 0, indice == primeroPesado, let trabajo = curso.propuesta(indice).pesoKg, let ejercicio {
                let subida = Calentamiento.aproximacion(
                    trabajo, pesos: modelo.estado[inventario: curso.lugar].pesos(para: ejercicio))
                if !subida.isEmpty {
                    Label("Para calentar, sin apuntar: " + subida.map { "\($0.reps) × \($0.kg.corto) kg" }
                        .joined(separator: " · "), systemImage: "thermometer.sun.fill")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
            if numero > 0 {
                SeriesHechas(series: curso.hechas[indice], ejercicio: ejercicio, color: curso.grupo.color) {
                    corrigiendo = SerieElegida(ejercicio: indice, numero: $0)
                }
            }
            SerieEditor(inicial: sugerida.serie, ejercicio: ejercicio,
                        inventario: modelo.estado[inventario: curso.lugar], color: curso.grupo.color) { serie in
                let esRecord = modelo.marcar(indice, serie: serie)
                record = esRecord ? "¡Récord en \(ejercicio?.nombre ?? "este ejercicio")!" : nil
                if esRecord { records += 1 }
                if numero + 1 >= paso.series || paso.pareja != nil { elegido = nil }
            }
            .id("\(paso.ejercicioId)-\(numero)-\(sugerida.serie.pesoKg ?? 0)-\(sugerida.serie.reps)")
            if numero == 0 {
                Button("No puedo con este, cambiar", systemImage: "arrow.triangle.2.circlepath") {
                    cambiando = Pendiente(id: paso.ejercicioId)
                }
                .font(.caption.bold())
                .buttonStyle(.glass)
            }
        }
        .tarjeta()
    }

    private func fila(_ indice: Int, activo: Int?) -> some View {
        let paso = curso.plan[indice]
        let ejercicio = Catalogo.ejercicio(paso.ejercicioId)
        let hechas = curso.hechas[indice]
        return Button {
            record = nil
            elegido = indice
        } label: {
            HStack(spacing: 12) {
                Muneco(ejercicioId: paso.ejercicioId, color: curso.grupo.color).frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 3) {
                    Text(ejercicio?.nombre ?? paso.ejercicioId).font(.subheadline.bold())
                    Text(hechas.isEmpty ? descripcion(paso) : hechas.map { texto($0, ejercicio) }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer()
                if hechas.count >= paso.series {
                    Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(curso.grupo.color)
                } else {
                    Text("\(hechas.count)/\(paso.series)").font(.subheadline.bold().monospacedDigit())
                }
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .strokeBorder(curso.grupo.color, lineWidth: activo == indice ? 2 : 0))
        }
        .buttonStyle(.plain)
    }

    private func texto(_ serie: SerieHecha, _ ejercicio: Ejercicio?) -> String {
        let peso = serie.pesoKg.map { "\($0.corto) kg × " } ?? ""
        return "\(peso)\(serie.reps) \(ejercicio?.medida.texto ?? "")"
    }
}

private struct Pendiente: Identifiable {
    let id: String
}

private struct ValoracionView: View {
    let ejercicioId: String
    let color: Color
    let elegir: (Sensacion) -> Void

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                Muneco(ejercicioId: ejercicioId, animado: true, color: color).frame(width: 70, height: 70)
                VStack(alignment: .leading) {
                    Text("¿Cómo se sintió?").font(.title3.bold())
                    Text(Catalogo.ejercicio(ejercicioId)?.nombre ?? "").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(Sensacion.allCases, id: \.self) { sensacion in
                    Button {
                        elegir(sensacion)
                    } label: {
                        Text(sensacion.texto).font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                }
            }
        }
        .padding(20)
        .presentationDetents([.height(250)])
    }
}

struct SerieEditor: View {
    let ejercicio: Ejercicio?
    let inventario: Inventario
    let pesos: [Double]
    let color: Color
    let boton: String
    let hecha: (SerieHecha) -> Void
    @State private var peso: Double
    @State private var reps: Int

    init(inicial: SerieHecha, ejercicio: Ejercicio?, inventario: Inventario, color: Color,
         boton: String = "Serie hecha", hecha: @escaping (SerieHecha) -> Void) {
        self.ejercicio = ejercicio
        self.inventario = inventario
        pesos = ejercicio.map { inventario.pesos(para: $0) } ?? []
        self.color = color
        self.boton = boton
        self.hecha = hecha
        _peso = State(initialValue: inicial.pesoKg ?? 0)
        _reps = State(initialValue: inicial.reps)
    }

    private var conPeso: Bool {
        (ejercicio?.carga ?? .corporal) != .corporal
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                if conPeso {
                    contador(peso > 0 ? peso.corto : "–", ejercicio?.carga == .mancuernas ? "kg por mancuerna" : "kg totales",
                             menos: { peso = siguiente(-1) }, mas: { peso = siguiente(1) })
                }
                contador("\(reps)", ejercicio?.medida.texto ?? "", menos: { reps = max(reps - 1, 1) },
                         mas: { reps = min(reps + 1, 300) })
            }
            if let ejercicio, let montaje = inventario.montaje(peso, para: ejercicio) {
                Label(montaje, systemImage: "circle.circle").font(.caption).foregroundStyle(.secondary)
            }
            BotonGrande(texto: boton, simbolo: "checkmark", color: color) {
                hecha(SerieHecha(pesoKg: conPeso && peso > 0 ? peso : nil, reps: reps))
            }
        }
    }

    /// Salta entre los pesos que se pueden montar.
    private func siguiente(_ sentido: Double) -> Double {
        if !pesos.isEmpty {
            let otro = sentido > 0 ? pesos.first { $0 > peso + 0.01 } : pesos.last { $0 < peso - 0.01 }
            return otro ?? peso
        }
        return max(peso + sentido, 0)
    }

    private func contador(_ valor: String, _ unidad: String, menos: @escaping () -> Void,
                          mas: @escaping () -> Void) -> some View {
        VStack(spacing: 6) {
            Text(valor)
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .contentTransition(.numericText())
            Text(unidad).font(.caption.bold()).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            HStack(spacing: 18) {
                Button("Menos", systemImage: "minus") { withAnimation(.snappy) { menos() } }
                Button("Más", systemImage: "plus") { withAnimation(.snappy) { mas() } }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .buttonRepeatBehavior(.enabled)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.12), in: .rect(cornerRadius: 20))
        .sensoryFeedback(.selection, trigger: valor)
    }
}

struct FinEntrenoView: View {
    @Environment(\.dismiss) private var cerrar
    let fin: FinEntreno

    var body: some View {
        let color = fin.entreno.grupo.color
        ZStack {
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 84))
                        .foregroundStyle(color)
                        .symbolEffect(.bounce, options: .repeat(2))
                        .padding(.top, 36)
                    Text("¡Entreno hecho!").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    Text(fin.entreno.grupo.texto).foregroundStyle(.secondary)
                    HStack {
                        Cifra(nombre: "Tiempo", valor: "\(max(Int(fin.duracion / 60), 1))", unidad: "min",
                              simbolo: "clock.fill", color: color)
                        Cifra(nombre: "Series", valor: "\(Estadisticas.series(fin.entreno))",
                              simbolo: "repeat", color: color)
                        Cifra(nombre: "Volumen", valor: Estadisticas.volumen(fin.entreno).corto, unidad: "kg",
                              simbolo: "scalemass.fill", color: color)
                    }
                    .tarjeta()
                    .aparecer(1)
                    if !fin.records.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Récords nuevos").font(.headline)
                            ForEach(fin.records, id: \.self) {
                                Label($0, systemImage: "trophy.fill").foregroundStyle(Tema.ambar)
                            }
                        }
                        .tarjeta()
                        .aparecer(2)
                    }
                }
                .padding(.horizontal)
            }
            Confeti()
        }
        .fondoApp(color)
        .safeAreaInset(edge: .bottom) {
            BotonGrande(texto: "Listo", simbolo: "checkmark", color: color) { cerrar() }.padding()
        }
        .sensoryFeedback(.success, trigger: fin.id)
    }
}

private struct TarjetaCalentamiento: View {
    let grupo: Grupo
    @State private var abierto = false

    var body: some View {
        DisclosureGroup(isExpanded: $abierto) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Calentamiento.de(grupo), id: \.self) { paso in
                    Label(paso, systemImage: "circle.fill").font(.caption)
                }
            }
            .labelStyle(.titleOnly)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        } label: {
            Label("Calienta 5 minutos", systemImage: "flame.fill").font(.subheadline.bold())
        }
        .tint(Tema.ambar)
        .tarjeta()
    }
}
