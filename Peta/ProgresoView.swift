import Charts
import PetaCore
import SwiftUI

private enum Seccion: String, CaseIterable {
    case cuerpo = "Cuerpo", fuerza = "Fuerza"
}

struct ProgresoView: View {
    @Environment(Modelo.self) private var modelo
    @State private var seccion = Seccion.cuerpo

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    TarjetaRevision(consejos: modelo.consejos)
                    Picker("Sección", selection: $seccion.animation()) {
                        ForEach(Seccion.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    if seccion == .cuerpo {
                        if let analisis = Ajustador.analizar(modelo.estado, hoy: .now, calendario: modelo.calendario) {
                            TarjetaTendencias(analisis: analisis)
                        }
                        if let ajuste = modelo.estado.ajusteVigente.texto {
                            Label("Tu rutina lleva \(ajuste) por tus pesajes.", systemImage: "slider.horizontal.3")
                                .font(.subheadline)
                                .tarjeta()
                        }
                        CuerpoView()
                    } else {
                        TarjetaMusculos()
                        FuerzaView()
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .fondoApp(seccion == .cuerpo ? Tema.menta : Tema.morado)
            .navigationTitle("Progreso")
            .navigationDestination(for: String.self) { EjercicioView(ejercicioId: $0) }
            .toolbar {
                Button("Registrar pesada", systemImage: "plus") { modelo.apuntandoPeso = true }
            }
            .onAppear {
                if modelo.demo == "fuerza" { seccion = .fuerza }
            }
        }
    }
}

private enum Periodo: String, CaseIterable {
    case mes = "1 mes", trimestre = "3 meses", todo = "Todo"

    var dias: Double? {
        switch self {
        case .mes: 30
        case .trimestre: 91
        case .todo: nil
        }
    }
}

private struct CuerpoView: View {
    @Environment(Modelo.self) private var modelo
    /// `nil` es el peso.
    @State private var indicador: Indicador?
    @State private var periodo = Periodo.trimestre
    @State private var seleccion: Date?
    @State private var editando: Pesada?

    private func serie(_ indicador: Indicador?) -> [Punto] {
        indicador.map { Tendencia.serie($0, modelo.pesadas) }
            ?? modelo.pesadas.map { Punto(fecha: $0.fecha, valor: $0.pesoKg) }
    }

    var body: some View {
        let pesadas = modelo.pesadas
        if pesadas.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "scalemass.fill").font(.system(size: 52)).foregroundStyle(Tema.menta)
                Text("Sin pesadas").font(.title3.bold())
                Text("Apunta los datos de tu báscula y aquí verás cómo cambian.")
                    .foregroundStyle(.secondary).multilineTextAlignment(.center)
                BotonGrande(texto: "Registrar pesada", simbolo: "plus") { modelo.apuntandoPeso = true }
            }
            .frame(maxWidth: .infinity)
            .tarjeta()
        } else {
            grafica.aparecer(0)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())], spacing: 12) {
                tarjeta(nil)
                ForEach(Indicador.allCases) { otro in
                    if !serie(otro).isEmpty { tarjeta(otro) }
                }
            }
            Titulo("Historial")
            ForEach(pesadas.reversed()) { pesada in
                Button {
                    editando = pesada
                } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text(pesada.fecha.formatted(.dateTime.weekday(.abbreviated).day().month())).font(.headline)
                            Text(detalle(pesada)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text("\(pesada.pesoKg.corto) kg").font(.system(.title3, design: .rounded, weight: .bold))
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .tarjeta()
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Borrar", systemImage: "trash", role: .destructive) {
                        withAnimation { modelo.borrar(pesada: pesada.id) }
                    }
                }
            }
            .sheet(item: $editando) { PesadaView(original: $0, anterior: nil) }
        }
    }

    private var grafica: some View {
        let desde = periodo.dias.map { Date.now.addingTimeInterval(-$0 * 86_400) } ?? .distantPast
        let puntos = serie(indicador).filter { $0.fecha >= desde }
        let media = indicador == nil
            ? Tendencia.mediaMovil(modelo.pesadas, calendario: modelo.calendario).filter { $0.fecha >= desde }
            : []
        let marcado = seleccion.flatMap { fecha in
            puntos.min { abs($0.fecha.timeIntervalSince(fecha)) < abs($1.fecha.timeIntervalSince(fecha)) }
        }
        let valores = puntos.map(\.valor)
        let margen = max(((valores.max() ?? 0) - (valores.min() ?? 0)) * 0.15, 0.5)
        let suelo = (valores.min() ?? 0) - margen
        let techo = (valores.max() ?? 1) + margen
        let unidad = indicador?.unidad ?? "kg"
        let visible = marcado ?? puntos.last
        return VStack(alignment: .leading, spacing: 12) {
            Text(indicador?.nombre ?? "Peso").font(.headline)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(visible?.valor.corto ?? "–").font(.system(size: 40, weight: .heavy, design: .rounded))
                    .contentTransition(.numericText())
                Text(unidad).font(.headline).foregroundStyle(.secondary)
                Spacer()
                if let visible {
                    Text(visible.fecha.formatted(.dateTime.day().month(.wide))).font(.caption.bold())
                        .foregroundStyle(.secondary)
                }
            }
            Chart {
                ForEach(puntos) { punto in
                    AreaMark(x: .value("Día", punto.fecha), yStart: .value("Base", suelo),
                             yEnd: .value(unidad, punto.valor))
                        .foregroundStyle(LinearGradient(colors: [Tema.menta.opacity(0.35), Tema.menta.opacity(0.02)],
                                                        startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                    LineMark(x: .value("Día", punto.fecha), y: .value(unidad, punto.valor),
                             series: .value("Serie", "dato"))
                        .foregroundStyle(Tema.menta)
                        .lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(.monotone)
                    PointMark(x: .value("Día", punto.fecha), y: .value(unidad, punto.valor))
                        .foregroundStyle(Tema.menta)
                        .symbolSize(30)
                }
                ForEach(Array(media.enumerated()), id: \.offset) { _, punto in
                    LineMark(x: .value("Día", punto.fecha), y: .value("Media", punto.pesoKg),
                             series: .value("Serie", "media"))
                        .foregroundStyle(Tema.ambar)
                        .lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                        .interpolationMethod(.monotone)
                }
                if let marcado {
                    RuleMark(x: .value("Día", marcado.fecha)).foregroundStyle(.secondary)
                }
            }
            .chartYScale(domain: suelo...techo)
            .chartXSelection(value: $seleccion)
            .frame(height: 210)
            if indicador == nil {
                Label("Media de 7 días", systemImage: "minus").font(.caption2.bold()).foregroundStyle(Tema.ambar)
            }
            Picker("Periodo", selection: $periodo.animation()) {
                ForEach(Periodo.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
        }
        .tarjeta()
        .sensoryFeedback(.selection, trigger: marcado?.fecha)
    }

    private func tarjeta(_ otro: Indicador?) -> some View {
        let puntos = serie(otro)
        let cambio = puntos.count > 1 ? puntos[puntos.count - 1].valor - puntos[puntos.count - 2].valor : 0
        let mejorBajar = otro?.mejorBajar ?? (modelo.estado.perfil?.objetivo != .ganarMusculo)
        let bien = cambio == 0 || (cambio < 0) == mejorBajar
        return Button {
            withAnimation(.snappy) { indicador = otro }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text(otro?.nombre ?? "Peso").font(.caption.bold()).foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.7)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(puntos.last?.valor.corto ?? "–").font(.system(.title2, design: .rounded, weight: .bold))
                    Text(otro?.unidad ?? "kg").font(.caption2.bold()).foregroundStyle(.secondary)
                }
                Chispa(valores: puntos.suffix(12).map(\.valor))
                    .stroke(Tema.menta, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(height: 24)
                Label(cambio == 0 ? "igual" : abs(cambio).corto,
                      systemImage: cambio == 0 ? "equal" : cambio < 0 ? "arrow.down" : "arrow.up")
                    .font(.caption2.bold())
                    .foregroundStyle(bien ? Tema.menta : Tema.coral)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Tema.menta, lineWidth: indicador == otro ? 2 : 0))
        }
        .buttonStyle(.plain)
    }

    private func detalle(_ pesada: Pesada) -> String {
        let datos = Indicador.allCases.compactMap { indicador in
            pesada[keyPath: indicador.campo].map { "\(indicador.nombre) \($0.corto) \(indicador.unidad)" }
        }
        return datos.isEmpty ? "Solo peso" : datos.joined(separator: " · ")
    }
}

/// Series de la semana por músculo, frente a las que convienen.
private struct TarjetaMusculos: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let hechas = VolumenMuscular.semana(modelo.estado.entrenos, hoy: .now)
        let meta = VolumenMuscular.meta(modelo.objetivo)
        VStack(alignment: .leading, spacing: 10) {
            Text("Series por músculo").font(.headline)
            Text("Últimos 7 días · lo ideal son de \(Int(meta.lowerBound)) a \(Int(meta.upperBound))")
                .font(.caption).foregroundStyle(.secondary)
            ForEach(Musculo.allCases, id: \.self) { musculo in
                let series = hechas[musculo] ?? 0
                HStack(spacing: 10) {
                    Text(musculo.texto).font(.caption).frame(width: 82, alignment: .leading)
                    ProgressView(value: min(series, meta.upperBound), total: meta.upperBound)
                        .tint(series >= meta.lowerBound ? Tema.menta : Tema.ambar)
                    Text(series.formatted(.number.precision(.fractionLength(0))))
                        .font(.caption.bold().monospacedDigit()).frame(width: 24, alignment: .trailing)
                }
            }
        }
        .tarjeta()
    }
}

private struct FuerzaView: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let entrenos = modelo.estado.entrenos.sorted { $0.fecha > $1.fecha }
        let semanas = Estadisticas.porSemana(entrenos, cuantas: 8, hoy: .now, calendario: modelo.calendario)
        let records = Catalogo.todos.compactMap { ejercicio in
            Historial.record(ejercicio.id, en: entrenos).map { (ejercicio: ejercicio, kg: $0) }
        }
        HStack {
            Cifra(nombre: "Entrenos", valor: "\(entrenos.count)", simbolo: "checkmark.circle.fill")
            Cifra(nombre: "Racha", valor: "\(modelo.racha)", unidad: "sem", simbolo: "flame.fill", color: Tema.naranja)
            Cifra(nombre: "Series", valor: "\(entrenos.reduce(0) { $0 + Estadisticas.series($1) })",
                  simbolo: "repeat", color: Tema.morado)
        }
        .tarjeta()
        .aparecer(0)
        VStack(alignment: .leading, spacing: 12) {
            Text("Kilos movidos por semana").font(.headline)
            if semanas.allSatisfy({ $0.kg == 0 }) {
                Text("Cuando apuntes series con peso, aquí verás cuánto mueves cada semana.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else {
                Chart(semanas) { semana in
                    BarMark(x: .value("Semana", semana.inicio, unit: .weekOfYear), y: .value("kg", semana.kg))
                        .foregroundStyle(Tema.morado.gradient)
                        .cornerRadius(6)
                }
                .frame(height: 180)
            }
        }
        .tarjeta()
        .aparecer(1)
        if !records.isEmpty {
            Titulo("Récords (1RM estimado)")
            ForEach(records, id: \.ejercicio.id) { record in
                NavigationLink(value: record.ejercicio.id) {
                    HStack(spacing: 12) {
                        Muneco(ejercicioId: record.ejercicio.id, color: Tema.ambar).frame(width: 46, height: 46)
                        Text(record.ejercicio.nombre).font(.subheadline.bold()).multilineTextAlignment(.leading)
                        Spacer()
                        Text("\(record.kg.corto) kg").font(.system(.title3, design: .rounded, weight: .bold))
                        Image(systemName: "trophy.fill").foregroundStyle(Tema.ambar)
                    }
                    .tarjeta()
                }
                .buttonStyle(.plain)
            }
        }
        if !entrenos.isEmpty {
            Titulo("Entrenos")
            ForEach(entrenos.prefix(30)) { entreno in
                NavigationLink { EntrenoView(id: entreno.id) } label: {
                HStack(spacing: 14) {
                    Image(systemName: entreno.grupo.simbolo)
                        .foregroundStyle(entreno.grupo.color)
                        .frame(width: 42, height: 42)
                        .background(entreno.grupo.color.opacity(0.16), in: .circle)
                    VStack(alignment: .leading) {
                        Text(entreno.grupo.texto).font(.headline)
                        Text(entreno.fecha.formatted(.dateTime.weekday(.abbreviated).day().month()))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(Estadisticas.series(entreno)) series\n\(Estadisticas.volumen(entreno).corto) kg")
                        .font(.caption.bold()).multilineTextAlignment(.trailing).foregroundStyle(.secondary)
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
                .tarjeta()
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Borrar", systemImage: "trash", role: .destructive) {
                        withAnimation { modelo.cambiar { $0.entrenos.removeAll { $0.id == entreno.id } } }
                    }
                }
            }
        }
    }
}
