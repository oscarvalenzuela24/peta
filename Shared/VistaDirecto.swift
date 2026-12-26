import AppIntents
import PetaCore
import SwiftUI

extension DescansoAttributes.ContentState {
    var color: Color { Grupo(rawValue: grupo)?.color ?? Tema.menta }

    var descanso: ClosedRange<Date>? {
        guard let inicioDescanso, let finDescanso, inicioDescanso < finDescanso else { return nil }
        return inicioDescanso...finDescanso
    }
}

/// Un tramo por serie del entreno.
struct BarraSeries: View {
    let hechas: Int
    let total: Int
    var color: Color = Tema.menta

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Capsule().fill(i < hechas ? color : Color.white.opacity(0.18))
            }
        }
        .frame(height: 5)
    }
}

struct BotonesEntreno: View {
    let estado: DescansoAttributes.ContentState

    var body: some View {
        if !estado.terminado {
            HStack(spacing: 8) {
                Button(intent: SerieHechaIntent()) {
                    Label("Serie hecha", systemImage: "checkmark").font(.subheadline.bold()).frame(maxWidth: .infinity)
                }
                .tint(estado.color)
                if estado.descanso != nil {
                    Button(intent: MasDescansoIntent()) { Text("+15 s").font(.subheadline.bold()) }
                        .tint(.gray)
                    Button(intent: SaltarDescansoIntent()) { Image(systemName: "forward.fill") }
                        .tint(.gray)
                }
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
    }
}

/// La Live Activity en la pantalla bloqueada.
struct VistaDirecto: View {
    let estado: DescansoAttributes.ContentState

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Muneco(ejercicioId: estado.ejercicioId, color: estado.color)
                    .frame(width: 50, height: 50)
                    .background(estado.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 2) {
                    Text(estado.ejercicio).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    Text(estado.detalle).font(.subheadline).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 2) {
                    if let descanso = estado.descanso {
                        Text(timerInterval: descanso, countsDown: true)
                            .font(.title.bold().monospacedDigit())
                            .foregroundStyle(estado.color)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 76)
                        Text("descanso").font(.caption2).foregroundStyle(.white.opacity(0.6))
                    } else {
                        Text(estado.inicioEntreno, style: .timer)
                            .font(.title3.bold().monospacedDigit())
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 76)
                        Text("entrenando").font(.caption2).foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            if let descanso = estado.descanso {
                ProgressView(timerInterval: descanso, countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(estado.color)
            }
            BarraSeries(hechas: estado.hechas, total: estado.total, color: estado.color)
            BotonesEntreno(estado: estado)
        }
        .foregroundStyle(.white)
        .padding(12)
    }
}
