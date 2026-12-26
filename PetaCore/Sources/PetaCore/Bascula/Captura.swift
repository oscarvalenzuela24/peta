import CoreGraphics
import Foundation
import Vision

/// Una línea de texto encontrada en la imagen. Coordenadas de 0 a 1 con el origen arriba a la izquierda.
public struct TextoLeido: Sendable, Equatable {
    public var texto: String
    public var x: Double
    public var y: Double
    public var ancho: Double
    public var alto: Double

    public init(_ texto: String, x: Double, y: Double, ancho: Double, alto: Double) {
        self.texto = texto
        self.x = x
        self.y = y
        self.ancho = ancho
        self.alto = alto
    }
}

public struct LecturaBascula: Sendable, Equatable {
    public var pesoKg: Double?
    public var valores: [Indicador: Double] = [:]

    public init() {}

    public var cuantos: Int { valores.count + (pesoKg == nil ? 0 : 1) }

    /// Junta lo leído en varias capturas; lo que ya estaba no se pisa.
    public mutating func fundir(_ otra: LecturaBascula) {
        pesoKg = pesoKg ?? otra.pesoKg
        valores.merge(otra.valores) { actual, _ in actual }
    }
}

/// Lee la pantalla «Peso» de Huawei Salud, en inglés o en español.
public enum LectorCaptura {
    /// El orden importa: «masa muscular esquelética» también contiene «masa muscular».
    private static let etiquetas: [(indicador: Indicador, claves: [String])] = [
        (.esqueletico, ["skeletal muscle", "musculo esqueletico", "muscular esqueletica"]),
        (.musculo, ["muscle mass", "masa muscular"]),
        (.visceral, ["visceral"]),
        (.magra, ["fat-free", "fat free", "libre de grasa", "sin grasa", "masa magra"]),
        (.grasa, ["body fat", "grasa corporal", "porcentaje de grasa"]),
        (.metabolismo, ["metabolic", "metabolismo", "metabolica"]),
        (.agua, ["body water", "agua corporal", "porcentaje de agua"]),
        (.hueso, ["bone", "oseo", "osea"]),
        (.proteina, ["protein"]),
        (.edadCorporal, ["body age", "edad corporal"]),
        (.pulso, ["heart rate", "frecuencia card", "ritmo card"]),
        (.puntuacion, ["score", "puntuacion"]),
    ]

    public static func interpretar(_ textos: [TextoLeido]) -> LecturaBascula {
        var lectura = LecturaBascula()
        for etiqueta in textos {
            let limpio = normalizar(etiqueta.texto)
            guard let indicador = etiquetas.first(where: { $0.claves.contains { limpio.contains($0) } })?.indicador,
                  lectura.valores[indicador] == nil,
                  let valor = valor(bajo: etiqueta, en: textos, indicador: indicador) else { continue }
            lectura.valores[indicador] = valor
        }
        lectura.pesoKg = peso(textos)
        return lectura
    }

    private static func normalizar(_ texto: String) -> String {
        texto.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es_ES"))
    }

    /// El número que cuelga de la etiqueta: el más cercano por debajo y alineado a la izquierda.
    private static func valor(bajo etiqueta: TextoLeido, en textos: [TextoLeido], indicador: Indicador) -> Double? {
        textos
            .filter { otro in
                let salto = otro.y - etiqueta.y
                return salto > etiqueta.alto * 0.5 && salto < 0.07 && abs(otro.x - etiqueta.x) < 0.06
            }
            .sorted { $0.y < $1.y }
            .lazy
            .compactMap { numero($0.texto, miles: indicador == .metabolismo) }
            .first { indicador.rango.contains($0) }
    }

    /// El número con el que empieza el texto. `miles` quita los separadores («1,666» son mil seiscientos).
    static func numero(_ texto: String, miles: Bool = false) -> Double? {
        var cifras = String(texto.trimmingCharacters(in: .whitespaces).prefix { "0123456789.,".contains($0) })
        guard cifras.first?.isNumber == true else { return nil }
        cifras = miles
            ? cifras.filter(\.isNumber)
            : cifras.replacingOccurrences(of: ",", with: ".")
        return Double(cifras)
    }

    /// Un texto que es solo un número, como mucho con «kg».
    private static func soloKilos(_ texto: String) -> Double? {
        let limpio = texto.lowercased().replacingOccurrences(of: "kg", with: "").trimmingCharacters(in: .whitespaces)
        guard !limpio.isEmpty, limpio.allSatisfy({ "0123456789.,".contains($0) }),
              let valor = numero(limpio), (20...300).contains(valor) else { return nil }
        return valor
    }

    private static func peso(_ textos: [TextoLeido]) -> Double? {
        // La cifra grande del centro.
        let grande = textos
            .filter { $0.alto > 0.028 && abs($0.x + $0.ancho / 2 - 0.5) < 0.17 && soloKilos($0.texto) != nil }
            .max { $0.alto < $1.alto }
        if let grande { return soloKilos(grande.texto) }
        // Si la captura está desplazada, el peso sigue en el centro del gráfico de composición.
        for etiqueta in textos where ["weight", "peso"].contains(normalizar(etiqueta.texto)) {
            let debajo = textos.filter {
                $0.y > etiqueta.y && $0.y - etiqueta.y < 0.05
                    && abs(($0.x + $0.ancho / 2) - (etiqueta.x + etiqueta.ancho / 2)) < 0.06
            }
            if let valor = debajo.lazy.compactMap({ soloKilos($0.texto) }).first { return valor }
        }
        return nil
    }

    /// Reconoce el texto en el propio dispositivo: la imagen no sale de él.
    public static func leer(_ imagen: CGImage) throws -> LecturaBascula {
        let peticion = VNRecognizeTextRequest()
        peticion.recognitionLevel = .accurate
        peticion.usesLanguageCorrection = false
        peticion.recognitionLanguages = ["en-US", "es-ES"]
        do {
            try VNImageRequestHandler(cgImage: imagen).perform([peticion])
        } catch {
            // Sin motor neuronal (máquinas virtuales) se reintenta solo con la CPU.
            for (fase, aparatos) in try peticion.supportedComputeStageDevices {
                let cpu = aparatos.first { if case .cpu = $0 { true } else { false } }
                peticion.setComputeDevice(cpu, for: fase)
            }
            try VNImageRequestHandler(cgImage: imagen).perform([peticion])
        }
        let textos = (peticion.results ?? []).compactMap { resultado -> TextoLeido? in
            guard let texto = resultado.topCandidates(1).first?.string else { return nil }
            let caja = resultado.boundingBox
            return TextoLeido(texto, x: caja.minX, y: 1 - caja.maxY, ancho: caja.width, alto: caja.height)
        }
        return interpretar(textos)
    }
}
