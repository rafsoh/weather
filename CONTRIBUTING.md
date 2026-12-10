# Contributing

Weather is free software under GPL-3.0-or-later. Contributions are welcome, and anything merged stays under that license. By submitting a change you agree it can be distributed under GPL-3.0-or-later.

The app is a placeholder. Keep the foundation small: SwiftUI, a `WeatherService` boundary, sample data that cannot be mistaken for a live forecast, and no network calls from tests.

## Setup

1. Install Xcode 26.
2. Open `Weather.xcodeproj`, or regenerate it after editing `project.yml`:

   ```bash
   brew install xcodegen
   xcodegen generate
   ```

3. Run the Weather scheme, or:

   ```bash
   xcodebuild test \
     -project Weather.xcodeproj \
     -scheme Weather \
     -destination 'platform=iOS Simulator,name=iPhone 17' \
     CODE_SIGNING_ALLOWED=NO
   ```

The committed Xcode project is the one CI builds. If you regenerate it, commit `Weather.xcodeproj` with the `project.yml` change.

## Style

CI lints `Weather` and `WeatherTests` with SwiftFormat 0.64 and the options in `.swiftformat`. Format before pushing:

```bash
swiftformat --config .swiftformat Weather WeatherTests
```

The language mode is Swift 6 with strict concurrency. Treat warnings as errors. Do not add third-party dependencies.

## Tests

Unit tests live in `WeatherTests`. They decode a checked-in Open-Meteo JSON fixture and check forecast formatting. They must not call the network. `OpenMeteoWeatherService` stays a stub until a live request is intentionally implemented, and even then tests should keep using fixtures.

## Pull requests

- Branch from `main`.
- Describe what changed and how you tested it. GitHub uses the pull request template.
- Do not commit secrets, certificates, provisioning profiles, API keys, or `.env` files.
- There is no TestFlight or signing workflow in this repo yet. Do not add one without an explicit decision.
- CI runs on GitHub-hosted macOS runners for changes that are not documentation-only. It needs to pass.
- TestFlight uploads run only from `main` on this repository, plus manual runs of that workflow. Pull requests do not upload, and forks do not receive the App Store Connect secrets.

## Reporting issues

Use the bug report or feature request template. Include the device and iOS version for UI bugs.
