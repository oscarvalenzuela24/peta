import SwiftUI

extension Double {
    /// Con un decimal como mucho.
    var corto: String { formatted(.number.precision(.fractionLength(0...1))) }
}

extension View {
    func tarjeta() -> some View {
        padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 26))
            .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(Color.primary.opacity(0.06)))
    }

    /// Fondo de las pantallas, con un resplandor del color que toque.
    func fondoApp(_ color: Color = Tema.menta) -> some View {
        background {
            ZStack {
                Color(.systemGroupedBackground)
                LinearGradient(colors: [color.opacity(0.24), .clear], startPoint: .top, endPoint: .center)
            }
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.6), value: color)
        }
    }

    /// Entra desde abajo, cada uno un poco después que el anterior.
    func aparecer(_ indice: Int) -> some View {
        modifier(Aparecer(indice: indice))
    }
}

private struct Aparecer: ViewModifier {
    let indice: Int
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible || sinMovimiento ? 0 : 26)
            .scaleEffect(visible || sinMovimiento ? 1 : 0.96)
            .onAppear {
                withAnimation(.spring(duration: 0.55, bounce: 0.25).delay(Double(indice) * 0.07)) { visible = true }
            }
    }
}

struct Titulo: View {
    let texto: String

    init(_ texto: String) { self.texto = texto }

    var body: some View {
        Text(texto).font(.title3.bold()).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
    }
}

/// Un número con su nombre.
struct Cifra: View {
    let nombre: String
    let valor: String
    var unidad = ""
    var simbolo: String?
    var color: Color = Tema.menta

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                if let simbolo { Image(systemName: simbolo).foregroundStyle(color) }
                Text(nombre).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(.caption.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(valor).font(.system(.title2, design: .rounded, weight: .bold)).contentTransition(.numericText())
                Text(unidad).font(.caption.bold()).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct Chip: View {
    let texto: String
    var simbolo: String?
    let elegido: Bool
    var color: Color = Tema.menta
    let accion: () -> Void

    var body: some View {
        Button {
            withAnimation(.snappy) { accion() }
        } label: {
            HStack(spacing: 6) {
                if let simbolo { Image(systemName: simbolo) }
                Text(texto)
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .foregroundStyle(elegido ? Tema.tinta : .primary)
            .background(elegido ? color : Color(.secondarySystemGroupedBackground), in: .capsule)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: elegido)
        .accessibilityAddTraits(elegido ? .isSelected : [])
    }
}

struct BotonGrande: View {
    let texto: String
    var simbolo = "play.fill"
    var color: Color = Tema.menta
    let accion: () -> Void

    var body: some View {
        Button(action: accion) {
            Label(texto, systemImage: simbolo)
                .font(.headline)
                .foregroundStyle(Tema.tinta)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.glassProminent)
        .tint(color)
        .controlSize(.large)
    }
}

/// Lluvia de papelitos durante tres segundos.
struct Confeti: View {
    @State private var inicio = Date.now
    private let colores = [Tema.menta, Tema.azul, Tema.coral, Tema.ambar, Tema.morado, Tema.naranja]

    var body: some View {
        TimelineView(.animation) { contexto in
            let t = contexto.date.timeIntervalSince(inicio)
            Canvas { lienzo, tamaño in
                guard t < 3 else { return }
                for i in 0..<110 {
                    let a = Double((i * 73) % 101) / 101
                    let b = Double((i * 37) % 97) / 97
                    let x = tamaño.width * a + sin(t * 3 + Double(i)) * 22
                    let y = -30 - b * 260 + t * (260 + a * 320)
                    var papel = lienzo
                    papel.translateBy(x: x, y: y)
                    papel.rotate(by: .radians(t * (2 + b * 6) + Double(i)))
                    papel.opacity = min(1, 3 - t)
                    papel.fill(Path(CGRect(x: -4, y: -6, width: 8, height: 12)), with: .color(colores[i % colores.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
