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

extension Objetivo {
    /// Qué le hace a la rutina.
    var rutina: String {
        switch self {
        case .perderGrasa: "10–15 repeticiones, descansos cortos y cardio al final."
        case .mantener: "8–12 repeticiones, equilibrado."
        case .ganarMusculo: "8–12 repeticiones, más series y descansos largos."
        }
    }
}

extension PatronTrabajo {
    var texto: String {
        switch self {
        case .aviso: "Varía: aviso yo"
        case .ninguno: "No trabajo"
        case .diasFijos: "Días fijos"
        case .diaSiDiaNo: "Un día sí y otro no"
        case .semanaSiSemanaNo: "Una semana sí y otra no"
        }
    }
}

extension TipoDia {
    var texto: String {
        switch self {
        case .escuela: "Escuela"
        case .trabajo: "Trabajo"
        case .libre: "Libre"
        case .vacaciones: "Vacaciones"
        case .descanso: "No puedo"
        }
    }

    var simbolo: String {
        switch self {
        case .escuela: "graduationcap.fill"
        case .trabajo: "briefcase.fill"
        case .libre: "house.fill"
        case .vacaciones: "sun.max.fill"
        case .descanso: "nosign"
        }
    }
}

extension Musculo {
    var texto: String {
        switch self {
        case .pecho: "Pecho"
        case .espalda: "Espalda"
        case .hombro: "Hombro"
        case .biceps: "Bíceps"
        case .triceps: "Tríceps"
        case .cuadriceps: "Cuádriceps"
        case .isquios: "Femoral"
        case .gluteos: "Glúteo"
        case .gemelos: "Gemelos"
        case .core: "Abdomen"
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
