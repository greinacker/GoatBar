import Foundation

struct Config: Codable {
    let apiBaseUrl: String
    let apiToken: String
}

struct TotalResponse: Decodable {
    // Response shape reference: docs/goatcounter-api-sample.md
    let total: Int
    let totalEvents: Int
    let stats: [DailyStats]

    private enum CodingKeys: String, CodingKey {
        case total
        case totalEvents = "total_events"
        case stats
    }

    struct DailyStats: Decodable {
        let day: String
        let hourly: [Int]
        let daily: Int
    }

    func hourlyValues(start: Date, end: Date, calendar: Calendar = .current) -> [Int] {
        Self.hourlyValues(from: stats, start: start, end: end, calendar: calendar)
    }

    static func hourlyValues(from stats: [DailyStats], start: Date, end: Date, calendar: Calendar = .current) -> [Int] {
        guard end > start else {
            return []
        }

        let hourCount = Int(end.timeIntervalSince(start) / 3600)
        guard hourCount > 0 else {
            return []
        }

        let groupedByDay = stats.reduce(into: [String: [Int]]()) { partialResult, dayStats in
            partialResult[dayStats.day] = dayStats.hourly
        }
        let dayFormatter = DateFormatter()
        dayFormatter.calendar = calendar
        dayFormatter.locale = Locale(identifier: "en_US_POSIX")
        dayFormatter.timeZone = calendar.timeZone
        dayFormatter.dateFormat = "yyyy-MM-dd"

        var values: [Int] = []
        values.reserveCapacity(hourCount)

        for offset in 0..<hourCount {
            guard let hourDate = calendar.date(byAdding: .hour, value: offset, to: start) else {
                values.append(0)
                continue
            }

            let dayKey = dayFormatter.string(from: hourDate)
            let hourIndex = calendar.component(.hour, from: hourDate)
            let value = groupedByDay[dayKey].flatMap { hourly in
                guard hourly.indices.contains(hourIndex) else {
                    return nil
                }
                return hourly[hourIndex]
            } ?? 0

            values.append(max(0, value))
        }

        return values
    }
}

struct TotalFetchResult {
    let totalPageviews: Int
    let hourlyPageviews: [Int]
}

struct GoatCounterClient {
    let config: Config

    func fetchTotal() async throws -> TotalFetchResult {
        guard let baseURL = URL(string: config.apiBaseUrl) else {
            throw GoatCounterError.invalidBaseURL
        }

        let window = DateRange.last24HoursWindow(now: Date())
        let response = try await fetchTotal(
            baseURL: baseURL,
            start: window.requestStart,
            end: window.requestEnd
        )
        let hourlyPageviews = response.hourlyValues(
            start: window.chartStartDate,
            end: window.chartEndDate
        )
        let totalPageviews = hourlyPageviews.reduce(0, +)

        return TotalFetchResult(
            totalPageviews: totalPageviews,
            hourlyPageviews: hourlyPageviews
        )
    }

    private func fetchTotal(baseURL: URL, start: String, end: String) async throws -> TotalResponse {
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
            URLQueryItem(name: "end", value: end),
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
    struct Window {
        let chartStartDate: Date
        let chartEndDate: Date
        let requestStartDate: Date
        let requestEndDate: Date
        let chartStart: String
        let chartEnd: String
        let requestStart: String
        let requestEnd: String
    }

    static func last24HoursWindow(now: Date = Date(), calendar: Calendar = .current) -> Window {
        let chartEndDate = roundedUpToHour(now: now, calendar: calendar)
        let chartStartDate = chartEndDate.addingTimeInterval(-24 * 60 * 60)
        let requestStartDate = calendar.startOfDay(for: chartStartDate)
        let requestEndDate = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: chartEndDate)) ?? chartEndDate

        let formatter = ISO8601DateFormatter()
        formatter.timeZone = calendar.timeZone
        formatter.formatOptions = [.withInternetDateTime, .withTimeZone]

        return Window(
            chartStartDate: chartStartDate,
            chartEndDate: chartEndDate,
            requestStartDate: requestStartDate,
            requestEndDate: requestEndDate,
            chartStart: formatter.string(from: chartStartDate),
            chartEnd: formatter.string(from: chartEndDate),
            requestStart: formatter.string(from: requestStartDate),
            requestEnd: formatter.string(from: requestEndDate)
        )
    }

    private static func roundedUpToHour(now: Date, calendar: Calendar) -> Date {
        let hourStart = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        if now.timeIntervalSince(hourStart) < 0.001 {
            return hourStart
        }
        return calendar.date(byAdding: .hour, value: 1, to: hourStart) ?? now
    }
}

private func debugLog(_ message: String) {
    #if DEBUG
    print(message)
    #endif
}
