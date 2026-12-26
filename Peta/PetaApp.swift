import SwiftUI

@main
struct PetaApp: App {
    @State private var modelo = Modelo()

    var body: some Scene {
        WindowGroup {
            Group {
                if modelo.estado.perfil == nil {
                    OnboardingView()
                } else {
                    TabView {
                        Tab("Hoy", systemImage: "sun.max") { HoyView() }
                        Tab("Rutina", systemImage: "calendar") { RutinaView() }
                    }
                }
            }
            .environment(modelo)
            .alert("Error", isPresented: Binding(get: { modelo.error != nil }, set: { if !$0 { modelo.error = nil } })) {
            } message: {
                Text(modelo.error ?? "")
            }
        }
    }
}
