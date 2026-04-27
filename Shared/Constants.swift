import Foundation

// MARK: - Backend
let BACKEND_URL = "https://think-tamer-ripcord.ngrok-free.dev"
let BACKEND_EVENT_ENDPOINT = "\(BACKEND_URL)/api/event"

// MARK: - Anomaly detection thresholds (tune as needed)
enum AnomalyThreshold {
    static let hrDeltaBpm: Double = 30
    static let hrSustainedSeconds: TimeInterval = 15
    static let impactGForce: Double = 4.0
    static let sprintMagnitude: Double = 2.5
    static let sprintDurationSeconds: TimeInterval = 3.0
}

// MARK: - Session timing
enum SessionTiming {
    static let baselineDurationSeconds: TimeInterval = 90
    static let audioBufferSeconds: TimeInterval = 30
    static let cancelGestureSeconds: TimeInterval = 3
}

// MARK: - Audio
enum AudioConfig {
    static let sampleRate: Double = 16000
    static let channels: UInt32 = 1
    static let bitRate: Int = 16000
}

// MARK: - Motion
enum MotionConfig {
    static let updateIntervalHz: Double = 50
}
