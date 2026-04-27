import CoreMotion
import Foundation

struct MotionSnapshot {
    let currentMagnitude: Double
    let jerk: Double
    let avgMagnitude: Double
    let maxMagnitude: Double

    static let zero = MotionSnapshot(
        currentMagnitude: 0, jerk: 0, avgMagnitude: 0, maxMagnitude: 0
    )
}

@Observable
class MotionMonitor {
    private(set) var snapshot: MotionSnapshot = .zero
    private(set) var isRunning = false

    private let manager = CMMotionManager()
    private var magnitudeHistory: [Double] = []
    private var previousMagnitude: Double = 0

    private let historyCapacity = 150 // 3 seconds at 50 Hz

    // MARK: - Lifecycle

    func start() {
        guard manager.isAccelerometerAvailable, !isRunning else { return }
        manager.accelerometerUpdateInterval = 1.0 / MotionConfig.updateIntervalHz
        manager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data else { return }
            self.process(data)
        }
        isRunning = true
    }

    func stop() {
        manager.stopAccelerometerUpdates()
        magnitudeHistory.removeAll()
        previousMagnitude = 0
        snapshot = .zero
        isRunning = false
    }

    // MARK: - Processing

    private func process(_ data: CMAccelerometerData) {
        let a = data.acceleration
        let mag = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
        let jerk = abs(mag - previousMagnitude) * MotionConfig.updateIntervalHz

        magnitudeHistory.append(mag)
        if magnitudeHistory.count > historyCapacity {
            magnitudeHistory.removeFirst()
        }

        let avg = magnitudeHistory.reduce(0, +) / Double(magnitudeHistory.count)
        let maxMag = magnitudeHistory.max() ?? mag

        snapshot = MotionSnapshot(
            currentMagnitude: mag,
            jerk: jerk,
            avgMagnitude: avg,
            maxMagnitude: maxMag
        )
        previousMagnitude = mag
    }

    // MARK: - Features for payload

    var currentFeatures: MotionFeatures {
        MotionFeatures(
            maxImpact: snapshot.maxMagnitude,
            avgMagnitude: snapshot.avgMagnitude
        )
    }
}
