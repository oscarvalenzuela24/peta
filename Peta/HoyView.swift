import PetaCore
import SwiftUI

struct HoyView: View {
    @Environment(Modelo.self) private var modelo

    private var saludo: String {
        switch modelo.calendario.component(.hour, from: .now) {
        case 6..<13: "Buenos días"
        case 13..<21: "Buenas tardes"
        default: "Buenas noches"
        }
    }

    private var fecha: String {
        let texto = Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide))
        return texto.prefix(1).uppercased() + texto.dropFirst()
    }

    var body: some View {
        let siguiente = modelo.pendientes.first
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if modelo.estado.condicion == nil || modelo.estado.horario == nil {
                        TarjetaTest().aparecer(0)
                    }
                    TarjetaProximo(sesion: siguiente).aparecer(0)
                    TarjetaDia().aparecer(1)
                    if let salud = modelo.salud {
                        TarjetaSalud(datos: salud).aparecer(1)
                    }
                    TarjetaRevision(consejos: modelo.consejos.filter { $0.tono == .ojo }).aparecer(1)
                    TarjetaSemana().aparecer(1)
                    TarjetaCuerpo().aparecer(2)
                    TarjetaNutricion().aparecer(3)
                    TarjetaUltimo().aparecer(4)
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .fondoApp(siguiente?.plan.grupo.color ?? Tema.menta)
            .navigationTitle(saludo)
            .navigationSubtitle(fecha)
            .toolbar {
                Button("Registrar pesada", systemImage: "scalemass.fill") { modelo.apuntandoPeso = true }
            }
        }
    }
}

private struct TarjetaTest: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        Button {
            modelo.ajustando = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "wand.and.sparkles")
                    .font(.title2)
                    .foregroundStyle(Tema.tinta)
                    .frame(width: 48, height: 48)
                    .background(Tema.menta, in: .circle)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Adapta Peta a ti").font(.headline)
                    Text("Tu horario, tu objetivo y tus fuerzas. Tres minutos.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .tarjeta()
        }
        .buttonStyle(.plain)
    }
}

private struct TarjetaProximo: View {
    @Environment(Modelo.self) private var modelo
    let sesion: Sesion?

    var body: some View {
        if let curso = modelo.estado.enCurso {
            cabecera(grupo: curso.grupo, ejercicio: curso.plan[curso.actual ?? 0].ejercicioId,
                     etiqueta: "EN CURSO", detalle: "\(curso.hechas.reduce(0) { $0 + $1.count }) series hechas",
                     boton: "Seguir entrenando") { modelo.pestaña = .entrenar }
        } else if let sesion, let inicio = sesion.inicio {
            let plan = modelo.plan(sesion.plan.grupo, minutos: sesion.duracionMin, dia: inicio)
            cabecera(grupo: sesion.plan.grupo, ejercicio: plan.first?.ejercicioId ?? "",
                     etiqueta: cuando(inicio) + (sesion.movida ? " · MOVIDO" : ""),
                     detalle: "\(sesion.duracionMin) min · \(plan.count) ejercicios",
                     boton: "Empezar") { modelo.preparar(sesion.plan.grupo, minutos: sesion.duracionMin) }
        } else {
            cabecera(grupo: .completo, ejercicio: "jumping-jacks", etiqueta: "SIN RUTINA",
                     detalle: "Elige una ya hecha y ajusta las horas", boton: "Elegir rutina") {
                modelo.pestaña = .rutina
            }
        }
    }

    private func cuando(_ fecha: Date) -> String {
        let hora = fecha.formatted(.dateTime.hour().minute())
        if modelo.calendario.isDateInToday(fecha) { return "HOY · \(hora)" }
        if modelo.calendario.isDateInTomorrow(fecha) { return "MAÑANA · \(hora)" }
        return "\(fecha.formatted(.dateTime.weekday(.wide).day()).uppercased()) · \(hora)"
    }

    private func cabecera(grupo: Grupo, ejercicio: String, etiqueta: String, detalle: String, boton: String,
                          accion: @escaping () -> Void) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(etiqueta).font(.caption.weight(.heavy)).foregroundStyle(grupo.color).kerning(1)
                    Text(grupo.texto).font(.system(.largeTitle, design: .rounded, weight: .heavy))
                        .lineLimit(2).minimumScaleFactor(0.7)
                    Text(detalle).font(.subheadline).foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Muneco(ejercicioId: ejercicio, animado: true, color: grupo.color)
                    .frame(width: 128, height: 128)
            }
            BotonGrande(texto: boton, color: grupo.color, accion: accion)
        }
        .foregroundStyle(.white)
        .padding(20)
        .background(grupo.gradiente, in: .rect(cornerRadius: 30))
        .shadow(color: grupo.color.opacity(0.3), radius: 18, y: 10)
    }
}

private struct TarjetaSemana: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let dias = modelo.diasSemana
        let hechos = dias.filter(\.hecho).count
        let total = dias.filter { $0.hecho || $0.planeado != nil }.count
        VStack(spacing: 16) {
            HStack(spacing: 18) {
                ZStack {
                    Anillo(progreso: total > 0 ? Double(hechos) / Double(total) : 0, grosor: 11)
                    Text("\(hechos)/\(total)").font(.system(.title3, design: .rounded, weight: .bold))
                        .contentTransition(.numericText())
                }
                .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Esta semana").font(.headline)
                    Label("\(modelo.racha) semanas seguidas", systemImage: "flame.fill")
                        .font(.subheadline.bold()).foregroundStyle(Tema.naranja)
                    Text(total == 0 ? "Sin entrenos planeados" : hechos >= total ? "Semana completada" : "Quedan \(total - hechos)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
            }
            PuntosSemana(dias: dias, tamaño: 28, tinta: .primary)
        }
        .tarjeta()
    }
}

private struct TarjetaCuerpo: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        let pesadas = modelo.pesadas
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Tu cuerpo").font(.headline)
                Spacer()
                Button("Ver progreso") { modelo.pestaña = .progreso }.font(.subheadline.bold())
            }
            if let ultima = pesadas.last {
                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(ultima.pesoKg.corto).font(.system(size: 46, weight: .heavy, design: .rounded))
                                .contentTransition(.numericText())
                            Text("kg").font(.headline).foregroundStyle(.secondary)
                        }
                        if pesadas.count > 1 {
                            let cambio = ultima.pesoKg - pesadas[pesadas.count - 2].pesoKg
                            Label("\(abs(cambio).corto) kg desde la anterior",
                                  systemImage: cambio <= 0 ? "arrow.down.right" : "arrow.up.right")
                                .font(.caption.bold()).foregroundStyle(.secondary)
                        }
                    }
                    Chispa(valores: pesadas.suffix(14).map(\.pesoKg))
                        .stroke(Tema.menta, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        .frame(height: 46)
                }
                HStack {
                    Cifra(nombre: "Grasa", valor: ultima.grasaPct?.corto ?? "–", unidad: "%",
                          simbolo: "drop.fill", color: Tema.ambar)
                    Cifra(nombre: "Músculo", valor: ultima.musculoKg?.corto ?? "–", unidad: "kg",
                          simbolo: "bolt.fill", color: Tema.coral)
                    Cifra(nombre: "IMC", valor: modelo.imc(ultima.pesoKg)?.corto ?? "–",
                          simbolo: "figure", color: Tema.azul)
                }
            } else {
                Text("Aún no has apuntado ninguna pesada.").foregroundStyle(.secondary)
            }
            BotonGrande(texto: "Registrar pesada", simbolo: "plus") { modelo.apuntandoPeso = true }
        }
        .tarjeta()
    }
}

private struct TarjetaNutricion: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        if let m = modelo.metricas {
            VStack(alignment: .leading, spacing: 12) {
                Text("Objetivo de hoy").font(.headline)
                HStack {
                    Cifra(nombre: "Calorías", valor: "\(Int(m.caloriasObjetivo))", unidad: "kcal",
                          simbolo: "flame.fill", color: Tema.naranja)
                    Cifra(nombre: "Proteína", valor: "\(Int(m.proteinaG))", unidad: "g",
                          simbolo: "fork.knife", color: Tema.menta)
                    Cifra(nombre: "Basal", valor: "\(Int(m.tmb))", unidad: "kcal",
                          simbolo: "heart.fill", color: Tema.coral)
                }
            }
            .tarjeta()
        }
    }
}

private struct TarjetaUltimo: View {
    @Environment(Modelo.self) private var modelo

    var body: some View {
        if let entreno = modelo.estado.entrenos.max(by: { $0.fecha < $1.fecha }) {
            HStack(spacing: 14) {
                Image(systemName: entreno.grupo.simbolo)
                    .font(.title2)
                    .foregroundStyle(entreno.grupo.color)
                    .frame(width: 52, height: 52)
                    .background(entreno.grupo.color.opacity(0.16), in: .circle)
                VStack(alignment: .leading) {
                    Text("Último: \(entreno.grupo.texto)").font(.headline)
                    Text("\(entreno.fecha.formatted(.dateTime.weekday(.wide).day().month())) · \(Estadisticas.series(entreno)) series · \(Estadisticas.volumen(entreno).corto) kg")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .tarjeta()
        }
    }
}
