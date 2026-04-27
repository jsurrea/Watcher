import Foundation

enum AnomalyType: Equatable {
    case none
    case hrElevated
    case impact(magnitude: Double)
    case sprint
}

// Stateful detector — call update() at polling cadence (~2 Hz from SafetySession).
// All thresholds are sourced from Constants.swift for easy tuning.
class AnomalyDetector {
    private var hrElevationStart: Date?
    private var sprintStart: Date?

    func update(hr: Double, hrBaseline: Double, motion: MotionSnapshot) -> AnomalyType {
        // 1. Instantaneous impact (highest priority)
        if motion.currentMagnitude > AnomalyThreshold.impactGForce {
            return .impact(magnitude: motion.currentMagnitude)
        }

        // 2. Sustained sprint
        if motion.avgMagnitude > AnomalyThreshold.sprintMagnitude {
            if sprintStart == nil { sprintStart = Date() }
            if let start = sprintStart,
               Date().timeIntervalSince(start) >= AnomalyThreshold.sprintDurationSeconds {
                sprintStart = nil
                return .sprint
            }
        } else {
            sprintStart = nil
        }

        // 3. Sustained HR elevation
        if hrBaseline > 0, hr > hrBaseline + AnomalyThreshold.hrDeltaBpm {
            if hrElevationStart == nil { hrElevationStart = Date() }
            if let start = hrElevationStart,
               Date().timeIntervalSince(start) >= AnomalyThreshold.hrSustainedSeconds {
                hrElevationStart = nil
                return .hrElevated
            }
        } else {
            hrElevationStart = nil
        }

        return .none
    }

    func reset() {
        hrElevationStart = nil
        sprintStart = nil
    }
}
