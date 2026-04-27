import Foundation

// Central orchestrator. Owns the session state machine and all sub-monitors.
// Entrypoint: startSession() / stopSession() from the UI.
@Observable
class SafetySession {
    // MARK: - Published state (observed by ContentView)
    var state: SessionState = .idle
    var currentHR: Double = 0
    var hrBaseline: Double = 0
    var statusMessage: String = ""
    var isTransitioning = false

    // MARK: - Private subsystems
    private let health = HealthMonitor()
    private let motion = MotionMonitor()
    private let audio = AudioBuffer()
    private let detector = AnomalyDetector()
    private let phoneSession = WatchPhoneSession()

    private var sessionId: String = ""
    private var baselineTask: Task<Void, Never>?
    private var monitoringTask: Task<Void, Never>?

    // MARK: - Session control

    func startSession() async {
        guard state == .idle, !isTransitioning else { return }
        isTransitioning = true
        defer { isTransitioning = false }

        sessionId = UUID().uuidString
        phoneSession.activate()

        // HealthKit authorization + workout
        do {
            try await health.requestAuthorization()
            try await health.startWorkout()
        } catch {
            statusMessage = "HealthKit: \(error.localizedDescription)"
            return
        }

        motion.start()
        audio.start()
        detector.reset()

        state = .baseline
        statusMessage = "Calibrating…"

        baselineTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: .seconds(SessionTiming.baselineDurationSeconds))
            guard !Task.isCancelled else { return }
            await self.transitionToMonitoring()
        }
    }

    func stopSession() async {
        guard state != .idle, !isTransitioning else { return }
        isTransitioning = true
        defer { isTransitioning = false }

        baselineTask?.cancel()
        monitoringTask?.cancel()
        await health.stopWorkout()
        motion.stop()
        audio.stop()
        detector.reset()

        state = .idle
        statusMessage = ""
        sessionId = ""
        currentHR = 0
        hrBaseline = 0
    }

    func cancelAlert() {
        guard state == .alert else { return }
        monitoringTask?.cancel()
        state = .monitoring
        statusMessage = "Monitoring"
        startMonitoringLoop()
    }

    // MARK: - WCSession bootstrap (called at app launch)

    func activatePhoneSession() {
        phoneSession.activate()
    }

    // MARK: - Debug

    func triggerTestEvent() async {
        await fireAlert(reason: "Manual test trigger")
    }

    // MARK: - Internal transitions

    private func transitionToMonitoring() async {
        hrBaseline = health.computeBaselineHR()
        state = .monitoring
        statusMessage = "Monitoring"
        startMonitoringLoop()
    }

    private func startMonitoringLoop() {
        monitoringTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled, self.state == .monitoring {
                self.currentHR = self.health.currentHR
                let anomaly = self.detector.update(
                    hr: self.currentHR,
                    hrBaseline: self.hrBaseline,
                    motion: self.motion.snapshot
                )
                if anomaly != .none {
                    let reason = Self.anomalyDescription(anomaly)
                    await self.fireAlert(reason: reason)
                    return
                }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    private func fireAlert(reason: String) async {
        guard state != .alert else { return }
        state = .alert
        statusMessage = "Alert: \(reason)"

        let audioData = await audio.captureLastNSeconds(SessionTiming.audioBufferSeconds)

        let payload = EventPayload(
            deviceId: persistentDeviceId(),
            sessionId: sessionId.isEmpty ? UUID().uuidString : sessionId,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            telemetry: TelemetryData(
                hrSeries: Array(health.hrSeries.suffix(60)),
                hrBaseline: hrBaseline,
                motionFeatures: motion.currentFeatures
            ),
            location: nil,
            audioBase64: audioData
        )

        await sendPayload(payload)
    }

    private func sendPayload(_ payload: EventPayload) async {
        do {
            try await phoneSession.sendEvent(payload)
        } catch {
            // Phone not reachable — send directly from Watch
            do {
                try await WatchBackendClient.sendEvent(payload)
                statusMessage = "Alert sent"
            } catch {
                statusMessage = "Send failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Helpers

    private func persistentDeviceId() -> String {
        let key = "watchDeviceId"
        if let id = UserDefaults.standard.string(forKey: key) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: key)
        return id
    }

    private static func anomalyDescription(_ anomaly: AnomalyType) -> String {
        switch anomaly {
        case .none:                       return "none"
        case .hrElevated:                 return "Elevated heart rate"
        case .impact(let mag):            return String(format: "Impact %.1fg", mag)
        case .sprint:                     return "Sprint detected"
        }
    }
}
