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
    public static func consejos(_ estado: Estado, hoy: Date, calendario: Calendar, sueño: Double? = nil) -> [Consejo] {
        guard estado.perfil != nil else { return [] }
        let dia: TimeInterval = 86_400
        var lista: [Consejo] = []
        func decir(_ titulo: String, _ texto: String, _ tono: Consejo.Tono) {
            lista.append(Consejo(titulo: titulo, texto: texto, tono: tono))
        }

        let ultima = estado.pesadas.map(\.fecha).max()
        if ultima.map({ hoy.timeIntervalSince($0) > 7 * dia }) ?? true {
            decir("Pésate esta semana",
                  "Sin datos recientes no sé si vas bien. Por la mañana, después de ir al baño y antes de desayunar.", .ojo)
        } else if let analisis = Ajustador.analizar(estado, hoy: hoy, calendario: calendario) {
            lista.append(analisis.consejo)
        }

        if let altura = estado.perfil?.alturaCm,
           let medida = Tendencia.serie(.cintura, estado.pesadas).last, hoy.timeIntervalSince(medida.fecha) <= 45 * dia,
           medida.valor >= altura / 2 {
            decir("Vigila la cintura",
                  "Lo sano es que mida menos de la mitad que tu altura: por debajo de \(Int(altura / 2)) cm.", .info)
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
        if estado.entrenos.count >= 3, estado.ultimaCopia.map({ hoy.timeIntervalSince($0) > 30 * dia }) ?? true {
            decir("Guarda una copia", "Si borras Peta se pierde todo. En Ajustes, «Guardar copia» y elige Archivos.", .info)
        }
        return lista
    }
}
