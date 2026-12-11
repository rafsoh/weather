// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI
import UIKit

/// The home screen. Every saved city is a band of its own sky, stacked like a landscape.
struct HorizonView: View {
    @Environment(CityStore.self) private var store

    @State private var selectedID: UUID?
    @State private var offsetHours: Double = 0
    @State private var detailCity: City?
    @State private var showingManager = false
    @State private var appliedDemo = false
    @AppStorage("dismissedAddCityHint") private var dismissedAddHint = false
    @Namespace private var zoom

    private let barHeight: CGFloat = 60

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { _ in
            let moment = store.now().addingTimeInterval(offsetHours * 3600)
            GeometryReader { proxy in
                let safe = proxy.safeAreaInsets
                ZStack(alignment: .bottom) {
                    if store.cities.isEmpty {
                        EmptySkyView(showingManager: $showingManager)
                    } else if store.cities.count == 1, let city = store.cities.first {
                        CityDetailView(city: city, moment: moment, offsetHours: offsetHours, bottomPadding: barHeight + safe.bottom + (dismissedAddHint ? 24 : 84), topPadding: safe.top, onClose: nil)
                    } else {
                        stack(moment: moment, size: proxy.size, safe: safe)
                    }

                    if !store.cities.isEmpty {
                        VStack(spacing: 10) {
                            if store.cities.count == 1, !dismissedAddHint {
                                addCityHint
                                    .transition(.opacity)
                            }
                            bottomBar
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, max(safe.bottom, 12))
                    }
                }
                .ignoresSafeArea()
            }
        }
        .sheet(isPresented: $showingManager) {
            CityManagerView()
                .environment(store)
                .presentationDetents([.large])
        }
        .fullScreenCover(item: $detailCity) { city in
            CityDetailView(city: city, moment: store.now().addingTimeInterval(offsetHours * 3600), offsetHours: offsetHours, bottomPadding: 40) {
                detailCity = nil
            }
            .environment(store)
            .navigationTransition(.zoom(sourceID: city.id, in: zoom))
        }
        .onAppear(perform: applyDemo)
    }

    // MARK: Bands

    private func stack(moment: Date, size: CGSize, safe: EdgeInsets) -> some View {
        let cities = store.cities
        let selectedIndex = cities.firstIndex { $0.id == selectedID } ?? 0
        let bottomReserve = barHeight + max(safe.bottom, 12) + 12
        let available = size.height + safe.bottom - bottomReserve
        var heights = BandLayout.heights(count: cities.count, selected: selectedIndex, available: available)
        heights[0] += safe.top
        heights[heights.count - 1] += bottomReserve
        let fits = heights.reduce(0, +) <= size.height + safe.top + safe.bottom + 1

        return ScrollView(.vertical) {
            VStack(spacing: 0) {
                ForEach(Array(cities.enumerated()), id: \.element.id) { index, city in
                    BandView(
                        city: city,
                        forecast: store.forecasts[city.id],
                        moment: moment,
                        unit: store.unit,
                        isExpanded: index == selectedIndex,
                        height: heights[index],
                        topInset: index == 0 ? safe.top : 0,
                        bottomInset: index == cities.count - 1 ? bottomReserve : 0,
                        isLoading: store.loading.contains(city.id)
                    )
                    .matchedTransitionSource(id: city.id, in: zoom)
                    .onTapGesture { tap(city, isExpanded: index == selectedIndex) }
                    .contextMenu { menu(for: city, index: index) }
                }
            }
        }
        .scrollDisabled(fits)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .refreshable { await store.refreshAll(force: true) }
        .sensoryFeedback(.selection, trigger: selectedID)
    }

    private func tap(_ city: City, isExpanded: Bool) {
        if isExpanded {
            detailCity = city
        } else {
            withAnimation(.smooth(duration: 0.4)) { selectedID = city.id }
        }
    }

    @ViewBuilder
    private func menu(for city: City, index: Int) -> some View {
        Button("Show forecast", systemImage: "sun.horizon") { detailCity = city }
        if index > 0, !city.isCurrentLocation {
            Button("Move to top", systemImage: "arrow.up.to.line") {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { store.makeFirst(city.id) }
            }
        }
        Button(city.isCurrentLocation ? "Stop using location" : "Remove", systemImage: "trash", role: .destructive) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) { store.remove(city.id) }
        }
    }

    // MARK: Bar

    private var bottomBar: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                TimeScrubber(
                    offsetHours: $offsetHours,
                    now: store.now(),
                    homeCity: store.cities.first,
                    homeForecast: store.cities.first.flatMap { store.forecasts[$0.id] }
                )
                .glassEffect(.regular, in: .capsule)

                // A system glass button: its own glass handles the touch, so the whole circle is tappable.
                Button {
                    showingManager = true
                } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: barHeight - 16, height: barHeight - 16)
                        .contentShape(Circle())
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Cities and settings")
                .accessibilityIdentifier("cities-button")
            }
        }
    }

    /// Shown once someone has a single city: the app is at its best with a few skies side by side.
    private var addCityHint: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    showingManager = true
                } label: {
                    Label("Add another city to compare skies", systemImage: "plus")
                        .font(.allo(15, .semibold, relativeTo: .subheadline))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .accessibilityIdentifier("add-city-hint")
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { dismissedAddHint = true }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .contentShape(Circle())
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("Dismiss")
                .accessibilityIdentifier("dismiss-hint")
            }
        }
    }

    private func applyDemo() {
        guard !appliedDemo, let demo = store.demo else { return }
        appliedDemo = true
        offsetHours = demo.offsetHours
        if store.cities.indices.contains(demo.selected) {
            selectedID = store.cities[demo.selected].id
            if demo.opensDetail {
                detailCity = store.cities[demo.selected]
            }
        }
    }
}

/// The first screen, before any city is saved.
struct EmptySkyView: View {
    @Binding var showingManager: Bool
    @Environment(CityStore.self) private var store
    @Environment(\.openURL) private var openURL
    private var location: LocationProvider {
        LocationProvider.shared
    }

    var body: some View {
        let hour = Double(LocalTime.hourOfDay(Date(), in: .current))
        let sky = SkyState.make(
            sunAltitude: 50 * sin((hour - 6) / 24 * 2 * .pi), solarHour: hour,
            moonAltitude: 30, moonPhase: 0.4, moonHour: hour - 6,
            cloudCover: 0.2, rain: 0, snow: 0, fog: 0, thunder: 0, wind: 6, seed: 0.42
        )
        ZStack {
            SkyView(state: sky).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                Spacer()
                Text("Horizon")
                    .font(.alloDisplay(64, .light))
                    .kerning(-2)
                Text("Every city you care about,\npainted as its own sky.")
                    .font(.allo(21, .regular, relativeTo: .title3))
                    .opacity(0.9)
                Spacer()
                VStack(spacing: 10) {
                    if location.isDenied {
                        Text("Location is off for Horizon. Turn it on in Settings, or search for a city instead.")
                            .font(.allo(15, .medium, relativeTo: .subheadline))
                            .opacity(0.9)
                            .padding(.bottom, 4)
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                openURL(url)
                            }
                        } label: {
                            Label("Open Settings", systemImage: "gear")
                                .font(.allo(17, .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                    } else {
                        Button {
                            store.usesCurrentLocation = true
                            LocationProvider.shared.request()
                        } label: {
                            HStack(spacing: 8) {
                                if location.isLocating {
                                    ProgressView().tint(.white)
                                    Text("Finding you…")
                                } else {
                                    Image(systemName: "location.fill")
                                    Text("Use my location")
                                }
                            }
                            .font(.allo(17, .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(location.isLocating)
                    }
                    Button {
                        showingManager = true
                    } label: {
                        Label("Search for a city", systemImage: "magnifyingglass")
                            .font(.allo(17, .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.glass)
                    Text("Add as many cities as you like. Each one gets its own sky.")
                        .font(.allo(13, .medium, relativeTo: .footnote))
                        .opacity(0.75)
                        .padding(.top, 4)
                }
                .padding(.bottom, 20)
            }
            .padding(.horizontal, 28)
            .foregroundStyle(Color.ink)
        }
    }
}
