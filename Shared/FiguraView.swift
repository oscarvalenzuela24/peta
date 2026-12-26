import PetaCore
import SwiftUI

/// Dibuja una postura de la figura. `fase` 0 y 1 son los dos extremos del movimiento.
struct FiguraView: View {
    let figura: Figura
    var fase: Double = 1
    var color: Color = Tema.menta
    var material: Color = Tema.ambar

    var body: some View {
        Canvas { contexto, tamaño in
            var lienzo = contexto
            let lado = min(tamaño.width, tamaño.height)
            let escala = lado / 100
            lienzo.translateBy(x: (tamaño.width - lado) / 2, y: (tamaño.height - lado) / 2)

            func en(_ p: Figura.Punto) -> CGPoint { CGPoint(x: p.x * escala, y: p.y * escala) }
            func linea(_ puntos: [Figura.Punto], _ ancho: Double, _ tinte: Color) {
                var camino = Path()
                camino.addLines(puntos.map(en))
                lienzo.stroke(camino, with: .color(tinte),
                              style: StrokeStyle(lineWidth: ancho * escala, lineCap: .round, lineJoin: .round))
            }
            func circulo(_ centro: Figura.Punto, _ radio: Double) -> Path {
                Path(ellipseIn: CGRect(x: (centro.x - radio) * escala, y: (centro.y - radio) * escala,
                                       width: radio * 2 * escala, height: radio * 2 * escala))
            }

            let p = figura.postura(fase)
            guard p.count >= 7 else { return }
            let (cabeza, hombro, codo, mano, cadera, rodilla, pie) = (p[0], p[1], p[2], p[3], p[4], p[5], p[6])
            func detras(_ punto: Figura.Punto) -> Figura.Punto { Figura.Punto(x: punto.x - 3, y: punto.y - 1.5) }
            let rodilla2 = p.count >= 9 ? p[7] : detras(rodilla)
            let pie2 = p.count >= 9 ? p[8] : detras(pie)
            let codo2 = p.count >= 11 ? p[9] : detras(codo)
            let mano2 = p.count >= 11 ? p[10] : detras(mano)

            linea([Figura.Punto(x: 6, y: 93), Figura.Punto(x: 94, y: 93)], 1, Color.gray.opacity(0.35))
            for (desde, hasta) in figura.escena { linea([desde, hasta], 2.6, Color.gray.opacity(0.65)) }

            let fondo = color.opacity(0.42)
            linea([cadera, rodilla2], 5.5, fondo)
            linea([rodilla2, pie2], 4.5, fondo)
            linea([hombro, codo2, mano2], 3.8, fondo)

            if let ancla = figura.ancla { linea([ancla, mano], 1.1, material) }
            linea([hombro, cadera], 8, color)
            linea([cadera, rodilla], 6.2, color)
            linea([rodilla, pie], 5.2, color)
            lienzo.fill(circulo(cabeza, 6), with: .color(color))
            linea([hombro, codo, mano], 4.2, color.mix(with: .white, by: 0.55))

            switch figura.carga {
            case .disco:
                lienzo.stroke(circulo(mano, 7.5), with: .color(material), lineWidth: 2.2 * escala)
                lienzo.fill(circulo(mano, 2), with: .color(material))
            case .discoCadera:
                lienzo.stroke(circulo(cadera, 7.5), with: .color(material), lineWidth: 2.2 * escala)
                lienzo.fill(circulo(cadera, 2), with: .color(material))
            case .mancuerna:
                let izquierda = Figura.Punto(x: mano.x - 5, y: mano.y)
                let derecha = Figura.Punto(x: mano.x + 5, y: mano.y)
                linea([izquierda, derecha], 2, material)
                lienzo.fill(circulo(izquierda, 3), with: .color(material))
                lienzo.fill(circulo(derecha, 3), with: .color(material))
            case .correa, .ninguna:
                break
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

/// La figura de un ejercicio, quieta o repitiendo el movimiento.
struct Muneco: View {
    let ejercicioId: String
    var animado = false
    var color: Color = Tema.menta
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        if let figura = Figura.de(ejercicioId) {
            if animado && !sinMovimiento {
                let periodo = Catalogo.ejercicio(ejercicioId)?.medida == .minutos ? 0.9 : 2.4
                TimelineView(.animation) { contexto in
                    let t = contexto.date.timeIntervalSinceReferenceDate
                    FiguraView(figura: figura, fase: (1 - cos(t * 2 * .pi / periodo)) / 2, color: color)
                }
            } else {
                FiguraView(figura: figura, color: color)
            }
        } else {
            Image(systemName: "dumbbell").foregroundStyle(color)
        }
    }
}
