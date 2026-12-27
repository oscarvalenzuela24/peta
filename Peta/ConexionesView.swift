import PetaCore
import SwiftUI

/// Calendario, alarmas, Apple Salud y reloj.
struct ConexionesView: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let conexiones = modelo.estado.conexiones
        Form {
            Section {
                Toggle("Elegir la hora según mi calendario", isOn: interruptor(\.calendario, "Da acceso completo al calendario a Peta en Ajustes de iOS.") {
                    await CalendarioiPhone.pedirPermiso()
                })
                Toggle("Apuntar mis entrenos en el calendario", isOn: interruptor(\.anotar, "Da acceso completo al calendario a Peta en Ajustes de iOS.") {
                    await CalendarioiPhone.pedirPermiso()
                })
            } header: {
                Text("Calendario")
            } footer: {
                Text("Un evento de 3 horas o más (o de todo el día) que se llame «trabajo» o «turno» marca el día como de trabajo; «vacaciones», como vacaciones. Lo demás solo ocupa sus horas.")
            }
            Section {
                Toggle("Alarma para levantarme", isOn: interruptor(\.alarmaDespertar, "Permite las alarmas de Peta en Ajustes de iOS.") {
                    await Alarmas.pedirPermiso()
                })
                Toggle("Alarma para entrenar", isOn: interruptor(\.alarmaEntreno, "Permite las alarmas de Peta en Ajustes de iOS.") {
                    await Alarmas.pedirPermiso()
                })
                if modelo.estado.horario != nil {
                    DatePicker("No entrenar después de", selection: ultimaHora, displayedComponents: .hourAndMinute)
                }
            } header: {
                Text("Alarmas y horas")
            } footer: {
                Text("Se ponen para los próximos 7 días y se actualizan cada vez que abres Peta.")
            }
            Section {
                Toggle("Leer sueño, pasos y pulso", isOn: Binding(
                    get: { conexiones.salud },
                    set: { activar in Task { await modelo.conectarSalud(activar) } }))
                if conexiones.salud, modelo.salud?.vacio ?? true {
                    Text("Todavía no llega ningún dato.").foregroundStyle(.secondary)
                }
            } header: {
                Text("Apple Salud")
            } footer: {
                Text("En Huawei Salud: Yo → Gestión de privacidad → Compartir datos → Apple Salud.")
            }
            Section {
                Toggle("Vibrar en el reloj al acabar el descanso", isOn: Binding(
                    get: { conexiones.reloj },
                    set: { activar in Task { await modelo.conectarReloj(activar) } }))
                Button(modelo.pulsometro.activo ? "Desconectar el pulso" : "Probar pulso en vivo",
                       systemImage: "heart.fill") {
                    if modelo.pulsometro.activo { modelo.pulsometro.parar() } else { modelo.pulsometro.conectar() }
                }
                if let pulso = modelo.pulsometro.pulso {
                    LabeledContent("Pulso", value: "\(pulso) ppm")
                } else if !modelo.pulsometro.texto.isEmpty {
                    Text(modelo.pulsometro.texto).foregroundStyle(.secondary)
                }
            } header: {
                Text("Reloj")
            } footer: {
                Text("Activa en Huawei Salud las notificaciones de Peta. Para el pulso, en el reloj: Ajustes → Transmisión de datos de FC. Si esa opción no aparece, tu reloj no lo envía.")
            }
        }
        .scrollContentBackground(.hidden)
        .fondoApp()
        .navigationTitle("Conexiones")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func interruptor(_ campo: WritableKeyPath<Conexiones, Bool> & Sendable, _ fallo: String,
                             _ pedir: @escaping @Sendable () async -> Bool) -> Binding<Bool> {
        Binding(get: { modelo.estado.conexiones[keyPath: campo] }, set: { activar in
            Task {
                let permitido = activar ? await pedir() : false
                if activar && !permitido { modelo.error = fallo }
                modelo.conectar(campo, permitido)
            }
        })
    }

    private var ultimaHora: Binding<Date> {
        Binding(get: {
            let minutos = modelo.estado.horario?.ultimaHora ?? 22 * 60
            return modelo.calendario.date(bySettingHour: minutos / 60, minute: minutos % 60, second: 0, of: .now) ?? .now
        }, set: { fecha in
            let c = modelo.calendario.dateComponents([.hour, .minute], from: fecha)
            modelo.cambiar { $0.horario?.ultimaHora = (c.hour ?? 22) * 60 + (c.minute ?? 0) }
        })
    }
}
