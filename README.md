# Horizon

[![CI](https://github.com/rafsoh/weather/actions/workflows/ci.yml/badge.svg)](https://github.com/rafsoh/weather/actions/workflows/ci.yml)

A free, open-source weather app for iPhone and iPad. Every city you save is a band of its own live sky, painted from the real position of the sun and moon and the current weather there. Built with SwiftUI and Metal. On the home screen the name is Horizon.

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

## Requirements

- Xcode 26 with the iOS 26 SDK
- Swift 6, strict concurrency, warnings treated as errors
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.49 or newer

`Weather.xcodeproj` is generated from `project.yml` and is not committed, the same as [Sheets](https://github.com/rafsoh/sheets). CI, screenshots and TestFlight all run `xcodegen generate` first. There are no third-party dependencies. The bundled Allo font is under the SIL Open Font License (see `Weather/Resources/Fonts/Allo-OFL.txt`).

## Build and test

```sh
brew install xcodegen
xcodegen generate
open Weather.xcodeproj
```

From the command line, on an iOS Simulator, without code signing:

```bash
xcodebuild test \
  -project Weather.xcodeproj \
  -scheme Weather \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO
```

SwiftFormat 0.64 checks the sources in CI:

```bash
swiftformat --lint --config .swiftformat Weather WeatherTests
```

### Demo mode

Launch arguments load ten sample cities with believable weather, without the network, for design review and screenshots:

| Argument | Effect |
| --- | --- |
| `-demoCities 5` | Show the first N sample cities (1 to 10). |
| `-demoDate 1796937000` | Pin "now" to a Unix time. |
| `-demoOffsetHours 9` | Start the time bar this many hours ahead. |
| `-demoSelected 2` | Open this band. |
| `-demoDetail 1` | Open the full forecast for the selected city. |

The Screenshots workflow builds every pull request and posts these layouts on it.

## Data

Forecasts and place search come from [Open-Meteo](https://open-meteo.com/), which needs no API key. Its data is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), and the app credits Open-Meteo on the forecast screen and in the city list. Demo mode never touches the network.

## TestFlight

Pushes to `main` that change the app, and manual runs of the TestFlight workflow, archive Horizon and upload it to App Store Connect app `6845756138` (`com.rafaelsoh.weather`, display name Horizon, team `5UNNTHMF44`). Pull requests do not upload. The workflow is limited to `github.repository == 'rafsoh/weather'`, so a fork never receives the signing secrets.

The upload job runs on the self-hosted `xcode-27` runner, the same label Sheets uses. A runner is registered to one repository, so this repo needs its own runner with that label on the Mac that builds Sheets. The job selects the newest stable Xcode there. Horizon deploys to iOS 26, and App Store Connect accepts that SDK.

`ITSAppUsesNonExemptEncryption` is `false`. `NSLocationWhenInUseUsageDescription` is set because the app requests location while it is in use. `PrivacyInfo.xcprivacy` declares UserDefaults (reason CA92.1), which the app uses to store cities and settings. The app icon is a 1024×1024 PNG with no alpha channel.

The uploaded build number is one higher than the newest TestFlight build for that marketing version, and one higher than `CURRENT_PROJECT_VERSION` when the version is unchanged. The project stays at marketing version `1.0` and build `1`. The chosen number is passed to `xcodebuild` and is not committed.

Signing uses the App Store Connect API key with `-allowProvisioningUpdates`. Export compliance is already answered in Info.plist, so the upload does not stop to ask.

Repository secrets:

| Secret | Required | What it is |
| --- | --- | --- |
| `ASC_KEY_ID` | yes | App Store Connect API key id |
| `ASC_ISSUER_ID` | yes | Issuer UUID |
| `ASC_KEY_P8` | yes | PEM text of the `.p8` key, including `-----BEGIN PRIVATE KEY-----` |
| `DEV_CERT_P12_BASE64` | optional | Base64 of the Apple Development `.p12` |
| `DEV_CERT_PASSWORD` | optional | Password for that `.p12` |

`DEV_CERT_P12_BASE64` and `DEV_CERT_PASSWORD` are used only together. If either one is missing, the job warns and continues with automatic signing, which may create an "Apple Development: Created via API" certificate on team `5UNNTHMF44`. Set both when you want the runner to reuse the existing development certificate instead. The values are never printed.

## License

Weather is free software under the [GNU General Public License v3.0](LICENSE) (GPL-3.0-or-later). You can run, study, share, and change it. If you distribute a modified version, you share that version's source under the same license.

Copyright (C) 2026 Rafael Soh.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
