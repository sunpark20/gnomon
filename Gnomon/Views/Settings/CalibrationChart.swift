//
//  CalibrationChart.swift
//  Gnomon
//
//  Draws the lux → brightness curve with the user's calibration points and
//  the current reading, so the effect of Remember is visible.
//

import Charts
import SwiftUI

struct CalibrationChart: View {
    let parameters: BrightnessCurve.Parameters
    let currentLux: Double

    private static let luxRange: ClosedRange<Double> = 1 ... 5000
    private static let samples: [Double] = {
        let lower = log10(luxRange.lowerBound)
        let upper = log10(luxRange.upperBound)
        let steps = 60
        return (0 ... steps).map { pow(10, lower + (upper - lower) * Double($0) / Double(steps)) }
    }()

    var body: some View {
        Chart {
            ForEach(Self.samples, id: \.self) { lux in
                LineMark(
                    x: .value("Lux", lux),
                    y: .value("Brightness", BrightnessCurve.value(lux: lux, parameters: parameters))
                )
                .foregroundStyle(Theme.textSecondary)
            }
            ForEach(parameters.anchors, id: \.self) { anchor in
                PointMark(
                    x: .value("Lux", Self.clamped(anchor.lux)),
                    y: .value("Brightness", Double(anchor.brightness))
                )
                .foregroundStyle(Theme.gold)
                .symbolSize(70)
            }
            if currentLux > 0 {
                RuleMark(x: .value("Lux", Self.clamped(currentLux)))
                    .foregroundStyle(Theme.textPrimary.opacity(0.25))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                PointMark(
                    x: .value("Lux", Self.clamped(currentLux)),
                    y: .value("Brightness", BrightnessCurve.value(lux: currentLux, parameters: parameters))
                )
                .foregroundStyle(Theme.textPrimary)
                .symbolSize(40)
            }
        }
        .chartXScale(domain: Self.luxRange, type: .log)
        .chartYScale(domain: 0.0 ... 100.0)
        .chartXAxis {
            AxisMarks(values: [1.0, 10.0, 100.0, 1000.0]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let lux = value.as(Double.self) {
                        Text("\(Int(lux)) lx")
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: [0.0, 50.0, 100.0]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let percent = value.as(Double.self) {
                        Text("\(Int(percent))%")
                    }
                }
            }
        }
        .accessibilityLabel("Brightness curve")
    }

    private static func clamped(_ lux: Double) -> Double {
        min(luxRange.upperBound, max(luxRange.lowerBound, lux))
    }
}
