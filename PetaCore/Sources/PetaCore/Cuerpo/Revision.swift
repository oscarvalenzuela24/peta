import Foundation

public struct Consejo: Sendable, Equatable, Identifiable {
    public enum Tono: Sendable { case bien, ojo, info }
    public let titulo: String
    public let texto: String
    public let tono: Tono
    public var id: String { titulo }
}

/// Mira el peso, lo entrenado y cómo se sintió, y dice qué cambiar y por qué.
public enum Revision {
    /// Cambio de peso por semana, en % del peso, comparando los últimos 7 días con las dos semanas anteriores.
    static func ritmoPeso(_ pesadas: [Pesada], hoy: Date) -> Double? {
        let dia: TimeInterval = 86_400
        let recientes = pesadas.filter { hoy.timeIntervalSince($0.fecha) <= 7 * dia }
        let antes = pesadas.filter {
            let edad = hoy.timeIntervalSince($0.fecha)
            return edad > 7 * dia && edad <= 28 * dia
        }
        guard !recientes.isEmpty, !antes.isEmpty, recientes.count + antes.count >= 3 else { return nil }
        func media(_ valores: [Double]) -> Double { valores.reduce(0, +) / Double(valores.count) }
        let kilos = media(recientes.map(\.pesoKg)) - media(antes.map(\.pesoKg))
        let semanas = (media(recientes.map(\.fecha.timeIntervalSinceReferenceDate))
                       - media(antes.map(\.fecha.timeIntervalSinceReferenceDate))) / (7 * dia)
        guard semanas > 0.5 else { return nil }
        return kilos / semanas / media(antes.map(\.pesoKg)) * 100
    }

    public static func consejos(_ estado: Estado, hoy: Date, calendario: Calendar, sueño: Double? = nil) -> [Consejo] {
        guard let perfil = estado.perfil else { return [] }
        let dia: TimeInterval = 86_400
        let menor = perfil.edad(en: hoy, calendario: calendario) < 18
        var lista: [Consejo] = []
        func decir(_ titulo: String, _ texto: String, _ tono: Consejo.Tono) {
            lista.append(Consejo(titulo: titulo, texto: texto, tono: tono))
        }

        let ultima = estado.pesadas.map(\.fecha).max()
        if ultima.map({ hoy.timeIntervalSince($0) > 7 * dia }) ?? true {
            decir("Pésate esta semana",
                  "Sin datos recientes no sé si vas bien. Por la mañana, después de ir al baño y antes de desayunar.", .ojo)
        } else if let ritmo = ritmoPeso(estado.pesadas, hoy: hoy) {
            let cambio = "\(abs(ritmo).formatted(.number.precision(.fractionLength(0...1)))) % por semana"
            switch perfil.objetivo {
            case .perderGrasa:
                if ritmo < -1 {
                    decir("Bajas demasiado rápido",
                          "Vas al \(cambio). Come un poco más: tan deprisa también se pierde músculo.", .ojo)
                } else if ritmo <= -0.2 {
                    decir("Vas bien", "Bajas un \(cambio). Sigue igual.", .bien)
                } else {
                    decir("El peso no baja", menor
                          ? "Añade 15 minutos de cardio o camina más, y duerme tus horas."
                          : "Añade 15 minutos de cardio o reduce un poco las raciones.", .ojo)
                }
            case .ganarMusculo:
                if ritmo > 0.6 {
                    decir("Subes demasiado rápido", "Vas al \(cambio): buena parte será grasa. Come algo menos.", .ojo)
                } else if ritmo >= 0.1 {
                    decir("Vas bien", "Subes un \(cambio). Sigue igual.", .bien)
                } else {
                    decir("No estás subiendo", "Para ganar músculo hace falta comer más: añade una merienda con proteína.", .ojo)
                }
            case .mantener:
                if abs(ritmo) <= 0.4 {
                    decir("Peso estable", "Justo lo que buscas.", .bien)
                } else {
                    decir(ritmo > 0 ? "El peso sube" : "El peso baja", "Vas al \(cambio). Ajusta un poco las raciones.", .ojo)
                }
            }
        }

        let semana = estado.entrenos.filter { hoy.timeIntervalSince($0.fecha) <= 7 * dia }
        let objetivo = estado.horario?.sesiones ?? estado.rutina.count
        if objetivo > 0, !estado.entrenos.isEmpty {
            if semana.count >= objetivo {
                decir("Semana completa", "\(semana.count) de \(objetivo) entrenos en los últimos 7 días.", .bien)
            } else {
                decir("Llevas \(semana.count) de \(objetivo)",
                      "Si no te caben, baja las sesiones por semana: es mejor cumplir pocas que fallar muchas.", .info)
            }
        }
        if let horas = sueño, horas < 6 {
            decir("Dormiste poco",
                  "\(horas.formatted(.number.precision(.fractionLength(0...1)))) horas: hoy quito una serie a cada ejercicio. Acuéstate antes.", .ojo)
        }
        let pesados = semana.flatMap(\.ejercicios).filter { $0.sensacion == .duro || $0.sensacion == .fallo }.count
        if pesados >= 4 {
            decir("Semana suave", "Muchos ejercicios se te han hecho pesados. Baja un poco los pesos esta semana y duerme bien.", .ojo)
        }
        if let fecha = estado.condicion?.fecha, hoy.timeIntervalSince(fecha) > 42 * dia {
            decir("Repite el test", "Han pasado más de seis semanas: seguro que ya haces más repeticiones.", .info)
        }
        return lista
    }
}
