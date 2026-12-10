// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

@main
struct WeatherApp: App {
    @State private var store = CityStore.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HorizonView()
                .environment(store)
                .preferredColorScheme(.dark)
                .task { await start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        Task { await start() }
                    }
                }
        }
    }

    private func start() async {
        if store.usesCurrentLocation {
            LocationProvider.shared.request()
        }
        await store.refreshAll()
    }
}
