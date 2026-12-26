// Lectura de la medida y modelo de composición de la Scale 3. Adaptado de openScale (GPL-3.0-or-later),
// https://github.com/oliexdev/openScale — HuaweiScale3BodyComposition.kt. Ver LICENSE.
import Foundation

public struct MedicionHagrid: Sendable, Equatable {
    public var pesoKg: Double
    public var grasaPct: Double?
    public var aguaPct: Double?
    public var musculoKg: Double?

    /// Datos en tiempo real de la báscula: peso, grasa, fecha e impedancias.
    init?(datos: [UInt8], usuario: UsuarioBascula) {
        guard datos.count == 26 || datos.count == 38 else { return nil }
        func u16(_ i: Int) -> Int { Int(datos[i]) | Int(datos[i + 1]) << 8 }
        let peso = Double(u16(0)) / 100
        guard peso > 0 else { return nil }
        pesoKg = peso

        let cruda = Double(u16(2)) / 10
        grasaPct = cruda > 0 && cruda < 80 ? cruda : nil
        if let c = Composicion(usuario: usuario, pesoKg: peso, impedancia: Double(u16(12)) / 10) {
            grasaPct = c.grasaPct
            aguaPct = c.aguaPct
            musculoKg = c.musculoKg
        }
    }
}

public struct UsuarioBascula: Sendable {
    public var hombre: Bool
    public var edad: Int
    public var alturaCm: Int
    public var pesoKg: Double

    public init(hombre: Bool, edad: Int, alturaCm: Int, pesoKg: Double) {
        self.hombre = hombre
        self.edad = edad
        self.alturaCm = alturaCm
        self.pesoKg = pesoKg
    }
}

/// Bioimpedancia de cuatro electrodos para adultos.
struct Composicion {
    let grasaPct: Double
    let aguaPct: Double
    let musculoKg: Double

    init?(usuario: UsuarioBascula, pesoKg w: Double, impedancia z: Double) {
        let h = Double(usuario.alturaCm)
        let edad = Double(usuario.edad)
        guard usuario.edad >= 18, (120...230).contains(h), (20...250).contains(w), (100...1000).contains(z)
        else { return nil }
        // h²/z, z, peso, altura, edad², edad, constante
        let x = [h * h / z, z, w, h, edad * edad, edad, 1]
        func evaluar(_ c: [Double]) -> Double { zip(c, x).reduce(0) { $0 + $1.0 * $1.1 } }

        let agua: [Double], magra: [Double], musculo: [Double]
        if usuario.hombre {
            agua = [0.446000315, 0.0140000556, 0.166999963, -0.103000253, -0.00104299708, 0.0356998392, 9.22059951]
            magra = [0.114000146, -0.0149999678, 0.322000075, 0.272999903, -0.000979001428, 0.0170001265, -13.0029150]
            musculo = [0.107999947, -0.0140000275, 0.305999991, 0.258999945, -0.000929995268, 0.0160995340, -12.5056628]
        } else {
            agua = [0.445999704, 0.0139999486, 0.167000103, -0.102999643, -0.00186499864, 0.172699790, 2.47318013]
            magra = [-0.0000000591396, -0.0150000073, 0.198000056, 0.313999865, -0.00148397395, 0.124597440, -16.3761132]
            musculo = [-0.0000000596289, -0.0130000008, 0.180999914, 0.286000079, -0.00136797854, 0.115597450, -14.1328394]
        }

        grasaPct = (1 - evaluar(magra) / w) * 100
        aguaPct = evaluar(agua) / w * 100
        musculoKg = 0.605 * evaluar(musculo) - 1.833
        guard (0...75).contains(grasaPct), (10...85).contains(aguaPct), (0...w).contains(musculoKg) else { return nil }
    }
}
