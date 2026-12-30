import SwiftUI
import UserNotifications

@main
struct PetaApp: App {
    @State private var modelo: Modelo
    private static let presentador = PresentadorAvisos()

    init() {
        var demo: String?
        #if targetEnvironment(simulator)
        demo = UserDefaults.standard.string(forKey: "demo")
        #endif
        let modelo = Modelo(demo: demo)
        _modelo = State(initialValue: modelo)
        // Los botones de la Live Activity pueden arrancar la app en segundo plano.
        BotonesDirecto.manejador = { await modelo.accionDirecto($0) }
        UNUserNotificationCenter.current().delegate = Self.presentador
    }

    var body: some Scene {
        WindowGroup {
            raiz
                .environment(modelo)
                .tint(Tema.menta)
                .alert("Aviso", isPresented: Binding(get: { modelo.error != nil },
                                                     set: { if !$0 { modelo.error = nil } })) {
                } message: {
                    Text(modelo.error ?? "")
                }
                .onOpenURL { url in
                    switch url.host() {
                    case "entrenar": modelo.pestaña = .entrenar
                    case "pesada": modelo.apuntandoPeso = true
                    default: modelo.pestaña = .hoy
                    }
                }
        }
    }

    @ViewBuilder private var raiz: some View {
        #if targetEnvironment(simulator)
        if modelo.demo == "widgets" || modelo.demo == "directo" {
            GaleriaWidgets(directo: modelo.demo == "directo")
        } else {
            entrada
        }
        #else
        entrada
        #endif
    }

    /// Con un entreno a medias o en las capturas se entra directo.
    private var entrada: some View {
        EntradaView(animar: modelo.demo == "entrada" || (modelo.demo == nil && modelo.estado.enCurso == nil),
                    congelada: modelo.demo == "entrada") { contenido }
    }

    @ViewBuilder private var contenido: some View {
        if modelo.estado.perfil == nil {
            OnboardingView()
        } else {
            PrincipalView()
        }
    }
}

private struct PrincipalView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.scenePhase) private var fase

    var body: some View {
        @Bindable var modelo = modelo
        TabView(selection: $modelo.pestaña) {
            Tab("Hoy", systemImage: "sun.max.fill", value: Pestaña.hoy) { HoyView() }
            Tab("Plan", systemImage: "calendar", value: Pestaña.rutina) { RutinaView() }
            Tab("Entrenar", systemImage: "dumbbell.fill", value: Pestaña.entrenar) { EntrenarView() }
            Tab("Progreso", systemImage: "chart.line.uptrend.xyaxis", value: Pestaña.progreso) { ProgresoView() }
            Tab("Ajustes", systemImage: "gearshape.fill", value: Pestaña.ajustes) { AjustesView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .sheet(isPresented: $modelo.apuntandoPeso) { PesadaView(original: nil, anterior: modelo.ultimaPesada) }
        .sheet(item: $modelo.fin) { FinEntrenoView(fin: $0) }
        .sheet(isPresented: $modelo.ajustando) {
            AjusteView(estado: modelo.estado, paso: modelo.demo == "marcas" ? 4 : modelo.demo == "turno" ? 1 : 0)
        }
        #if targetEnvironment(simulator)
        .sheet(isPresented: .constant(modelo.demo == "cambiar")) { CambiarView(ejercicioId: "dominadas") }
        .sheet(isPresented: .constant(modelo.demo == "conexiones")) { NavigationStack { ConexionesView() } }
        .sheet(isPresented: .constant(modelo.demo == "entreno")) {
            if let entreno = modelo.estado.entrenos.last { NavigationStack { EntrenoView(id: entreno.id) } }
        }
        .sheet(isPresented: .constant(modelo.demo == "discos")) { NavigationStack { EquipoView(lugar: .casa) } }
        #endif
        .onChange(of: fase, initial: true) { _, nueva in
            if nueva == .active {
                modelo.publicar()
                Task { await modelo.refrescar() }
            }
        }
        .onAppear {
            switch modelo.demo {
            case "rutina", "plantilla", "ejercicios", "detalle": modelo.pestaña = .rutina
            case "entrenar", "encurso", "primera", "pareja": modelo.pestaña = .entrenar
            case "progreso", "fuerza", "entreno": modelo.pestaña = .progreso
            case "ajustes", "conexiones", "discos": modelo.pestaña = .ajustes
            case "pesada", "captura", "analisis": modelo.apuntandoPeso = true
            case "turno", "marcas", "objetivo": modelo.ajustando = true
            case "fin":
                if let entreno = modelo.estado.entrenos.last {
                    modelo.fin = FinEntreno(entreno: entreno, duracion: 2_700, records: ["Sentadilla goblet"])
                }
            default: break
            }
        }
    }
}
