//
//  UpdateCheckerTests.swift
//  GnomonTests
//
//  Preference synchronization and version comparison for the GitHub-release updater.
//

import XCTest
@testable import Gnomon

final class UpdateCheckerTests: XCTestCase {
    @MainActor
    func testUpdatePreferencesOnlyWriteWhenChanged() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for enabled in [false, true] {
            defaults.set(!enabled, forKey: UpdateChecker.disabledKey)
            let updater = RecordingUpdater(enabled: !enabled)
            let checker = UpdateChecker(defaults: defaults, updaterController: updater)
            await checker.checkOnLaunch()
            await checker.checkOnLaunch()
            XCTAssertEqual(updater.writes, [enabled])
            checker.setAutomaticChecksEnabled(!enabled)
            checker.setAutomaticChecksEnabled(!enabled)
            XCTAssertEqual(defaults.bool(forKey: UpdateChecker.disabledKey), enabled)
            defaults.set(50, forKey: "brightness")
            NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: defaults)
            await Task.yield()
            await checker.checkManually()
            XCTAssertEqual(updater.writes, [enabled, !enabled])
            XCTAssertEqual(updater.starts, 1)
            XCTAssertEqual(updater.manualChecks, 1)
        }
    }

    @MainActor
    func testManualCheckBeforeLaunchKeepsMatchingPreference() async throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: UpdateChecker.disabledKey)
        let updater = RecordingUpdater(enabled: false)
        let checker = UpdateChecker(defaults: defaults, updaterController: updater)

        await checker.checkManually()
        await checker.checkOnLaunch()

        XCTAssertTrue(updater.writes.isEmpty)
        XCTAssertEqual(updater.manualChecks, 1)
        XCTAssertEqual(updater.starts, 1)
    }

    func testNewerPatchVersion() {
        XCTAssertTrue(UpdateChecker.isVersion("1.8.1", newerThan: "1.8.0"))
    }

    func testSameVersionIsNotNewer() {
        XCTAssertFalse(UpdateChecker.isVersion("1.8.0", newerThan: "1.8.0"))
    }

    func testOlderVersionIsNotNewer() {
        XCTAssertFalse(UpdateChecker.isVersion("1.7.9", newerThan: "1.8.0"))
    }

    func testLeadingVPrefixIsIgnored() {
        XCTAssertTrue(UpdateChecker.isVersion("v2.0.0", newerThan: "1.8.0"))
        XCTAssertFalse(UpdateChecker.isVersion("v1.8.0", newerThan: "1.8.0"))
    }

    func testNumericNotLexicographicComparison() {
        XCTAssertTrue(UpdateChecker.isVersion("1.10", newerThan: "1.9"))
        XCTAssertFalse(UpdateChecker.isVersion("1.9", newerThan: "1.10"))
    }

    func testMissingSegmentsCountAsZero() {
        XCTAssertTrue(UpdateChecker.isVersion("1.8.0.1", newerThan: "1.8.0"))
        XCTAssertFalse(UpdateChecker.isVersion("1.8", newerThan: "1.8.0"))
    }

    func testGarbageInputDoesNotCrash() {
        XCTAssertFalse(UpdateChecker.isVersion("abc", newerThan: "1.8.0"))
        XCTAssertTrue(UpdateChecker.isVersion("2.0-beta", newerThan: "1.8.0"))
    }
}

@MainActor
private final class RecordingUpdater: UpdateControlling {
    var writes: [Bool] = []
    var starts = 0
    var manualChecks = 0
    var automaticChecksEnabled: Bool {
        didSet { writes.append(automaticChecksEnabled) }
    }

    init(enabled: Bool) {
        automaticChecksEnabled = enabled
    }

    func startUpdater() {
        starts += 1
    }

    func checkForUpdates(_ sender: Any?) {
        manualChecks += 1
    }
}
