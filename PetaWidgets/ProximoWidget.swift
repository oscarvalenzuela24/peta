import SwiftUI
import WidgetKit

struct Entrada: TimelineEntry {
    let date: Date
    let resumen: Resumen?

    var proximo: Resumen.Proximo? { resumen?.proximos.first { $0.fecha > date } }

    /// Al cambiar de semana el recuento anterior deja de valer.
    var semana: (hechos: Int, total: Int)? {
        guard let resumen, date < resumen.finSemana, resumen.total > 0 else { return nil }
        return (resumen.hechos, resumen.total)
    }
}

struct Proveedor: TimelineProvider {
    func placeholder(in context: Context) -> Entrada { Entrada(date: .now, resumen: nil) }

    func getSnapshot(in context: Context, completion: @escaping (Entrada) -> Void) {
        completion(Entrada(date: .now, resumen: Resumen.leer()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        let resumen = Resumen.leer()
        let cambios = (resumen?.proximos.map(\.fecha) ?? []) + [resumen?.finSemana].compactMap { $0 }
        let fechas = [Date.now] + cambios.filter { $0 > .now }.sorted().prefix(10)
        completion(Timeline(entries: fechas.map { Entrada(date: $0, resumen: resumen) },
                            policy: .after(.now.addingTimeInterval(24 * 3600))))
    }
}

struct ProximoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "proximo", provider: Proveedor()) { entrada in
            ProximoVista(entrada: entrada).containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Próximo entreno")
        .description("Tu siguiente sesión y cómo va la semana.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

struct ProximoVista: View {
    @Environment(\.widgetFamily) private var familia
    let entrada: Entrada

    var body: some View {
        switch familia {
        case .accessoryCircular:
            let semana = entrada.semana
            Gauge(value: Double(semana?.hechos ?? 0), in: 0...Double(semana?.total ?? 1)) {
                Image(systemName: "dumbbell")
            } currentValueLabel: {
                Text("\(semana?.hechos ?? 0)")
            }
            .gaugeStyle(.accessoryCircularCapacity)
        case .systemMedium:
            HStack(alignment: .top) {
                proximo
                Spacer()
                VStack(alignment: .trailing) {
                    if let semana = entrada.semana {
                        Text("\(semana.hechos)/\(semana.total)").font(.title.bold())
                        Text("esta semana").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let peso = entrada.resumen?.pesoKg { Text("\(peso.formatted()) kg").font(.headline) }
                    if let grasa = entrada.resumen?.grasaPct {
                        Text("\(grasa.formatted(.number.precision(.fractionLength(1)))) % grasa").font(.caption)
                    }
                }
            }
        default:
            proximo
        }
    }

    private var proximo: some View {
        VStack(alignment: .leading) {
            if let proximo = entrada.proximo {
                Text(proximo.nombre).font(.headline)
                Text(proximo.fecha, format: .dateTime.weekday().hour().minute()).font(.subheadline)
                Text(proximo.fecha, style: .relative).font(.caption).foregroundStyle(.secondary)
            } else {
                Image(systemName: "dumbbell")
                Text(entrada.resumen == nil ? "Abre Peta" : "Sin entrenos").font(.caption)
            }
        }
    }
}
