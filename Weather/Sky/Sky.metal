// Copyright (C) 2026 Rafael Soh
// SPDX-License-Identifier: GPL-3.0-or-later

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The Horizon sky. One pass paints gradient, sun, moon, stars, clouds, fog, rain, snow and lightning.
// Coordinates: `pos` in points from the top left, `size` in points. y grows downward, the horizon is the bottom edge.

namespace sky {

float hash21(float2 p) {
    p = fract(p * float2(233.34, 851.73));
    p += dot(p, p + 23.45);
    return fract(p.x * p.y);
}

float hash11(float x) {
    return fract(sin(x * 127.1) * 43758.5453);
}

float noise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    float2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(float2 p, int octaves) {
    float value = 0.0;
    float amplitude = 0.5;
    const float2x2 rotate = float2x2(float2(1.6, 1.2), float2(-1.2, 1.6));
    for (int i = 0; i < octaves; i++) {
        value += amplitude * noise(p);
        p = rotate * p;
        amplitude *= 0.5;
    }
    return value;
}

// Thin falling streaks for one depth layer of rain. Returns brightness 0...1.
float rainLayer(float2 pos, float time, float amount, float slant,
                float columnWidth, float speed, float streakLength, float thickness, float layerSeed) {
    float2 q = pos;
    q.x += q.y * slant;
    float column = floor(q.x / columnWidth);
    float r1 = hash11(column * 1.37 + layerSeed);
    float r2 = hash11(column * 7.91 + layerSeed * 3.1);
    float period = streakLength * (2.2 + 5.0 * r2) / max(amount, 0.05);
    float y = q.y - time * speed * (0.8 + 0.4 * r1) + r1 * 977.0;
    float cell = floor(y / period);
    float within = y - cell * period;
    float present = step(hash21(float2(column, cell) + layerSeed), amount * 0.9 + 0.08);
    float head = 1.0 - smoothstep(streakLength * 0.9, streakLength, within);
    float tail = smoothstep(0.0, streakLength, within);
    float alongStreak = head * tail * step(within, streakLength);
    float x = (fract(q.x / columnWidth) - (0.25 + 0.5 * r2)) * columnWidth;
    float across = 1.0 - smoothstep(0.0, thickness, abs(x));
    return present * alongStreak * across * (0.55 + 0.45 * r1);
}

// Soft flakes drifting on one depth layer. Returns coverage 0...1.
float snowLayer(float2 pos, float time, float amount, float cellSize, float speed, float radius, float layerSeed, float wind) {
    float2 q = pos / cellSize;
    q.y -= time * speed / cellSize;
    q.x -= time * wind * speed * 0.5 / cellSize;
    q.x += sin(q.y * 0.9 + time * 0.6 + layerSeed) * 0.35;
    float2 id = floor(q);
    float2 f = fract(q) - 0.5;
    float h = hash21(id + layerSeed);
    if (h > amount * 0.85 + 0.05) { return 0.0; }
    float2 offset = float2(hash21(id + 3.1), hash21(id + 9.7)) - 0.5;
    float d = length(f - offset * 0.6) * cellSize;
    float r = radius * (0.6 + 0.8 * hash21(id + 5.3));
    return 1.0 - smoothstep(r * 0.25, r, d);
}

float3 moonDisc(float2 q, float phase, float3 base) {
    // q is -1...1 across the disc. Light falls on the side the sun is on.
    float k = cos(phase * 2.0 * M_PI_F);
    float rim = sqrt(max(0.0, 1.0 - q.y * q.y));
    float litSide = phase < 0.5
        ? smoothstep(k * rim - 0.06, k * rim + 0.06, q.x)
        : 1.0 - smoothstep(-k * rim - 0.06, -k * rim + 0.06, q.x);
    float maria = fbm(q * 2.6 + 4.0, 3);
    float3 surface = float3(0.93, 0.92, 0.88) * (0.82 + 0.22 * smoothstep(0.35, 0.7, maria));
    return mix(base * 1.15 + 0.012, surface, litSide);
}

} // namespace sky

[[ stitchable ]] half4 horizonSky(float2 pos, half4 color, float2 size, float time,
                                   float3 zenith, float3 horizon, float4 glow,
                                   float4 sun, float4 moon, float4 weather, float4 extra,
                                   float3 cloudLit, float3 cloudShade) {
    float2 uv = pos / size;
    float width = max(size.x, 1.0);
    float2 p = pos / width;                       // width-normalised, so features keep their shape in short bands
    float aspectY = size.y / width;

    float cloud = weather.x;
    float rain = weather.y;
    float snow = weather.z;
    float fog = weather.w;
    float thunder = extra.x;
    float slant = extra.y;
    float seed = extra.z;
    float daylight = extra.w;

    // Gradient. A curved ramp keeps the zenith color high and pools the horizon color near the bottom.
    float t = pow(clamp(uv.y, 0.0, 1.0), 1.7);
    float3 col = mix(zenith, horizon, t);

    // Sun glow, broad and tight, plus a warm band along the horizon under it.
    float2 sunPos = float2(sun.x, sun.y * aspectY);
    float sunDist = length(p - sunPos);
    float glowAmount = glow.w * (0.55 * exp(-sunDist * 2.4) + 0.45 * exp(-sunDist * 9.0));
    float horizonBand = exp(-(1.0 - uv.y) * 3.2) * exp(-abs(p.x - sun.x) * 1.4) * glow.w * 0.65;
    col += glow.rgb * (glowAmount + horizonBand) * (1.0 - cloud * 0.55);

    // Stars and a faint wash of the galaxy.
    float starVisibility = sun.w;
    if (starVisibility > 0.01) {
        float horizonFade = 1.0 - smoothstep(0.55, 1.0, uv.y);
        float stars = 0.0;
        for (int layer = 0; layer < 2; layer++) {
            float cellSize = layer == 0 ? 4.0 : 10.0;
            float threshold = layer == 0 ? 0.962 : 0.975;
            float2 cellPos = pos / cellSize + seed * 91.0 + float(layer) * 17.0;
            float2 id = floor(cellPos);
            float2 f = fract(cellPos) - 0.5;
            float h = sky::hash21(id);
            if (h > threshold) {
                float2 offset = float2(sky::hash21(id + 1.7), sky::hash21(id + 8.3)) - 0.5;
                float d = length(f - offset * 0.6) * cellSize;
                float twinkle = 0.65 + 0.35 * sin(time * (1.2 + h * 3.0) + h * 60.0);
                float radius = layer == 0 ? 0.6 : 1.1;
                float core = 1.0 - smoothstep(0.0, radius, d);
                float bloom = exp(-d * (layer == 0 ? 2.6 : 1.4)) * 0.35;
                stars += (core + bloom) * twinkle * (layer == 0 ? 0.75 : 1.0) * (0.55 + 0.45 * fract(h * 37.0));
            }
        }
        float band = sky::fbm(float2(p.x * 3.0 + p.y * 1.5, p.y * 6.0 - p.x) + seed * 10.0, 4);
        float galaxy = smoothstep(0.42, 0.85, band) * 0.09;
        col += (float3(0.92, 0.95, 1.0) * stars + float3(0.55, 0.6, 0.85) * galaxy) * starVisibility * horizonFade;
    }

    // Moon with phase, a gentle halo and a hint of surface.
    if (moon.w > 0.01) {
        float2 moonPos = float2(moon.x, moon.y * aspectY);
        float moonRadius = min(0.034, aspectY * 0.22);
        float2 q = (p - moonPos) / moonRadius;
        float d = length(q);
        float halo = exp(-max(d - 1.0, 0.0) * 1.1) * 0.09 * (0.3 + 0.7 * sin(moon.z * M_PI_F));
        col += float3(0.75, 0.80, 0.95) * halo * moon.w;
        if (d < 1.05) {
            float3 disc = sky::moonDisc(q, moon.z, col);
            col = mix(col, disc, (1.0 - smoothstep(0.96, 1.04, d)) * moon.w);
        }
    }

    // Sun disc, softened by haze near the horizon.
    if (sun.z > 0.01) {
        float radius = 0.028;
        float disc = 1.0 - smoothstep(radius * 0.85, radius * 1.15, sunDist);
        float3 sunColor = mix(float3(1.0, 0.62, 0.35), float3(1.0, 0.98, 0.92), smoothstep(0.93, 0.68, sun.y));
        col = mix(col, sunColor, disc * sun.z);
        col += sunColor * exp(-sunDist * 26.0) * 0.35 * sun.z;
    }

    // Clouds: two drifting layers of fractal noise, lit from the sun's side.
    if (cloud > 0.02) {
        float drift = time * (0.006 + abs(slant) * 0.02);
        float2 cp = float2(p.x * 2.2 + drift, p.y * 4.2 - drift * 0.15) + seed * 13.0;
        float base = sky::fbm(cp, 5);
        float detail = sky::fbm(cp * 2.7 + float2(-drift * 1.7, 0.0), 4);
        float shape = base * 0.78 + detail * 0.32;
        float threshold = mix(0.78, 0.18, cloud);
        float density = smoothstep(threshold, threshold + 0.22, shape);
        if (cloud > 0.85) {
            density = max(density, smoothstep(0.85, 1.0, cloud) * 0.9);
        }
        float2 toSun = normalize(sunPos - p + 0.0001);
        float lightSample = sky::fbm(cp + toSun * 0.09, 4) * 0.78 + detail * 0.32;
        float lit = clamp(0.55 + (shape - lightSample) * 5.0, 0.0, 1.0);
        lit *= 0.75 + 0.25 * (1.0 - uv.y);
        float3 cloudColor = mix(cloudShade, cloudLit, lit);
        // Silver lining where thin cloud crosses the sun.
        float lining = (1.0 - density) * density * 4.0 * exp(-sunDist * 5.0) * glow.w;
        cloudColor += glow.rgb * lining * 0.6;
        // Clouds thin out toward the horizon so the gradient still reads.
        float opacity = density * (0.96 - 0.25 * smoothstep(0.6, 1.0, uv.y) * (1.0 - cloud));
        col = mix(col, cloudColor, opacity);
    }

    // Lightning lights the whole cloud deck for a moment, now and then.
    if (thunder > 0.01) {
        float period = 5.5;
        float cycle = floor(time / period + seed * 7.0);
        float sinceStrike = (time / period + seed * 7.0 - cycle) * period;
        float strikes = step(0.45, sky::hash11(cycle + 3.0));
        float flash = (exp(-sinceStrike * 9.0) + 0.7 * exp(-abs(sinceStrike - 0.16) * 45.0)) * strikes;
        float spread = 0.6 + 0.4 * sky::fbm(p * 3.0 + cycle, 3);
        col += float3(0.70, 0.74, 0.92) * flash * spread * thunder * 0.85;
    }

    // Fog: slow banks that thicken toward the ground.
    if (fog > 0.01) {
        float2 fp = float2(p.x * 1.4 + time * 0.012, p.y * 5.0) + seed * 5.0;
        float bank = sky::fbm(fp, 4);
        float height = 0.3 + 0.7 * smoothstep(0.05, 1.0, uv.y);
        float amount = fog * height * (0.62 + 0.55 * bank);
        float3 fogColor = mix(horizon, cloudLit * 0.92, 0.55);
        col = mix(col, fogColor, clamp(amount, 0.0, 0.94));
    }

    // Rain: four depths of thin streaks, nearest fastest and brightest, over a cool veil of spray.
    if (rain > 0.01) {
        // Drops catch whatever light there is: daylight, or a faint warm glow from the city at night.
        float3 nightDrop = float3(0.42, 0.44, 0.50) + float3(0.08, 0.05, 0.0);
        float3 dropColor = mix(nightDrop, mix(cloudLit, float3(1.0), 0.4), daylight);
        float r = 0.0;
        r += sky::rainLayer(pos, time, rain,        slant,        11.0, 1150.0, 46.0, 0.95, 1.0) * 0.50;
        r += sky::rainLayer(pos, time, rain,        slant * 0.9,   7.0,  900.0, 30.0, 0.75, 2.0) * 0.36;
        r += sky::rainLayer(pos, time, rain,        slant * 0.8,   4.5,  650.0, 19.0, 0.55, 3.0) * 0.24;
        r += sky::rainLayer(pos, time, rain * 0.8,  slant * 0.7,   3.0,  420.0, 12.0, 0.45, 4.0) * 0.15;
        col = mix(col, cloudShade * 0.8 + horizon * 0.2, rain * 0.18 * (0.5 + 0.5 * uv.y));
        col += dropColor * r * (0.35 + 0.65 * rain);
    }

    // Snow: three depths of drifting flakes, the nearest large and out of focus.
    if (snow > 0.01) {
        float wind = slant * 2.0;
        float s = 0.0;
        s += sky::snowLayer(pos, time, snow, 46.0, 34.0, 4.2, 1.0, wind) * 0.55;
        s += sky::snowLayer(pos, time, snow, 26.0, 22.0, 2.4, 2.0, wind) * 0.75;
        s += sky::snowLayer(pos, time, snow, 14.0, 13.0, 1.4, 3.0, wind) * 0.65;
        float3 flake = mix(cloudLit, float3(1.0), 0.6) * (0.6 + 0.4 * daylight) + 0.1;
        col = mix(col, cloudLit * 0.85 + 0.05, snow * 0.10 * uv.y);
        col = mix(col, flake, clamp(s, 0.0, 1.0));
    }

    // Blue-noise style dither so long gradients never band.
    float dither = (sky::hash21(pos + fract(time) * 31.0) - 0.5) / 255.0 * 1.6;
    col = clamp(col + dither, 0.0, 1.0);
    return half4(half3(col), 1.0h);
}
