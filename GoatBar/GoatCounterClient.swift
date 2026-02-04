import Foundation

struct Config: Codable {
    let apiBaseUrl: String
    let apiToken: String
}

struct TotalResponse: Decodable {
    let total: Int
    let totalEvents: Int

    private enum CodingKeys: String, CodingKey {
        case total
        case totalEvents = "total_events"
    }
}

struct GoatCounterClient {
    let config: Config

    func fetchTotal() async throws -> TotalResponse {
        guard let baseURL = URL(string: config.apiBaseUrl) else {
            throw GoatCounterError.invalidBaseURL
        }

        let start = DateRange.last24HoursStart(now: Date())

        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw GoatCounterError.invalidBaseURL
        }

        let basePath = baseURL.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if basePath.isEmpty {
            components.path = "/api/v0/stats/total"
        } else if basePath.hasSuffix("api/v0") {
            components.path = "/\(basePath)/stats/total"
        } else {
            components.path = "/\(basePath)/api/v0/stats/total"
        }

        components.queryItems = [
            URLQueryItem(name: "start", value: start),
        ]

        guard let url = components.url else {
            throw GoatCounterError.invalidBaseURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(config.apiToken)", forHTTPHeaderField: "Authorization")
        debugLog("GoatCounter request: \(request.httpMethod ?? "GET") \(url.absoluteString)")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let body = String(data: data, encoding: .utf8) {
            debugLog("GoatCounter response: \(body)")
        } else {
            debugLog("GoatCounter response: <non-utf8 body, \(data.count) bytes>")
        }
        guard let httpResponse = response as? HTTPURLResponse else {
            throw GoatCounterError.invalidResponse
        }
        guard (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8)
            throw GoatCounterError.httpError(httpResponse.statusCode, url.absoluteString, body)
        }

        do {
            return try JSONDecoder().decode(TotalResponse.self, from: data)
        } catch {
            let body = String(data: data, encoding: .utf8)
            throw GoatCounterError.decodeError(body)
        }
    }
}

enum GoatCounterError: LocalizedError {
    case invalidBaseURL
    case invalidResponse
    case httpError(Int, String, String?)
    case decodeError(String?)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "Invalid apiBaseUrl"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let status, let url, let body):
            if let body, !body.isEmpty {
                return "GoatCounter error: HTTP \(status) for \(url). Body: \(body)"
            }
            return "GoatCounter error: HTTP \(status) for \(url)"
        case .decodeError(let body):
            if let body, !body.isEmpty {
                return "Failed to decode GoatCounter response. Body: \(body)"
            }
            return "Failed to decode GoatCounter response"
        }
    }
}

struct DateRange {
    static func last24HoursStart(now: Date = Date()) -> String {
        let startDate = Calendar.current.date(byAdding: .hour, value: -24, to: now) ?? now

        let formatter = ISO8601DateFormatter()
        formatter.timeZone = .current
        formatter.formatOptions = [.withInternetDateTime, .withTimeZone]

        return formatter.string(from: startDate)
    }
}

private func debugLog(_ message: String) {
    #if DEBUG
    print(message)
    #endif
}
