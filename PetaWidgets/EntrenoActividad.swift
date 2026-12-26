import ActivityKit
import PetaCore
import SwiftUI
import WidgetKit

struct EntrenoActividad: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DescansoAttributes.self) { contexto in
            VistaDirecto(estado: vigente(contexto))
                .activityBackgroundTint(Tema.tinta.opacity(0.92))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { contexto in
            let estado = vigente(contexto)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Muneco(ejercicioId: estado.ejercicioId, color: estado.color).frame(width: 46, height: 46)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    cuenta(estado)
                        .font(.title2.bold().monospacedDigit())
                        .foregroundStyle(estado.color)
                        .frame(maxWidth: 72)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(estado.ejercicio).font(.headline).lineLimit(2).multilineTextAlignment(.center)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 6) {
                        Text(estado.detalle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        BarraSeries(hechas: estado.hechas, total: estado.total, color: estado.color)
                        BotonesEntreno(estado: estado)
                    }
                }
            } compactLeading: {
                Muneco(ejercicioId: estado.ejercicioId, color: estado.color).frame(width: 24, height: 24)
            } compactTrailing: {
                if estado.descanso != nil {
                    cuenta(estado).monospacedDigit().foregroundStyle(estado.color).frame(maxWidth: 44)
                } else {
                    Text("\(estado.hechas)/\(estado.total)").monospacedDigit().foregroundStyle(estado.color)
                }
            } minimal: {
                Anillo(progreso: Double(estado.hechas) / Double(max(estado.total, 1)), color: estado.color, grosor: 3)
            }
            .keylineTint(estado.color)
        }
    }

    /// Pasado el fin del descanso el sistema marca el contenido como viejo: se quita la cuenta atrás.
    private func vigente(_ contexto: ActivityViewContext<DescansoAttributes>) -> DescansoAttributes.ContentState {
        var estado = contexto.state
        if contexto.isStale {
            estado.inicioDescanso = nil
            estado.finDescanso = nil
        }
        return estado
    }

    @ViewBuilder private func cuenta(_ estado: DescansoAttributes.ContentState) -> some View {
        if let descanso = estado.descanso {
            Text(timerInterval: descanso, countsDown: true).multilineTextAlignment(.trailing)
        } else {
            Text(estado.inicioEntreno, style: .timer).multilineTextAlignment(.trailing)
        }
    }
}
