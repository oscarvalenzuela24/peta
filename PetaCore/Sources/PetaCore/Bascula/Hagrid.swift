// Protocolo Huawei Hagrid/WSP. Adaptado de openScale (GPL-3.0-or-later),
// https://github.com/oliexdev/openScale — HuaweiHagridWspLib.kt. Ver LICENSE.
import CommonCrypto
import CryptoKit
import Foundation

public enum Hagrid {
    // MARK: Tramas

    /// CRC-16/XMODEM, el de las tramas que se escriben.
    static func crcEscritura(_ datos: [UInt8]) -> UInt16 {
        datos.reduce(0) { crc, byte in
            (0..<8).reduce(crc ^ UInt16(byte) << 8) { c, _ in c & 0x8000 != 0 ? (c << 1) ^ 0x1021 : c << 1 }
        }
    }

    /// CRC-16/MODBUS, el de las tramas que llegan.
    static func crcNotificacion(_ datos: [UInt8]) -> UInt16 {
        datos.reduce(0xFFFF) { crc, byte in
            (0..<8).reduce(crc ^ UInt16(byte)) { c, _ in c & 1 != 0 ? (c >> 1) ^ 0xA001 : c >> 1 }
        }
    }

    static func tramas(_ datos: [UInt8], cifradas: Bool = false) -> [[UInt8]] {
        let total = max(1, (datos.count + 14) / 15)
        return (0..<total).map { i in
            let trozo = datos.dropFirst(i * 15).prefix(15)
            var trama: [UInt8] = [cifradas ? 0xDC : 0xDB, UInt8(trozo.count + 3), UInt8((total - 1) << 4 | i)]
            trama += trozo
            trama += [0, 0]
            let crc = crcEscritura(trama)
            trama[trama.count - 2] = UInt8(crc & 0xFF)
            trama[trama.count - 1] = UInt8(crc >> 8)
            return trama
        }
    }

    /// Junta las tramas de una característica.
    struct Ensamblador {
        private var total = 0
        private var cifrada = false
        private var trozos: [Int: [UInt8]] = [:]

        init() {}

        mutating func añadir(_ trama: [UInt8]) -> (datos: [UInt8], cifrada: Bool)? {
            guard trama.count >= 5, trama[0] == 0xBD || trama[0] == 0xCD else { return nil }
            let crc = UInt16(trama[trama.count - 2]) | UInt16(trama[trama.count - 1]) << 8
            let largo = Int(trama[1]) - 3
            let cuantas = Int(trama[2] >> 4) + 1
            let indice = Int(trama[2] & 0x0F)
            let esCifrada = trama[0] == 0xCD
            guard crcNotificacion(Array(trama.dropLast(2))) == crc,
                  largo >= 0, trama.count >= largo + 5, indice < cuantas else { return nil }
            let datos = Array(trama[3..<3 + largo])
            if cuantas == 1 {
                total = 0
                return (datos, esCifrada)
            }
            if indice == 0 {
                total = cuantas
                cifrada = esCifrada
                trozos = [:]
            } else if total != cuantas || cifrada != esCifrada {
                total = 0
                return nil
            }
            trozos[indice] = datos
            guard trozos.count == total else { return nil }
            let junto = (0..<total).flatMap { trozos[$0] ?? [] }
            total = 0
            return (junto, cifrada)
        }
    }

    // MARK: Criptografía

    static func token(randA: [UInt8], randB: [UInt8], cak: [UInt8], sufijo: String) -> [UInt8] {
        func hmac(_ mensaje: [UInt8], _ clave: [UInt8]) -> [UInt8] {
            Array(HMAC<SHA256>.authenticationCode(for: mensaje, using: SymmetricKey(data: clave)))
        }
        return hmac(randA + randB, hmac(randA + randB, cak + Array(sufijo.utf8)))
    }

    static func claveRaiz(c1: [UInt8], c2: [UInt8], mac: String) -> [UInt8] {
        func resumen(_ datos: [UInt8]) -> [UInt8] { Array(SHA256.hash(data: datos).prefix(16)) }
        let c3 = Array((mac + "0000").utf8)
        let mezcla = zip(c1, c2).map { ($0 << 4) ^ $1 }
        return resumen(zip(resumen(mezcla), c3).map { ($0 >> 6) ^ $1 })
    }

    /// AES-128-CTR: cifrar y descifrar son la misma operación.
    static func aesCTR(_ datos: [UInt8], clave: [UInt8], iv: [UInt8]) -> [UInt8] {
        var cifrador: CCCryptorRef?
        let estado = CCCryptorCreateWithMode(
            CCOperation(kCCEncrypt), CCMode(kCCModeCTR), CCAlgorithm(kCCAlgorithmAES), CCPadding(ccNoPadding),
            iv, clave, clave.count, nil, 0, 0, 0, &cifrador)
        guard estado == kCCSuccess, let cifrador else { return [] }
        defer { CCCryptorRelease(cifrador) }
        var salida = [UInt8](repeating: 0, count: datos.count)
        var escritos = 0
        guard CCCryptorUpdate(cifrador, datos, datos.count, &salida, datos.count, &escritos) == kCCSuccess
        else { return [] }
        return salida
    }

    public static func bytes(hex: String) -> [UInt8]? {
        let limpio = hex.filter { !$0.isWhitespace && $0 != ":" && $0 != "-" }
        guard limpio.count.isMultiple(of: 2), limpio.allSatisfy(\.isHexDigit) else { return nil }
        let letras = Array(limpio)
        return stride(from: 0, to: letras.count, by: 2).compactMap { UInt8(String(letras[$0...$0 + 1]), radix: 16) }
    }
}
