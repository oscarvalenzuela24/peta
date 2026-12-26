import SwiftUI

@main
struct PetaApp: App {
    @State private var modelo: Modelo

    init() {
        let modelo = Modelo()
        _modelo = State(initialValue: modelo)
        // El botón de la Live Activity puede arrancar la app en segundo plano.
        SerieHechaIntent.manejador = { await modelo.marcarSiguiente() }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if modelo.estado.perfil == nil {
                    OnboardingView()
                } else {
                    PrincipalView()
                }
            }
            .environment(modelo)
            .alert("Aviso", isPresented: Binding(get: { modelo.error != nil }, set: { if !$0 { modelo.error = nil } })) {
            } message: {
                Text(modelo.error ?? "")
            }
        }
    }
}

private struct PrincipalView: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.scenePhase) private var fase

    var body: some View {
        @Bindable var modelo = modelo
        TabView(selection: $modelo.pestaña) {
            Tab("Hoy", systemImage: "sun.max", value: Pestaña.hoy) { HoyView() }
            Tab("Rutina", systemImage: "calendar", value: Pestaña.rutina) { RutinaView() }
            Tab("Entrenar", systemImage: "dumbbell", value: Pestaña.entrenar) { EntrenarView() }
            Tab("Progreso", systemImage: "chart.line.uptrend.xyaxis", value: Pestaña.progreso) { ProgresoView() }
            Tab("Ajustes", systemImage: "gearshape", value: Pestaña.ajustes) { AjustesView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .onChange(of: fase, initial: true) { _, nueva in
            if nueva == .active { modelo.publicar() }
        }
    }
}
