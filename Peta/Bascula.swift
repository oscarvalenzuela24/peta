@preconcurrency import CoreBluetooth
import Observation
import PetaCore

/// El Bluetooth de la báscula; el protocolo está en `SesionHagrid`.
@MainActor @Observable
final class Bascula: NSObject {
    private(set) var texto = ""
    private(set) var encontradas: [CBPeripheral] = []

    @ObservationIgnored private var central: CBCentralManager?
    @ObservationIgnored private var periferico: CBPeripheral?
    @ObservationIgnored private var caracteristicas: [CaracteristicaHagrid: CBCharacteristic] = [:]
    @ObservationIgnored private var serviciosPendientes = 0
    @ObservationIgnored private var avisosPendientes: Set<CBUUID> = []
    @ObservationIgnored private var sesion: SesionHagrid?
    @ObservationIgnored private var silencio: Task<Void, Never>?
    @ObservationIgnored private var claves: ClavesBascula?
    @ObservationIgnored private var usuario: UsuarioBascula?
    @ObservationIgnored private var alMedir: ((MedicionHagrid) -> Void)?

    func buscar(claves: ClavesBascula, usuario: UsuarioBascula, alMedir: @escaping (MedicionHagrid) -> Void) {
        parar()
        self.claves = claves
        self.usuario = usuario
        self.alMedir = alMedir
        texto = "Súbete a la báscula para despertarla…"
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func conectar(_ encontrada: CBPeripheral) {
        central?.stopScan()
        periferico = encontrada
        encontrada.delegate = self
        texto = "Conectando…"
        central?.connect(encontrada)
    }

    func parar() {
        silencio?.cancel()
        sesion = nil
        if let periferico { central?.cancelPeripheralConnection(periferico) }
        central?.stopScan()
        central = nil
        periferico = nil
        caracteristicas = [:]
        encontradas = []
    }

    private func terminar(_ motivo: String) {
        parar()
        texto = motivo
    }

    private func empezarSesion() {
        guard let claves, let usuario else { return }
        let nueva = SesionHagrid(claves: claves, usuario: usuario, calendario: .current)
        sesion = nueva
        texto = "Midiendo: quédate quieto y descalzo."
        ejecutar(nueva.empezar())
    }

    private func ejecutar(_ acciones: [SesionHagrid.Accion]) {
        for accion in acciones {
            switch accion {
            case .escribir(let destino, let tramas):
                guard let periferico, let caracteristica = caracteristicas[destino] else { continue }
                let tipo: CBCharacteristicWriteType =
                    caracteristica.properties.contains(.write) ? .withResponse : .withoutResponse
                for trama in tramas { periferico.writeValue(Data(trama), for: caracteristica, type: tipo) }
            case .medicion(let medicion):
                alMedir?(medicion)
                terminar("Guardado: \(medicion.pesoKg.formatted()) kg")
                return
            case .fallo(let motivo):
                terminar(motivo)
                return
            }
        }
        esperar()
    }

    /// Tras dos segundos sin noticias se empuja la conversación.
    private func esperar() {
        silencio?.cancel()
        silencio = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self, let acciones = self.sesion?.continuar() else { return }
            self.ejecutar(acciones)
        }
    }
}

extension Bascula: @preconcurrency CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: central.scanForPeripherals(withServices: nil)
        case .poweredOff: texto = "Activa el Bluetooth."
        case .unauthorized: texto = "Da permiso de Bluetooth a Peta en Ajustes de iOS."
        default: break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let nombre = (peripheral.name ?? "").uppercased()
        guard ["SCALE", "HEM", "HAGRID", "HUAWEI"].contains(where: { nombre.contains($0) }),
              !encontradas.contains(where: { $0.identifier == peripheral.identifier }) else { return }
        encontradas.append(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        terminar("No se pudo conectar.")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral,
                        error: (any Error)?) {
        if peripheral == periferico { terminar("La báscula se ha desconectado sin dar la medida.") }
    }
}

extension Bascula: @preconcurrency CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        let servicios = peripheral.services ?? []
        serviciosPendientes = servicios.count
        for servicio in servicios { peripheral.discoverCharacteristics(nil, for: servicio) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        for caracteristica in service.characteristics ?? [] {
            if let tipo = CaracteristicaHagrid(rawValue: caracteristica.uuid.uuidString) {
                caracteristicas[tipo] = caracteristica
            }
        }
        serviciosPendientes -= 1
        guard serviciosPendientes == 0 else { return }
        guard caracteristicas[.pedirAuth] != nil else { return terminar("Esto no parece una báscula Huawei compatible.") }

        let avisables = caracteristicas.values.filter { !$0.properties.isDisjoint(with: [.notify, .indicate]) }
        avisosPendientes = Set(avisables.map(\.uuid))
        for caracteristica in avisables { peripheral.setNotifyValue(true, for: caracteristica) }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic,
                    error: (any Error)?) {
        if avisosPendientes.remove(characteristic.uuid) != nil, avisosPendientes.isEmpty { empezarSesion() }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard let datos = characteristic.value,
              let tipo = CaracteristicaHagrid(rawValue: characteristic.uuid.uuidString),
              let acciones = sesion?.recibir(tipo, Array(datos), ahora: .now) else { return }
        ejecutar(acciones)
    }
}
