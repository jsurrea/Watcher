import Foundation

// MARK: - Session State

enum SessionState: String, Codable, Equatable {
    case idle
    case baseline
    case monitoring
    case alert
}

// MARK: - Payload types

struct HRSample: Codable {
    let t: String
    let bpm: Int
}

struct MotionFeatures: Codable {
    let maxImpact: Double
    let avgMagnitude: Double
}

struct LocationData: Codable {
    let lat: Double
    let lng: Double
    let accuracy: Double
}

struct TelemetryData: Codable {
    let hrSeries: [HRSample]
    let hrBaseline: Double
    let motionFeatures: MotionFeatures
}

struct EventPayload: Codable {
    let deviceId: String
    let sessionId: String
    let timestamp: String
    let telemetry: TelemetryData
    let location: LocationData?
    let audioBase64: String?
}

// MARK: - WCSession message keys

enum WCMessageKey {
    static let eventPayload = "eventPayload"
    static let sessionState = "sessionState"
}

// MARK: - Shared errors

enum BackendError: LocalizedError {
    case invalidURL
    case serverError

    var errorDescription: String? {
        switch self {
        case .invalidURL:  return "Invalid backend URL — check BACKEND_URL in Constants.swift."
        case .serverError: return "Backend returned an error response."
        }
    }
}
