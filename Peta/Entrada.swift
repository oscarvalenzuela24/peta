import SwiftUI

/// Lo primero que se ve: se monta una barra, sale el nombre y deja paso a la app.
struct EntradaView<Contenido: View>: View {
    /// `false` para ir directo, por ejemplo con un entreno a medias.
    let animar: Bool
    /// Se queda en el último fotograma, para la captura de la CI.
    var congelada = false
    @ViewBuilder let contenido: () -> Contenido
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var dentro = false

    var body: some View {
        ZStack {
            if dentro || !animar || (sinMovimiento && !congelada) {
                contenido().transition(.opacity)
            } else {
                Presentacion(congelada: congelada, alTerminar: entrar)
                    .transition(.asymmetric(insertion: .identity,
                                            removal: .scale(scale: 1.5).combined(with: .opacity)))
                    .zIndex(1)
            }
        }
    }

    private func entrar() {
        guard !dentro else { return }
        withAnimation(.easeInOut(duration: 0.4)) { dentro = true }
    }
}

private struct Presentacion: View {
    let congelada: Bool
    let alTerminar: () -> Void
    /// 0 nada, 1 barra, 2 a 4 los discos de dentro afuera, 5 el nombre.
    @State private var fase = 0

    private static let discos: [(alto: Double, ancho: Double, color: Color)] = [
        (112, 20, Tema.menta), (84, 17, Tema.azul), (56, 14, Tema.coral),
    ]

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
            RadialGradient(colors: [Tema.menta.opacity(0.38), .clear], center: .center, startRadius: 0, endRadius: 330)
                .scaleEffect(fase >= 5 ? 1.25 : 0.5)
                .opacity(fase >= 1 ? 1 : 0)
            VStack(spacing: 30) {
                barra
                    // Al entrar cada disco, la barra acusa el golpe.
                    .rotationEffect(.degrees(fase == 2 ? -2.5 : fase == 3 ? 2 : 0))
                    .offset(y: fase >= 5 ? -6 : 0)
                VStack(spacing: 4) {
                    Text("Peta")
                        .font(.system(size: 58, weight: .black, design: .rounded))
                        .kerning(fase >= 5 ? 0 : 16)
                    Text("A por otra")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .opacity(fase >= 5 ? 1 : 0)
                .offset(y: fase >= 5 ? 0 : 26)
            }
        }
        .ignoresSafeArea()
        .contentShape(.rect)
        .onTapGesture { if !congelada { alTerminar() } }
        .sensoryFeedback(trigger: fase) { _, nueva in
            (2...4).contains(nueva) ? .impact(weight: .medium) : nueva == 5 ? .success : nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Peta")
        .task {
            for siguiente in 1...5 {
                withAnimation(.spring(duration: 0.36, bounce: 0.38)) { fase = siguiente }
                try? await Task.sleep(for: .milliseconds(siguiente == 5 ? 620 : 150))
                if Task.isCancelled { return }
            }
            if !congelada { alTerminar() }
        }
    }

    private var barra: some View {
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [.gray.opacity(0.65), .gray], startPoint: .top, endPoint: .bottom))
                .frame(width: 270, height: 10)
                .scaleEffect(x: fase >= 1 ? 1 : 0.05)
                .opacity(fase >= 1 ? 1 : 0)
            ForEach(0..<3, id: \.self) { i in
                disco(i, lado: -1)
                disco(i, lado: 1)
            }
        }
        .frame(height: 124)
    }

    private func disco(_ i: Int, lado: Double) -> some View {
        let puesto = fase >= i + 2
        let datos = Self.discos[i]
        return RoundedRectangle(cornerRadius: 6)
            .fill(datos.color.gradient)
            .frame(width: datos.ancho, height: datos.alto)
            .offset(x: lado * (puesto ? 66 + Double(i) * 21 : 280))
            .opacity(puesto ? 1 : 0)
    }
}
