import PetaCore
import SwiftUI

struct FondoWidget: View {
    var grupo: Grupo?

    var body: some View {
        ZStack {
            (grupo ?? .completo).gradiente
            Circle()
                .fill((grupo ?? .completo).color.opacity(0.28))
                .frame(width: 150, height: 150)
                .blur(radius: 36)
                .offset(x: 60, y: -60)
        }
    }
}

private func dia(_ fecha: Date) -> String {
    let calendario = Calendar.current
    let hora = fecha.formatted(.dateTime.hour().minute())
    if calendario.isDateInToday(fecha) { return "Hoy · \(hora)" }
    if calendario.isDateInTomorrow(fecha) { return "Mañana · \(hora)" }
    return "\(fecha.formatted(.dateTime.weekday(.abbreviated).day())) · \(hora)"
}

private func kilos(_ valor: Double) -> String {
    valor.formatted(.number.precision(.fractionLength(0...1)))
}

private struct SinDatos: View {
    let resumen: Resumen?

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "dumbbell.fill").font(.title2).foregroundStyle(Tema.menta)
            Text(resumen == nil ? "Abre Peta" : "Sin entrenos").font(.caption.bold())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PuntosSemana: View {
    let dias: [Resumen.Dia]
    var tamaño: Double = 22
    var tinta: Color = .white

    var body: some View {
        HStack(spacing: 4) {
            ForEach(dias) { d in
                VStack(spacing: 4) {
                    Text(d.fecha.formatted(.dateTime.weekday(.narrow))).font(.caption2.bold())
                        .foregroundStyle(tinta.opacity(Calendar.current.isDateInToday(d.fecha) ? 1 : 0.5))
                    ZStack {
                        if d.hecho {
                            Circle().fill(Tema.menta)
                            Image(systemName: "checkmark").font(.system(size: tamaño * 0.45, weight: .black))
                                .foregroundStyle(Tema.tinta)
                        } else if let grupo = d.planeado {
                            Circle().stroke(grupo.color, lineWidth: 2.5)
                        } else {
                            Circle().fill(tinta.opacity(0.12))
                        }
                    }
                    .frame(width: tamaño, height: tamaño)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct WidgetProximoPequeno: View {
    let resumen: Resumen?
    let proximo: Resumen.Proximo?

    var body: some View {
        if let proximo {
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .top) {
                    Muneco(ejercicioId: proximo.ejercicios.first ?? "", color: proximo.grupo.color)
                        .frame(width: 56, height: 56)
                    Spacer()
                    Image(systemName: proximo.grupo.simbolo).font(.title3).foregroundStyle(proximo.grupo.color)
                }
                Spacer(minLength: 0)
                Text(proximo.grupo.texto).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
                Text(dia(proximo.fecha)).font(.caption.bold()).foregroundStyle(proximo.grupo.color)
                Text("\(proximo.minutos) min").font(.caption2).foregroundStyle(.white.opacity(0.6))
            }
            .foregroundStyle(.white)
        } else {
            SinDatos(resumen: resumen).foregroundStyle(.white)
        }
    }
}

struct WidgetProximoMediano: View {
    let resumen: Resumen?
    let proximo: Resumen.Proximo?

    var body: some View {
        if let resumen {
            HStack(spacing: 12) {
                WidgetProximoPequeno(resumen: resumen, proximo: proximo)
                VStack(alignment: .trailing, spacing: 6) {
                    ZStack {
                        Anillo(progreso: resumen.total > 0 ? Double(resumen.hechos) / Double(resumen.total) : 0, grosor: 8)
                        VStack(spacing: 0) {
                            Text("\(resumen.hechos)/\(resumen.total)").font(.headline.monospacedDigit())
                            Text("semana").font(.system(size: 8, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                        }
                    }
                    .frame(width: 66, height: 66)
                    Spacer(minLength: 0)
                    if let peso = resumen.pesoKg {
                        Chispa(valores: resumen.pesos)
                            .stroke(Tema.menta, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 72, height: 18)
                        Text("\(kilos(peso)) kg").font(.subheadline.bold())
                        if let grasa = resumen.grasaPct {
                            Text("\(kilos(grasa)) % grasa").font(.caption2).foregroundStyle(.white.opacity(0.6))
                        }
                    }
                }
            }
            .foregroundStyle(.white)
        } else {
            SinDatos(resumen: nil).foregroundStyle(.white)
        }
    }
}

struct WidgetGrande: View {
    let resumen: Resumen?
    let ahora: Date

    var body: some View {
        if let resumen {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Tu semana").font(.headline)
                    Spacer()
                    Label("\(resumen.racha)", systemImage: "flame.fill").font(.subheadline.bold()).foregroundStyle(Tema.naranja)
                }
                PuntosSemana(dias: resumen.semana)
                Divider().overlay(.white.opacity(0.2))
                ForEach(resumen.proximos.filter { $0.fecha > ahora }.prefix(3)) { proximo in
                    HStack(spacing: 10) {
                        Muneco(ejercicioId: proximo.ejercicios.first ?? "", color: proximo.grupo.color)
                            .frame(width: 38, height: 38)
                            .background(proximo.grupo.color.opacity(0.18), in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading) {
                            Text(proximo.grupo.texto).font(.subheadline.bold())
                            Text(dia(proximo.fecha)).font(.caption).foregroundStyle(.white.opacity(0.65))
                        }
                        Spacer()
                        Text("\(proximo.minutos) min").font(.caption.bold()).foregroundStyle(proximo.grupo.color)
                    }
                }
                Spacer(minLength: 0)
                if let peso = resumen.pesoKg {
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading) {
                            Text("Peso").font(.caption).foregroundStyle(.white.opacity(0.6))
                            Text("\(kilos(peso)) kg").font(.title3.bold())
                        }
                        Chispa(valores: resumen.pesos)
                            .stroke(Tema.menta, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                            .frame(height: 30)
                            .padding(.leading, 12)
                    }
                }
            }
            .foregroundStyle(.white)
        } else {
            SinDatos(resumen: nil).foregroundStyle(.white)
        }
    }
}

struct WidgetPeso: View {
    let resumen: Resumen?

    var body: some View {
        if let resumen, let peso = resumen.pesoKg {
            VStack(alignment: .leading, spacing: 4) {
                Label("Peso", systemImage: "scalemass.fill").font(.caption.bold()).foregroundStyle(Tema.menta)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(kilos(peso)).font(.system(size: 34, weight: .bold, design: .rounded))
                    Text("kg").font(.caption.bold()).foregroundStyle(.white.opacity(0.6))
                }
                if let cambio = resumen.cambioPeso {
                    Label("\(kilos(abs(cambio))) kg", systemImage: cambio <= 0 ? "arrow.down.right" : "arrow.up.right")
                        .font(.caption2.bold()).foregroundStyle(.white.opacity(0.75))
                }
                Chispa(valores: resumen.pesos)
                    .stroke(Tema.menta, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .padding(.vertical, 4)
                if let grasa = resumen.grasaPct {
                    Text("\(kilos(grasa)) % grasa").font(.caption2).foregroundStyle(.white.opacity(0.6))
                }
            }
            .foregroundStyle(.white)
        } else {
            VStack(spacing: 6) {
                Image(systemName: "scalemass.fill").font(.title2).foregroundStyle(Tema.menta)
                Text("Apunta tu peso").font(.caption.bold()).foregroundStyle(.white)
            }
        }
    }
}

struct WidgetSemana: View {
    let resumen: Resumen?

    var body: some View {
        if let resumen {
            VStack(spacing: 8) {
                ZStack {
                    Anillo(progreso: resumen.total > 0 ? Double(resumen.hechos) / Double(resumen.total) : 0, grosor: 12)
                    VStack(spacing: 0) {
                        Text("\(resumen.hechos)/\(resumen.total)").font(.title2.bold().monospacedDigit())
                        Text("entrenos").font(.caption2).foregroundStyle(.white.opacity(0.6))
                    }
                }
                Label("\(resumen.racha) sem. seguidas", systemImage: "flame.fill")
                    .font(.caption2.bold()).foregroundStyle(Tema.naranja)
            }
            .foregroundStyle(.white)
        } else {
            SinDatos(resumen: nil).foregroundStyle(.white)
        }
    }
}

struct AccesorioCircular: View {
    let resumen: Resumen?

    var body: some View {
        Gauge(value: Double(resumen?.hechos ?? 0), in: 0...Double(max(resumen?.total ?? 1, 1))) {
            Image(systemName: "dumbbell.fill")
        } currentValueLabel: {
            Text("\(resumen?.hechos ?? 0)/\(resumen?.total ?? 0)")
        }
        .gaugeStyle(.accessoryCircularCapacity)
    }
}

struct AccesorioRectangular: View {
    let resumen: Resumen?
    let proximo: Resumen.Proximo?

    var body: some View {
        if let proximo {
            VStack(alignment: .leading, spacing: 1) {
                Label(proximo.grupo.texto, systemImage: proximo.grupo.simbolo).font(.headline).lineLimit(1)
                Text(dia(proximo.fecha)).font(.subheadline)
                Text("\(proximo.minutos) min · \(resumen?.hechos ?? 0)/\(resumen?.total ?? 0) semana").font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Label(resumen == nil ? "Abre Peta" : "Sin entrenos", systemImage: "dumbbell.fill")
        }
    }
}

struct AccesorioLinea: View {
    let proximo: Resumen.Proximo?

    var body: some View {
        if let proximo {
            Label("\(proximo.grupo.texto) · \(dia(proximo.fecha))", systemImage: proximo.grupo.simbolo)
        } else {
            Label("Peta", systemImage: "dumbbell.fill")
        }
    }
}
