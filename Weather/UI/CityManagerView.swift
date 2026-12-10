// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UIKit

/// Add, remove and reorder cities, and choose units.
struct CityManagerView: View {
    @Environment(CityStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var query = ""
    @State private var results: [City] = []
    @State private var searching = false
    @State private var searchFailed = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section {
                        Toggle(isOn: $store.usesCurrentLocation) {
                            Label("Current location", systemImage: "location.fill")
                        }
                        if store.usesCurrentLocation, LocationProvider.shared.isDenied {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Location access is off for Horizon. Turn it on in Settings to see the sky where you are.")
                                    .font(.allo(13, .medium, relativeTo: .footnote))
                                    .foregroundStyle(.secondary)
                                Button("Open Settings") {
                                    if let url = URL(string: UIApplication.openSettingsURLString) {
                                        openURL(url)
                                    }
                                }
                                .font(.allo(15, .semibold))
                            }
                        } else if LocationProvider.shared.isLocating {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Finding you…").foregroundStyle(.secondary)
                            }
                        }
                    }

                    Section("Cities") {
                        if store.cities.isEmpty {
                            Text("Search above to add your first city.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(store.cities) { city in
                            CityRow(city: city, forecast: store.forecasts[city.id], unit: store.unit)
                                .moveDisabled(city.isCurrentLocation)
                                .deleteDisabled(city.isCurrentLocation)
                        }
                        .onMove { source, destination in
                            store.move(fromOffsets: source, toOffset: max(destination, store.cities.first?.isCurrentLocation == true ? 1 : 0))
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                store.remove(store.cities[index].id)
                            }
                        }
                    }

                    Section("Units") {
                        Picker("Temperature", selection: $store.unit) {
                            ForEach(TemperatureUnit.allCases) { unit in
                                Text(unit.title).tag(unit)
                            }
                        }
                    }

                    Section {
                        Text("Forecasts from Open-Meteo.com, under CC BY 4.0. Horizon is free and open source.")
                            .font(.allo(13, .medium, relativeTo: .footnote))
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        if searching, results.isEmpty {
                            HStack { ProgressView()
                                Text("Searching…").foregroundStyle(.secondary)
                            }
                        } else if searchFailed {
                            Text("Couldn't reach the search service. Check your connection.")
                                .foregroundStyle(.secondary)
                        } else if results.isEmpty {
                            Text("No places found.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(results) { result in
                            let saved = store.cities.contains { $0.isNear(result) }
                            Button {
                                store.add(result)
                                query = ""
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(result.name).font(.allo(17, .medium))
                                        Text(result.region).font(.allo(13, .medium)).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: saved ? "checkmark" : "plus.circle.fill")
                                        .foregroundStyle(saved ? Color.secondary : Color.accentColor)
                                }
                            }
                            .disabled(saved)
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
            .font(.allo(17, .regular))
            .navigationTitle("Cities")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Add a city or place")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: query) { await search() }
        }
    }

    private func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard text.count >= 2 else {
            results = []
            searchFailed = false
            return
        }
        searching = true
        try? await Task.sleep(for: .milliseconds(280))
        guard !Task.isCancelled else { return }
        do {
            let found = try await WeatherService.search(text)
            guard !Task.isCancelled else { return }
            results = found
            searchFailed = false
        } catch {
            if !Task.isCancelled {
                searchFailed = true
            }
        }
        searching = false
    }
}

private struct CityRow: View {
    var city: City
    var forecast: Forecast?
    var unit: TemperatureUnit

    var body: some View {
        let now = Date()
        HStack(spacing: 12) {
            SkyView(state: SkyState.make(city: city, forecast: forecast, at: now), isAnimating: false)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    if city.isCurrentLocation {
                        Image(systemName: "location.fill").font(.system(size: 11))
                    }
                    Text(city.name).font(.allo(17, .medium))
                }
                Text("\(LocalTime.time(now, in: city.timeZone)) · \(city.region)")
                    .font(.allo(13, .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if let forecast {
                Text(unit.format(forecast.conditions(at: now).temperature))
                    .font(.allo(22, .regular))
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 2)
    }
}
