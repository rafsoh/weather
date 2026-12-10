// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

@main
struct WeatherApp: App {
    var body: some Scene {
        WindowGroup {
            ForecastView(viewModel: WeatherViewModel(service: MockWeatherService()))
        }
    }
}
