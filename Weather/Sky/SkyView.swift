// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import SwiftUI

/// A live, animated sky for one city. The shader runs every frame through a TimelineView.
struct SkyView: View {
    var state: SkyState
    /// Pauses the animation, for example while the band is scrolled away or Reduce Motion is on.
    var isAnimating: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// UI tests pass `-pauseSky 1` so the app goes idle between taps.
    private static let pausedForTests = UserDefaults.standard.bool(forKey: "pauseSky")

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !isAnimating || reduceMotion || Self.pausedForTests)) { context in
            let time: Float = reduceMotion ? 0 : Float(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600))
            let sky = state
            Rectangle()
                .fill(.black)
                .visualEffect { content, proxy in
                    content.colorEffect(SkyView.shader(for: sky, size: proxy.size, time: time))
                }
        }
        .accessibilityHidden(true)
    }

    nonisolated static func shader(for state: SkyState, size: CGSize, time: Float) -> Shader {
        ShaderLibrary.horizonSky(
            .float2(size),
            .float(time),
            .float3(state.zenith.x, state.zenith.y, state.zenith.z),
            .float3(state.horizon.x, state.horizon.y, state.horizon.z),
            .float4(state.glow.x, state.glow.y, state.glow.z, state.glow.w),
            .float4(state.sun.x, state.sun.y, state.sun.z, state.sun.w),
            .float4(state.moon.x, state.moon.y, state.moon.z, state.moon.w),
            .float4(state.weather.x, state.weather.y, state.weather.z, state.weather.w),
            .float4(state.extra.x, state.extra.y, state.extra.z, state.extra.w),
            .float3(state.cloudLit.x, state.cloudLit.y, state.cloudLit.z),
            .float3(state.cloudShade.x, state.cloudShade.y, state.cloudShade.z)
        )
    }
}
