import Foundation

/// Lo que se ve en los pesajes de las últimas cuatro semanas.
public enum Caso: String, Codable, Sendable {
    case sinDatos, pesoBajo, bien, recomposicion, bajaRapido, pierdeMusculo, noBaja, noSube, subeGrasa, sube, baja
}

public struct Analisis: Sendable, Equatable {
    public let caso: Caso
    /// Cambios en kg por semana; `nil` si no hay datos bastantes.
    public let peso: Double?
    public let grasa: Double?
    public let musculo: Double?
    public let consejo: Consejo
}

/// Lo que los pesajes han cambiado en la rutina. Se guarda y se mueve poco a poco.
public struct Ajuste: Codable, Sendable, Equatable {
    /// Minutos de cardio que se suman o se quitan al final de cada sesión.
    public var cardio = 0
    /// Series de más en lo que va atrasado.
    public var series = 0
    public var fecha: Date?
    public var caso: Caso?
    /// Para qué objetivo se hizo: con otro, se empieza de cero.
    public var objetivo: Objetivo?

    public init() {}

    public var texto: String? {
        var partes: [String] = []
        if cardio != 0 { partes.append("\(cardio > 0 ? "+" : "−")\(abs(cardio)) min de cardio por sesión") }
        if series > 0 { partes.append("+\(series) serie en lo más atrasado") }
        return partes.isEmpty ? nil : partes.joined(separator: " · ")
    }
}

public struct ResultadoPesaje: Sendable, Equatable {
    public let analisis: Analisis
    public let ajuste: Ajuste
    /// Qué cambia desde hoy; `nil` si no cambia nada.
    public let cambio: String?
    /// Por qué no se ha cambiado, cuando haría falta.
    public let nota: String?
}

/// Lee la tendencia de la báscula y mueve la rutina un paso pequeño cada vez.
public enum Ajustador {
    private static let dia: TimeInterval = 86_400

    /// Media de los últimos 7 días contra las tres semanas anteriores. Una pesada suelta no dice nada.
    static func ritmo(_ puntos: [Punto], hoy: Date, recientesMinimo: Int = 1) -> (kg: Double, pct: Double)? {
        let ventana = puntos.filter { hoy.timeIntervalSince($0.fecha) <= 28 * dia }
        guard !ventana.isEmpty else { return nil }
        // Un dato muy lejos de los demás es un error al apuntar o de la báscula.
        let centro = ventana.map(\.valor).sorted()[ventana.count / 2]
        let limpios = ventana.filter { abs($0.valor - centro) <= centro * 0.08 }
        let recientes = limpios.filter { hoy.timeIntervalSince($0.fecha) <= 7 * dia }
        let antes = limpios.filter { hoy.timeIntervalSince($0.fecha) > 7 * dia }
        guard limpios.count >= 4, recientes.count >= recientesMinimo, !antes.isEmpty,
              let primera = limpios.map(\.fecha).min(), let ultima = limpios.map(\.fecha).max(),
              ultima.timeIntervalSince(primera) >= 10 * dia else { return nil }
        func media(_ valores: [Double]) -> Double { valores.reduce(0, +) / Double(valores.count) }
        let semanas = (media(recientes.map(\.fecha.timeIntervalSinceReferenceDate))
                       - media(antes.map(\.fecha.timeIntervalSinceReferenceDate))) / (7 * dia)
        let base = media(antes.map(\.valor))
        guard semanas > 0.5, base > 0 else { return nil }
        let kg = (media(recientes.map(\.valor)) - base) / semanas
        return (kg, kg / base * 100)
    }

    public static func analizar(_ estado: Estado, hoy: Date, calendario: Calendar) -> Analisis? {
        guard let perfil = estado.perfil else { return nil }
        let pesadas = estado.pesadas
        let menor = perfil.edad(en: hoy, calendario: calendario) < 18
        let peso = ritmo(pesadas.map { Punto(fecha: $0.fecha, valor: $0.pesoKg) }, hoy: hoy)
        // La grasa oscila mucho en porcentaje: se mira en kilos y con dos pesajes recientes.
        let grasa = ritmo(pesadas.compactMap { p in
            p.grasaPct.map { Punto(fecha: p.fecha, valor: p.pesoKg * $0 / 100) }
        }, hoy: hoy, recientesMinimo: 2)
        let esqueletico = Tendencia.serie(.esqueletico, pesadas)
        let musculo = ritmo(esqueletico.count >= 4 ? esqueletico : Tendencia.serie(.musculo, pesadas),
                            hoy: hoy, recientesMinimo: 2)

        func salida(_ caso: Caso, _ titulo: String, _ texto: String, _ tono: Consejo.Tono) -> Analisis {
            Analisis(caso: caso, peso: peso?.kg, grasa: grasa?.kg, musculo: musculo?.kg,
                     consejo: Consejo(titulo: titulo, texto: texto, tono: tono))
        }

        if perfil.objetivo == .perderGrasa, let ultima = pesadas.max(by: { $0.fecha < $1.fecha }) {
            let imc = ultima.pesoKg / pow(perfil.alturaCm / 100, 2)
            if imc < (menor ? 17 : 18.5) {
                return salida(.pesoBajo, "Tu peso ya es bajo",
                              "Perder más no te conviene. Cambia el objetivo a mantener o ganar músculo y, si tienes dudas, háblalo con un médico.", .ojo)
            }
        }
        guard let peso else {
            let recientes = pesadas.filter { hoy.timeIntervalSince($0.fecha) <= 28 * dia }.count
            return salida(.sinDatos, "Aún faltan pesajes",
                          "Con 4 pesajes repartidos en 10 días empiezo a ajustar tu rutina. Llevas \(recientes) este mes.", .info)
        }
        let cambio = "\(abs(peso.pct).formatted(.number.precision(.fractionLength(0...1)))) % por semana"
        // La báscula calcula el músculo por el agua: si la fuerza aguanta, no se está perdiendo.
        let marcaMenos = (musculo?.pct ?? 0) < -0.7 && peso.pct < 0
        let aguanta = Descarga.fuerza(estado.entrenos, hoy: hoy).map { $0 >= 0.98 } ?? false
        let pierdeMusculo = marcaMenos && !aguanta
        let agua = marcaMenos && aguanta
            ? " La báscula marca menos músculo, pero tu fuerza se mantiene: suele ser agua." : ""
        let cintura = Tendencia.cintura(pesadas, hoy: hoy) ?? 0
        let come = "Come un poco más, sobre todo proteína."

        switch perfil.objetivo {
        case .perderGrasa:
            if peso.pct < (menor ? -0.7 : -1) {
                return salida(.bajaRapido, "Bajas demasiado rápido",
                              "Vas al \(cambio). Tan deprisa también se pierde músculo. \(come)", .ojo)
            }
            if pierdeMusculo {
                return salida(.pierdeMusculo, "Estás perdiendo músculo",
                              "Bajas un \(cambio), pero parte es músculo. No bajes los pesos y duerme bien. \(come)", .ojo)
            }
            if peso.pct <= -0.2 { return salida(.bien, "Vas bien", "Bajas un \(cambio). Sigue igual.\(agua)", .bien) }
            if let grasa, grasa.pct < -0.7, (musculo?.pct ?? 0) > -0.3 {
                return salida(.recomposicion, "Vas bien aunque el peso no baje",
                              "Pierdes grasa y conservas el músculo. Sigue igual.", .bien)
            }
            if cintura <= -1 {
                return salida(.recomposicion, "Vas bien aunque el peso no baje",
                              "Tu cintura ha bajado \(abs(cintura).formatted(.number.precision(.fractionLength(0...1)))) cm: estás perdiendo grasa. Sigue igual.", .bien)
            }
            return salida(.noBaja, "El peso no baja", menor
                          ? "Camina más cada día y duerme tus horas." : "Camina más cada día o reduce un poco las raciones.", .ojo)
        case .ganarMusculo:
            let casiTodoGrasa = peso.pct > 0.25 && (grasa?.kg ?? 0) > peso.kg * 0.6
            if peso.pct > 0.6 || casiTodoGrasa {
                return salida(.subeGrasa, casiTodoGrasa ? "Subes sobre todo en grasa" : "Subes demasiado rápido",
                              "Vas al \(cambio). " + (menor ? "Cambia dulces y refrescos por comida de verdad."
                                                      : "Come algo menos y mantén la proteína."), .ojo)
            }
            if peso.pct >= 0.1 { return salida(.bien, "Vas bien", "Subes un \(cambio). Sigue igual.", .bien) }
            if peso.pct > -0.2, let musculo, musculo.pct > 0.3 {
                return salida(.recomposicion, "Vas bien aunque el peso no suba", "Ganas músculo sin sumar grasa. Sigue igual.", .bien)
            }
            return salida(.noSube, "No estás subiendo",
                          "Para ganar músculo hace falta comer más: añade una merienda con proteína.", .ojo)
        case .mantener:
            if pierdeMusculo {
                return salida(.pierdeMusculo, "Estás perdiendo músculo", "No bajes los pesos y duerme bien. \(come)", .ojo)
            }
            if abs(peso.pct) <= 0.4 { return salida(.bien, "Peso estable", "Justo lo que buscas.\(agua)", .bien) }
            return peso.pct > 0
                ? salida(.sube, "El peso sube", "Vas al \(cambio). Muévete algo más cada día.", .ojo)
                : salida(.baja, "El peso baja", "Vas al \(cambio). \(come)", .ojo)
        }
    }

    /// Sesiones hechas en dos semanas y las que bastan (siete de cada diez) para fiarse del plan.
    static func constancia(_ estado: Estado, hoy: Date, calendario: Calendar) -> (hechas: Int, minimo: Int) {
        let sesiones = estado.horario?.sesiones ?? estado.rutina.count
        guard let primero = estado.entrenos.map(\.fecha).min() else { return (0, 1) }
        let tramo = min(14, dias(desde: primero, hasta: hoy, calendario) + 1)
        let hechas = estado.entrenos.filter { hoy.timeIntervalSince($0.fecha) <= 14 * dia }.count
        return (hechas, max(1, Int(Double(sesiones * tramo) / 7 * 0.7)))
    }

    private static func dias(desde: Date, hasta: Date, _ calendario: Calendar) -> Int {
        calendario.dateComponents([.day], from: calendario.startOfDay(for: desde),
                                  to: calendario.startOfDay(for: hasta)).day ?? 0
    }

    /// Se llama tras cada pesaje. Como mucho un paso por semana, o cada dos si es seguir en lo mismo.
    public static func revisar(_ estado: Estado, hoy: Date, calendario: Calendar) -> ResultadoPesaje? {
        guard let perfil = estado.perfil, let analisis = analizar(estado, hoy: hoy, calendario: calendario)
        else { return nil }
        let antes = estado.ajusteVigente
        var nuevo = antes
        nuevo.objetivo = perfil.objetivo
        func igual(_ nota: String?) -> ResultadoPesaje {
            ResultadoPesaje(analisis: analisis, ajuste: antes, cambio: nil, nota: nota)
        }
        guard ![.sinDatos, .bien, .recomposicion].contains(analisis.caso) else { return igual(nil) }

        if let fecha = antes.fecha {
            let pasados = dias(desde: fecha, hasta: hoy, calendario)
            if pasados < (antes.caso == analisis.caso ? 14 : 7) {
                return igual("Ya ajusté la rutina \(pasados == 0 ? "hoy" : pasados == 1 ? "ayer" : "hace \(pasados) días"): espero a ver el efecto.")
            }
        }
        let (hechas, minimo) = constancia(estado, hoy: hoy, calendario: calendario)
        let cumple = hechas >= minimo
        let falta = "Antes de añadir más, cumple tus sesiones: llevas \(hechas) en dos semanas."

        switch analisis.caso {
        case .noBaja, .sube, .subeGrasa:
            guard cumple else { return igual(falta) }
            nuevo.cardio = min(antes.cardio + 5, 10)
        case .bajaRapido, .pierdeMusculo, .baja, .pesoBajo:
            nuevo.cardio = max(antes.cardio - 5, -10)
        case .noSube:
            if antes.cardio > 0 {
                nuevo.cardio = antes.cardio - 5
            } else if Descarga.empeorando(estado.entrenos, hoy: hoy) {
                if antes.series == 0 { return igual("No añado series: ahora mismo necesitas recuperar.") }
                nuevo.series = 0
            } else {
                guard cumple else { return igual(falta) }
                nuevo.series = 1
            }
        case .sinDatos, .bien, .recomposicion: break
        }

        var cambio: String?
        if nuevo.cardio > antes.cardio { cambio = "Añado \(nuevo.cardio - antes.cardio) min de cardio al final de tus sesiones." }
        if nuevo.cardio < antes.cardio { cambio = "Quito \(antes.cardio - nuevo.cardio) min de cardio de tus sesiones." }
        if nuevo.series > antes.series { cambio = "Añado una serie a lo que llevas más atrasado." }
        if nuevo.series < antes.series { cambio = "Quito la serie extra para que recuperes." }
        guard let cambio else { return igual("La rutina ya está ajustada al máximo: ahora depende de la comida y el descanso.") }
        nuevo.fecha = hoy
        nuevo.caso = analisis.caso
        return ResultadoPesaje(analisis: analisis, ajuste: nuevo, cambio: cambio, nota: nil)
    }
}

extension Estado {
    /// El ajuste guardado, si sigue siendo para el objetivo de ahora.
    public var ajusteVigente: Ajuste {
        ajuste.objetivo == perfil?.objetivo ? ajuste : Ajuste()
    }
}
