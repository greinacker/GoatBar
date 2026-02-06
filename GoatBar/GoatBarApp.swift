//
//  GoatBarApp.swift
//  GoatBar
//
//  Created by Greg Reinacker on 2/4/26.
//

import AppKit
import Combine
import Foundation
import SwiftUI

@main
struct GoatBarApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        MenuBarExtra {
            VStack(alignment: .leading, spacing: 8) {
                HourlyBarChartView(values: state.hourlyPageviews)
                    .frame(maxWidth: .infinity)

                if let lastUpdated = state.lastUpdated {
                    Text("Last updated: \(state.format(date: lastUpdated))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Last updated: —")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if let error = state.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                Button("Refresh Now") {
                    state.triggerRefresh()
                }

                if let siteURL = state.siteURL {
                    Button("Open GoatCounter") {
                        NSWorkspace.shared.open(siteURL)
                    }
                }

                SettingsLink {
                    Text("Settings...")
                }

                Button("About GoatBar") {
                    NSApp.orderFrontStandardAboutPanel(nil)
                }

                Button("Quit") {
                    NSApp.terminate(nil)
                }
            }
            .padding(12)
        } label: {
            HStack(spacing: 4) {
                MenuBarIconView()
                Text(state.labelText)
            }
            .help("GoatCounter pageviews (last 24h)")
        }
        Settings {
            SettingsView(state: state)
        }
    }
}

@MainActor
final class AppState: ObservableObject {
    private enum DefaultsKey {
        static let baseURL = "GoatBar.baseURL"
        static let tokenAccount = "GoatBar.apiToken"
        static let tokenService = "com.rassoc.GoatBar"
    }

    @Published private(set) var labelText: String = "—"
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var errorMessage: String?
    @Published private(set) var siteURL: URL?
    @Published private(set) var hourlyPageviews: [Int] = Array(repeating: 0, count: 24)

    @Published private(set) var baseURL: String
    @Published private(set) var apiToken: String

    private var isLoading = false
    private var timer: Timer?

    init() {
        let defaults = UserDefaults.standard
        baseURL = defaults.string(forKey: DefaultsKey.baseURL) ?? ""
        apiToken = Keychain.read(service: DefaultsKey.tokenService, account: DefaultsKey.tokenAccount) ?? ""
        siteURL = URL(string: baseURL)
        scheduleTimer()
        triggerRefresh()
    }

    func updateConfig(baseURL: String, apiToken: String) {
        self.baseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        self.apiToken = apiToken.trimmingCharacters(in: .whitespacesAndNewlines)

        let defaults = UserDefaults.standard
        defaults.set(self.baseURL, forKey: DefaultsKey.baseURL)
        if self.apiToken.isEmpty {
            Keychain.delete(service: DefaultsKey.tokenService, account: DefaultsKey.tokenAccount)
        } else {
            Keychain.save(self.apiToken, service: DefaultsKey.tokenService, account: DefaultsKey.tokenAccount)
        }

        siteURL = URL(string: self.baseURL)
        triggerRefresh()
    }

    nonisolated func triggerRefresh() {
        Task { @MainActor [weak self] in
            await self?.refresh()
        }
    }

    func format(date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5 * 60, repeats: true) { [weak self] _ in
            self?.triggerRefresh()
        }
    }

    private func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let trimmedBaseURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedToken = apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedBaseURL.isEmpty else {
            updateError("Missing Base URL. Open Settings to configure.")
            return
        }
        guard !trimmedToken.isEmpty else {
            updateError("Missing API Token. Open Settings to configure.")
            return
        }

        do {
            let config = Config(apiBaseUrl: trimmedBaseURL, apiToken: trimmedToken)
            let result = try await GoatCounterClient(config: config).fetchTotal()
            labelText = Self.formatNumber(result.totalPageviews)
            hourlyPageviews = result.hourlyPageviews
            lastUpdated = Date()
            errorMessage = nil
        } catch {
            updateError(error.localizedDescription)
        }
    }

    private func updateError(_ message: String) {
        labelText = "—"
        hourlyPageviews = Array(repeating: 0, count: 24)
        errorMessage = message
    }

    static func formatNumber(_ value: Int) -> String {
        if value <= 999 {
            return "\(value)"
        }

        if value <= 9_999 {
            let formatter = NumberFormatter()
            formatter.locale = .current
            formatter.numberStyle = .decimal
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = 0
            formatter.usesGroupingSeparator = true
            return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
        }

        if value < 1_000_000 {
            return formatCompactNumber(value, divisor: 1_000, suffix: "K")
        }

        return formatCompactNumber(value, divisor: 1_000_000, suffix: "M")
    }

    private static func formatCompactNumber(_ value: Int, divisor: Double, suffix: String) -> String {
        let formatter = NumberFormatter()
        formatter.locale = .current
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1

        let scaled = floor((Double(value) / divisor) * 10) / 10
        let formatted = formatter.string(from: NSNumber(value: scaled)) ?? "\(scaled)"
        return "\(formatted)\(suffix)"
    }
}

struct HourlyBarChartView: View {
    @State private var appearanceVersion = 0
    @State private var isDarkMode = false
    let values: [Int]
    private let barSpacing: CGFloat = 1
    private let chartSize = CGSize(width: 180, height: 22)

    var body: some View {
        Image(nsImage: makeChartImage())
            .interpolation(.none)
            .frame(width: chartSize.width, height: chartSize.height, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .onAppear {
                updateAppearanceMode()
            }
            .onReceive(
                DistributedNotificationCenter.default().publisher(
                    for: Notification.Name("AppleInterfaceThemeChangedNotification")
                )
            ) { _ in
                updateAppearanceMode()
                appearanceVersion += 1
            }
            .id(appearanceVersion)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pageviews by hour for the last 24 hours")
    }

    private func makeChartImage() -> NSImage {
        let image = NSImage(size: chartSize)
        image.lockFocus()

        let barValues = values.isEmpty ? Array(repeating: 0, count: 24) : values
        let maxValue = max(barValues.max() ?? 0, 1)
        let baselineY: CGFloat = 0
        let barAreaHeight = max(chartSize.height - 1, 1)
        let totalSpacing = barSpacing * CGFloat(max(barValues.count - 1, 0))
        let barWidth = max((chartSize.width - totalSpacing) / CGFloat(barValues.count), 1)
        let barColor = isDarkMode
            ? NSColor(calibratedWhite: 1.0, alpha: 0.60)
            : NSColor(calibratedWhite: 0.0, alpha: 0.45)
        let lineColor = isDarkMode
            ? NSColor(calibratedWhite: 1.0, alpha: 0.45)
            : NSColor(calibratedWhite: 0.0, alpha: 0.30)

        for (index, value) in barValues.enumerated() {
            guard value > 0 else { continue }
            let ratio = CGFloat(value) / CGFloat(maxValue)
            let barHeight = max(1, barAreaHeight * ratio)
            let x = CGFloat(index) * (barWidth + barSpacing)
            barColor.setFill()
            NSBezierPath(rect: CGRect(x: x, y: baselineY + 1, width: barWidth, height: barHeight)).fill()
        }

        lineColor.setFill()
        NSBezierPath(rect: CGRect(x: 0, y: baselineY, width: chartSize.width, height: 1)).fill()

        image.unlockFocus()
        image.isTemplate = false
        return image
    }

    private func updateAppearanceMode() {
        let globalDomain = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)
        if let style = globalDomain?["AppleInterfaceStyle"] as? String {
            isDarkMode = style.caseInsensitiveCompare("Dark") == .orderedSame
            return
        }

        let appearance = NSApp?.effectiveAppearance ?? NSAppearance(named: .aqua)
        isDarkMode = appearance?.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
}

struct MenuBarIconView: View {
    private static let iconSize: CGFloat = 16

    var body: some View {
        if let image = Self.loadIcon() {
            Image(nsImage: image)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "gauge.with.dots.needle.50percent")
                .font(.system(size: Self.iconSize))
                .accessibilityHidden(true)
        }
    }

    private static func loadIcon() -> NSImage? {
        guard let image = NSImage(named: "MenuBarIcon") else {
            return nil
        }
        image.size = NSSize(width: iconSize, height: iconSize)
        image.isTemplate = true
        return image
    }
}
