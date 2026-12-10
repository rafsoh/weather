#!/usr/bin/env bash
# Use the newest stable Xcode on the runner.
# TestFlight uses the xcode-27 runner, the same label as Sheets. Screenshots
# on the GitHub-hosted image use this script too, so the floor stays the
# iOS 26 SDK that Horizon deploys to. App Store Connect accepts that SDK.
set -euo pipefail

XCODE=$(python3 - <<'PY'
import pathlib
import sys

apps = [
    path
    for path in pathlib.Path("/Applications").glob("Xcode_*.app")
    if "beta" not in path.name.lower()
]


def version(path: pathlib.Path):
    stem = path.name.removeprefix("Xcode_").removesuffix(".app")
    parts = []
    for piece in stem.split("."):
        if not piece.isdigit():
            return None
        parts.append(int(piece))
    return parts


ranked = [(version(path), path) for path in apps]
ranked = [item for item in ranked if item[0]]
if not ranked:
    sys.exit(0)
print(max(ranked)[1])
PY
)

if [ -z "${XCODE}" ] || [ ! -d "${XCODE}" ]; then
  echo "::error::No stable Xcode under /Applications."
  ls -d /Applications/Xcode*.app >&2 || true
  exit 1
fi

echo "Using $XCODE"
sudo xcode-select -s "$XCODE/Contents/Developer"
xcodebuild -version

sdk=$(xcrun --sdk iphoneos --show-sdk-version)
echo "iOS SDK $sdk"
python3 - "$sdk" <<'PY'
import sys

text = sys.argv[1]
parts = []
for piece in text.split("."):
    if not piece.isdigit():
        raise SystemExit("Could not read the iOS SDK version %r." % text)
    parts.append(int(piece))
need = [26, 0]
width = max(len(parts), len(need))
parts += [0] * (width - len(parts))
need += [0] * (width - len(need))
if parts < need:
    raise SystemExit(
        "App Store Connect requires the iOS 26 SDK (Xcode 26 or later). "
        "This Xcode has iOS SDK %s." % text
    )
print("iOS SDK %s meets the App Store Connect minimum (iOS 26)." % text)
PY
