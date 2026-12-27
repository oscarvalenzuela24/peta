@preconcurrency import CoreBluetooth
import Observation

/// Pulso en vivo de cualquier reloj o banda que lo transmita por el perfil estándar de Bluetooth.
@MainActor @Observable
final class Pulsometro: NSObject {
    private(set) var pulso: Int?
    private(set) var texto = ""
    private(set) var activo = false

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var periferico: CBPeripheral?
    @ObservationIgnored private var espera: Task<Void, Never>?
    private let servicio = CBUUID(string: "180D")
    private let medida = CBUUID(string: "2A37")

    func conectar() {
        parar()
        activo = true
        texto = "Buscando tu reloj…"
        central = CBCentralManager(delegate: self, queue: .main)
        espera = Task {
            try? await Task.sleep(for: .seconds(25))
            guard !Task.isCancelled, pulso == nil else { return }
            parar()
            texto = "No encontré ningún reloj transmitiendo el pulso."
        }
    }

    func parar() {
        espera?.cancel()
        if let periferico { central?.cancelPeripheralConnection(periferico) }
        if central?.state == .poweredOn { central?.stopScan() }
        central = nil
        periferico = nil
        pulso = nil
        activo = false
        texto = ""
    }

    #if targetEnvironment(simulator)
    func simular(_ valor: Int) {
        pulso = valor
        activo = true
    }
    #endif
}

extension Pulsometro: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            // El reloj puede estar ya enlazado con Huawei Salud y entonces no se anuncia.
            if let enlazado = central.retrieveConnectedPeripherals(withServices: [servicio]).first {
                enlazar(enlazado)
            } else {
                central.scanForPeripherals(withServices: [servicio])
            }
        case .poweredOff: texto = "Activa el Bluetooth."
        case .unauthorized: texto = "Da permiso de Bluetooth a Peta en Ajustes de iOS."
        default: break
        }
    }

    private func enlazar(_ encontrado: CBPeripheral) {
        central?.stopScan()
        periferico = encontrado
        encontrado.delegate = self
        texto = "Conectando…"
        central?.connect(encontrado)
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if periferico == nil { enlazar(peripheral) }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([servicio])
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                        error: (any Error)?) {
        guard peripheral == periferico else { return }
        pulso = nil
        texto = "Reconectando…"
        central.connect(peripheral)
    }
}

extension Pulsometro: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        for encontrado in peripheral.services ?? [] {
            peripheral.discoverCharacteristics([medida], for: encontrado)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        for caracteristica in service.characteristics ?? [] where caracteristica.uuid == medida {
            peripheral.setNotifyValue(true, for: caracteristica)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard let datos = characteristic.value.map({ [UInt8]($0) }), datos.count >= 2 else { return }
        // El primer bit dice si el pulso ocupa uno o dos bytes.
        let valor = datos[0] & 1 == 0 || datos.count < 3 ? Int(datos[1]) : Int(datos[1]) | Int(datos[2]) << 8
        if valor > 0 {
            pulso = valor
            texto = ""
        }
    }
}
