import ActivityKit
import SwiftUI
import WidgetKit

struct EntrenoActividad: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DescansoAttributes.self) { contexto in
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading) {
                        Text(contexto.state.ejercicio).font(.headline)
                        Text(contexto.state.detalle).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    cuenta(contexto.state).font(.title.monospacedDigit())
                }
                boton(contexto.state)
            }
            .padding()
        } dynamicIsland: { contexto in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "dumbbell") }
                DynamicIslandExpandedRegion(.trailing) { cuenta(contexto.state).monospacedDigit() }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(contexto.state.ejercicio).font(.headline)
                    Text(contexto.state.detalle).font(.caption)
                    boton(contexto.state)
                }
            } compactLeading: {
                Image(systemName: "dumbbell")
            } compactTrailing: {
                cuenta(contexto.state).monospacedDigit().frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "dumbbell")
            }
        }
    }

    @ViewBuilder private func cuenta(_ estado: DescansoAttributes.ContentState) -> some View {
        if let fin = estado.finDescanso {
            Text(timerInterval: min(estado.inicio, fin)...fin, countsDown: true).multilineTextAlignment(.trailing)
        }
    }

    @ViewBuilder private func boton(_ estado: DescansoAttributes.ContentState) -> some View {
        if !estado.terminado {
            Button(intent: SerieHechaIntent()) { Label("Serie hecha", systemImage: "checkmark") }
        }
    }
}
