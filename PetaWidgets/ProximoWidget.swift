import PetaCore
import SwiftUI
import WidgetKit

struct Entrada: TimelineEntry {
    let date: Date
    let resumen: Resumen?

    var proximo: Resumen.Proximo? { resumen?.proximos.first { $0.fecha > date } }

    /// Al cambiar de semana lo hecho la anterior deja de valer.
    var vigente: Resumen? {
        guard var copia = resumen, let lunes = copia.semana.first?.fecha,
              let fin = Calendar.current.date(byAdding: .day, value: 7, to: lunes), date >= fin else { return resumen }
        let semanas = Int(date.timeIntervalSince(lunes) / (7 * 86_400))
        copia.semana = copia.semana.compactMap { dia in
            guard let fecha = Calendar.current.date(byAdding: .day, value: 7 * semanas, to: dia.fecha) else { return nil }
            let grupo = copia.proximos.first { Calendar.current.isDate($0.fecha, inSameDayAs: fecha) }?.grupo
            return Resumen.Dia(fecha: fecha, hecho: false, planeado: grupo)
        }
        return copia
    }
}

struct Proveedor: TimelineProvider {
    func placeholder(in context: Context) -> Entrada { Entrada(date: .now, resumen: .ejemplo) }

    func getSnapshot(in context: Context, completion: @escaping (Entrada) -> Void) {
        completion(Entrada(date: .now, resumen: Resumen.leer() ?? (context.isPreview ? .ejemplo : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entrada>) -> Void) {
        let resumen = Resumen.leer()
        // Además de cada sesión, cada medianoche: cambian "hoy", "mañana" y la semana.
        let medianoches = (1...7).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: .now))
        }
        let cambios = (resumen?.proximos.map(\.fecha) ?? []) + medianoches
        let fechas = [Date.now] + cambios.filter { $0 > .now }.sorted().prefix(12)
        completion(Timeline(entries: fechas.map { Entrada(date: $0, resumen: resumen) },
                            policy: .after(.now.addingTimeInterval(24 * 3600))))
    }
}

struct ProximoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "proximo", provider: Proveedor()) { entrada in
            ProximoVista(entrada: entrada)
        }
        .configurationDisplayName("Próximo entreno")
        .description("Tu siguiente sesión, la semana y el peso.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

private struct ProximoVista: View {
    @Environment(\.widgetFamily) private var familia
    let entrada: Entrada

    var body: some View {
        Group {
            switch familia {
            case .accessoryCircular: AccesorioCircular(resumen: entrada.vigente)
            case .accessoryRectangular: AccesorioRectangular(resumen: entrada.vigente, proximo: entrada.proximo)
            case .accessoryInline: AccesorioLinea(proximo: entrada.proximo)
            case .systemMedium: WidgetProximoMediano(resumen: entrada.vigente, proximo: entrada.proximo)
            case .systemLarge: WidgetGrande(resumen: entrada.vigente, ahora: entrada.date)
            default: WidgetProximoPequeno(resumen: entrada.vigente, proximo: entrada.proximo)
            }
        }
        .containerBackground(for: .widget) {
            switch familia {
            case .systemSmall, .systemMedium, .systemLarge: FondoWidget(grupo: entrada.proximo?.grupo)
            default: Color.clear
            }
        }
        .widgetURL(URL(string: "peta://hoy"))
    }
}

struct PesoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "peso", provider: Proveedor()) { entrada in
            WidgetPeso(resumen: entrada.resumen)
                .containerBackground(for: .widget) { FondoWidget(grupo: .completo) }
                .widgetURL(URL(string: "peta://pesada"))
        }
        .configurationDisplayName("Peso")
        .description("Tu peso y su tendencia. Toca para apuntar.")
        .supportedFamilies([.systemSmall])
    }
}

struct SemanaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "semana", provider: Proveedor()) { entrada in
            WidgetSemana(resumen: entrada.vigente)
                .containerBackground(for: .widget) { FondoWidget(grupo: .tiron) }
                .widgetURL(URL(string: "peta://hoy"))
        }
        .configurationDisplayName("Semana")
        .description("Entrenos hechos y tu racha.")
        .supportedFamilies([.systemSmall])
    }
}
