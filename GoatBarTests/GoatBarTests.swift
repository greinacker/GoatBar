//
//  GoatBarTests.swift
//  GoatBarTests
//
//  Created by Greg Reinacker on 2/4/26.
//

import Foundation
import Testing
@testable import GoatBar

struct GoatBarTests {

    @Test @MainActor
    func formatNumber_usesExpectedThresholds() {
        #expect(AppState.formatNumber(999) == "999")
        #expect(AppState.formatNumber(1_000) == grouped(1_000))
        #expect(AppState.formatNumber(9_999) == grouped(9_999))

        #expect(AppState.formatNumber(10_000) == "\(oneDecimal(10.0))K")
        #expect(AppState.formatNumber(132_456) == "\(oneDecimal(132.4))K")
        #expect(AppState.formatNumber(999_999) == "\(oneDecimal(999.9))K")

        #expect(AppState.formatNumber(1_000_000) == "\(oneDecimal(1.0))M")
        #expect(AppState.formatNumber(13_234_567) == "\(oneDecimal(13.2))M")
    }

    @Test
    func dateRange_usesRounded24HourWindow() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let now = try #require(isoDate("2026-02-06T11:44:52Z"))

        let window = DateRange.last24HoursWindow(now: now, calendar: calendar)

        #expect(window.chartStart == "2026-02-05T12:00:00Z")
        #expect(window.chartEnd == "2026-02-06T12:00:00Z")
        #expect(window.requestStart == "2026-02-05T00:00:00Z")
        #expect(window.requestEnd == "2026-02-07T00:00:00Z")
    }

    @Test
    func totalResponse_hourlyValues_stitchesTwoDaysInto24Hours() throws {
        var previousDay = Array(repeating: 0, count: 24)
        previousDay[12] = 4
        previousDay[13] = 2
        previousDay[23] = 3

        var currentDay = Array(repeating: 0, count: 24)
        currentDay[0] = 1
        currentDay[1] = 3
        currentDay[11] = 5

        let response = TotalResponse(
            total: 18,
            totalEvents: 0,
            stats: [
                .init(day: "2026-02-05", hourly: previousDay, daily: 9),
                .init(day: "2026-02-06", hourly: currentDay, daily: 9),
            ]
        )

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: 0))
        let start = try #require(isoDate("2026-02-05T12:00:00Z"))
        let end = try #require(isoDate("2026-02-06T12:00:00Z"))

        let values = response.hourlyValues(start: start, end: end, calendar: calendar)

        #expect(values.count == 24)
        #expect(values[0] == 4)
        #expect(values[1] == 2)
        #expect(values[11] == 3)
        #expect(values[12] == 1)
        #expect(values[13] == 3)
        #expect(values[23] == 5)
        #expect(values.reduce(0, +) == 18)
    }

    private func grouped(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private func oneDecimal(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    private func isoDate(_ value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withTimeZone]
        return formatter.date(from: value)
    }

}
