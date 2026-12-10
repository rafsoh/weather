# Contributing

Weather is free software under GPL-3.0-or-later. Contributions are welcome, and anything merged stays under that license. By submitting a change you agree it can be distributed under GPL-3.0-or-later.

Horizon is SwiftUI with one Metal sky shader. Keep it small: no third-party dependencies, sample data only behind the demo launch arguments, and no network calls from tests.

## Setup

1. Install Xcode 26.
2. Generate the project, and again after editing `project.yml` or adding files:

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

`Weather.xcodeproj` is not committed. CI generates it from `project.yml`.

## Style

CI lints `Weather` and `WeatherTests` with SwiftFormat 0.64 and the options in `.swiftformat`. Format before pushing:

```bash
swiftformat --config .swiftformat Weather WeatherTests
```

The language mode is Swift 6 with strict concurrency. Treat warnings as errors. Do not add third-party dependencies.

## Tests

Unit tests live in `WeatherTests` and use Swift Testing. They decode a checked-in Open-Meteo JSON fixture and check the astronomy, band layout, sky text color, units and forecast sentences. They must not call the network.

## Pull requests

- Branch from `main`.
- Describe what changed and how you tested it. GitHub uses the pull request template.
- Do not commit secrets, certificates, provisioning profiles, API keys, or `.env` files.
- CI runs on GitHub-hosted macOS runners for changes that are not documentation-only. It needs to pass.
- TestFlight uploads run only from `main` on this repository, plus manual runs of that workflow. Pull requests do not upload, and forks do not receive the App Store Connect secrets.

## Reporting issues

Use the bug report or feature request template. Include the device and iOS version for UI bugs.
