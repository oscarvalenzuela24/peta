@preconcurrency import HealthKit

/// Lo que Huawei Salud (u otra app) deja en Apple Salud.
struct DatosSalud: Sendable, Equatable {
    var sueño: Double?
    var pasos: Int?
    var reposo: Int?

    var vacio: Bool { sueño == nil && pasos == nil && reposo == nil }
}

enum Salud {
    private static let tipos: Set<HKObjectType> = [
        HKCategoryType(.sleepAnalysis), HKQuantityType(.stepCount), HKQuantityType(.restingHeartRate),
    ]

    /// Lanza si la app se instaló sin el permiso de HealthKit.
    nonisolated static func pedirPermiso() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try await HKHealthStore().requestAuthorization(toShare: [], read: tipos)
    }

    nonisolated static func leer(calendario: Calendar) async -> DatosSalud {
        let almacen = HKHealthStore()
        let hoy = calendario.startOfDay(for: .now)
        var datos = DatosSalud()
        // La noche va desde las 18:00 de ayer.
        let noche = HKQuery.predicateForSamples(withStart: hoy.addingTimeInterval(-6 * 3600), end: .now)
        let muestras = (try? await HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: noche)],
            sortDescriptors: []).result(for: almacen)) ?? []
        let dormido = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        var tramos = muestras.filter { dormido.contains($0.value) }
        if tramos.isEmpty { tramos = muestras.filter { $0.value == HKCategoryValueSleepAnalysis.inBed.rawValue } }
        // Dos apps pueden apuntar la misma noche: los tramos solapados cuentan una vez.
        var total: TimeInterval = 0
        var hasta = Date.distantPast
        for tramo in tramos.sorted(by: { $0.startDate < $1.startDate }) {
            total += max(tramo.endDate.timeIntervalSince(max(tramo.startDate, hasta)), 0)
            hasta = max(hasta, tramo.endDate)
        }
        if total > 0 { datos.sueño = total / 3600 }

        let deHoy = HKQuery.predicateForSamples(withStart: hoy, end: .now)
        let pasos = try? await HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: deHoy),
            options: .cumulativeSum).result(for: almacen)
        datos.pasos = pasos?.sumQuantity().map { Int($0.doubleValue(for: .count())) }

        let pulsos = (try? await HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.restingHeartRate))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1).result(for: almacen)) ?? []
        datos.reposo = pulsos.first.map {
            Int($0.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())))
        }
        return datos
    }
}
