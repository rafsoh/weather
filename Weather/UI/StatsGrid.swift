// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// The details, each tile written as an answer rather than a raw number.
struct StatsGrid: View {
    var city: City
    var forecast: Forecast
    var moment: Date
    var unit: TemperatureUnit

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        let point = forecast.conditions(at: moment)
        let day = forecast.day(containing: moment)

        VStack(spacing: 12) {
            SunTile(city: city, day: day, moment: moment)

            LazyVGrid(columns: columns, spacing: 12) {
                StatTile(title: "Feels like", symbol: "thermometer.medium", value: unit.format(point.apparentTemperature), caption: feelsCaption(point))

                if let change = forecast.changeSinceYesterday(at: moment) {
                    StatTile(
                        title: "Since yesterday", symbol: "arrow.up.arrow.down",
                        value: unit.formatDelta(change),
                        caption: abs(change) < 1 ? "About the same as this time yesterday." : (change > 0 ? "Warmer than this time yesterday." : "Colder than this time yesterday.")
                    )
                } else {
                    StatTile(title: "Pressure", symbol: "gauge.with.dots.needle.50percent", value: "\(Int(point.pressure.rounded())) hPa", caption: pressureCaption(point))
                }

                StatTile(title: "Wind", symbol: "wind", value: unit.formatWind(point.windSpeed), caption: "Gusts \(unit.formatWind(point.windGusts)) from the \(Compass.point(point.windDirection)).") {
                    WindDial(direction: point.windDirection)
                }

                StatTile(title: "Humidity", symbol: "humidity", value: "\(Int(point.humidity.rounded()))%", caption: "Dew point \(unit.format(point.dewPoint)). \(dewCaption(point.dewPoint))")

                StatTile(title: "UV index", symbol: "sun.max", value: "\(Int(point.uvIndex.rounded()))", caption: uvLabel(day?.uvIndexMax ?? point.uvIndex)) {
                    UVBar(value: point.uvIndex)
                }

                StatTile(title: "Visibility", symbol: "eye", value: unit.formatDistance(point.visibility), caption: visibilityCaption(point.visibility))

                StatTile(title: "Rain, next 24h", symbol: "drop", value: unit.formatPrecipitation(rainNext24h), caption: nextRainCaption)

                if forecast.changeSinceYesterday(at: moment) != nil {
                    StatTile(title: "Pressure", symbol: "gauge.with.dots.needle.50percent", value: "\(Int(point.pressure.rounded())) hPa", caption: pressureCaption(point))
                }
            }
        }
    }

    private var rainNext24h: Double {
        forecast.hours(from: moment, count: 24).map(\.precipitation).reduce(0, +)
    }

    private var nextRainCaption: String {
        let ahead = forecast.hourly.filter { $0.time > moment && $0.precipitation >= 0.2 }
        guard let next = ahead.first else { return "None expected in the next week." }
        let tz = forecast.timeZone
        if LocalTime.isSameDay(next.time, moment, in: tz) {
            return "Next around \(LocalTime.hour(next.time, in: tz))."
        }
        return "Next on \(LocalTime.weekday(next.time, in: tz)) around \(LocalTime.hour(next.time, in: tz))."
    }

    private func feelsCaption(_ point: HourPoint) -> String {
        let difference = point.apparentTemperature - point.temperature
        if difference <= -2 {
            return point.windSpeed > 15 ? "Wind makes it feel colder." : "Feels colder than it is."
        }
        if difference >= 2 {
            return point.humidity > 60 ? "Humidity makes it feel warmer." : "Feels warmer than it is."
        }
        return "Close to the actual temperature."
    }

    private func dewCaption(_ dew: Double) -> String {
        switch dew {
        case ..<10: "Dry and comfortable."
        case ..<16: "Comfortable."
        case ..<20: "A little sticky."
        default: "Muggy."
        }
    }

    private func uvLabel(_ uv: Double) -> String {
        switch uv {
        case ..<3: "Low for the rest of the day."
        case ..<6: "Moderate. Shade at midday."
        case ..<8: "High. Sunscreen recommended."
        case ..<11: "Very high. Limit midday sun."
        default: "Extreme. Avoid the midday sun."
        }
    }

    private func visibilityCaption(_ metres: Double) -> String {
        switch metres {
        case ..<1000: "Fog. Take care on the roads."
        case ..<5000: "Hazy."
        case ..<10000: "Fairly clear."
        default: "Perfectly clear."
        }
    }

    private func pressureCaption(_ point: HourPoint) -> String {
        let earlier = forecast.conditions(at: moment.addingTimeInterval(-3 * 3600)).pressure
        let change = point.pressure - earlier
        if change > 1 {
            return "Rising. Settling weather."
        }
        if change < -1 {
            return "Falling. Change on the way."
        }
        return "Steady."
    }
}

struct StatTile<Accessory: View>: View {
    var title: String
    var symbol: String
    var value: String
    var caption: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title.uppercased(), systemImage: symbol)
                .font(.allo(11, .medium, relativeTo: .caption2))
                .kerning(0.7)
                .opacity(0.65)
                .lineLimit(1)
            HStack(alignment: .center) {
                Text(value)
                    .font(.allo(30, .regular, relativeTo: .title))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                accessory
            }
            Spacer(minLength: 0)
            Text(caption)
                .font(.allo(13, .medium, relativeTo: .footnote))
                .opacity(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }
}

extension StatTile where Accessory == EmptyView {
    init(title: String, symbol: String, value: String, caption: String) {
        self.init(title: title, symbol: symbol, value: value, caption: caption) { EmptyView() }
    }
}

struct WindDial: View {
    var direction: Double

    var body: some View {
        ZStack {
            Circle().strokeBorder(.primary.opacity(0.25), lineWidth: 1)
            ForEach(0 ..< 4) { index in
                Capsule()
                    .fill(.primary.opacity(0.4))
                    .frame(width: 1.5, height: 5)
                    .offset(y: -16)
                    .rotationEffect(.degrees(Double(index) * 90))
            }
            // Wind direction is where it comes from, so the arrow points the way it blows.
            Image(systemName: "location.north.fill")
                .font(.system(size: 13))
                .rotationEffect(.degrees(direction + 180))
        }
        .frame(width: 40, height: 40)
    }
}

struct UVBar: View {
    var value: Double

    var body: some View {
        let colors: [Color] = [Color(hex: 0x6CD97E), Color(hex: 0xF5D04C), Color(hex: 0xFF9B3D), Color(hex: 0xF0504A), Color(hex: 0xA85BE3)]
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                Circle()
                    .fill(.white)
                    .overlay(Circle().strokeBorder(.black.opacity(0.3), lineWidth: 1))
                    .frame(width: 9, height: 9)
                    .offset(x: CGFloat(min(value, 11) / 11) * (proxy.size.width - 9))
            }
        }
        .frame(width: 56, height: 9)
    }
}

/// Sunrise to sunset as an arc, with the sun where it is right now.
struct SunTile: View {
    var city: City
    var day: DayPoint?
    var moment: Date

    var body: some View {
        let tz = city.timeZone
        let rise = day?.sunrise
        let set = day?.sunset
        let progress: Double? = {
            guard let rise, let set, set > rise else { return nil }
            return moment.timeIntervalSince(rise) / set.timeIntervalSince(rise)
        }()

        VStack(alignment: .leading, spacing: 10) {
            Label("SUN", systemImage: "sun.horizon")
                .font(.allo(11, .medium, relativeTo: .caption2))
                .kerning(0.7)
                .opacity(0.65)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Sunrise").font(.allo(12, .medium)).opacity(0.7)
                    Text(rise.map { LocalTime.time($0, in: tz) } ?? "–").font(.allo(22, .regular)).monospacedDigit()
                }
                Spacer()
                SunArc(progress: progress)
                    .frame(width: 150, height: 64)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Sunset").font(.allo(12, .medium)).opacity(0.7)
                    Text(set.map { LocalTime.time($0, in: tz) } ?? "–").font(.allo(22, .regular)).monospacedDigit()
                }
            }
            Text(daylightCaption(rise: rise, set: set))
                .font(.allo(13, .medium, relativeTo: .footnote))
                .opacity(0.8)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }

    private func daylightCaption(rise: Date?, set: Date?) -> String {
        guard let rise, let set else { return "The sun stays on one side of the horizon today." }
        let minutes = Int(set.timeIntervalSince(rise) / 60)
        let base = "\(minutes / 60) h \(minutes % 60) min of daylight"
        if moment < rise {
            return base + "."
        }
        if moment > set {
            return base + ". The sun has set."
        }
        let left = Int(set.timeIntervalSince(moment) / 60)
        return base + ", \(left / 60) h \(left % 60) min left."
    }
}

struct SunArc: View {
    var progress: Double?

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height - 4)
            let radius = min(size.width / 2 - 6, size.height - 10)
            func arc(from: Double, to: Double) -> Path {
                var path = Path()
                let steps = 48
                for step in 0 ... steps {
                    let angle = from + (to - from) * Double(step) / Double(steps)
                    let point = CGPoint(x: center.x + CGFloat(cos(angle)) * radius, y: center.y - CGFloat(sin(angle)) * radius)
                    if step == 0 {
                        path.move(to: point)
                    } else {
                        path.addLine(to: point)
                    }
                }
                return path
            }
            context.stroke(arc(from: .pi, to: 0), with: .color(.primary.opacity(0.35)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 4]))
            context.fill(Path(CGRect(x: 0, y: center.y, width: size.width, height: 1)), with: .color(.primary.opacity(0.35)))
            guard let progress, progress >= 0, progress <= 1 else { return }
            let angle = Double.pi * (1 - progress)
            context.stroke(arc(from: .pi, to: angle), with: .color(Color(hex: 0xFFC65C)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            let sun = CGPoint(x: center.x + CGFloat(cos(angle)) * radius, y: center.y - CGFloat(sin(angle)) * radius)
            context.fill(Path(ellipseIn: CGRect(x: sun.x - 7, y: sun.y - 7, width: 14, height: 14)), with: .color(Color(hex: 0xFFD978)))
        }
    }
}
