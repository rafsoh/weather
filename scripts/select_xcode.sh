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
    for path in [*pathlib.Path("/Applications").glob("Xcode_*.app"), pathlib.Path("/Applications/Xcode.app")]
    if "beta" not in path.name.lower() and path.is_dir()
]


def version(path: pathlib.Path):
    if path.name == "Xcode.app":
        # The App Store name has no version. Read it from the bundle.
        try:
            import plistlib
            with open(path / "Contents/Info.plist", "rb") as handle:
                stem = plistlib.load(handle)["CFBundleShortVersionString"]
        except Exception:
            return None
    else:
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
# GitHub-hosted runners allow passwordless sudo. A self-hosted Mac does not, so
# select Xcode for the rest of the job with DEVELOPER_DIR instead.
export DEVELOPER_DIR="$XCODE/Contents/Developer"
if [ -n "${GITHUB_ENV:-}" ]; then
  echo "DEVELOPER_DIR=${DEVELOPER_DIR}" >> "$GITHUB_ENV"
fi
if sudo -n true 2>/dev/null; then
  sudo xcode-select -s "$DEVELOPER_DIR"
fi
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
