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

}
