import PetaCore
import SwiftUI

nonisolated enum Tema {
    static let menta = Color(red: 0.16, green: 0.83, blue: 0.62)
    static let azul = Color(red: 0.25, green: 0.56, blue: 1.0)
    static let naranja = Color(red: 1.0, green: 0.55, blue: 0.22)
    static let coral = Color(red: 1.0, green: 0.35, blue: 0.42)
    static let morado = Color(red: 0.58, green: 0.43, blue: 1.0)
    static let ambar = Color(red: 1.0, green: 0.71, blue: 0.20)
    static let tinta = Color(red: 0.06, green: 0.08, blue: 0.11)
}

extension Grupo {
    var texto: String {
        switch self {
        case .completo: "Cuerpo completo"
        case .torso: "Torso"
        case .pierna: "Pierna"
        case .empuje: "Empuje"
        case .tiron: "Tirón"
        case .cardio: "Cardio"
        }
    }

    var color: Color {
        switch self {
        case .completo: Tema.menta
        case .torso: Tema.azul
        case .pierna: Tema.naranja
        case .empuje: Tema.coral
        case .tiron: Tema.morado
        case .cardio: Tema.ambar
        }
    }

    var simbolo: String {
        switch self {
        case .completo: "figure.strengthtraining.functional"
        case .torso: "figure.strengthtraining.traditional"
        case .pierna: "figure.step.training"
        case .empuje: "figure.arms.open"
        case .tiron: "figure.rower"
        case .cardio: "figure.elliptical"
        }
    }

    /// Fondo oscuro teñido del color del grupo, para texto blanco.
    var gradiente: LinearGradient {
        LinearGradient(colors: [color.mix(with: Tema.tinta, by: 0.25), color.mix(with: Tema.tinta, by: 0.72)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct Anillo: View {
    var progreso: Double
    var color: Color = Tema.menta
    var grosor: Double = 10

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: grosor)
            Circle()
                .trim(from: 0, to: min(max(progreso, 0.001), 1))
                .stroke(AngularGradient(colors: [color.opacity(0.7), color], center: .center),
                        style: StrokeStyle(lineWidth: grosor, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(grosor / 2)
    }
}

/// Una línea de tendencia sin ejes.
struct Chispa: Shape {
    var valores: [Double]

    func path(in rect: CGRect) -> Path {
        var camino = Path()
        guard valores.count > 1, let minimo = valores.min(), let maximo = valores.max() else {
            camino.move(to: CGPoint(x: rect.minX, y: rect.midY))
            camino.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return camino
        }
        let rango = max(maximo - minimo, 0.5)
        let puntos = valores.enumerated().map { indice, valor in
            CGPoint(x: rect.minX + rect.width * Double(indice) / Double(valores.count - 1),
                    y: rect.maxY - rect.height * (valor - minimo) / rango)
        }
        camino.addLines(puntos)
        return camino
    }
}
