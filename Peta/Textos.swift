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

extension Lugar {
    var texto: String { rawValue.capitalized }
}

extension Aparato {
    var texto: String {
        switch self {
        case .mancuernas: "Mancuernas"
        case .barra: "Barra y discos"
        case .bancoInclinable: "Banco inclinable"
        case .bancoAbdominal: "Banco abdominal curvo"
        case .torre: "Torre de dominadas y fondos"
        case .trx: "TRX"
        case .eliptica: "Elíptica"
        case .caminadora: "Caminadora"
        }
    }
}

extension Sensacion {
    var texto: String {
        switch self {
        case .facil: "Fácil"
        case .justo: "Justo"
        case .duro: "Muy pesado"
        case .fallo: "No me salió"
        }
    }
}

extension Ritmo {
    var texto: String {
        switch self {
        case .rapido: "Rápido"
        case .normal: "Normal"
        case .suave: "Con calma"
        }
    }

    var detalle: String {
        switch self {
        case .rapido: "Subo en cuanto completes una sesión entera."
        case .normal: "Subo tras dos sesiones completas seguidas."
        case .suave: "Subo tras tres sesiones completas seguidas."
        }
    }
}

extension Turno.Reparto {
    var texto: String {
        switch self {
        case .completo: "Cuerpo completo"
        case .torsoPierna: "Torso y pierna"
        case .empujeTiron: "Empuje, tirón, pierna"
        }
    }
}
