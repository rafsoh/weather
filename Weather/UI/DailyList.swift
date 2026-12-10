// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// Ten days, each with its range drawn on one shared scale so warm and cold days read at a glance.
struct DailyList: View {
    var forecast: Forecast
    var moment: Date
    var unit: TemperatureUnit

    var body: some View {
        let tz = forecast.timeZone
        let days = forecast.daily.filter { $0.date.addingTimeInterval(86400) > moment }.prefix(10)
        let low = days.map(\.low).min() ?? 0
        let high = days.map(\.high).max() ?? 1
        let current = forecast.conditions(at: moment).temperature

        VStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element.date) { index, day in
                HStack(spacing: 10) {
                    Text(index == 0 ? "Today" : LocalTime.weekday(day.date, in: tz))
                        .font(.allo(17, index == 0 ? .medium : .regular, relativeTo: .body))
                        .frame(width: 58, alignment: .leading)
                    VStack(spacing: 0) {
                        Image(systemName: day.condition.symbol(isDay: true))
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 17))
                        if day.precipitationProbability >= 20 {
                            Text("\(Int(day.precipitationProbability.rounded()))%")
                                .font(.allo(10, .medium, relativeTo: .caption2))
                                .foregroundStyle(Color(hex: 0x6FB8FF))
                        }
                    }
                    .frame(width: 34)
                    Text(unit.format(day.low))
                        .font(.allo(17, .regular, relativeTo: .body))
                        .monospacedDigit()
                        .opacity(0.65)
                        .frame(width: 40, alignment: .trailing)
                    RangeBar(
                        low: day.low, high: day.high, scaleLow: low, scaleHigh: high,
                        marker: index == 0 && LocalTime.isSameDay(day.date, moment, in: tz) ? current : nil
                    )
                    Text(unit.format(day.high))
                        .font(.allo(17, .medium, relativeTo: .body))
                        .monospacedDigit()
                        .frame(width: 40, alignment: .trailing)
                }
                .frame(height: 50)
                .accessibilityElement(children: .combine)
                if index < days.count - 1 {
                    Divider().opacity(0.5)
                }
            }
        }
    }
}

/// A day's low-to-high span on a shared scale, filled with the colors of those temperatures.
struct RangeBar: View {
    var low: Double
    var high: Double
    var scaleLow: Double
    var scaleHigh: Double
    var marker: Double?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let span = max(scaleHigh - scaleLow, 0.1)
            let start = CGFloat((low - scaleLow) / span) * width
            let end = CGFloat((high - scaleLow) / span) * width
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.12))
                Capsule()
                    .fill(TemperatureColor.gradient(from: low, to: high))
                    .frame(width: max(end - start, 6))
                    .offset(x: start)
                if let marker {
                    let x = CGFloat((marker - scaleLow) / span) * width
                    Circle()
                        .fill(.white)
                        .overlay(Circle().strokeBorder(.black.opacity(0.25), lineWidth: 1))
                        .frame(width: 8, height: 8)
                        .offset(x: min(max(x - 4, start - 1), end - 7))
                }
            }
            .frame(height: 6)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 20)
    }
}
