// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

import Foundation
import simd

/// Everything the sky shader needs to paint one city at one moment.
/// Built on the CPU from the forecast and the sun's position, so the shader only draws.
struct SkyState: Equatable {
    var zenith: SIMD3<Float>
    var horizon: SIMD3<Float>
    /// Glow color around the sun, and its strength in the alpha.
    var glow: SIMD4<Float>
    /// Sun x and y in band coordinates (y below 1 is above the horizon), disc strength, star visibility.
    var sun: SIMD4<Float>
    /// Moon x, y, phase, visibility.
    var moon: SIMD4<Float>
    /// Cloud cover, rain, snow, fog. Each 0...1.
    var weather: SIMD4<Float>
    /// Thunder, wind slant, seed, daylight.
    var extra: SIMD4<Float>
    var cloudLit: SIMD3<Float>
    var cloudShade: SIMD3<Float>

    /// True when white text reads better than dark text over the middle of this sky.
    var prefersLightText: Bool {
        prefersLightText(atY: 0.45)
    }

    /// Picks white or dark ink by contrast against the sky behind text sitting at `y`
    /// (0 is the top of the band, 1 the horizon). Leans slightly toward white, which carries a soft shadow.
    func prefersLightText(atY y: Float, x: Float = 0.3) -> Bool {
        let background = SkyState.relativeLuminance(estimatedColor(atY: y, x: x))
        let whiteContrast = 1.05 / (background + 0.05)
        let darkContrast = (background + 0.05) / (SkyState.darkInkLuminance + 0.05)
        return whiteContrast >= darkContrast * 0.85
    }

    /// A CPU estimate of the color the shader paints at a point, without the moving detail.
    func estimatedColor(atY y: Float, x: Float = 0.3) -> SIMD3<Float> {
        let cloud = weather.x, rain = weather.y, snow = weather.z, fog = weather.w
        var color = zenith + (horizon - zenith) * pow(min(max(y, 0), 1), 1.7)

        let dx = x - sun.x
        let dy = (y - sun.y) * 0.5
        let distance = (dx * dx + dy * dy).squareRoot()
        let glowAmount = glow.w * (0.55 * exp(-distance * 2.4) + 0.45 * exp(-distance * 9))
        let horizonBand = exp(-(1 - y) * 3.2) * exp(-abs(x - sun.x) * 1.4) * glow.w * 0.65
        color += SIMD3(glow.x, glow.y, glow.z) * (glowAmount + horizonBand) * (1 - cloud * 0.55)

        let coverage = SkyState.smooth(0.1, 0.9, cloud) * 0.85
        let cloudColor = cloudShade + (cloudLit - cloudShade) * 0.55
        color += (cloudColor - color) * coverage

        let fogColor = horizon + (cloudLit * 0.92 - horizon) * 0.55
        color += (fogColor - color) * min(0.94, fog * (0.3 + 0.7 * y) * 0.85)
        color += (cloudShade * 0.8 + horizon * 0.2 - color) * rain * 0.18
        color += (cloudLit * 0.85 - color) * snow * 0.1 * y
        return simd_clamp(color, SIMD3<Float>(repeating: 0), SIMD3<Float>(repeating: 1))
    }

    private static let darkInkLuminance: Float = relativeLuminance(SIMD3<Float>(11.0 / 255, 27.0 / 255, 46.0 / 255))

    static func relativeLuminance(_ srgb: SIMD3<Float>) -> Float {
        func linear(_ c: Float) -> Float {
            c <= 0.040_45 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(srgb.x) + 0.7152 * linear(srgb.y) + 0.0722 * linear(srgb.z)
    }

    static let placeholder = SkyState.make(
        sunAltitude: 30, solarHour: 13, moonAltitude: -20, moonPhase: 0.3, moonHour: 3,
        cloudCover: 0.1, rain: 0, snow: 0, fog: 0, thunder: 0, wind: 8, seed: 0.3
    )
}

extension SkyState {
    /// The sky over `city` at `date`, using the forecast when there is one.
    static func make(city: City, forecast: Forecast?, at date: Date) -> SkyState {
        let sun = Astronomy.sun(at: date, latitude: city.latitude, longitude: city.longitude)
        let moon = Astronomy.moon(at: date, latitude: city.latitude, longitude: city.longitude)
        let seed = Float(abs(city.latitude * 12.9898 + city.longitude * 78.233).truncatingRemainder(dividingBy: 1))

        var cloud = 0.15, rain = 0.0, snow = 0.0, fog = 0.0, thunder = 0.0, wind = 8.0
        if let point = forecast?.conditions(at: date) {
            let condition = point.condition
            cloud = point.cloudCover / 100
            let intensity = min(1, log2(1 + point.precipitation * 1.6) / 3.2)
            let showing = condition.isPrecipitation || point.precipitation > 0.15
            if showing {
                let amount = max(intensity, condition == .drizzle ? 0.22 : 0.35)
                let snowShare = condition.isSnow ? 1.0 : (point.precipitation > 0 ? min(1, point.snowfall * 0.7 / max(point.precipitation, 0.01)) : 0)
                snow = amount * snowShare
                rain = amount * (1 - snowShare)
                if condition == .heavyRain {
                    rain = max(rain, 0.85)
                }
                if condition == .heavySnow {
                    snow = max(snow, 0.85)
                }
                cloud = max(cloud, 0.8)
            }
            if condition == .thunderstorm {
                thunder = 1
                rain = max(rain, 0.7)
            }
            if condition == .fog {
                fog = 0.85
            }
            let visibilityFog = 1 - min(1, max(0, (point.visibility - 400) / 9000))
            fog = max(fog, visibilityFog * 0.8)
            wind = point.windSpeed
        }

        return make(
            sunAltitude: sun.altitude, solarHour: 12 + sun.hourAngle / 15,
            moonAltitude: moon.altitude, moonPhase: Astronomy.moonPhase(at: date), moonHour: 12 + moon.hourAngle / 15,
            cloudCover: cloud, rain: rain, snow: snow, fog: fog, thunder: thunder, wind: wind, seed: seed
        )
    }

    static func make(
        sunAltitude: Double, solarHour: Double,
        moonAltitude: Double, moonPhase: Double, moonHour: Double,
        cloudCover: Double, rain: Double, snow: Double, fog: Double, thunder: Double, wind: Double, seed: Float
    ) -> SkyState {
        let alt = Float(sunAltitude)
        let cloud = Float(min(max(cloudCover, 0), 1))
        let rainF = Float(rain), snowF = Float(snow), fogF = Float(fog), thunderF = Float(thunder)
        let daylight = smooth(-8, 10, alt)

        var key = SkyPalette.sample(altitude: alt)

        // Heavy cloud flattens the sky toward a grey that still follows the time of day.
        let overcast = min(1, smooth(0.55, 1.0, cloud) * 0.85 + rainF * 0.35 + snowF * 0.25 + thunderF * 0.2)
        let greyZenith = mix(SIMD3<Float>(0.030, 0.034, 0.046), SIMD3<Float>(0.47, 0.52, 0.59), daylight)
        let greyHorizon = mix(SIMD3<Float>(0.065, 0.070, 0.088), SIMD3<Float>(0.69, 0.72, 0.76), daylight)
        key.zenith = mix(key.zenith, greyZenith * (1 - thunderF * 0.35), overcast)
        key.horizon = mix(key.horizon, greyHorizon * (1 - thunderF * 0.3), overcast * 0.92)
        key.glow.w *= 1 - overcast * 0.75

        // Clouds pick up the sun's color when it is low, and go blue-grey at night.
        let twilight = 1 - min(1, abs(alt) / 12)
        var lit = mix(SIMD3<Float>(0.13, 0.15, 0.21), SIMD3<Float>(1.0, 0.985, 0.965), daylight)
        lit = mix(lit, SIMD3<Float>(key.glow.x, key.glow.y, key.glow.z) * 0.95 + 0.05, twilight * 0.65 * (1 - thunderF * 0.8))
        let darkening = max(0.18, 0.62 - rainF * 0.22 - thunderF * 0.18 - cloud * 0.08)
        let shade = mix(lit * darkening, key.zenith * 0.6, 0.25)

        let starVisibility = smooth(-5, -13, alt) * (1 - cloud * 0.92)
        let sunX = Float(0.5 + (solarHour - 12) / 15)
        let sunY = skyHeight(alt)
        let moonX = Float(0.5 + ((moonHour + 24).truncatingRemainder(dividingBy: 24) - 12) / 15)
        let moonY = skyHeight(Float(moonAltitude))
        let moonVisibility = smooth(-1, 4, Float(moonAltitude)) * (1 - daylight * 0.75) * (1 - cloud * 0.85)

        // A bright moon lifts the night sky toward a deep blue.
        let moonlight = moonVisibility * Float(sin(moonPhase * .pi)) * (1 - daylight)
        key.zenith += SIMD3<Float>(0.010, 0.022, 0.050) * moonlight
        key.horizon += SIMD3<Float>(0.020, 0.032, 0.060) * moonlight
        let slant = Float(min(max(wind / 60, 0), 1)) * (seed > 0.5 ? 1 : -1) * 0.35

        return SkyState(
            zenith: key.zenith,
            horizon: key.horizon,
            glow: key.glow,
            sun: SIMD4(sunX, sunY, smooth(-1.5, 1, alt) * (1 - cloud * 0.9), starVisibility),
            moon: SIMD4(moonX, moonY, Float(moonPhase), moonVisibility),
            weather: SIMD4(cloud, rainF, snowF, fogF),
            extra: SIMD4(thunderF, slant, seed, daylight),
            cloudLit: lit,
            cloudShade: shade
        )
    }

    /// Where a body at `altitude` sits in a band: 1 is the horizon at the bottom edge, 0 the top.
    /// Compressed so the high sun still sits inside short bands.
    static func skyHeight(_ altitude: Float) -> Float {
        if altitude <= 0 {
            return 1 - altitude / 25
        }
        return 1 - 0.82 * pow(min(altitude, 90) / 90, 0.55)
    }

    static func smooth(_ edge0: Float, _ edge1: Float, _ x: Float) -> Float {
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }

    private static func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
        a + (b - a) * t
    }
}

/// Hand-tuned sky colors keyed to the sun's altitude, from deep night to high noon.
enum SkyPalette {
    struct Key {
        var altitude: Float
        var zenith: SIMD3<Float>
        var horizon: SIMD3<Float>
        var glow: SIMD4<Float>
    }

    static let keys: [Key] = [
        Key(altitude: -90, zenith: SIMD3(0.010, 0.017, 0.045), horizon: SIMD3(0.030, 0.050, 0.105), glow: SIMD4(0.10, 0.12, 0.25, 0.00)),
        Key(altitude: -18, zenith: SIMD3(0.014, 0.024, 0.068), horizon: SIMD3(0.055, 0.082, 0.170), glow: SIMD4(0.20, 0.18, 0.40, 0.12)),
        Key(altitude: -11, zenith: SIMD3(0.030, 0.050, 0.150), horizon: SIMD3(0.230, 0.190, 0.380), glow: SIMD4(0.55, 0.32, 0.55, 0.30)),
        Key(altitude: -5, zenith: SIMD3(0.075, 0.130, 0.320), horizon: SIMD3(0.800, 0.430, 0.380), glow: SIMD4(1.00, 0.48, 0.32, 0.55)),
        Key(altitude: 0, zenith: SIMD3(0.150, 0.270, 0.520), horizon: SIMD3(0.990, 0.600, 0.390), glow: SIMD4(1.00, 0.60, 0.32, 0.75)),
        Key(altitude: 5, zenith: SIMD3(0.200, 0.400, 0.720), horizon: SIMD3(0.960, 0.780, 0.600), glow: SIMD4(1.00, 0.80, 0.55, 0.55)),
        Key(altitude: 14, zenith: SIMD3(0.160, 0.420, 0.810), horizon: SIMD3(0.640, 0.800, 0.930), glow: SIMD4(1.00, 0.95, 0.85, 0.35)),
        Key(altitude: 40, zenith: SIMD3(0.090, 0.380, 0.840), horizon: SIMD3(0.560, 0.780, 0.960), glow: SIMD4(1.00, 0.98, 0.93, 0.28)),
        Key(altitude: 90, zenith: SIMD3(0.070, 0.350, 0.830), horizon: SIMD3(0.540, 0.770, 0.960), glow: SIMD4(1.00, 0.99, 0.95, 0.25)),
    ]

    static func sample(altitude: Float) -> Key {
        let a = min(max(altitude, -90), 90)
        for index in 1 ..< keys.count where a <= keys[index].altitude {
            let lower = keys[index - 1]
            let upper = keys[index]
            var t = (a - lower.altitude) / (upper.altitude - lower.altitude)
            t = t * t * (3 - 2 * t)
            return Key(
                altitude: a,
                zenith: lower.zenith + (upper.zenith - lower.zenith) * t,
                horizon: lower.horizon + (upper.horizon - lower.horizon) * t,
                glow: lower.glow + (upper.glow - lower.glow) * t
            )
        }
        return keys[keys.count - 1]
    }
}
