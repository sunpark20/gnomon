//
//  BrightnessCurve.swift
//  Gnomon
//
//  Maps ambient light (lux) → target monitor brightness %.
//
//  The curve is a polyline on x = log10(lux + 1), because perceived light is
//  logarithmic (research/adaptive-curves.md §1). Default points are
//  (darkLux → Min) and (luxCeiling → Max). Calibration anchors the user saved
//  sit between them, so the curve passes through every brightness the user
//  confirmed. Outside the outermost points the curve stays flat. The curve is
//  continuous and never decreases.
//

import Foundation

public enum BrightnessCurve {
    /// User-facing explanation of calibration. Shown in onboarding and Settings.
    public static let calibrationTip = String(localized: """
    Hold white paper next to a white window. Drag the brightness slider until the screen \
    matches the paper, then click Remember. Auto keeps that brightness in that light. \
    Repeat once in dim light and once in bright light.
    """)

    /// Lux at or below which the default curve returns Min on new installs.
    /// macOS reports about 1–3 lux even with the sensor completely covered.
    public static let darkLux: Double = 3

    /// Anchors closer than this on the log axis replace each other (about 1.4× lux).
    static let anchorMergeDistance = 0.15

    public struct Parameters: Sendable, Equatable {
        public var minBrightness: Int
        public var maxBrightness: Int
        /// Lux at or above which the default curve returns Max.
        public var luxCeiling: Double
        /// Lux at or below which the default curve returns Min. 0 keeps the 1.8.x curve.
        public var darkLux: Double
        /// User calibration points, sorted by lux with non-decreasing brightness.
        public var anchors: [CalibrationAnchor]

        public init(
            minBrightness: Int = 0,
            maxBrightness: Int = 100,
            luxCeiling: Double = 2000,
            darkLux: Double = BrightnessCurve.darkLux,
            anchors: [CalibrationAnchor] = []
        ) {
            self.minBrightness = minBrightness
            self.maxBrightness = maxBrightness
            self.luxCeiling = luxCeiling
            self.darkLux = darkLux
            self.anchors = anchors
        }

        public static let `default` = Parameters()
    }

    private struct Point {
        let x: Double
        let y: Double
    }

    /// Computes target brightness percent for a given lux reading.
    /// Returned value is clamped to [minBrightness, maxBrightness] and rounded to nearest Int.
    public static func target(lux: Double, parameters: Parameters = .default) -> Int {
        Int(value(lux: lux, parameters: parameters).rounded())
    }

    /// Unrounded target brightness, used to draw the curve.
    public static func value(lux: Double, parameters: Parameters = .default) -> Double {
        let low = Double(parameters.minBrightness)
        let high = Double(parameters.maxBrightness)
        let points = curvePoints(parameters)
        let x = position(lux)
        let raw: Double
        if let first = points.first, x <= first.x {
            raw = first.y
        } else if let upperIndex = points.firstIndex(where: { $0.x >= x }), upperIndex > 0 {
            let lower = points[upperIndex - 1]
            let upper = points[upperIndex]
            let width = upper.x - lower.x
            raw = width > 0 ? lower.y + (upper.y - lower.y) * (x - lower.x) / width : upper.y
        } else {
            raw = points.last?.y ?? low
        }
        return min(high, max(low, raw))
    }

    /// Adds an anchor and removes the ones it replaces: anchors within
    /// `anchorMergeDistance` on the log axis, and anchors that would make the curve
    /// go down (darker light with higher brightness, or brighter light with lower).
    public static func inserting(
        _ anchor: CalibrationAnchor,
        into anchors: [CalibrationAnchor]
    ) -> [CalibrationAnchor] {
        let x = position(anchor.lux)
        let kept = anchors.filter { other in
            let otherX = position(other.lux)
            if abs(otherX - x) < anchorMergeDistance { return false }
            return otherX < x ? other.brightness <= anchor.brightness : other.brightness >= anchor.brightness
        }
        return (kept + [anchor]).sorted { $0.lux < $1.lux }
    }

    /// Position on the curve's horizontal axis.
    static func position(_ lux: Double) -> Double {
        log10(max(0, lux) + 1)
    }

    private static func curvePoints(_ parameters: Parameters) -> [Point] {
        let low = Double(parameters.minBrightness)
        let high = Double(parameters.maxBrightness)
        var points = parameters.anchors
            .sorted { $0.lux < $1.lux }
            .map { Point(x: position($0.lux), y: min(high, max(low, Double($0.brightness)))) }
        let darkX = position(parameters.darkLux)
        let brightX = position(parameters.luxCeiling)
        if points.first.map({ $0.x > darkX }) ?? true {
            points.insert(Point(x: darkX, y: low), at: 0)
        }
        if points.last.map({ $0.x < brightX }) ?? true {
            points.append(Point(x: brightX, y: high))
        }
        return points
    }
}
