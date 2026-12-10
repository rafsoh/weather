// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

struct ForecastView: View {
    @State private var model: WeatherViewModel

    init(viewModel: WeatherViewModel) {
        _model = State(initialValue: viewModel)
    }

    var body: some View {
        ZStack {
            background
            Group {
                if model.snapshot == nil && model.errorMessage == nil {
                    ProgressView()
                        .controlSize(.large)
                        .tint(.white)
                        .accessibilityLabel("Loading forecast")
                } else if let errorMessage = model.errorMessage, model.snapshot == nil {
                    errorContent(errorMessage)
                } else {
                    forecastContent
                }
            }
        }
        .preferredColorScheme(.dark)
        .task {
            await model.load()
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [ForecastPalette.top, ForecastPalette.bottom],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var forecastContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                currentConditions
                if !model.hourly.isEmpty {
                    hourlyRow
                }
                footer
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 32)
            .frame(maxWidth: 520, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.cityName)
                .font(.largeTitle.weight(.semibold))
                .accessibilityIdentifier("forecast.city")
            if model.showsSampleNotice {
                Text(WeatherViewModel.sampleBadge)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.16), in: Capsule())
                    .accessibilityIdentifier("forecast.sampleBadge")
            }
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .contain)
    }

    private var currentConditions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.temperatureText)
                .font(.system(size: 84, weight: .thin))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityLabel(model.temperatureAccessibilityLabel)
                .accessibilityIdentifier("forecast.temperature")
            Label(model.conditionLabel, systemImage: model.conditionSymbolName)
                .font(.title3.weight(.medium))
                .accessibilityIdentifier("forecast.condition")
        }
        .foregroundStyle(.white)
    }

    private var hourlyRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hourly")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(model.hourly) { hour in
                        VStack(spacing: 8) {
                            Text(hour.timeText)
                                .font(.caption.weight(.medium))
                            Image(systemName: hour.symbolName)
                                .font(.body)
                                .accessibilityHidden(true)
                            Text(hour.temperatureText)
                                .font(.callout.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(minWidth: 68)
                        .padding(.vertical, 12)
                        .padding(.horizontal, 6)
                        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(hour.timeText), \(hour.temperatureText)")
                    }
                }
            }
            .accessibilityIdentifier("forecast.hourly")
        }
        .foregroundStyle(.white)
    }

    private var footer: some View {
        Text(model.showsSampleNotice ? WeatherViewModel.sampleFooter : "Weather data by Open-Meteo.")
            .font(.footnote)
            .foregroundStyle(.white.opacity(0.75))
            .fixedSize(horizontal: false, vertical: true)
    }

    private func errorContent(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.title2)
            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .padding(24)
        .accessibilityIdentifier("forecast.error")
    }
}

private enum ForecastPalette {
    static let top = Color(red: 0.106, green: 0.310, blue: 0.510)
    static let bottom = Color(red: 0.561, green: 0.706, blue: 0.788)
}

#Preview("Sample") {
    ForecastView(viewModel: WeatherViewModel(service: MockWeatherService()))
}
