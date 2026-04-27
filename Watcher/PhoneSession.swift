import WatchConnectivity
import Foundation

@Observable
class PhoneSession: NSObject {
    private(set) var isWatchReachable = false
    private(set) var watchSessionState: SessionState = .idle
    private(set) var lastEvent: EventPayload?

    private let session = WCSession.default
    private let location = LocationService()
    private let backend = PhoneBackendClient()

    func activate() {
        guard WCSession.isSupported() else { return }
        session.delegate = self
        session.activate()
    }

    // MARK: - Receive and relay

    private func handle(messageData: Data) async {
        guard let payload = try? JSONDecoder().decode(EventPayload.self, from: messageData) else {
            return
        }

        // Enrich with current location if available
        let loc = await location.currentLocation()
        let enriched = EventPayload(
            deviceId: payload.deviceId,
            sessionId: payload.sessionId,
            timestamp: payload.timestamp,
            telemetry: payload.telemetry,
            location: loc ?? payload.location,
            audioBase64: payload.audioBase64
        )

        lastEvent = enriched

        do {
            try await backend.sendEvent(enriched)
        } catch {
            // Swallow — best effort on phone relay
        }
    }
}

// MARK: - WCSessionDelegate

extension PhoneSession: WCSessionDelegate {
    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        isWatchReachable = session.isReachable
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        isWatchReachable = session.isReachable
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        replyHandler([:])
        guard let data = message[WCMessageKey.eventPayload] as? Data else { return }
        Task { await handle(messageData: data) }
    }
}
