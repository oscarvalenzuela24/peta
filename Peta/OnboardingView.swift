import PetaCore
import SwiftUI

struct OnboardingView: View {
    @Environment(Modelo.self) private var modelo
    @State private var sexo = Sexo.hombre
    @State private var nacimiento = Calendar.current.date(byAdding: .year, value: -25, to: .now)!
    @State private var altura = 170.0
    @State private var peso = 70.0
    @State private var actividad = Actividad.ligera
    @State private var objetivo = Objetivo.mantener

    var body: some View {
        NavigationStack {
            Form {
                Section("Sobre ti") {
                    Picker("Sexo", selection: $sexo) {
                        ForEach(Sexo.allCases, id: \.self) { Text($0.texto) }
                    }
                    DatePicker("Nacimiento", selection: $nacimiento, in: ...Date.now, displayedComponents: .date)
                    LabeledContent("Altura (cm)") {
                        TextField("cm", value: $altura, format: .number).keyboardType(.decimalPad)
                    }
                    LabeledContent("Peso (kg)") {
                        TextField("kg", value: $peso, format: .number).keyboardType(.decimalPad)
                    }
                }
                Section {
                    BotonRestaurarCopia()
                } footer: {
                    Text("Si ya usabas Peta, recupera aquí tus datos.")
                }
                Section("Objetivo") {
                    Picker("Actividad diaria", selection: $actividad) {
                        ForEach(Actividad.allCases, id: \.self) { Text($0.texto) }
                    }
                    Picker("Objetivo", selection: $objetivo) {
                        ForEach(Objetivo.allCases, id: \.self) { Text($0.texto) }
                    }
                }
            }
            .multilineTextAlignment(.trailing)
            .scrollContentBackground(.hidden)
            .fondoApp()
            .navigationTitle("Peta")
            .toolbar {
                Button("Empezar") {
                    modelo.cambiar {
                        $0.perfil = Perfil(sexo: sexo, nacimiento: nacimiento, alturaCm: altura,
                                           actividad: actividad, objetivo: objetivo)
                        $0.pesadas.append(Pesada(fecha: .now, pesoKg: peso))
                    }
                }
                .disabled(!(100...250).contains(altura) || !(30...300).contains(peso))
            }
        }
    }
}
