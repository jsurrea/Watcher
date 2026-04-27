import WatchConnectivity
import Foundation

@Observable
class WatchPhoneSession: NSObject {
    private(set) var isPhoneReachable = false
    private let session = WCSession.default

    func activate() {
        guard WCSession.isSupported() else { return }
        session.delegate = self
        session.activate()
    }

    // Attempts to route the event payload through the paired iPhone.
    // Throws WatchSessionError.phoneNotReachable if phone is unavailable.
    func sendEvent(_ payload: EventPayload) async throws {
        guard session.activationState == .activated, session.isReachable else {
            throw WatchSessionError.phoneNotReachable
        }
        let data = try JSONEncoder().encode(payload)
        return try await withCheckedThrowingContinuation { continuation in
            session.sendMessage(
                [WCMessageKey.eventPayload: data],
                replyHandler: { _ in continuation.resume() },
                errorHandler: { continuation.resume(throwing: $0) }
            )
        }
    }
}

// MARK: - WCSessionDelegate

extension WatchPhoneSession: WCSessionDelegate {
    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        isPhoneReachable = session.isReachable
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        isPhoneReachable = session.isReachable
    }
}

// MARK: - Errors

enum WatchSessionError: LocalizedError {
    case phoneNotReachable

    var errorDescription: String? {
        "iPhone not reachable — sending directly from Watch."
    }
}
