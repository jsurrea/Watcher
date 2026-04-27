import HealthKit
import Foundation

@Observable
class HealthMonitor: NSObject {
    var currentHR: Double = 0
    var hrSeries: [HRSample] = []
    private(set) var isRunning = false

    // true when HealthKit entitlement is missing (no paid dev account).
    // In that mode we generate synthetic HR so the rest of the pipeline
    // can be tested on a real device.
    private(set) var isSimulated = false

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var simulationTask: Task<Void, Never>?

    // MARK: - Authorization

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            // watchOS Simulator or Watch without HealthKit — fall back to simulation
            isSimulated = true
            return
        }
        let share: Set<HKSampleType> = [HKObjectType.workoutType()]
        let read: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!
        ]
        do {
            try await healthStore.requestAuthorization(toShare: share, read: read)
        } catch {
            // Entitlement missing (no paid dev account) — fall back to simulation
            isSimulated = true
        }
    }

    // MARK: - Workout lifecycle

    func startWorkout() async throws {
        if isSimulated {
            startSimulation()
            isRunning = true
            return
        }

        let config = HKWorkoutConfiguration()
        config.activityType = .other
        config.locationType = .unknown

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: config)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(
                healthStore: healthStore,
                workoutConfiguration: config
            )
            session.delegate = self
            builder.delegate = self
            workoutSession = session
            workoutBuilder = builder
            session.startActivity(with: Date())
            try await builder.beginCollection(at: Date())
        } catch {
            // HKWorkoutSession creation failed (entitlement missing) — fall back
            isSimulated = true
            startSimulation()
        }
        isRunning = true
    }

    func stopWorkout() async {
        guard isRunning else { return }
        simulationTask?.cancel()
        simulationTask = nil
        workoutSession?.end()
        try? await workoutBuilder?.endCollection(at: Date())
        workoutSession = nil
        workoutBuilder = nil
        isRunning = false
    }

    // MARK: - Data snapshot

    func computeBaselineHR() -> Double {
        let recent = hrSeries.suffix(Int(SessionTiming.baselineDurationSeconds))
        guard !recent.isEmpty else { return 72 }
        return recent.map { Double($0.bpm) }.reduce(0, +) / Double(recent.count)
    }

    // MARK: - Synthetic HR (no HealthKit entitlement)

    private func startSimulation() {
        var base = Double.random(in: 60...75)
        simulationTask = Task {
            while !Task.isCancelled {
                let noise = Double.random(in: -3...3)
                base = max(45, min(200, base + noise))
                let sample = HRSample(
                    t: ISO8601DateFormatter().string(from: Date()),
                    bpm: Int(base)
                )
                currentHR = base
                hrSeries.append(sample)
                if hrSeries.count > 300 { hrSeries.removeFirst() }
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

// MARK: - HKWorkoutSessionDelegate

extension HealthMonitor: HKWorkoutSessionDelegate {
    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {}

    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didFailWithError error: Error
    ) {
        // Session failed at runtime — fall back to simulation
        isSimulated = true
        if isRunning { startSimulation() }
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension HealthMonitor: HKLiveWorkoutBuilderDelegate {
    func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}

    func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        guard
            let hrType = HKQuantityType.quantityType(forIdentifier: .heartRate),
            collectedTypes.contains(hrType),
            let stats = workoutBuilder.statistics(for: hrType),
            let quantity = stats.mostRecentQuantity()
        else { return }

        let bpm = quantity.doubleValue(for: HKUnit(from: "count/min"))
        let sample = HRSample(t: ISO8601DateFormatter().string(from: Date()), bpm: Int(bpm))
        currentHR = bpm
        hrSeries.append(sample)
        if hrSeries.count > 300 { hrSeries.removeFirst() }
    }
}

// MARK: - Errors

enum HealthMonitorError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        "HealthKit is not available on this device."
    }
}
