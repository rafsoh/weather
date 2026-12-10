// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// One city in full: its sky behind everything, then the reading, the next two days, ten days and the details.
struct CityDetailView: View {
    var city: City
    var moment: Date
    var offsetHours: Double
    var bottomPadding: CGFloat
    /// Extra room at the top when the view is drawn under the status bar.
    var topPadding: CGFloat = 0
    var onClose: (() -> Void)?

    @Environment(CityStore.self) private var store
    @State private var scrolled: CGFloat = 0

    var body: some View {
        let forecast = store.forecasts[city.id]
        let sky = SkyState.make(city: city, forecast: forecast, at: moment)
        let light = sky.prefersLightText(atY: 0.3)

        ZStack(alignment: .topTrailing) {
            SkyView(state: sky)
                .ignoresSafeArea()
            // A soft scrim rises as the cards scroll up, so they always sit on calm color.
            LinearGradient(colors: [.clear, .black.opacity(light ? 0.35 : 0.12)], startPoint: .top, endPoint: .bottom)
                .opacity(min(1, scrolled / 260))
                .ignoresSafeArea()
                .allowsHitTesting(false)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header(forecast: forecast)
                        .padding(.top, 36 + topPadding)
                        .padding(.bottom, 120)
                        .padding(.horizontal, 10)

                    if let forecast {
                        Card(title: "Next 48 hours", symbol: "clock") {
                            HourlyChart(forecast: forecast, start: moment, unit: store.unit)
                        }
                        Card(title: "10 days", symbol: "calendar") {
                            DailyList(forecast: forecast, moment: moment, unit: store.unit)
                        }
                        StatsGrid(city: city, forecast: forecast, moment: moment, unit: store.unit)
                        Text("Weather data by Open-Meteo.com")
                            .font(.allo(12, .medium, relativeTo: .caption))
                            .opacity(0.6)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, bottomPadding)
            }
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, value in
                scrolled = value
            }
            .refreshable { await store.refresh(city, force: true) }

            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .padding(.trailing, 18)
                .padding(.top, 6)
                .accessibilityLabel("Close")
            }
        }
        .foregroundStyle(light ? Color.nightInk : Color.dayInk)
        .environment(\.colorScheme, light ? .dark : .light)
        .tint(light ? Color.nightInk : Color.dayInk)
    }

    @ViewBuilder
    private func header(forecast: Forecast?) -> some View {
        let point = forecast?.conditions(at: moment)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if city.isCurrentLocation {
                    Image(systemName: "location.fill").font(.system(size: 13, weight: .semibold))
                }
                Text(city.name)
                    .font(.allo(26, .medium, relativeTo: .title2))
            }
            Text("\(LocalTime.day(moment, in: city.timeZone)) · \(LocalTime.time(moment, in: city.timeZone))\(offsetHours >= 0.25 ? "  ·  forecast" : "")")
                .font(.allo(15, .medium, relativeTo: .subheadline))
                .opacity(0.75)
            Text(point.map { store.unit.format($0.temperature) } ?? "–")
                .font(.alloDisplay(132, .light))
                .kerning(-4)
                .monospacedDigit()
                .padding(.top, 4)
                .frame(height: 140, alignment: .top)
            if let forecast {
                Text(Summary.line(for: forecast, at: moment, unit: store.unit))
                    .font(.allo(23, .regular, relativeTo: .title3))
                    .fixedSize(horizontal: false, vertical: true)
                if let day = forecast.day(containing: moment), let point {
                    Text("H \(store.unit.format(day.high))   L \(store.unit.format(day.low))   Feels \(store.unit.format(point.apparentTemperature))")
                        .font(.allo(16, .medium, relativeTo: .subheadline))
                        .opacity(0.8)
                        .padding(.top, 2)
                }
            }
        }
        .shadow(color: .black.opacity(0.15), radius: 10, y: 1)
    }
}

/// A frosted card for one section of the forecast.
struct Card<Content: View>: View {
    var title: String
    var symbol: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title.uppercased(), systemImage: symbol)
                .font(.allo(12, .medium, relativeTo: .caption))
                .kerning(0.8)
                .opacity(0.65)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
        )
    }
}
