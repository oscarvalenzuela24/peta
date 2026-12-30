import Foundation

/// Decide el peso y las repeticiones de la próxima vez y explica por qué.
public enum Progresion {
    public struct Propuesta: Sendable, Equatable {
        public var pesoKg: Double?
        public var repsMin: Int
        public var repsMax: Int
        public var motivo: String?
    }

    static func sesiones(_ ejercicioId: String, en entrenos: [Entreno]) -> [(fecha: Date, hecho: EjercicioHecho)] {
        entrenos.sorted { $0.fecha > $1.fecha }.compactMap { entreno in
            entreno.ejercicios.first { $0.ejercicioId == ejercicioId }.map { (entreno.fecha, $0) }
        }
    }

    /// El peso de trabajo para unas diez repeticiones a partir de una marca.
    public static func pesoSugerido(_ marca: Marca, ejercicio: Ejercicio, inventario: Inventario) -> Double {
        let maximo = marca.reps <= 1 ? marca.pesoKg : marca.pesoKg * (1 + Double(marca.reps) / 30)
        // Con 12 repeticiones por hacer, dejando margen.
        var objetivo = maximo / 1.4
        if marca.sensacion == .facil { objetivo *= 1.05 }
        if marca.sensacion == .duro { objetivo *= 0.93 }
        if marca.sensacion == .fallo { objetivo *= 0.88 }
        return redondear(objetivo, ejercicio: ejercicio, inventario: inventario)
    }

    /// Baja al peso que de verdad se puede montar.
    static func redondear(_ kilos: Double, ejercicio: Ejercicio, inventario: Inventario) -> Double {
        if ejercicio.carga == .barra, inventario.discos == nil {
            let paso = 2 * (inventario.discosKg.min() ?? 1.25)
            return inventario.barraKg + max(((kilos - inventario.barraKg) / paso).rounded(.down), 0) * paso
        }
        let pesos = inventario.pesos(para: ejercicio)
        return pesos.last { $0 <= kilos + 0.01 } ?? pesos.first ?? kilos
    }

    static func subir(_ kilos: Double, ejercicio: Ejercicio, inventario: Inventario) -> Double {
        if ejercicio.carga == .barra, inventario.discos == nil {
            return kilos + 2 * (inventario.discosKg.min() ?? 1.25)
        }
        return inventario.pesos(para: ejercicio).first { $0 > kilos + 0.01 } ?? kilos
    }

    static func bajar(_ kilos: Double, ejercicio: Ejercicio, inventario: Inventario) -> Double {
        if ejercicio.carga == .barra, inventario.discos == nil {
            return max(kilos - 2 * (inventario.discosKg.min() ?? 1.25), inventario.barraKg)
        }
        return inventario.pesos(para: ejercicio).last { $0 < kilos - 0.01 } ?? kilos
    }

    static func conPeso(_ ejercicio: Ejercicio, repsMin: Int, repsMax: Int, inventario: Inventario,
                        historial: [Entreno], condicion: Condicion) -> Propuesta {
        /// Con discos contados, ni siquiera se repite un peso que no se pueda montar.
        func montable(_ peso: Double) -> Double {
            inventario.discos == nil ? peso : redondear(peso, ejercicio: ejercicio, inventario: inventario)
        }
        func propuesta(_ peso: Double?, _ motivo: String?) -> Propuesta {
            Propuesta(pesoKg: peso.map(montable), repsMin: repsMin, repsMax: repsMax, motivo: motivo)
        }
        let anteriores = sesiones(ejercicio.id, en: historial)
        let marca = condicion.marcas[ejercicio.id]
        // Una marca apuntada después del último entreno manda.
        if let marca, marca.fecha > (anteriores.first?.fecha ?? .distantPast) {
            return propuesta(pesoSugerido(marca, ejercicio: ejercicio, inventario: inventario),
                             "Según tu marca: \(kilos(marca.pesoKg)) kg × \(marca.reps)")
        }
        guard let ultima = anteriores.first?.hecho, let usado = ultima.series.compactMap(\.pesoKg).max() else {
            return propuesta(nil, nil)
        }
        if ultima.sensacion == .fallo {
            return propuesta(bajar(usado, ejercicio: ejercicio, inventario: inventario),
                             "Bajas: la última vez no te salió")
        }
        // Si a mitad hubo que bajar el peso, se empieza por el que salió bien.
        let conKilos = ultima.series.compactMap(\.pesoKg)
        if let final = conKilos.last, final < usado, conKilos.filter({ $0 < usado }).count * 2 >= conKilos.count {
            return propuesta(final, "Empiezas con el peso que te salió bien")
        }
        func exito(_ hecho: EjercicioHecho) -> Bool {
            hecho.series.count >= 2 && hecho.series.allSatisfy { $0.reps >= repsMax }
                && hecho.series.compactMap(\.pesoKg).max() == usado
                && hecho.sensacion != .duro && hecho.sensacion != .fallo
        }
        if exito(ultima) {
            let seguidas = anteriores.prefix { exito($0.hecho) }.count
            if ultima.sensacion == .facil || seguidas >= condicion.ritmo.sesiones {
                let nuevo = subir(usado, ejercicio: ejercicio, inventario: inventario)
                let hechas = ultima.series.map(\.reps).min() ?? repsMax
                /// Las mismas fuerzas, más repeticiones con el peso de ahora.
                func masReps(_ tope: Int, _ motivo: String) -> Propuesta {
                    let desde = min(hechas + 1, tope)
                    return Propuesta(pesoKg: montable(usado), repsMin: desde, repsMax: max(desde, min(hechas + 2, tope)),
                                     motivo: motivo)
                }
                if nuevo == usado {
                    return masReps(30, "No tienes más peso: suma repeticiones")
                }
                // Cuántas saldrían con el peso siguiente (Epley). Si son muy pocas, el salto es demasiado.
                let fuerza = usado * (1 + Double(hechas + (ultima.sensacion == .facil ? 2 : 0)) / 30)
                let saldrian = 30 * (fuerza / nuevo - 1)
                if saldrian < Double(repsMin) - 2.001, hechas < 25 {
                    let meta = Int((30 * (nuevo * (1 + Double(repsMin - 2) / 30) / usado - 1)).rounded(.up))
                    return masReps(meta, "De \(kilos(usado)) a \(kilos(nuevo)) kg es mucho salto: primero llega a \(meta) repeticiones")
                }
                return propuesta(nuevo, ultima.sensacion == .facil
                    ? "Subes: la última vez fue fácil"
                    : "Subes: completaste \(repsMax) repeticiones en todas las series")
            }
            let faltan = condicion.ritmo.sesiones - seguidas
            return propuesta(usado, "Repite: \(faltan == 1 ? "una sesión más" : "\(faltan) sesiones más") así y subes")
        }
        if ultima.sensacion == .duro { return propuesta(usado, "Mantienes: se sintió pesado") }
        return propuesta(usado, "Llega a \(repsMax) repeticiones en todas las series para subir")
    }

    /// Sin peso (o por tiempo): lo que sube son las repeticiones.
    static func sinPeso(_ ejercicio: Ejercicio, historial: [Entreno], condicion: Condicion) -> Propuesta {
        let segundos = ejercicio.medida == .segundos
        var repsMin = segundos ? 30 : 8
        var repsMax = segundos ? 60 : 12
        var motivo: String?
        if let maximo = condicion.maximo(ejercicio.id) {
            repsMin = max(segundos ? 10 : 1, Int((Double(maximo) * 0.5).rounded()))
            repsMax = max(repsMin + (segundos ? 5 : 2), Int((Double(maximo) * 0.75).rounded()))
            motivo = "Según tu test"
        }
        if let ultima = sesiones(ejercicio.id, en: historial).first?.hecho,
           let hecho = ultima.series.map(\.reps).min() {
            let paso = segundos ? 5 : 1
            switch ultima.sensacion ?? .justo {
            case .fallo:
                repsMin = max(hecho - 2 * paso, 1)
                repsMax = repsMin + 2 * paso
                motivo = "Bajas un poco: la última vez no te salió"
            case .facil:
                repsMin = hecho + paso
                repsMax = hecho + 3 * paso
                motivo = "Subes: la última vez fue fácil"
            case .justo where hecho >= repsMax:
                repsMin = hecho
                repsMax = hecho + 2 * paso
                motivo = "Sumas: la última vez llegaste a \(hecho)"
            default:
                repsMin = max(min(hecho, repsMax), 1)
                repsMax = max(repsMax, repsMin + paso)
                motivo = "La última vez hiciste \(hecho)"
            }
        }
        if ejercicio.id == "flexiones", let flexiones = condicion.flexiones, flexiones < 5 {
            motivo = "Apoya las rodillas hasta que te salgan 5 seguidas"
        }
        return Propuesta(pesoKg: nil, repsMin: repsMin, repsMax: repsMax, motivo: motivo)
    }

    private static func kilos(_ valor: Double) -> String {
        valor.formatted(.number.precision(.fractionLength(0...2)))
    }
}
