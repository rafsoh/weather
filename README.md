# Horizon

A free, open-source weather app for iPhone. Every city you save is a band of its own live sky, painted from the real position of the sun and moon and the current weather there. Built with SwiftUI and Metal.

## The idea

- **Bands of sky.** The home screen stacks your cities like a landscape. One band is open with the full reading; the others stay calm and compact. Tap a band to open it, tap the open band for the full forecast.
- **One clock for every city.** Drag the time bar at the bottom and every band moves forward together, up to 48 hours, each in its own local time. The bar itself is painted with your first city's sky for those two days.
- **Works at any count.** One city fills the screen with its forecast. Two to five share the screen. Ten or more keep a comfortable height and scroll.

## The sky

`Weather/Sky/Sky.metal` is one SwiftUI `colorEffect` shader that draws, in a single pass:

- a sky gradient keyed to the sun's altitude (night, astronomical, nautical and civil twilight, golden hour, day), dithered so it never bands
- the sun disc and a two-part glow, plus the warm band along the horizon under it
- stars with twinkle and a faint galaxy wash, fading with twilight and cloud
- the moon with its real phase, a halo, and a hint of surface
- two layers of drifting fractal cloud, lit from the sun's side, with silver linings
- fog banks that thicken toward the ground
- rain in four depths of thin, slanted streaks over a veil of spray
- snow in three depths, the nearest large and soft
- lightning that lights the whole cloud deck

`SkyState` turns a forecast and the sun and moon positions (`Astronomy.swift`) into the shader's inputs. All color decisions live there, on the CPU, so they are easy to tune.

## Data

Forecasts and place search come from [Open-Meteo](https://open-meteo.com), which is free and needs no API key. The data is CC BY 4.0 and the app credits it on the forecast screen.

## Build

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen), the same setup as [Sheets](https://github.com/rafsoh/sheets).

```sh
brew install xcodegen
xcodegen generate
open Weather.xcodeproj
```

Requires Xcode with the iOS 26 SDK. To run on a device, set your own `DEVELOPMENT_TEAM` and bundle identifier in `project.yml`.

### Demo mode

Launch arguments load ten sample cities with believable weather, without the network, for design review and screenshots:

| Argument | Effect |
| --- | --- |
| `-demoCities 5` | Show the first N sample cities (1 to 10). |
| `-demoDate 1796937000` | Pin "now" to a Unix time. |
| `-demoOffsetHours 9` | Start the time bar this many hours ahead. |
| `-demoSelected 2` | Open this band. |
| `-demoDetail 1` | Open the full forecast for the selected city. |

CI builds every pull request and posts screenshots of these layouts on it.

## License

[GPL-3.0](LICENSE). The bundled Allo font is under the SIL Open Font License (see `Weather/Resources/Fonts/Allo-OFL.txt`).
