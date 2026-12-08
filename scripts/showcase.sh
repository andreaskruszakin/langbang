#!/bin/bash
# Opens the app in the simulator, ready to show someone. Runs on a Mac with Xcode.
#
#   scripts/showcase.sh            the seeded demo account
#   scripts/showcase.sh first-run  the first run, from its first screen
#
# SHOWCASE_DEVICE names the simulator (default "iPhone 17e"). The script boots it if it is not
# running, and leaves every other simulator alone. The app always starts in demo mode, which
# keeps it off the network.
set -euo pipefail

MODE="${1:-demo}"
DEVICE="${SHOWCASE_DEVICE:-iPhone 17e}"
BUNDLE_ID="com.davidpukha.TunnelVision"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

case "$MODE" in
  demo) ARGS=(-demo) ;;
  first-run) ARGS=(-demoOnboarding -firstRun) ;;
  *) echo "usage: scripts/showcase.sh [demo|first-run]" >&2; exit 64 ;;
esac

UDID="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
devices = [d for runtime in json.load(sys.stdin)["devices"].values() for d in runtime if d["name"] == name]
booted = [d for d in devices if d["state"] == "Booted"]
print((booted or devices or [{"udid": ""}])[0]["udid"])
' "$DEVICE")"
if [ -z "$UDID" ]; then
  echo "No simulator named \"$DEVICE\". Set SHOWCASE_DEVICE to one from: xcrun simctl list devices available" >&2
  exit 1
fi

echo "Building for $DEVICE"
xcodebuild build -project "$ROOT/TunnelVision.xcodeproj" -scheme TunnelVision \
  -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$ROOT/.derived" \
  CODE_SIGNING_ALLOWED=NO -quiet

if ! xcrun simctl list devices | grep -q "$UDID) (Booted)"; then
  echo "Booting $DEVICE"
  xcrun simctl boot "$UDID"
fi
xcrun simctl bootstatus "$UDID" >/dev/null

xcrun simctl install "$UDID" "$ROOT/.derived/Build/Products/Debug-iphonesimulator/TunnelVision.app"
xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
xcrun simctl launch "$UDID" "$BUNDLE_ID" "${ARGS[@]}" >/dev/null
# Shows the window. Xcode 27 shows simulators in DeviceHub; older Xcodes ship Simulator.app.
# Over ssh there is no screen to show it on, and the app runs all the same.
HUB="$(xcode-select -p)/../Applications/DeviceHub.app"
if [ -d "$HUB" ]; then
  # DeviceHub opens on the device it showed last, so name ours before it starts.
  if ! pgrep -xq DeviceHub; then
    defaults write com.apple.dt.Devices lastSelectedDeviceIdentifier \
      -data "$(printf '"%s"' "$UDID" | xxd -p | tr -d '\n')"
  fi
  open -a "$HUB" 2> /dev/null || echo "DeviceHub did not open (no screen?); the app is running on $DEVICE."
  echo "If DeviceHub shows another device, pick $DEVICE in its sidebar."
else
  open -a Simulator --args -CurrentDeviceUDID "$UDID" 2> /dev/null \
    || echo "Simulator app did not open (no screen?); the app is running on $DEVICE."
fi
echo "Running: ${ARGS[*]}"
