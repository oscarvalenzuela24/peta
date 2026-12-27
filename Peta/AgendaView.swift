import PetaCore
import SwiftUI

/// Las próximas dos semanas, día por día: qué toca, a qué hora y por qué.
struct AgendaView: View {
    @Environment(Modelo.self) private var modelo
    let abrir: (String) -> Void
    @State private var abierto: Date?

    var body: some View {
        HStack {
            Label(modelo.descarga?.activa == true ? "Semana de descarga" : "Semana \(modelo.semanaCiclo) de \(Ciclo.largo)",
                  systemImage: "arrow.triangle.2.circlepath")
            Spacer()
            NavigationLink { ConexionesView() } label: {
                Label("Calendario y alarmas", systemImage: "alarm.fill")
            }
        }
        .font(.caption.bold())
        .foregroundStyle(.secondary)
        ForEach(Array(modelo.planDias.enumerated()), id: \.element.id) { indice, dia in
            tarjeta(dia, indice: indice)
                .aparecer(min(indice, 5))
        }
    }

    private func tarjeta(_ dia: DiaPlan, indice: Int) -> some View {
        let color = dia.grupo?.color ?? .gray
        let desplegado = abierto == dia.fecha || (abierto == nil && indice == 0)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                VStack(spacing: 0) {
                    Text(dia.fecha.formatted(.dateTime.weekday(.abbreviated)).uppercased()).font(.caption2.bold())
                    Text(dia.fecha.formatted(.dateTime.day())).font(.system(.title2, design: .rounded, weight: .bold))
                }
                .foregroundStyle(dia.grupo == nil ? Color.secondary : Tema.tinta)
                .frame(width: 50, height: 56)
                .background(dia.grupo == nil ? Color.primary.opacity(0.08) : color, in: .rect(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(dia.grupo?.texto ?? "Descanso").font(.headline)
                        if dia.hecho { Image(systemName: "checkmark.circle.fill").foregroundStyle(Tema.menta) }
                    }
                    if dia.grupo != nil, let hora = dia.hora, !dia.hecho {
                        Text("\(Planificador.reloj(hora)) · \(dia.minutos) min").font(.subheadline.bold())
                            .foregroundStyle(color)
                    }
                    if let despertar = dia.despertar {
                        Label("Arriba \(Planificador.reloj(despertar))\(dia.pesarse ? " · pésate" : "")",
                              systemImage: dia.pesarse ? "scalemass.fill" : "alarm.fill")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                MenuDia(dia: dia)
            }
            if desplegado {
                Text(dia.motivo).font(.caption).foregroundStyle(.secondary)
                ForEach(dia.eventos.indices, id: \.self) { i in
                    let evento = dia.eventos[i]
                    Label(evento.todoElDia ? evento.titulo
                          : "\(evento.inicio.formatted(date: .omitted, time: .shortened)) \(evento.titulo)",
                          systemImage: "calendar")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                if let grupo = dia.grupo, !dia.hecho {
                    FilaMunecos(plan: modelo.plan(grupo, minutos: dia.minutos, dia: dia.fecha), color: color, abrir: abrir)
                    if indice == 0 {
                        BotonGrande(texto: "Entrenar", color: color) { modelo.preparar(grupo, minutos: dia.minutos) }
                    }
                }
            }
        }
        .tarjeta()
        .contentShape(.rect)
        .onTapGesture {
            withAnimation(.spring(duration: 0.35)) { abierto = desplegado ? .distantPast : dia.fecha }
        }
    }
}

/// Cambiar qué clase de día es: el plan se recoloca solo.
struct MenuDia: View {
    @Environment(Modelo.self) private var modelo
    let dia: DiaPlan
    @State private var eligiendo = false
    @State private var elegida = Date.now

    var body: some View {
        Menu {
            ForEach(TipoDia.allCases, id: \.self) { tipo in
                Button(tipo.texto, systemImage: tipo.simbolo) {
                    withAnimation(.spring(duration: 0.4)) { modelo.marcar(dia: dia.fecha, como: tipo) }
                }
            }
            Button("Según mi horario", systemImage: "arrow.uturn.backward") {
                withAnimation(.spring(duration: 0.4)) {
                    modelo.marcar(dia: dia.fecha, como: nil)
                    modelo.fijar(hora: nil, dia: dia.fecha)
                }
            }
            if dia.grupo != nil, !dia.hecho {
                Button("Cambiar la hora…", systemImage: "clock") {
                    let minutos = dia.hora ?? 17 * 60
                    elegida = modelo.calendario.date(bySettingHour: minutos / 60, minute: minutos % 60, second: 0,
                                                     of: dia.fecha) ?? .now
                    eligiendo = true
                }
            }
        } label: {
            Label(dia.tipo.texto, systemImage: dia.tipo.simbolo)
                .font(.caption.bold())
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.08), in: .capsule)
        }
        .tint(.primary)
        .sensoryFeedback(.selection, trigger: dia.tipo)
        .sheet(isPresented: $eligiendo) {
            NavigationStack {
                DatePicker("Hora", selection: $elegida, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .navigationTitle("¿A qué hora entrenas?")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancelar") { eligiendo = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Guardar") {
                                let c = modelo.calendario.dateComponents([.hour, .minute], from: elegida)
                                modelo.fijar(hora: (c.hour ?? 0) * 60 + (c.minute ?? 0), dia: dia.fecha)
                                eligiendo = false
                            }
                        }
                    }
            }
            .presentationDetents([.height(320)])
        }
    }
}

/// Lo que hay que hacer hoy, en orden.
struct TarjetaDia: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let dias = modelo.planDias
        if let hoy = dias.first, let horario = modelo.estado.horario {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Tu día").font(.headline)
                    Spacer()
                    MenuDia(dia: hoy)
                }
                if let despertar = hoy.despertar {
                    fila(despertar, "Levántate", "alarm.fill", Tema.ambar)
                    if hoy.pesarse {
                        let pesado = modelo.estado.pesadas.contains { modelo.calendario.isDateInToday($0.fecha) }
                        fila(despertar + 5, pesado ? "Pesado" : "Pésate antes de desayunar",
                             pesado ? "checkmark.circle.fill" : "scalemass.fill", Tema.menta)
                    }
                }
                if hoy.tipo == .escuela || (hoy.tipo == .trabajo
                    && horario.diasEscuela.contains(modelo.calendario.component(.weekday, from: hoy.fecha))) {
                    fila(horario.entrada, "Escuela hasta las \(Planificador.reloj(horario.salida))",
                         "graduationcap.fill", Tema.azul)
                    fila(horario.comido, "Ya comido", "fork.knife", Tema.naranja)
                }
                if let grupo = hoy.grupo, hoy.hecho {
                    Label("\(grupo.texto): hecho", systemImage: "checkmark.circle.fill")
                        .font(.subheadline).foregroundStyle(Tema.menta)
                } else if let grupo = hoy.grupo, let hora = hoy.hora {
                    fila(hora, "Entrena \(grupo.texto.lowercased())", grupo.simbolo, grupo.color)
                    if hoy.movida {
                        Text(hoy.motivo).font(.caption).foregroundStyle(Tema.ambar)
                    }
                } else {
                    Label(hoy.motivo, systemImage: "bed.double.fill").font(.subheadline).foregroundStyle(.secondary)
                }
                if let dormir = hoy.dormir {
                    fila(dormir, "A dormir", "moon.fill", Tema.morado)
                }
                if dias.count > 1 {
                    let mañana = dias[1]
                    Divider()
                    Text("Mañana: \(mañana.grupo?.texto.lowercased() ?? "descanso")")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        boton("Hoy", hoy)
                        boton("Mañana", mañana)
                    }
                }
            }
            .tarjeta()
        }
    }

    private func fila(_ minuto: Int, _ texto: String, _ simbolo: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Text(Planificador.reloj(minuto)).font(.subheadline.bold().monospacedDigit()).frame(width: 48, alignment: .trailing)
            Image(systemName: simbolo).foregroundStyle(color).frame(width: 22)
            Text(texto).font(.subheadline)
        }
    }

    /// Un toque para decir que se trabaja, y otro para deshacerlo.
    private func boton(_ cuando: String, _ dia: DiaPlan) -> some View {
        let trabaja = dia.tipo == .trabajo
        return Button {
            let marcado = modelo.estado.horario?.marcados[Horario.clave(dia.fecha, modelo.calendario)]
            let nuevo: TipoDia? = trabaja ? (marcado == .trabajo ? nil : .libre) : .trabajo
            withAnimation(.spring(duration: 0.4)) { modelo.marcar(dia: dia.fecha, como: nuevo) }
        } label: {
            Label(trabaja ? "\(cuando) no trabajo" : "\(cuando) trabajo",
                  systemImage: trabaja ? "arrow.uturn.backward" : "briefcase.fill")
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
        }
        .font(.subheadline.bold())
        .buttonStyle(.glass)
    }
}

/// La revisión: qué va bien y qué cambiar.
struct TarjetaRevision: View {
    var titulo = "Tu revisión"
    let consejos: [Consejo]

    var body: some View {
        if !consejos.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text(titulo).font(.headline)
                ForEach(consejos) { consejo in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: consejo.tono == .bien ? "checkmark.circle.fill"
                              : consejo.tono == .ojo ? "exclamationmark.triangle.fill" : "info.circle.fill")
                            .foregroundStyle(consejo.tono == .bien ? Tema.menta : consejo.tono == .ojo ? Tema.ambar : Tema.azul)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(consejo.titulo).font(.subheadline.bold())
                            Text(consejo.texto).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .tarjeta()
        }
    }
}

/// Sueño, pasos y pulso en reposo que llegan a Apple Salud.
struct TarjetaSalud: View {
    let datos: DatosSalud

    var body: some View {
        if !datos.vacio {
            HStack {
                if let sueño = datos.sueño {
                    dato("Dormiste", "\(sueño.formatted(.number.precision(.fractionLength(1)))) h", "moon.fill", Tema.morado)
                }
                if let pasos = datos.pasos {
                    dato("Pasos", pasos.formatted(), "figure.walk", Tema.menta)
                }
                if let reposo = datos.reposo {
                    dato("En reposo", "\(reposo) ppm", "heart.fill", Tema.coral)
                }
            }
            .tarjeta()
        }
    }

    private func dato(_ titulo: String, _ valor: String, _ simbolo: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(titulo, systemImage: simbolo).font(.caption).foregroundStyle(color)
            Text(valor).font(.system(.title3, design: .rounded, weight: .bold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
