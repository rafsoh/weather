# Weather

[![CI](https://github.com/rafsoh/weather/actions/workflows/ci.yml/badge.svg)](https://github.com/rafsoh/weather/actions/workflows/ci.yml)

Weather is a free, open-source weather app for iPhone and iPad.

The app is a SwiftUI placeholder. It shows one forecast screen — city, current temperature, a condition symbol, and a short hourly row — filled with sample data that is labeled as sample. On the home screen the name is Weather: Minimal Forecasts. A `WeatherService` protocol separates that screen from the data source. `MockWeatherService` is what the app uses today. `OpenMeteoWeatherService` is a stub for the live provider and does not make a network request.

## License

Weather is free software under the [GNU General Public License v3.0](LICENSE) (GPL-3.0-or-later). You can run, study, share, and change it. If you distribute a modified version, you share that version's source under the same license.

Copyright (C) 2026 Rafael Soh.

## Requirements

- Xcode 26, with the iOS 17 SDK or newer
- Swift 6, strict concurrency
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.49 or newer, only when you change `project.yml`

`Weather.xcodeproj` is committed, so the project opens without generating it first. The bundle identifier is `com.rafaelsoh.weather`. The project sets development team `5UNNTHMF44` for a local run. Continuous integration builds with code signing turned off.

There are no third-party dependencies.

## Build and test

Open `Weather.xcodeproj` and run the Weather scheme.

From the command line, on an iOS Simulator, without code signing:

```bash
xcodebuild test \
  -project Weather.xcodeproj \
  -scheme Weather \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO
```

If you change `project.yml` or add files, regenerate the project and commit it:

```bash
brew install xcodegen
xcodegen generate
```

SwiftFormat checks the sources in CI. With SwiftFormat 0.64 installed:

```bash
swiftformat --lint --config .swiftformat Weather WeatherTests
```

## Data

The forecast on screen is sample data, not a live observation.

Live forecasts are planned to use the [Open-Meteo](https://open-meteo.com/) forecast API:

`https://api.open-meteo.com/v1/forecast`

Open-Meteo does not require an API key. Its weather data is licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). A build that displays Open-Meteo data must credit Open-Meteo and link to https://open-meteo.com/. The placeholder screen already reserves that credit for when the live service is connected. The sample forecast does not claim to be Open-Meteo data.

## TestFlight

Pushes to `main` that change the app, and manual runs of the TestFlight workflow, archive Weather and upload it to App Store Connect app `6845756138` (`com.rafaelsoh.weather`, team `5UNNTHMF44`). Pull requests do not upload. The workflow is limited to `github.repository == 'rafsoh/weather'`, so a fork never receives the signing secrets.

The runner is a GitHub-hosted `macos-26` machine. It selects the newest stable Xcode on that image. App Store Connect currently accepts the iOS 26 SDK (Xcode 26 or later). The iOS 27 SDK is not required until April 2027.

The uploaded build number is one higher than the newest TestFlight build for that marketing version, and one higher than `CURRENT_PROJECT_VERSION` when the version is unchanged. The project stays at marketing version `1.0` and build `1`. The chosen number is passed to `xcodebuild` and is not committed.

Signing uses the App Store Connect API key with `-allowProvisioningUpdates`. `ITSAppUsesNonExemptEncryption` is `false`, so the upload does not stop to ask about export compliance.

Repository secrets:

| Secret | Required | What it is |
| --- | --- | --- |
| `ASC_KEY_ID` | yes | App Store Connect API key id |
| `ASC_ISSUER_ID` | yes | Issuer UUID |
| `ASC_KEY_P8` | yes | PEM text of the `.p8` key, including `-----BEGIN PRIVATE KEY-----` |
| `DEV_CERT_P12_BASE64` | optional | Base64 of the Apple Development `.p12` |
| `DEV_CERT_PASSWORD` | optional | Password for that `.p12` |

`DEV_CERT_P12_BASE64` and `DEV_CERT_PASSWORD` are used only together. If either one is missing, the job warns and continues with automatic signing, which may create an "Apple Development: Created via API" certificate on team `5UNNTHMF44`. Set both when you want the runner to reuse the existing development certificate instead. The values are never printed.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
