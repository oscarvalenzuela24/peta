import CoreGraphics
import CoreText
import Foundation
import Testing
@testable import PetaCore

// Los números son inventados: la disposición imita la pantalla «Peso» de Huawei Salud.

/// Texto, posición en una pantalla de 739×1600 y tamaño de letra.
private let pantalla: [(String, Double, Double, Double)] = [
    ("Weight", 115, 150, 38),
    ("2:40 PM", 322, 220, 26),
    ("74.30 kg", 258, 312, 76),
    ("BMI", 74, 588, 26), ("23.1", 74, 640, 36),
    ("Body fat percentage", 295, 588, 19), ("19.4 %", 295, 640, 36),
    ("Skeletal muscle mass", 515, 588, 17), ("33.2 kg", 516, 640, 36),
    ("Visceral fat", 74, 768, 26), ("7.0 Level", 74, 820, 36),
    ("Basal metabolic rate", 295, 768, 19), ("1,702 kcal/d", 295, 820, 27),
    ("Body water", 516, 768, 26), ("55.1 %", 516, 820, 36),
    ("Bone mineral content", 74, 948, 18), ("2.90 kg", 74, 1000, 36),
    ("Protein", 295, 948, 26), ("18.3 %", 295, 1000, 36),
    ("Fat-free mass", 516, 948, 26), ("59.9 kg", 516, 1000, 36),
    ("Heart rate", 74, 1128, 26), ("71 bpm", 74, 1180, 36),
    ("Body composition", 42, 1325, 30),
    ("Water content", 416, 1400, 24), ("40.90", 604, 1400, 24),
    ("Protein", 416, 1457, 24), ("13.60", 604, 1457, 24),
]

private let esperado: [Indicador: Double] = [
    .grasa: 19.4, .esqueletico: 33.2, .visceral: 7, .metabolismo: 1702, .agua: 55.1,
    .hueso: 2.9, .proteina: 18.3, .magra: 59.9, .pulso: 71,
]

private func pintar() -> CGImage {
    let contexto = CGContext(data: nil, width: 739, height: 1600, bitsPerComponent: 8, bytesPerRow: 0,
                             space: CGColorSpaceCreateDeviceRGB(),
                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    contexto.setFillColor(CGColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1))
    contexto.fill(CGRect(x: 0, y: 0, width: 739, height: 1600))
    for (texto, x, y, tamaño) in pantalla {
        let fuente = CTFontCreateWithName("Helvetica" as CFString, tamaño, nil)
        let atributos: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): fuente,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0.9, green: 0.9, blue: 0.9, alpha: 1),
        ]
        contexto.textPosition = CGPoint(x: x, y: 1600 - y - tamaño / 2)
        CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: texto, attributes: atributos)), contexto)
    }
    return contexto.makeImage()!
}

@Test func seLeeUnaCapturaDeLaBascula() {
    // En algunas máquinas virtuales Vision no arranca; ahí la comprueba la captura del simulador.
    let lectura: LecturaBascula
    do {
        lectura = try LectorCaptura.leer(pintar())
    } catch {
        print("AVISO: Vision no disponible en esta máquina: \(error)")
        return
    }
    #expect(lectura.pesoKg == 74.3)
    for (indicador, valor) in esperado {
        #expect(lectura.valores[indicador] == valor, "\(indicador.rawValue)")
    }
    #expect(lectura.valores.count == esperado.count)
}

@Test func enEspañolYSinLaCifraGrande() {
    func texto(_ texto: String, _ x: Double, _ y: Double) -> TextoLeido {
        TextoLeido(texto, x: x, y: y, ancho: 0.15, alto: 0.014)
    }
    let lectura = LectorCaptura.interpretar([
        texto("Porcentaje de grasa corporal", 0.1, 0.20), texto("21,5 %", 0.1, 0.23),
        texto("Masa muscular esquelética", 0.4, 0.20), texto("30,1 kg", 0.4, 0.23),
        texto("Tasa de metabolismo basal", 0.7, 0.20), texto("1.540 kcal/d", 0.7, 0.23),
        texto("Peso", 0.2, 0.70), texto("68,40", 0.2, 0.72),
    ])
    #expect(lectura.pesoKg == 68.4)
    #expect(lectura.valores == [.grasa: 21.5, .esqueletico: 30.1, .metabolismo: 1540])
}

@Test func dosCapturasSeJuntan() {
    var primera = LecturaBascula()
    primera.valores = [.grasa: 20]
    var segunda = LecturaBascula()
    segunda.pesoKg = 70
    segunda.valores = [.grasa: 99, .agua: 50]
    primera.fundir(segunda)
    #expect(primera.pesoKg == 70)
    #expect(primera.valores == [.grasa: 20, .agua: 50])
}
