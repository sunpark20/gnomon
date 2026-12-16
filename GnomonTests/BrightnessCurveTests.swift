//
//  BrightnessCurveTests.swift
//  GnomonTests
//
//  Verifies the default curve, its continuity, and calibration anchors.
//

import XCTest
@testable import Gnomon

final class BrightnessCurveTests: XCTestCase {
    private func makeParams(
        min: Int = 0,
        max: Int = 100,
        anchors: [(lux: Double, brightness: Int)] = []
    ) -> BrightnessCurve.Parameters {
        BrightnessCurve.Parameters(
            minBrightness: min,
            maxBrightness: max,
            anchors: anchors.map { CalibrationAnchor(lux: $0.lux, brightness: $0.brightness) }
        )
    }

    func testDefaultCurveSamplePoints() {
        let cases: [(lux: Double, expected: Int)] = [
            (0, 0),
            (3, 0),
            (10, 16),
            (36, 36),
            (100, 52),
            (500, 78),
            (2000, 100),
        ]
        for (lux, expected) in cases {
            XCTAssertEqual(BrightnessCurve.target(lux: lux), expected, "lux=\(lux)")
        }
    }

    func testClampsAtBoundaries() {
        XCTAssertEqual(BrightnessCurve.target(lux: -100), 0, "Negative lux clamps to bMin")
        XCTAssertEqual(BrightnessCurve.target(lux: 5000), 100, "Way above ceiling clamps to bMax")
        XCTAssertEqual(BrightnessCurve.target(lux: 999_999), 100)
    }

    func testCustomParameters() {
        let params = BrightnessCurve.Parameters(minBrightness: 10, maxBrightness: 100, luxCeiling: 1000)
        XCTAssertEqual(BrightnessCurve.target(lux: 0, parameters: params), 10)
        XCTAssertEqual(BrightnessCurve.target(lux: 1000, parameters: params), 100)
    }

    func testDarkEndReturnsMin() {
        let params = makeParams(min: 20)
        for lux in [0.0, 1, 2, 3] {
            XCTAssertEqual(BrightnessCurve.target(lux: lux, parameters: params), 20, "lux=\(lux)")
        }
        XCTAssertGreaterThan(BrightnessCurve.target(lux: 5, parameters: params), 20)
    }

    /// The old dark floor jumped 37–48 points at one lux step. The curve must not.
    func testCurveHasNoCliff() {
        let curves = [
            makeParams(),
            makeParams(anchors: [(36, 30)]),
            makeParams(min: 10, max: 90, anchors: [(10, 20), (300, 60)]),
        ]
        for params in curves {
            var previous = BrightnessCurve.target(lux: 0, parameters: params)
            for lux in 1 ... 3000 {
                let current = BrightnessCurve.target(lux: Double(lux), parameters: params)
                XCTAssertLessThanOrEqual(abs(current - previous), 4, "lux=\(lux) params=\(params)")
                XCTAssertGreaterThanOrEqual(current, previous, "Curve must not go down at lux=\(lux)")
                previous = current
            }
        }
    }

    func testCurvePassesThroughAnchors() {
        let anchors: [(lux: Double, brightness: Int)] = [(5, 10), (36, 30), (500, 80)]
        let params = makeParams(anchors: anchors)
        for anchor in anchors {
            XCTAssertEqual(BrightnessCurve.target(lux: anchor.lux, parameters: params), anchor.brightness)
        }
        XCTAssertEqual(BrightnessCurve.target(lux: 0, parameters: params), 0)
        XCTAssertEqual(BrightnessCurve.target(lux: 2000, parameters: params), 100)
    }

    func testSingleAnchorLowersWholeDimRange() {
        let calibrated = makeParams(anchors: [(36, 30)])
        XCTAssertEqual(BrightnessCurve.target(lux: 10, parameters: calibrated), 14)
        XCTAssertEqual(BrightnessCurve.target(lux: 500, parameters: calibrated), 76)
    }

    func testAnchorsOutsideMinMaxAreClamped() {
        let params = makeParams(min: 20, max: 80, anchors: [(36, 5), (500, 95)])
        XCTAssertEqual(BrightnessCurve.target(lux: 36, parameters: params), 20)
        XCTAssertEqual(BrightnessCurve.target(lux: 500, parameters: params), 80)
    }

    func testAnchorBelowDarkLuxReplacesDarkEnd() {
        let params = makeParams(anchors: [(1, 10)])
        XCTAssertEqual(BrightnessCurve.target(lux: 0, parameters: params), 10)
        XCTAssertEqual(BrightnessCurve.target(lux: 1, parameters: params), 10)
        XCTAssertGreaterThan(BrightnessCurve.target(lux: 36, parameters: params), 10)
    }

    func testInsertingReplacesNearbyAnchor() {
        let anchors = BrightnessCurve.inserting(
            CalibrationAnchor(lux: 40, brightness: 25),
            into: [CalibrationAnchor(lux: 36, brightness: 30)]
        )
        XCTAssertEqual(anchors, [CalibrationAnchor(lux: 40, brightness: 25)])
    }

    func testInsertingDropsAnchorsThatWouldReverseTheCurve() {
        let anchors = BrightnessCurve.inserting(
            CalibrationAnchor(lux: 100, brightness: 70),
            into: [CalibrationAnchor(lux: 10, brightness: 40), CalibrationAnchor(lux: 500, brightness: 60)]
        )
        XCTAssertEqual(
            anchors,
            [CalibrationAnchor(lux: 10, brightness: 40), CalibrationAnchor(lux: 100, brightness: 70)]
        )
    }

    /// Installs upgraded from 1.8.x keep the old curve, minus the dark-floor cliff.
    func testLegacyDarkLuxKeepsOldCurve() {
        let legacy = BrightnessCurve.Parameters(darkLux: 0)
        let cases: [(lux: Double, expected: Int)] = [
            (0, 0),
            (5, 24),
            (15, 36),
            (16, 37),
            (36, 48),
            (500, 82),
            (2000, 100),
        ]
        for (lux, expected) in cases {
            XCTAssertEqual(BrightnessCurve.target(lux: lux, parameters: legacy), expected, "lux=\(lux)")
        }
    }

    func testSettleDarkLuxSeparatesUpgradesFromNewInstalls() throws {
        let name = gnomonTestDefaultsSuite
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let cases: [(key: String?, expected: Double)] = [
            (nil, BrightnessCurve.darkLux),
            ("onboardingCompletedAt", 0),
            (CalibrationStore.legacyDarkFloorKey, 0),
        ]
        for (key, expected) in cases {
            defaults.removePersistentDomain(forName: name)
            if let key { defaults.set(35.0, forKey: key) }
            CalibrationStore.settleDarkLux(in: defaults)
            XCTAssertEqual(CalibrationStore.darkLux(in: defaults), expected, "key=\(key ?? "none")")
        }
        // Once settled, finishing onboarding later must not flip a new install to the old curve.
        defaults.removePersistentDomain(forName: name)
        CalibrationStore.settleDarkLux(in: defaults)
        defaults.set(1.0, forKey: "onboardingCompletedAt")
        CalibrationStore.settleDarkLux(in: defaults)
        XCTAssertEqual(CalibrationStore.darkLux(in: defaults), BrightnessCurve.darkLux)
    }

    func testStoreRoundTripsAndRepairsAnchors() throws {
        let name = gnomonTestDefaultsSuite
        UserDefaults().removePersistentDomain(forName: name)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let saved = [CalibrationAnchor(lux: 10, brightness: 20), CalibrationAnchor(lux: 300, brightness: 60)]
        CalibrationStore.save(saved, to: defaults)
        XCTAssertEqual(CalibrationStore.load(from: defaults), saved)

        let damaged = [CalibrationAnchor(lux: 300, brightness: 10), CalibrationAnchor(lux: -1, brightness: 50)]
        try defaults.set(JSONEncoder().encode(saved + damaged), forKey: CalibrationStore.key)
        XCTAssertEqual(CalibrationStore.load(from: defaults), [CalibrationAnchor(lux: 300, brightness: 10)])

        CalibrationStore.save([], to: defaults)
        XCTAssertNil(defaults.object(forKey: CalibrationStore.key))
    }
}
