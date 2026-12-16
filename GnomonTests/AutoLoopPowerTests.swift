import AppKit
import XCTest
@testable import Gnomon

extension AutoLoopControllerTests {
    func testStartupAtZeroPreservesHardwareBrightness() async throws {
        let state = AutoLoopFakeState(brightness: 77)
        await state.setLux(0)
        let controller = makeController(state: state)
        controller.sampleInterval = 0.04
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.sensorStuck }
        XCTAssertEqual(controller.lastSentBrightness, 77)
        let writes = await state.writes
        XCTAssertTrue(writes.isEmpty)
        controller.userSetBrightness(60)
        try await waitUntil { await state.writes == [60] }
    }

    func testZeroHoldsBrightnessUntilPositiveSample() async throws {
        let state = AutoLoopFakeState()
        let controller = makeController(state: state)
        controller.sampleInterval = 0.08
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.nextSyncAt != nil }
        await state.clearWrites()
        await state.setLux(0)
        try await waitUntil { controller.currentLux == 0 }
        XCTAssertFalse(controller.sensorStuck)
        controller.applyNow()
        try await waitUntil { controller.sensorStuck }
        XCTAssertNil(controller.nextSyncAt)
        let held = await state.writes
        XCTAssertTrue(held.isEmpty)
        await state.setLux(88)
        try await waitUntil { controller.nextSyncAt != nil }
        XCTAssertFalse(controller.sensorStuck)
        let resumed = await state.writes
        XCTAssertEqual(resumed, [50])
    }

    func testVisibleManualPreviewStopsWhenHiddenAndResumesAuto() async throws {
        let state = AutoLoopFakeState()
        let controller = makeController(state: state)
        controller.autoEnabled = false
        controller.sampleInterval = 0.04
        await controller.start()
        defer { controller.stop() }
        controller.setWindowVisible(true)
        try await waitUntil { controller.currentLux == 88 }
        await state.setLux(0)
        try await waitUntil { controller.sensorStuck }
        controller.setWindowVisible(false)
        let reads = await state.luxReads
        try await Task.sleep(for: .milliseconds(180))
        let hiddenReads = await state.luxReads
        XCTAssertEqual(hiddenReads, reads)
        let writes = await state.writes
        XCTAssertTrue(writes.isEmpty)
        controller.setWindowVisible(true)
        controller.resumeAuto()
        await state.setLux(0.5)
        try await waitUntil { controller.nextSyncAt != nil }
        XCTAssertEqual(controller.emaLux, 0.5)
        XCTAssertFalse(controller.sensorStuck)
    }

    func testRegularSyncRecoversAfterDDCReadFailuresWithoutDisplayEvent() async throws {
        let state = AutoLoopFakeState()
        let controller = makeController(state: state)
        controller.disconnectedRetryInterval = .milliseconds(80)
        await controller.start()
        defer { controller.stop() }
        // Override persisted preferences before the first sample schedules regular sync.
        controller.syncInterval = 0.08
        try await waitUntil { controller.nextSyncAt != nil }

        await state.failNextBrightnessReads(4)
        controller.parameters = .init(minBrightness: 65, maxBrightness: 65)
        try await waitUntil { !controller.monitorConnected }
        XCTAssertNil(controller.nextSyncAt)
        try await waitUntil { controller.lastSentBrightness == 65 && controller.nextSyncAt != nil }
    }

    func testTransientReadbackFailureDoesNotRepeatBrightnessWrite() async throws {
        let state = AutoLoopFakeState()
        let controller = makeController(state: state)
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.nextSyncAt != nil }
        let originalSync = controller.lastSyncAt
        await state.clearWrites()
        await state.failNextBrightnessReads(1)
        controller.applyNow()
        try await waitUntil { controller.lastSyncAt != originalSync }
        let writes = await state.writes
        XCTAssertEqual(writes, [50])
    }

    func testRetryContinuesAfterWakeAttemptsRunOutAndStopsWhenPausedOrAsleep() async throws {
        let state = AutoLoopFakeState(monitors: [])
        let controller = makeController(state: state)
        controller.displayRecoveryDelays = [.zero]
        controller.disconnectedRetryInterval = .milliseconds(50)
        await controller.start()
        defer { controller.stop() }
        controller.startDisplayRecovery(reason: "screen-wake")
        // Startup, the last wake attempt, then the first periodic retry.
        try await waitUntil { await state.listCalls >= 3 }
        controller.togglePause()
        let calls = await state.listCalls
        try await Task.sleep(for: .milliseconds(160))
        let pausedCalls = await state.listCalls
        XCTAssertEqual(pausedCalls, calls)

        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        controller.togglePause()
        try await Task.sleep(for: .milliseconds(160))
        let sleepingCalls = await state.listCalls
        let reads = await state.luxReads
        XCTAssertEqual(sleepingCalls, calls)
        XCTAssertEqual(reads, 0)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        try await waitUntil { await state.listCalls > calls }
        await state.setMonitorBatches([[state.monitor]])
        try await waitUntil { controller.nextSyncAt != nil }
        XCTAssertEqual(controller.lastSentBrightness, 50)
    }

    func testInternalDisplayOnlySkipsBackgroundDDCButSyncNowStillProbes() async throws {
        let state = AutoLoopFakeState(monitors: [])
        let controller = makeController(state: state, hasOnlineExternalDisplay: { false })
        controller.disconnectedRetryInterval = .milliseconds(30)
        await controller.start()
        defer { controller.stop() }
        try await Task.sleep(for: .milliseconds(120))
        let calls = await state.listCalls
        let reads = await state.luxReads
        XCTAssertEqual(calls, 1)
        XCTAssertEqual(reads, 0)
        await state.setMonitorBatches([[state.monitor]])
        controller.applyNow()
        try await waitUntil { controller.nextSyncAt != nil }
        XCTAssertEqual(controller.lastSentBrightness, 50)
    }

    func testAutoOffDiscardsInFlightLuxAndResumesWithFreshReading() async throws {
        let state = AutoLoopFakeState()
        await state.holdNextLux()
        let controller = makeController(state: state)
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { await state.pendingLux != nil }

        controller.toggleAuto()
        await state.releaseLux(500)
        try await Task.sleep(for: .milliseconds(1100))
        let disabledReads = await state.luxReads
        let disabledWrites = await state.writes
        XCTAssertEqual(disabledReads, 1)
        XCTAssertTrue(disabledWrites.isEmpty)
        XCTAssertEqual(controller.currentLux, 0)
        XCTAssertNil(controller.nextSyncAt)

        controller.resumeAuto()
        try await waitUntil { controller.nextSyncAt != nil }
        let resumedReads = await state.luxReads
        let resumedWrites = await state.writes
        XCTAssertEqual(resumedReads, 2)
        XCTAssertEqual(resumedWrites.count, 1)
        XCTAssertEqual(controller.currentLux, 88)
    }

    func testPauseSleepAndRepeatedStartDoNotCreateExtraWork() async throws {
        let state = AutoLoopFakeState()
        let controller = makeController(state: state)
        controller.isPaused = true
        await controller.start()
        await controller.start()
        defer { controller.stop() }
        let discoveries = await state.listCalls
        XCTAssertEqual(discoveries, 1)

        try await Task.sleep(for: .milliseconds(1100))
        let pausedReads = await state.luxReads
        XCTAssertEqual(pausedReads, 0)

        controller.togglePause()
        try await waitUntil { controller.nextSyncAt != nil }
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        XCTAssertNil(controller.nextSyncAt)
        try await Task.sleep(for: .milliseconds(1100))
        let sleepingReads = await state.luxReads
        XCTAssertEqual(sleepingReads, 1)

        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        try await waitUntil { controller.nextSyncAt != nil }
        let resumedReads = await state.luxReads
        XCTAssertEqual(resumedReads, 2)
    }
}
