import Foundation

/// Un muñeco de perfil que alterna entre dos posturas, en una cuadrícula de 100 × 100 con el suelo en y = 92.
///
/// Cada postura son puntos `x,y`: cabeza, hombro, codo, mano, cadera, rodilla y pie; opcionalmente la otra
/// rodilla y pie, y después el otro codo y mano.
public struct Figura: Sendable {
    public enum Carga: Sendable {
        case ninguna, mancuerna, disco, discoCadera, correa
    }

    public struct Punto: Sendable, Equatable {
        public var x: Double
        public var y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }
    }

    public let a: [Punto]
    public let b: [Punto]
    public let carga: Carga
    /// Pares de puntos de los muebles y aparatos.
    public let escena: [(Punto, Punto)]
    /// De dónde cuelga la correa del TRX.
    public let ancla: Punto?

    init(_ a: String, _ b: String, _ carga: Carga = .ninguna, escena: String = "", ancla: String = "") {
        self.a = Figura.puntos(a)
        self.b = Figura.puntos(b)
        self.carga = carga
        let extremos = Figura.puntos(escena)
        self.escena = stride(from: 0, to: extremos.count - 1, by: 2).map { (extremos[$0], extremos[$0 + 1]) }
        self.ancla = Figura.puntos(ancla).first
    }

    private static func puntos(_ texto: String) -> [Punto] {
        texto.split(separator: " ").compactMap { par in
            let n = par.split(separator: ",").compactMap { Double($0) }
            return n.count == 2 ? Punto(x: n[0], y: n[1]) : nil
        }
    }

    /// La postura intermedia: `fase` 0 es la primera y 1 la segunda.
    public func postura(_ fase: Double) -> [Punto] {
        zip(a, b).map { Punto(x: $0.x + ($1.x - $0.x) * fase, y: $0.y + ($1.y - $0.y) * fase) }
    }

    public static func de(_ ejercicioId: String) -> Figura? {
        todas[ejercicioId]
    }

    static let todas: [String: Figura] = [
        "goblet": Figura("50,19 50,30 55,41 57,33 49,54 51,73 50,91", "58,37 53,47 57,58 61,50 40,70 60,73 50,91", .mancuerna),
        "bulgara": Figura("52,19 52,30 52,43 52,55 50,54 58,72 58,91 40,70 26,70", "55,32 54,43 54,56 54,68 49,67 66,73 60,91 40,86 26,70", .mancuerna, escena: "18,73 34,73 20,73 20,92 32,73 32,92"),
        "sentadilla-trx": Figura("40,21 42,32 54,38 65,34 45,55 52,73 54,91", "33,40 37,50 50,55 62,48 34,73 54,72 54,91", .correa, ancla: "90,6"),
        "sentadilla": Figura("50,19 50,30 53,42 56,53 49,54 51,73 50,91", "58,37 53,47 66,49 79,48 40,70 60,73 50,91"),
        "zancada-mancuernas": Figura("50,19 50,30 50,43 50,55 50,54 56,72 62,91 44,72 38,91", "50,31 50,42 50,55 50,67 50,66 68,71 68,91 42,87 26,89", .mancuerna),
        "zancada": Figura("50,19 50,30 56,41 50,50 50,54 56,72 62,91 44,72 38,91", "50,31 50,42 56,53 50,62 50,66 68,71 68,91 42,87 26,89"),
        "rdl": Figura("48,19 48,30 50,43 52,55 48,54 50,73 50,91", "72,43 63,48 63,61 63,73 40,58 48,74 50,91", .mancuerna),
        "peso-muerto": Figura("70,43 62,50 62,63 62,77 39,63 57,73 52,91", "50,19 50,30 51,43 52,55 49,54 51,73 52,91", .disco),
        "hip-thrust": Figura("16,55 25,64 34,71 44,75 46,80 62,68 66,91", "15,59 26,64 37,65 48,62 49,65 68,68 68,91", .discoCadera, escena: "12,68 30,68 15,68 15,92 27,68 27,92"),
        "puente": Figura("16,84 27,87 38,89 49,89 49,87 62,72 66,90", "16,85 28,85 39,89 50,89 48,71 65,67 66,90"),
        "press-mancuernas": Figura("25,61 36,64 41,75 40,61 58,65 73,68 75,91", "25,61 36,64 38,51 37,38 58,65 73,68 75,91", .mancuerna, escena: "20,70 66,70 26,70 26,92 60,70 60,92"),
        "press-suelo": Figura("19,84 31,87 41,89 41,76 54,87 68,72 76,90", "19,84 31,87 33,74 33,61 54,87 68,72 76,90", .disco),
        "press-inclinado": Figura("28,41 36,50 46,62 46,48 54,69 71,68 74,91", "28,41 36,50 38,37 38,24 54,69 71,68 74,91", .mancuerna, escena: "28,50 52,74 52,74 68,74 32,54 32,92 62,74 62,92"),
        "fondos": Figura("52,14 50,25 51,40 52,55 47,49 42,66 30,72", "56,29 52,39 39,45 52,55 46,63 42,79 30,84", escena: "40,56 66,56 62,56 62,92"),
        "flexiones": Figura("76,57 66,63 66,76 66,90 45,72 31,80 17,89", "77,75 66,79 54,79 66,90 45,83 31,86 17,89"),
        "flexiones-inclinadas": Figura("78,42 69,49 69,61 69,73 49,64 35,76 22,90", "80,55 70,62 58,66 69,73 49,72 35,81 22,90", escena: "60,75 88,75 64,75 64,92 84,75 84,92"),
        "militar": Figura("46,21 49,33 58,43 56,31 49,56 50,74 50,91", "46,21 49,33 53,20 52,7 49,56 50,74 50,91", .disco),
        "press-hombro": Figura("46,21 49,33 58,43 57,30 49,56 50,74 50,91", "46,21 49,33 54,20 52,7 49,56 50,74 50,91", .mancuerna),
        "pica": Figura("70,64 62,57 66,73 70,90 45,38 33,64 24,90", "75,80 65,72 55,77 70,90 45,45 33,68 24,90"),
        "remo-barra": Figura("72,39 63,45 63,58 63,70 40,55 49,72 50,91", "72,39 63,45 49,46 60,56 40,55 49,72 50,91", .disco),
        "remo-mancuerna": Figura("76,43 66,49 64,62 64,74 40,53 44,72 40,91 56,66 44,68 72,57 74,67", "76,43 66,49 51,48 60,59 40,53 44,72 40,91 56,66 44,68 72,57 74,67", .mancuerna, escena: "52,69 86,69 58,69 58,92 82,69 82,92"),
        "remo-trx": Figura("27,50 36,55 46,47 56,39 55,70 68,80 82,90", "40,38 47,46 42,58 55,46 62,66 72,78 82,90", .correa, ancla: "68,5"),
        "superman": Figura("75,82 64,86 76,88 88,89 42,87 27,88 13,89", "74,69 64,77 76,73 88,67 43,87 27,82 13,75"),
        "dominadas": Figura("44,28 50,34 51,22 52,9 49,58 49,74 40,83", "45,13 46,23 59,23 52,9 47,47 49,63 40,72", escena: "36,8 68,8"),
        "dominadas-negativas": Figura("45,13 46,23 59,23 52,9 47,47 49,63 40,72", "44,28 50,34 51,22 52,9 49,58 49,74 40,83", escena: "36,8 68,8"),
        "face-pull-trx": Figura("38,22 40,32 52,35 64,28 46,55 53,73 58,91", "49,20 49,31 40,29 56,23 52,55 56,73 58,91", .correa, ancla: "92,8"),
        "curl": Figura("50,19 50,30 50,43 53,55 49,54 51,73 50,91", "50,19 50,30 50,43 59,33 49,54 51,73 50,91", .mancuerna),
        "curl-martillo": Figura("50,19 50,30 50,43 53,55 49,54 51,73 50,91", "50,19 50,30 50,43 59,33 49,54 51,73 50,91", .mancuerna),
        "curl-barra": Figura("50,19 50,30 50,43 53,55 49,54 51,73 50,91", "50,19 50,30 50,43 59,33 49,54 51,73 50,91", .disco),
        "curl-trx": Figura("27,50 36,55 46,47 56,39 55,70 68,80 82,90", "36,42 44,48 54,50 50,38 61,68 72,79 82,90", .correa, ancla: "68,5"),
        "triceps-frances": Figura("50,21 49,33 52,19 42,23 49,56 50,74 50,91", "50,21 49,33 52,19 53,6 49,56 50,74 50,91", .mancuerna),
        "patada-triceps": Figura("72,39 63,45 51,44 51,56 40,55 49,72 50,91", "72,39 63,45 51,44 38,43 40,55 49,72 50,91", .mancuerna),
        "fondos-banco": Figura("40,39 39,50 30,57 32,67 46,70 66,70 70,91", "41,49 40,60 27,62 32,67 47,80 66,72 70,91", escena: "18,68 36,68 22,68 22,92 34,68 34,92"),
        "flexiones-diamante": Figura("76,57 66,63 66,76 66,90 45,72 31,80 17,89", "77,75 66,79 54,79 66,90 45,83 31,86 17,89"),
        "elevacion-lateral": Figura("50,19 50,30 52,43 53,55 49,54 51,73 50,91", "50,19 50,30 62,32 74,31 49,54 51,73 50,91", .mancuerna),
        "gemelos": Figura("50,19 50,30 50,43 50,55 50,54 50,72 50,91", "50,13 50,24 50,37 50,49 50,48 50,66 50,85"),
        "gemelos-mancuernas": Figura("50,19 50,30 50,43 50,55 50,54 50,72 50,91", "50,13 50,24 50,37 50,49 50,48 50,66 50,85", .mancuerna),
        "caminata": Figura("55,18 52,29 62,38 68,29 48,53 62,66 58,84 40,70 26,76 42,40 46,50", "55,18 52,29 42,40 46,50 48,53 40,70 26,76 62,66 58,84 62,38 68,29"),
        "y-tumbado": Figura("73,80 62,85 74,88 86,89 40,87 26,88 12,89", "73,78 62,83 72,73 82,62 40,87 26,88 12,89"),
        "rodillas": Figura("50,20 50,32 50,48 62,48 49,56 50,73 50,88", "50,20 50,32 50,48 62,48 50,55 67,53 64,71", escena: "43,28 43,64 43,49 64,49 43,64 43,92"),
        "crunch": Figura("21,72 32,70 29,60 21,66 56,72 72,60 78,88", "37,49 43,58 47,47 37,46 56,72 72,60 78,88", escena: "30,80 44,74 44,74 58,76 58,76 66,84 36,78 36,92 60,78 60,92"),
        "plancha": Figura("77,66 67,72 67,89 80,89 45,77 31,83 17,89", "77,64 67,70 67,89 80,89 45,74 31,82 17,89"),
        "eliptica": Figura("52,18 52,29 60,40 69,35 48,53 58,68 62,84 42,70 38,88 56,43 70,47", "52,18 52,29 56,43 70,47 48,53 46,70 40,87 58,68 60,83 60,40 69,35", escena: "70,28 76,92 28,92 82,92"),
        "caminadora": Figura("55,18 52,29 62,38 68,29 48,53 62,66 58,84 40,70 26,76 42,40 46,50", "55,18 52,29 42,40 46,50 48,53 40,70 26,76 62,66 58,84 62,38 68,29", escena: "16,90 80,90 78,90 82,48 82,48 72,48"),
        "jumping-jacks": Figura("50,18 50,29 58,41 60,54 50,54 54,73 55,91 46,73 45,91 42,41 40,54", "50,16 50,27 66,19 60,6 50,52 61,70 70,89 39,70 30,89 34,19 40,6"),
    ]
}
