// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// One city as a slice of its own sky. Open, it shows the full reading; closed, a single calm line.
struct BandView: View {
    var city: City
    var forecast: Forecast?
    var moment: Date
    var unit: TemperatureUnit
    var isExpanded: Bool
    var height: CGFloat
    var topInset: CGFloat
    var bottomInset: CGFloat
    var isLoading: Bool
    var namespace: Namespace.ID

    var body: some View {
        let sky = SkyState.make(city: city, forecast: forecast, at: moment)
        let lightText = sky.prefersLightText(atY: isExpanded ? 0.32 : 0.5)
        let ink = lightText ? Color.nightInk : Color.dayInk

        ZStack(alignment: .topLeading) {
            SkyView(state: sky)

            Group {
                if isExpanded {
                    expanded
                        .transition(.opacity.combined(with: .offset(y: 10)))
                } else {
                    collapsed
                        .transition(.opacity)
                }
            }
            .padding(.top, topInset)
            .padding(.bottom, bottomInset)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: height)
        .clipped()
        .foregroundStyle(ink)
        .shadow(color: lightText ? .black.opacity(0.22) : .white.opacity(0.12), radius: lightText ? 10 : 6, y: lightText ? 1 : 0)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var point: HourPoint? {
        forecast?.conditions(at: moment)
    }

    private var temperatureText: String {
        point.map { unit.format($0.temperature) } ?? "–"
    }

    private var localTime: String {
        LocalTime.time(moment, in: city.timeZone)
    }

    // MARK: Open

    private var expanded: some View {
        let big = min(max(height * 0.3, 84), 168)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    if city.isCurrentLocation {
                        Image(systemName: "location.fill").font(.system(size: 12, weight: .semibold))
                    }
                    Text(city.name)
                        .font(.allo(19, .medium, relativeTo: .headline))
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .opacity(0.6)
                }
                Spacer(minLength: 12)
                VStack(alignment: .trailing, spacing: 2) {
                    Text(localTime)
                        .font(.allo(15, .medium, relativeTo: .subheadline))
                        .monospacedDigit()
                    Text(LocalTime.offsetLabel(for: city.timeZone, at: moment))
                        .font(.allo(12, .medium, relativeTo: .caption))
                        .opacity(0.7)
                }
            }
            .padding(.top, 14)

            Text(temperatureText)
                .font(.alloDisplay(big, .light))
                .kerning(-big * 0.03)
                .monospacedDigit()
                .contentTransition(.numericText(value: point?.temperature ?? 0))
                .matchedGeometryEffect(id: "temperature-\(city.id)", in: namespace, properties: .position)
                .padding(.top, big * 0.06)
                .frame(height: big * 1.02, alignment: .top)

            if let forecast {
                Text(Summary.line(for: forecast, at: moment, unit: unit))
                    .font(.allo(21, .regular, relativeTo: .title3))
                    .lineLimit(2)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 320, alignment: .leading)
                    .padding(.top, 8)

                if let day = forecast.day(containing: moment) {
                    Text("H \(unit.format(day.high))   L \(unit.format(day.low))")
                        .font(.allo(15, .medium, relativeTo: .subheadline))
                        .opacity(0.8)
                        .padding(.top, 10)
                }

                Spacer(minLength: 0)

                if height > 440 {
                    HourStrip(forecast: forecast, start: moment, unit: unit, count: 7)
                        .padding(.bottom, 18)
                }
            } else {
                Text(isLoading ? "Reading the sky…" : "No forecast yet. Pull to retry.")
                    .font(.allo(19, .regular))
                    .opacity(0.8)
                    .padding(.top, 8)
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Closed

    private var collapsed: some View {
        let roomy = height >= 112
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if city.isCurrentLocation {
                        Image(systemName: "location.fill").font(.system(size: 11, weight: .semibold))
                    }
                    Text(city.name)
                        .font(.allo(20, .medium, relativeTo: .headline))
                        .lineLimit(1)
                }
                Text(collapsedCaption)
                    .font(.allo(13, .medium, relativeTo: .caption))
                    .opacity(0.78)
                    .lineLimit(1)
                if roomy, let forecast {
                    Text(Summary.line(for: forecast, at: moment, unit: unit))
                        .font(.allo(14, .regular, relativeTo: .footnote))
                        .opacity(0.85)
                        .lineLimit(1)
                        .padding(.top, 2)
                }
            }
            Spacer(minLength: 8)
            Text(temperatureText)
                .font(.alloDisplay(min(46, height * 0.48), .regular))
                .monospacedDigit()
                .contentTransition(.numericText(value: point?.temperature ?? 0))
                .matchedGeometryEffect(id: "temperature-\(city.id)", in: namespace, properties: .position)
        }
        .frame(maxHeight: .infinity)
    }

    private var collapsedCaption: String {
        var parts = [localTime]
        if let point {
            parts.append(point.condition.label)
        } else {
            parts.append(Summary.period(for: moment, city: city))
        }
        return parts.joined(separator: " · ")
    }

    private var accessibilityText: String {
        var text = "\(city.name), \(localTime), \(temperatureText)"
        if let forecast {
            text += ", " + Summary.line(for: forecast, at: moment, unit: unit)
        }
        return text
    }
}

/// The next few hours in a row, used inside an open band.
struct HourStrip: View {
    var forecast: Forecast
    var start: Date
    var unit: TemperatureUnit
    var count: Int

    var body: some View {
        let hours = Array(forecast.hours(from: start, count: count + 1).dropFirst().prefix(count))
        HStack(spacing: 0) {
            ForEach(hours, id: \.time) { hour in
                VStack(spacing: 7) {
                    Text(LocalTime.hour(hour.time, in: forecast.timeZone))
                        .font(.allo(12, .medium, relativeTo: .caption))
                        .opacity(0.75)
                    Image(systemName: hour.condition.symbol(isDay: hour.isDay))
                        .symbolRenderingMode(.hierarchical)
                        .font(.system(size: 15))
                        .frame(height: 18)
                    Text(unit.format(hour.temperature))
                        .font(.allo(15, .medium, relativeTo: .subheadline))
                        .monospacedDigit()
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
