import PetaCore

extension Sexo {
    var texto: String { self == .hombre ? "Hombre" : "Mujer" }
}

extension Actividad {
    var texto: String { rawValue.capitalized }
}

extension Objetivo {
    var texto: String {
        switch self {
        case .perderGrasa: "Perder grasa"
        case .mantener: "Mantener"
        case .ganarMusculo: "Ganar músculo"
        }
    }
}

extension Grupo {
    var texto: String {
        switch self {
        case .completo: "Cuerpo completo"
        case .tiron: "Tirón"
        default: rawValue.capitalized
        }
    }
}
