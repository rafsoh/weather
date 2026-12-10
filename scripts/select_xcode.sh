#!/usr/bin/env bash
# Use the newest stable Xcode on the runner, the same way Dime and Sheets do.
set -euo pipefail
# shellcheck disable=SC2010
XCODE=$(ls -d /Applications/Xcode_*.app 2>/dev/null | grep -v -i beta | sort -V | tail -1 || true)
if [ -z "${XCODE}" ] || [ ! -d "${XCODE}" ]; then
  echo "::error::No stable Xcode under /Applications."
  ls -d /Applications/Xcode*.app >&2 || true
  exit 1
fi
echo "Using $XCODE"
sudo xcode-select -s "$XCODE/Contents/Developer"
xcodebuild -version
