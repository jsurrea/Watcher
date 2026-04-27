import SwiftUI

struct ContentView: View {
    @Environment(SafetySession.self) private var session

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                StatusBadgeView(state: session.state)

                if session.state != .idle {
                    HRDisplayView(hr: session.currentHR, baseline: session.hrBaseline)
                }

                actionButton

                if session.state == .alert {
                    cancelAlertButton
                }

                if !session.statusMessage.isEmpty {
                    Text(session.statusMessage)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                #if DEBUG
                debugButton
                #endif
            }
            .padding()
        }
    }

    private var actionButton: some View {
        Button {
            Task {
                if session.state == .idle {
                    await session.startSession()
                } else {
                    await session.stopSession()
                }
            }
        } label: {
            Text(session.state == .idle ? "Start Safety Session" : "Stop Session")
                .font(.headline)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(session.state == .idle ? Color.green : Color.red)
                .cornerRadius(12)
        }
        .buttonStyle(.plain)
        .disabled(session.isTransitioning)
    }

    private var cancelAlertButton: some View {
        Button("Cancel Alert") {
            session.cancelAlert()
        }
        .buttonStyle(.bordered)
        .tint(.orange)
        .font(.caption)
    }

    #if DEBUG
    private var debugButton: some View {
        Button("Trigger Test Event") {
            Task { await session.triggerTestEvent() }
        }
        .font(.caption2)
        .foregroundColor(.secondary)
    }
    #endif
}

// MARK: - Sub-views

private struct StatusBadgeView: View {
    let state: SessionState

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(color.opacity(0.15))
        .cornerRadius(20)
    }

    private var label: String {
        switch state {
        case .idle:       return "Idle"
        case .baseline:   return "Calibrating..."
        case .monitoring: return "Monitoring"
        case .alert:      return "ALERT"
        }
    }

    private var color: Color {
        switch state {
        case .idle:       return .gray
        case .baseline:   return .blue
        case .monitoring: return .green
        case .alert:      return .red
        }
    }
}

private struct HRDisplayView: View {
    let hr: Double
    let baseline: Double

    var body: some View {
        VStack(spacing: 2) {
            Text("\(Int(hr))")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundColor(.red)
            Text("BPM")
                .font(.caption2)
                .foregroundColor(.secondary)
            if baseline > 0 {
                Text("Baseline \(Int(baseline))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}
