import PetaCore
import SwiftUI

struct FilaSesion: View {
    let sesion: Sesion

    var body: some View {
        VStack(alignment: .leading) {
            Text(sesion.plan.grupo.texto).font(.headline)
            if let inicio = sesion.inicio {
                Text("\(inicio.formatted(.dateTime.weekday(.wide).day().month().hour().minute())) · \(sesion.duracionMin) min")
                if sesion.movida {
                    Text("Movido desde el \(sesion.diaOriginal.formatted(.dateTime.weekday(.wide).day()))")
                        .font(.caption).foregroundStyle(.orange)
                }
            } else {
                Text("No cabe: \(sesion.diaOriginal.formatted(.dateTime.day().month()))").foregroundStyle(.red)
            }
        }
    }
}

struct RutinaView: View {
    @Environment(Modelo.self) private var modelo
    @State private var nuevoDia = false
    @State private var nuevoBloqueo = false

    var body: some View {
        NavigationStack {
            List {
                Section("Próximas dos semanas") {
                    ForEach(modelo.sesiones) { FilaSesion(sesion: $0) }
                }
                Section("Semana tipo") {
                    ForEach(modelo.estado.rutina) { plan in
                        LabeledContent(
                            "\(modelo.calendario.weekdaySymbols[plan.diaSemana - 1].capitalized) · \(plan.grupo.texto)",
                            value: "\(plan.hora):\(String(format: "%02d", plan.minuto)) · \(plan.duracionMin) min")
                    }
                    .onDelete { indices in modelo.cambiar { $0.rutina.remove(atOffsets: indices) } }
                    Button("Añadir día") { nuevoDia = true }
                }
                Section("Bloqueos") {
                    ForEach(modelo.estado.bloqueos) { bloqueo in
                        LabeledContent(
                            "\(bloqueo.desde.formatted(.dateTime.day().month())) – \(bloqueo.hasta.formatted(.dateTime.day().month()))",
                            value: bloqueo.maxMinutos.map { "máx. \($0) min" } ?? "sin entreno")
                    }
                    .onDelete { indices in modelo.cambiar { $0.bloqueos.remove(atOffsets: indices) } }
                    Button("Añadir bloqueo") { nuevoBloqueo = true }
                }
            }
            .navigationTitle("Rutina")
            .sheet(isPresented: $nuevoDia) { NuevoDiaView() }
            .sheet(isPresented: $nuevoBloqueo) { NuevoBloqueoView() }
        }
    }
}

private struct NuevoDiaView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State private var diaSemana = 2
    @State private var hora = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now)!
    @State private var duracion = 45
    @State private var grupo = Grupo.completo

    var body: some View {
        NavigationStack {
            Form {
                Picker("Día", selection: $diaSemana) {
                    ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) {
                        Text(modelo.calendario.weekdaySymbols[$0 - 1].capitalized)
                    }
                }
                DatePicker("Hora", selection: $hora, displayedComponents: .hourAndMinute)
                Stepper("\(duracion) min", value: $duracion, in: 10...180, step: 5)
                Picker("Grupo", selection: $grupo) {
                    ForEach(Grupo.allCases, id: \.self) { Text($0.texto) }
                }
            }
            .navigationTitle("Nuevo día")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        let c = modelo.calendario.dateComponents([.hour, .minute], from: hora)
                        modelo.cambiar {
                            $0.rutina.append(DiaEntreno(diaSemana: diaSemana, hora: c.hour ?? 18,
                                                        minuto: c.minute ?? 0, duracionMin: duracion, grupo: grupo))
                        }
                        cerrar()
                    }
                }
            }
        }
    }
}

private struct NuevoBloqueoView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.dismiss) private var cerrar
    @State private var desde = Date.now
    @State private var hasta = Date.now
    @State private var soloRecortar = false
    @State private var minutos = 20

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Desde", selection: $desde, displayedComponents: .date)
                DatePicker("Hasta", selection: $hasta, in: desde..., displayedComponents: .date)
                Toggle("Puedo, pero menos tiempo", isOn: $soloRecortar)
                if soloRecortar {
                    Stepper("Máximo \(minutos) min", value: $minutos, in: 10...120, step: 5)
                }
            }
            .navigationTitle("Bloqueo")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        modelo.cambiar {
                            $0.bloqueos.append(Bloqueo(desde: desde, hasta: max(desde, hasta),
                                                       maxMinutos: soloRecortar ? minutos : nil))
                        }
                        cerrar()
                    }
                }
            }
        }
    }
}
