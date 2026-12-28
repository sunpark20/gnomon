//
//  UpdateChecker.swift
//  Gnomon
//
//  Sparkle updater integration. Sparkle handles signed feed checks, download
//  verification, installation, and relaunch. The existing preference key is
//  kept so users' automatic-check setting survives the updater change.
//

import AppKit
import Combine
import Foundation
import Sparkle

@MainActor
protocol UpdateControlling: AnyObject {
    var automaticChecksEnabled: Bool { get set }
    func startUpdater()
    func checkForUpdates(_ sender: Any?)
}

extension SPUStandardUpdaterController: UpdateControlling {
    var automaticChecksEnabled: Bool {
        get { updater.automaticallyChecksForUpdates }
        set { updater.automaticallyChecksForUpdates = newValue }
    }
}

@MainActor
public final class UpdateChecker: ObservableObject {
    public static let shared = UpdateChecker()

    public static let disabledKey = "updateCheckDisabled"
    public static let skippedVersionKey = "updateSkippedVersion"
    private static let scheduledCheckInterval: TimeInterval = 24 * 60 * 60

    @Published public private(set) var statusMessage: String?
    @Published public private(set) var isBusy = false

    private let defaults: UserDefaults
    private let updaterController: (any UpdateControlling)?
    private var updaterStarted = false

    public convenience init(defaults: UserDefaults = .standard) {
        var controller: SPUStandardUpdaterController?
        if Self.hasValidUpdaterConfiguration {
            controller = SPUStandardUpdaterController(
                startingUpdater: false,
                updaterDelegate: nil,
                userDriverDelegate: nil
            )
            controller?.updater.updateCheckInterval = Self.scheduledCheckInterval
        }
        self.init(defaults: defaults, updaterController: controller)
    }

    init(defaults: UserDefaults, updaterController: (any UpdateControlling)?) {
        self.defaults = defaults
        self.updaterController = updaterController
        defaults.register(defaults: [Self.disabledKey: false])
    }

    private static var hasValidUpdaterConfiguration: Bool {
        #if DEBUG
        return false
        #else
        guard
            let feedString = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
            let feedURL = URL(string: feedString),
            feedURL.scheme == "https",
            let publicKey = Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String,
            Data(base64Encoded: publicKey)?.count == 32 else
        {
            return false
        }
        return true
        #endif
    }

    // MARK: - Public entry points

    /// Starts Sparkle's scheduled checks. Sparkle handles the daily interval;
    /// this does not force an immediate update check on every launch.
    public func checkOnLaunch() async {
        startUpdaterIfNeeded()
    }

    /// Opens Sparkle's native update checker and installation flow.
    public func checkManually() async {
        guard let updaterController else {
            statusMessage = String(localized: "Updates are available in installed release builds.")
            return
        }

        isBusy = true
        defer { isBusy = false }
        statusMessage = nil
        startUpdaterIfNeeded()
        updaterController.checkForUpdates(nil)
    }

    func setAutomaticChecksEnabled(_ enabled: Bool) {
        if defaults.bool(forKey: Self.disabledKey) == enabled {
            defaults.set(!enabled, forKey: Self.disabledKey)
        }
        applyAutomaticChecks(enabled)
    }

    private func applyAutomaticChecks(_ enabled: Bool) {
        guard let updaterController, updaterController.automaticChecksEnabled != enabled else { return }
        updaterController.automaticChecksEnabled = enabled
    }

    private func startUpdaterIfNeeded() {
        guard let updaterController, !updaterStarted else { return }
        applyAutomaticChecks(!defaults.bool(forKey: Self.disabledKey))
        updaterController.startUpdater()
        updaterStarted = true
    }

    // MARK: - Version comparison

    /// Numeric segment-wise comparison, tolerant of a leading "v" ("1.10" > "1.9").
    public nonisolated static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
        let lhs = numericSegments(of: candidate)
        let rhs = numericSegments(of: current)
        let count = max(lhs.count, rhs.count)
        for i in 0 ..< count {
            let l = i < lhs.count ? lhs[i] : 0
            let r = i < rhs.count ? rhs[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    private nonisolated static func numericSegments(of version: String) -> [Int] {
        var trimmed = version.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            trimmed = String(trimmed.dropFirst())
        }
        return trimmed.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
    }
}
