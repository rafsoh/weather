#!/usr/bin/env python3
"""Print an xcodebuild destination for an available iPhone simulator."""

import json
import re
import subprocess
import sys


def main() -> None:
    raw = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"])
    data = json.loads(raw)
    parsed: list[tuple[tuple[int, int], str, str]] = []
    for runtime, devices in data.get("devices", {}).items():
        match = re.search(r"iOS-(\d+)-(\d+)", runtime)
        if not match:
            continue
        version = (int(match.group(1)), int(match.group(2)))
        for device in devices:
            name = device.get("name", "")
            if device.get("isAvailable") and name.startswith("iPhone"):
                parsed.append((version, name, device["udid"]))

    if not parsed:
        sys.exit("No available iPhone simulator")

    newest = max(item[0] for item in parsed)
    same_os = [item for item in parsed if item[0] == newest]
    preferred = ("iPhone 17", "iPhone 17 Pro", "iPhone 16", "iPhone 17e", "iPhone Air")
    chosen = next(
        (item for name in preferred for item in same_os if item[1] == name),
        same_os[0],
    )
    version_text = f"{chosen[0][0]}.{chosen[0][1]}"
    print(f"Using {chosen[1]} on iOS {version_text} ({chosen[2]})", file=sys.stderr)
    print(f"platform=iOS Simulator,id={chosen[2]}")


if __name__ == "__main__":
    main()
