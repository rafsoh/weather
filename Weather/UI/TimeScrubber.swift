// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// Moves every city forward in time together, up to two days. The track is painted with the
/// first city's sky for those 48 hours, so night and day are visible before you drag.
struct TimeScrubber: View {
    @Binding var offsetHours: Double
    var now: Date
    var homeCity: City?
    var homeForecast: Forecast?

    static let range: Double = 48

    @State private var dragStart: Double?

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.allo(15, .medium, relativeTo: .subheadline))
                    .contentTransition(.numericText())
                Text(subtitle)
                    .font(.allo(12, .medium, relativeTo: .caption))
                    .opacity(0.7)
                    .monospacedDigit()
            }
            .frame(width: 96, alignment: .leading)
            .onTapGesture(count: 2) { reset() }

            GeometryReader { proxy in
                let width = proxy.size.width
                let x = CGFloat(offsetHours / Self.range) * width
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(trackGradient)
                        .frame(height: 8)
                        .overlay(Capsule().strokeBorder(.white.opacity(0.25), lineWidth: 0.5))
                    ticks(width: width)
                    Circle()
                        .fill(.white)
                        .frame(width: 22, height: 22)
                        .shadow(color: .black.opacity(0.3), radius: 4, y: 1)
                        .offset(x: x - 11)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if dragStart == nil {
                                dragStart = abs(value.startLocation.x - x) < 30 ? offsetHours : Double(value.startLocation.x / width) * Self.range
                            }
                            let delta = Double(value.translation.width / width) * Self.range
                            offsetHours = min(max((dragStart ?? 0) + delta, 0), Self.range)
                        }
                        .onEnded { _ in
                            dragStart = nil
                            if offsetHours < 0.35 {
                                withAnimation(.snappy) { offsetHours = 0 }
                            }
                        }
                )
            }
            .frame(height: 44)
        }
        .padding(.leading, 18)
        .padding(.trailing, 16)
        .frame(height: 60)
        .foregroundStyle(.white)
        .sensoryFeedback(.selection, trigger: Int(offsetHours))
        .accessibilityElement()
        .accessibilityLabel("Time")
        .accessibilityValue(offsetHours < 0.25 ? "Now" : "\(title), \(subtitle)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: offsetHours = min(Self.range, offsetHours.rounded(.down) + 1)
            case .decrement: offsetHours = max(0, offsetHours.rounded(.up) - 1)
            @unknown default: break
            }
        }
    }

    private var moment: Date {
        now.addingTimeInterval(offsetHours * 3600)
    }

    private var title: String {
        if offsetHours < 0.25 {
            return "Now"
        }
        let hours = Int(offsetHours.rounded())
        return "In \(hours) hour\(hours == 1 ? "" : "s")"
    }

    private var subtitle: String {
        let tz = TimeZone.current
        let time = LocalTime.time(moment, in: tz)
        if LocalTime.isSameDay(moment, now, in: tz) {
            return "Today \(time)"
        }
        if LocalTime.isSameDay(moment, now.addingTimeInterval(86400), in: tz) {
            return "Tmrw \(time)"
        }
        return "\(LocalTime.weekday(moment, in: tz)) \(time)"
    }

    private func reset() {
        withAnimation(.snappy) { offsetHours = 0 }
    }

    /// Daylight across the next 48 hours for the first city: warm light by day, a glow at sunrise
    /// and sunset, deep blue at night. Softer than the sky itself so the bar stays calm.
    private var trackGradient: LinearGradient {
        guard let homeCity else {
            return LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.25)], startPoint: .leading, endPoint: .trailing)
        }
        let night = SIMD3<Float>(0.20, 0.25, 0.46)
        let day = SIMD3<Float>(1.0, 0.97, 0.88)
        let dusk = SIMD3<Float>(1.0, 0.58, 0.36)
        let stops = stride(from: 0.0, through: Self.range, by: 1).map { hour -> Gradient.Stop in
            let date = now.addingTimeInterval(hour * 3600)
            let altitude = Float(Astronomy.sun(at: date, latitude: homeCity.latitude, longitude: homeCity.longitude).altitude)
            let daylight = SkyState.smooth(-6, 6, altitude)
            let twilight = max(0, 1 - abs(altitude) / 7)
            var rgb = night + (day - night) * daylight
            rgb += (dusk - rgb) * twilight * 0.8
            return Gradient.Stop(color: Color(rgb, opacity: Double(0.55 + 0.4 * daylight)), location: hour / Self.range)
        }
        return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
    }

    private func ticks(width: CGFloat) -> some View {
        Canvas { context, size in
            let tz = TimeZone.current
            for hour in stride(from: 0, through: Int(Self.range), by: 1) {
                let date = now.addingTimeInterval(Double(hour) * 3600)
                let local = LocalTime.hourOfDay(date, in: tz)
                guard local == 0, hour > 0 else { continue }
                // A small mark at each midnight, above the track, so days are easy to count.
                let x = CGFloat(Double(hour) / Self.range) * size.width
                let rect = CGRect(x: x - 0.75, y: size.height / 2 - 13, width: 1.5, height: 6)
                context.fill(Path(roundedRect: rect, cornerRadius: 0.75), with: .color(.white.opacity(0.6)))
            }
        }
        .allowsHitTesting(false)
    }
}
