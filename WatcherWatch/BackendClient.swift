import Foundation

// MARK: - Backend URL
// TODO: Replace with your ngrok URL before testing on device
private let WATCH_BACKEND_URL = BACKEND_EVENT_ENDPOINT

struct WatchBackendClient {
    static func sendEvent(_ payload: EventPayload) async throws {
        guard let url = URL(string: WATCH_BACKEND_URL) else {
            throw BackendError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(payload)
        request.timeoutInterval = 30

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw BackendError.serverError
        }
    }
}

