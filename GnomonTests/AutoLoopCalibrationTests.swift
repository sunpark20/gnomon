//
//  AutoLoopCalibrationTests.swift
//  GnomonTests
//
//  Remember button flow: save the manual brightness at the current lux and resume Auto.
//

import XCTest
@testable import Gnomon

extension AutoLoopControllerTests {
    func testRememberCalibrationSavesAnchorAndResumesAuto() async throws {
        let defaults = makeIsolatedDefaults()
        let state = AutoLoopFakeState()
        let controller = makeController(state: state, defaults: defaults)
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.nextSyncAt != nil }
        controller.userSetBrightness(30)
        XCTAssertFalse(controller.autoEnabled)

        controller.rememberCalibration()

        let anchor = CalibrationAnchor(lux: 88, brightness: 30)
        XCTAssertTrue(controller.autoEnabled)
        XCTAssertEqual(controller.parameters.anchors, [anchor])
        XCTAssertEqual(CalibrationStore.load(from: defaults), [anchor])
        XCTAssertEqual(controller.targetBrightness, 30)
        try await waitUntil { await state.writes.last == 30 && controller.nextSyncAt != nil }
        XCTAssertEqual(controller.lastSentBrightness, 30)
    }

    func testRememberCalibrationNeedsLightReading() {
        let controller = makeController()
        controller.userSetBrightness(30)
        XCTAssertFalse(controller.canRememberCalibration)

        controller.rememberCalibration()

        XCTAssertFalse(controller.autoEnabled)
        XCTAssertTrue(controller.parameters.anchors.isEmpty)
    }

    func testStartLoadsCalibrationAndDropsLegacyDarkFloor() async throws {
        let defaults = makeIsolatedDefaults()
        let anchor = CalibrationAnchor(lux: 88, brightness: 30)
        CalibrationStore.save([anchor], to: defaults)
        defaults.set(35.0, forKey: CalibrationStore.legacyDarkFloorKey)
        let state = AutoLoopFakeState()
        let controller = makeController(state: state, defaults: defaults)
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.nextSyncAt != nil }

        XCTAssertEqual(controller.parameters.anchors, [anchor])
        XCTAssertNil(defaults.object(forKey: CalibrationStore.legacyDarkFloorKey))
        let writes = await state.writes
        XCTAssertEqual(writes, [30])
    }

    func testResetCalibrationAppliesDefaultCurveImmediately() async throws {
        let defaults = makeIsolatedDefaults()
        CalibrationStore.save([CalibrationAnchor(lux: 88, brightness: 30)], to: defaults)
        let state = AutoLoopFakeState()
        let controller = makeController(state: state, defaults: defaults)
        await controller.start()
        defer { controller.stop() }
        try await waitUntil { controller.nextSyncAt != nil }

        controller.resetCalibration()

        XCTAssertTrue(controller.parameters.anchors.isEmpty)
        XCTAssertNil(defaults.object(forKey: CalibrationStore.key))
        try await waitUntil { controller.lastSentBrightness == 50 }
        let writes = await state.writes
        XCTAssertEqual(writes, [30, 50])
    }
}
