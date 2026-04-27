import Foundation

struct PhoneBackendClient {
    func sendEvent(_ payload: EventPayload) async throws {
        guard let url = URL(string: BACKEND_EVENT_ENDPOINT) else {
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
