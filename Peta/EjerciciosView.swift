import Charts
import PetaCore
import SwiftUI

extension Patron {
    var color: Color {
        switch self {
        case .sentadilla, .zancada, .bisagra: Tema.naranja
        case .empujeHorizontal, .empujeVertical: Tema.coral
        case .tironHorizontal, .tironVertical: Tema.morado
        case .biceps, .triceps, .hombroLateral, .posterior: Tema.azul
        case .gemelos: Tema.naranja
        case .core: Tema.menta
        case .cardio: Tema.ambar
        }
    }
}

private enum Filtro: String, CaseIterable {
    case todos = "Todos", pierna = "Pierna", empuje = "Empuje", tiron = "Tirón", brazos = "Brazos", core = "Core", cardio = "Cardio"

    func incluye(_ patron: Patron) -> Bool {
        switch self {
        case .todos: true
        case .pierna: [.sentadilla, .zancada, .bisagra, .gemelos].contains(patron)
        case .empuje: [.empujeHorizontal, .empujeVertical, .hombroLateral].contains(patron)
        case .tiron: [.tironHorizontal, .tironVertical, .posterior].contains(patron)
        case .brazos: [.biceps, .triceps].contains(patron)
        case .core: patron == .core
        case .cardio: patron == .cardio
        }
    }
}

struct CatalogoView: View {
    @Environment(Modelo.self) private var modelo
    let abrir: (String) -> Void
    @State private var filtro = Filtro.todos

    var body: some View {
        let inventario = modelo.estado[inventario: modelo.estado.lugar]
        ScrollView {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(Filtro.allCases, id: \.self) { opcion in
                        Chip(texto: opcion.rawValue, elegido: filtro == opcion) { filtro = opcion }
                    }
                }
                .padding(.horizontal)
            }
            .scrollIndicators(.hidden)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(Catalogo.todos.filter { filtro.incluye($0.patron) }) { ejercicio in
                    Button {
                        abrir(ejercicio.id)
                    } label: {
                        VStack(spacing: 8) {
                            Muneco(ejercicioId: ejercicio.id, animado: true, color: ejercicio.patron.color)
                                .frame(height: 112)
                            Text(ejercicio.nombre).font(.subheadline.bold())
                                .lineLimit(2, reservesSpace: true).multilineTextAlignment(.center)
                            if !ejercicio.disponible(en: inventario) {
                                Label("Falta equipo", systemImage: "lock.fill").font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
        .fondoApp(Tema.morado)
        .navigationTitle("Ejercicios")
    }
}

struct EjercicioView: View {
    @Environment(Modelo.self) private var modelo
    let ejercicioId: String
    @State private var apuntando = false
    @State private var cambiando = false

    var body: some View {
        let ejercicio = Catalogo.ejercicio(ejercicioId)
        let color = ejercicio?.patron.color ?? Tema.menta
        let entrenos = modelo.estado.entrenos.sorted { $0.fecha < $1.fecha }
        let marcas = entrenos.compactMap { entreno -> Punto? in
            Historial.record(ejercicioId, en: [entreno]).map { Punto(fecha: entreno.fecha, valor: $0) }
        }
        ScrollView {
            VStack(spacing: 16) {
                Muneco(ejercicioId: ejercicioId, animado: true, color: color)
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .frame(height: 280)
                    .background(LinearGradient(colors: [color.mix(with: Tema.tinta, by: 0.65), Tema.tinta],
                                               startPoint: .top, endPoint: .bottom),
                                in: .rect(cornerRadius: 30))
                if let guia = Guia.de(ejercicioId) {
                    HStack {
                        ForEach(guia.musculos, id: \.self) { musculo in
                            Text(musculo).font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 6)
                                .background(color.opacity(0.18), in: .capsule)
                                .lineLimit(1).minimumScaleFactor(0.6)
                        }
                    }
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Cómo se hace").font(.headline)
                        ForEach(Array(guia.consejos.enumerated()), id: \.offset) { numero, consejo in
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(numero + 1)").font(.subheadline.bold()).foregroundStyle(Tema.tinta)
                                    .frame(width: 26, height: 26).background(color, in: .circle)
                                Text(consejo)
                            }
                        }
                    }
                    .tarjeta()
                }
                if let ejercicio {
                    nivel(ejercicio, color: color)
                }
                if let ultima = Historial.ultimaVez(ejercicioId, en: entrenos) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Cifra(nombre: "Última vez", valor: "\(ultima.count) × \(ultima.last?.reps ?? 0)",
                                  unidad: ultima.last?.pesoKg.map { "\($0.corto) kg" } ?? "", color: color)
                            if let record = marcas.map(\.valor).max() {
                                Cifra(nombre: "1RM estimado", valor: record.corto, unidad: "kg",
                                      simbolo: "trophy.fill", color: Tema.ambar)
                            }
                        }
                        if marcas.count > 1 {
                            Chart(marcas) { punto in
                                LineMark(x: .value("Día", punto.fecha), y: .value("kg", punto.valor))
                                    .foregroundStyle(color)
                                PointMark(x: .value("Día", punto.fecha), y: .value("kg", punto.valor))
                                    .foregroundStyle(color)
                            }
                            .chartYScale(domain: .automatic(includesZero: false))
                            .frame(height: 140)
                        }
                    }
                    .tarjeta()
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .fondoApp(color)
        .navigationTitle(ejercicio?.nombre ?? "Ejercicio")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $cambiando) { CambiarView(ejercicioId: ejercicioId) }
        .sheet(isPresented: $apuntando) {
            if let ejercicio {
                MarcaView(ejercicio: ejercicio, marca: modelo.estado.condicion?.marcas[ejercicioId])
            }
        }
    }

    private func nivel(_ ejercicio: Ejercicio, color: Color) -> some View {
        let marca = modelo.estado.condicion?.marcas[ejercicio.id]
        return VStack(alignment: .leading, spacing: 12) {
            if ejercicio.carga != .corporal {
                if let marca {
                    let trabajo = Progresion.pesoSugerido(marca, ejercicio: ejercicio,
                                                          inventario: modelo.estado[inventario: modelo.estado.lugar])
                    HStack {
                        Cifra(nombre: "Tu máximo", valor: "\(marca.pesoKg.corto) × \(marca.reps)", unidad: "kg", color: color)
                        Cifra(nombre: "Para trabajar", valor: trabajo.corto, unidad: "kg", simbolo: "scope", color: color)
                    }
                }
                Button(marca == nil ? "¿Cuánto levantas?" : "Actualizar mi máximo", systemImage: "dumbbell.fill") {
                    apuntando = true
                }
                .buttonStyle(.glass)
            }
            Button("Cambiar por otro", systemImage: "arrow.triangle.2.circlepath") { cambiando = true }
                .buttonStyle(.glass)
            Toggle("No puedo hacerlo o me molesta", isOn: Binding(
                get: { modelo.estado.condicion?.excluidos.contains(ejercicio.id) ?? false },
                set: { modelo.excluir(ejercicio.id, $0) }))
                .tint(Tema.coral)
        }
        .tarjeta()
    }
}

struct PlantillaView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    let plantilla: Plantilla
    let abrir: (String) -> Void
    @State private var hora = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
    @State private var duracion: Int
    @State private var confirmando = false
    @State private var aplicada = false

    init(plantilla: Plantilla, abrir: @escaping (String) -> Void) {
        self.plantilla = plantilla
        self.abrir = abrir
        _duracion = State(initialValue: plantilla.minutos)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(plantilla.resumen).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                VStack(spacing: 10) {
                    DatePicker("Hora", selection: $hora, displayedComponents: .hourAndMinute)
                    Stepper("\(duracion) min por sesión", value: $duracion, in: 15...120, step: 5)
                }
                .tarjeta()
                ForEach(Array(plantilla.dias.enumerated()), id: \.offset) { indice, dia in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: dia.grupo.simbolo).foregroundStyle(dia.grupo.color)
                            Text(modelo.calendario.weekdaySymbols[dia.diaSemana - 1].capitalized).font(.headline)
                            Spacer()
                            Text(dia.grupo.texto).font(.subheadline.bold()).foregroundStyle(dia.grupo.color)
                        }
                        FilaMunecos(plan: modelo.plan(dia.grupo, minutos: duracion), color: dia.grupo.color, abrir: abrir)
                    }
                    .tarjeta()
                    .aparecer(indice)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 12)
        }
        .fondoApp(plantilla.dias.first?.grupo.color ?? Tema.menta)
        .navigationTitle(plantilla.nombre)
        .safeAreaInset(edge: .bottom) {
            BotonGrande(texto: aplicada ? "Rutina aplicada" : "Usar esta rutina", simbolo: "checkmark") {
                if modelo.estado.rutina.isEmpty { usar() } else { confirmando = true }
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .confirmationDialog("Se sustituye tu semana actual.", isPresented: $confirmando, titleVisibility: .visible) {
            Button("Sustituir", role: .destructive) { usar() }
        }
        .sensoryFeedback(.success, trigger: aplicada)
    }

    private func usar() {
        let c = modelo.calendario.dateComponents([.hour, .minute], from: hora)
        modelo.aplicar(plantilla, hora: c.hour ?? 18, minuto: c.minute ?? 0, duracion: duracion)
        aplicada = true
        cerrar()
    }
}
