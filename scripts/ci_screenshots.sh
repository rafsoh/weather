#!/usr/bin/env bash
# Launches the demo build in the simulator with fixed sample data and a fixed moment
# (Thursday 10 December 2026, 1:10 PM in San Francisco), and saves one PNG per layout.
# Usage: ci_screenshots.sh <path to .app> <output folder>. Needs SIM_UDID.
set -uo pipefail

APP="$1"
OUT="$2"
BUNDLE_ID=com.rafaelsoh.weather
DATE=1796937000
mkdir -p "$OUT"

xcrun simctl bootstatus "$SIM_UDID" -b
xcrun simctl install "$SIM_UDID" "$APP"
xcrun simctl status_bar "$SIM_UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3 || true

shot() {
  local name="$1"; shift
  xcrun simctl terminate "$SIM_UDID" "$BUNDLE_ID" > /dev/null 2>&1 || true
  xcrun simctl launch "$SIM_UDID" "$BUNDLE_ID" -demoDate "$DATE" "$@" > /dev/null
  sleep 7
  xcrun simctl io "$SIM_UDID" screenshot --type=png "$OUT/$name.png" > /dev/null 2>&1 && echo "Saved $name"
}

shot 01-two-cities -demoCities 2
shot 02-five-cities -demoCities 5
shot 03-ten-cities -demoCities 10
shot 04-one-city -demoCities 1
shot 05-london-detail -demoCities 5 -demoSelected 1 -demoDetail 1
shot 06-later-tonight -demoCities 5 -demoOffsetHours 9
shot 07-storms-and-snow -demoCities 10 -demoSelected 6
shot 08-reykjavik-detail -demoCities 10 -demoSelected 5 -demoDetail 1
