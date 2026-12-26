import Foundation

public struct Plantilla: Sendable, Identifiable {
    public let id: String
    public let nombre: String
    public let resumen: String
    public let nivel: String
    /// Día de la semana (como en `Calendar`) y grupo.
    public let dias: [(diaSemana: Int, grupo: Grupo)]
    public let minutos: Int

    public func rutina(hora: Int, minuto: Int, duracionMin: Int) -> [DiaEntreno] {
        dias.map { DiaEntreno(diaSemana: $0.diaSemana, hora: hora, minuto: minuto, duracionMin: duracionMin, grupo: $0.grupo) }
    }

    public static let todas: [Plantilla] = [
        Plantilla(id: "completo", nombre: "Cuerpo completo", resumen: "Todo el cuerpo cada día, con descanso entre medias.",
                  nivel: "Para empezar", dias: [(2, .completo), (4, .completo), (6, .completo)], minutos: 45),
        Plantilla(id: "torso-pierna", nombre: "Torso y pierna", resumen: "Cada zona dos veces por semana.",
                  nivel: "Intermedio", dias: [(2, .torso), (3, .pierna), (5, .torso), (6, .pierna)], minutos: 50),
        Plantilla(id: "ppl", nombre: "Empuje, tirón, pierna", resumen: "Un patrón de movimiento por sesión.",
                  nivel: "Intermedio", dias: [(2, .empuje), (4, .tiron), (6, .pierna)], minutos: 60),
        Plantilla(id: "cardio", nombre: "Fuerza y cardio", resumen: "Dos días de fuerza y dos de elíptica o caminadora.",
                  nivel: "Salud", dias: [(2, .completo), (3, .cardio), (5, .completo), (7, .cardio)], minutos: 40),
        Plantilla(id: "expres", nombre: "Exprés", resumen: "Poco tiempo: veinte minutos y a otra cosa.",
                  nivel: "Sin excusas", dias: [(2, .completo), (4, .completo), (6, .completo)], minutos: 20),
    ]
}
