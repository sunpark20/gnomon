//
//  CalibrationAnchor.swift
//  Gnomon
//
//  A point the user confirmed on the brightness curve: "in this light, this
//  brightness is right". Saved when the user matches the monitor to white
//  paper and clicks Remember.
//

import Foundation

public struct CalibrationAnchor: Codable, Sendable, Hashable {
    public var lux: Double
    public var brightness: Int

    public init(lux: Double, brightness: Int) {
        self.lux = lux
        self.brightness = brightness
    }
}

/// Stores calibration anchors in UserDefaults as JSON.
enum CalibrationStore {
    static let key = "calibrationAnchors"
    /// Setting from 1.8.x and earlier, replaced by anchors. Removed on launch.
    static let legacyDarkFloorKey = "darkFloorLux"

    static func load(from defaults: UserDefaults) -> [CalibrationAnchor] {
        guard let data = defaults.data(forKey: key),
              let stored = try? JSONDecoder().decode([CalibrationAnchor].self, from: data) else { return [] }
        // Re-insert one by one so a damaged list still gives a valid curve.
        return stored
            .filter { $0.lux.isFinite && $0.lux > 0 && (0 ... 100).contains($0.brightness) }
            .reduce(into: []) { anchors, anchor in
                anchors = BrightnessCurve.inserting(anchor, into: anchors)
            }
    }

    /// Dark end of the curve, decided once per install by `settleDarkLux(in:)`.
    static let darkLuxKey = "calibrationDarkLux"

    /// Runs at launch, before onboarding can finish. Installs that already ran
    /// 1.8.x keep their old curve (Min at 0 lx, no cliff). New installs get Min
    /// at `BrightnessCurve.darkLux`. The choice is saved so it never flips later.
    static func settleDarkLux(in defaults: UserDefaults) {
        guard defaults.object(forKey: darkLuxKey) == nil else { return }
        let upgraded = defaults.double(forKey: "onboardingCompletedAt") > 0
            || defaults.object(forKey: legacyDarkFloorKey) != nil
        defaults.set(upgraded ? 0.0 : BrightnessCurve.darkLux, forKey: darkLuxKey)
    }

    static func darkLux(in defaults: UserDefaults) -> Double {
        (defaults.object(forKey: darkLuxKey) as? Double) ?? BrightnessCurve.darkLux
    }

    static func save(_ anchors: [CalibrationAnchor], to defaults: UserDefaults) {
        guard !anchors.isEmpty, let data = try? JSONEncoder().encode(anchors) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }
}
