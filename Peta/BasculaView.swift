import PetaCore
import SwiftUI

struct BasculaView: View {
    @Environment(Modelo.self) private var modelo
    @State private var bascula = Bascula()
    @AppStorage("bascula.cak") private var cak = ""
    @AppStorage("bascula.c1") private var c1 = ""
    @AppStorage("bascula.c2") private var c2 = ""
    @AppStorage("bascula.mac") private var mac = ""

    var body: some View {
        let claves = ClavesBascula(cak: cak, c1: c1, c2: c2, mac: mac)
        Form {
            Section {
                Button("Buscar báscula") {
                    if let claves { buscar(claves) }
                }
                .buttonStyle(.glassProminent)
                .disabled(claves == nil)
                if !bascula.texto.isEmpty { Text(bascula.texto) }
                ForEach(bascula.encontradas, id: \.identifier) { encontrada in
                    Button(encontrada.name ?? "Sin nombre") { bascula.conectar(encontrada) }
                }
            }
            Section {
                campo("CAK", $cak)
                campo("C1", $c1)
                campo("C2", $c2)
                campo("MAC (AA:BB:CC:DD:EE:FF)", $mac)
            } header: {
                Text("Claves (experimental)")
            } footer: {
                Text("CAK, C1 y C2 son 32 cifras hexadecimales cada una; son claves de Huawei y Peta no las trae. La MAC es la dirección Bluetooth de tu báscula. Sin ellas, apunta el peso a mano desde Hoy.")
            }
        }
        .navigationTitle("Báscula")
        .onDisappear { bascula.parar() }
    }

    private func campo(_ nombre: String, _ valor: Binding<String>) -> some View {
        TextField(nombre, text: valor)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(.body.monospaced())
    }

    private func buscar(_ claves: ClavesBascula) {
        guard let perfil = modelo.estado.perfil else { return }
        let usuario = UsuarioBascula(hombre: perfil.sexo == .hombre,
                                     edad: perfil.edad(en: .now, calendario: modelo.calendario),
                                     alturaCm: Int(perfil.alturaCm.rounded()),
                                     pesoKg: modelo.ultimaPesada?.pesoKg ?? 70)
        bascula.buscar(claves: claves, usuario: usuario) { medicion in
            modelo.cambiar {
                var pesada = Pesada(fecha: .now, pesoKg: medicion.pesoKg, grasaPct: medicion.grasaPct,
                                    fuente: .bascula, aguaPct: medicion.aguaPct)
                pesada.esqueleticoKg = medicion.musculoKg
                $0.pesadas.append(pesada)
            }
        }
    }
}
