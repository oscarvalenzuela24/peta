#if targetEnvironment(simulator)
import PetaCore
import SwiftUI

/// Datos inventados para las capturas de la CI. No existe en el iPhone.
enum Demo {
    static func estado(para pantalla: String) -> Estado {
        var estado = Estado()
        guard pantalla != "inicio" else { return estado }
        let calendario = Calendar.current
        let ahora = Date.now
        func hace(_ dias: Int) -> Date { calendario.date(byAdding: .day, value: -dias, to: ahora)! }

        estado.perfil = Perfil(sexo: .hombre, nacimiento: hace(30 * 365), alturaCm: 176,
                               actividad: .moderada, objetivo: .perderGrasa)
        for (n, dias) in [56, 49, 42, 35, 28, 21, 16, 12, 7, 4, 1].enumerated() {
            let paso = Double(n)
            var pesada = Pesada(fecha: hace(dias), pesoKg: 82.4 - paso * 0.42 + [0, 0.3, -0.2][n % 3],
                                grasaPct: 22.1 - paso * 0.33, aguaPct: 54 + paso * 0.2, musculoKg: 59.5 + paso * 0.1)
            pesada.esqueleticoKg = 33.1 + paso * 0.07
            pesada.proteinaPct = 17.2 + paso * 0.05
            pesada.huesoKg = 3.1
            pesada.grasaVisceral = max(10 - paso * 0.3, 1).rounded()
            pesada.metabolismoBasal = 1690 + paso * 4
            pesada.magraKg = 63.8 + paso * 0.08
            pesada.edadCorporal = (33 - paso * 0.4).rounded()
            pesada.pulso = 68 - paso.truncatingRemainder(dividingBy: 4)
            pesada.puntuacion = 72 + paso
            estado.pesadas.append(pesada)
        }

        let hoy = calendario.component(.weekday, from: ahora)
        estado.rutina = [DiaEntreno(diaSemana: hoy, hora: 23, minuto: 30, duracionMin: 45, grupo: .torso)]
        let otros: [(Int, Grupo)] = [(2, .pierna), (4, .empuje), (6, .tiron)]
        for (dia, grupo) in otros {
            let semana: Int = (hoy + dia - 1) % 7 + 1
            estado.rutina.append(DiaEntreno(diaSemana: semana, hora: 18, duracionMin: 50, grupo: grupo))
        }

        let grupos: [Grupo] = [.torso, .pierna, .empuje, .tiron]
        for (n, dias) in [52, 49, 45, 42, 38, 35, 31, 28, 24, 21, 17, 14, 10, 7, 4, 2].enumerated() {
            let grupo = grupos[n % grupos.count]
            let plan = Generador.generar(grupo: grupo, minutos: 45, inventario: estado.casa, historial: [])
            var ejercicios: [EjercicioHecho] = []
            for paso in plan {
                let conPeso: Bool = Catalogo.ejercicio(paso.ejercicioId)?.carga != .corporal
                let peso: Double? = conPeso ? 15 + Double(n / 4) * 2.5 : nil
                let serie = SerieHecha(pesoKg: peso, reps: paso.repsMin + n % 3)
                ejercicios.append(EjercicioHecho(ejercicioId: paso.ejercicioId,
                                                 series: Array(repeating: serie, count: paso.series)))
            }
            estado.entrenos.append(Entreno(fecha: hace(dias), grupo: grupo, lugar: .casa, ejercicios: ejercicios))
        }

        var horario = Horario()
        horario.sesiones = 5
        estado.horario = horario

        if pantalla == "analisis" {
            horario.sesiones = 3
            estado.horario = horario
            for i in estado.pesadas.indices { estado.pesadas[i].pesoKg = 79 + [0, 0.3, -0.2][i % 3] }
            for i in estado.pesadas.indices { estado.pesadas[i].grasaPct = 21 + [0, 0.2, -0.1][i % 3] }
        }

        if pantalla == "detalle" || pantalla == "marcas" {
            var condicion = Condicion()
            condicion.marcas["press-mancuernas"] = Marca(pesoKg: 25, reps: 8, sensacion: .justo, fecha: ahora)
            estado.condicion = condicion
        }

        if pantalla == "encurso" {
            let plan = Generador.generar(grupo: .torso, minutos: 45, inventario: estado.casa,
                                         historial: estado.entrenos)
            var curso = EnCurso(inicio: ahora.addingTimeInterval(-11 * 60), grupo: .torso, lugar: .casa, plan: plan)
            for _ in 0..<((plan.first?.series ?? 0) + 1) {
                if let i = curso.actual { curso.marcar(i, serie: curso.propuesta(i), ahora: ahora) }
            }
            estado.enCurso = curso
        }
        if pantalla == "discos" || pantalla == "primera" {
            estado.casa.barraKg = 10
            estado.casa.discos = Discos(barra: [Disco(peso: 10, libras: true, cantidad: 8)],
                                        mancuerna: [Disco(peso: 2.5, cantidad: 6), Disco(peso: 1.25, cantidad: 6)])
        }
        if pantalla == "pareja" {
            let plan = Generador.emparejar(Generador.generar(grupo: .tiron, minutos: 60, inventario: estado.casa,
                                                             historial: estado.entrenos))
            var curso = EnCurso(inicio: ahora.addingTimeInterval(-31 * 60), grupo: .tiron, lugar: .casa, plan: plan)
            while let i = curso.actual, plan[i].pareja == nil || curso.hechas[i].count < 1 {
                curso.marcar(i, serie: curso.propuesta(i), ahora: ahora)
                curso.valorar(plan[i].ejercicioId, .justo)
            }
            estado.enCurso = curso
        }
        if pantalla == "primera" {
            let plan = Generador.generar(grupo: .pierna, minutos: 45, inventario: estado.casa,
                                         historial: estado.entrenos)
            estado.enCurso = EnCurso(inicio: ahora, grupo: .pierna, lugar: .casa, plan: plan)
        }
        return estado
    }
}

extension Demo {
    static let salud = DatosSalud(sueño: 7.4, pasos: 6_230, reposo: 61)

    static func ocupado() -> [Ocupado] {
        let calendario = Calendar.current
        func evento(_ titulo: String, _ dias: Int, _ desde: Int, _ hasta: Int) -> Ocupado {
            let dia = calendario.date(byAdding: .day, value: dias, to: calendario.startOfDay(for: .now))!
            return Ocupado(titulo: titulo, inicio: dia.addingTimeInterval(Double(desde) * 3_600),
                           fin: dia.addingTimeInterval(Double(hasta) * 3_600))
        }
        return [evento("Dentista", 1, 17, 18), evento("Turno en la tienda", 3, 9, 17)]
    }

    /// Una pantalla «Peso» inventada, con la disposición de Huawei Salud, para probar la lectura.
    @MainActor static func captura() -> Data? {
        let textos: [(String, Double, Double, Double)] = [
            ("Weight", 115, 150, 38), ("2:40 PM", 322, 220, 26), ("74.30 kg", 258, 312, 72),
            ("BMI", 74, 588, 26), ("23.1", 74, 640, 36),
            ("Body fat percentage", 295, 588, 19), ("19.4 %", 295, 640, 36),
            ("Skeletal muscle mass", 515, 588, 17), ("33.2 kg", 516, 640, 36),
            ("Visceral fat", 74, 768, 26), ("7.0 Level", 74, 820, 36),
            ("Basal metabolic rate", 295, 768, 19), ("1,702 kcal/d", 295, 820, 27),
            ("Body water", 516, 768, 26), ("55.1 %", 516, 820, 36),
            ("Bone mineral content", 74, 948, 18), ("2.90 kg", 74, 1000, 36),
            ("Protein", 295, 948, 26), ("18.3 %", 295, 1000, 36),
            ("Fat-free mass", 516, 948, 26), ("59.9 kg", 516, 1000, 36),
            ("Heart rate", 74, 1128, 26), ("71 bpm", 74, 1180, 36),
        ]
        let pantalla = ZStack(alignment: .topLeading) {
            Color(white: 0.08)
            ForEach(Array(textos.enumerated()), id: \.offset) { _, texto in
                Text(texto.0)
                    .font(.system(size: texto.3))
                    .foregroundStyle(Color(white: 0.9))
                    .fixedSize()
                    .offset(x: texto.1, y: texto.2 - texto.3 / 2)
            }
        }
        .frame(width: 739, height: 1600, alignment: .topLeading)
        return ImageRenderer(content: pantalla).uiImage?.pngData()
    }
}

/// Los widgets y la Live Activity pintados dentro de la app, para poder fotografiarlos.
struct GaleriaWidgets: View {
    let directo: Bool
    private let resumen = Resumen.ejemplo

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if directo {
                    VistaDirecto(estado: estado(descansando: true)).modifier(Tarjeta())
                    VistaDirecto(estado: estado(descansando: false)).modifier(Tarjeta())
                } else {
                    HStack(spacing: 16) {
                        marco(.torso, 170, 170) { WidgetProximoPequeno(resumen: resumen, proximo: resumen.proximos[0]) }
                        marco(.completo, 170, 170) { WidgetPeso(resumen: resumen) }
                    }
                    marco(.torso, 356, 170) { WidgetProximoMediano(resumen: resumen, proximo: resumen.proximos[0]) }
                    marco(.torso, 356, 372) { WidgetGrande(resumen: resumen, ahora: .now) }
                    HStack(spacing: 16) {
                        marco(.tiron, 170, 170) { WidgetSemana(resumen: resumen) }
                        VStack(spacing: 12) {
                            AccesorioCircular(resumen: resumen)
                            AccesorioRectangular(resumen: resumen, proximo: resumen.proximos[0])
                        }
                        .frame(width: 170)
                        .foregroundStyle(.white)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical)
            .scaleEffect(directo ? 1 : 0.8, anchor: .top)
        }
        .background(Color(red: 0.12, green: 0.13, blue: 0.2))
    }

    private func marco(_ grupo: Grupo, _ ancho: Double, _ alto: Double,
                       @ViewBuilder _ contenido: () -> some View) -> some View {
        contenido()
            .padding(16)
            .frame(width: ancho, height: alto)
            .background { FondoWidget(grupo: grupo) }
            .clipShape(.rect(cornerRadius: 24))
    }

    private struct Tarjeta: ViewModifier {
        func body(content: Content) -> some View {
            content.background(Tema.tinta, in: .rect(cornerRadius: 24)).padding(.horizontal, 12)
        }
    }

    private func estado(descansando: Bool) -> DescansoAttributes.ContentState {
        DescansoAttributes.ContentState(
            ejercicio: "Press banca con mancuernas", ejercicioId: "press-mancuernas", grupo: "torso",
            detalle: "Serie 2/4 · 8 reps · 17,5 kg", serie: 2, series: 4, hechas: 5, total: 18,
            inicioEntreno: .now.addingTimeInterval(-720), inicioDescanso: descansando ? .now : nil,
            finDescanso: descansando ? .now.addingTimeInterval(90) : nil, terminado: false)
    }
}
#endif
