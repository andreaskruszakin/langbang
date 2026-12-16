#!/bin/bash
# Records one take of the app on a simulator. Runs on a Mac with Xcode.
#   scripts/langbang-walkthrough.sh [out.mp4]
# Builds, opens the simulator window, runs one WalkthroughRecording take while simctl records, and
# writes an H.264 master at CRF 16 to exports/ (the raw capture stays next to it in /tmp).
# LANGBANG_TAKE picks the take: Round (default, one whole round), Onboarding (the fourteen screens),
# FirstWord (onboarding through the first answer, no test queries during playback),
# Talk (a live call with Bang) or FullRun (onboarding, two rounds, progress, Talk and reset).
# Talk and FullRun call the real voice agent, so they need the network, and Bang talks out of the
# Mac's speakers. Answer him out loud at the Mac and the take stays for his reply. The Mac cannot
# answer for you: the call cancels echo, which removes sound the Mac itself plays. The recording
# has no sound.
# LANGBANG_UDID pins a simulator. Otherwise LANGBANG_DEVICE names it (default "LangBang iPhone 17 Pro").
# LANGBANG_NO_WINDOW=1 records without opening the simulator window.
set -euo pipefail
# ffmpeg comes from Homebrew, which a non-login shell over ssh leaves off the path.
export PATH="/opt/homebrew/bin:$PATH"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TAKE="${LANGBANG_TAKE:-Round}"
OUT="${1:-$ROOT/exports/langbang-$(echo "$TAKE" | tr '[:upper:]' '[:lower:]').mp4}"
NAME="${LANGBANG_DEVICE:-LangBang iPhone 17 Pro}"
UDID=${LANGBANG_UDID:-$(xcrun simctl list devices available | grep "$NAME (" | grep -oE "[0-9A-F-]{36}" | head -1)}
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
# Shows the window: Xcode 27 shows simulators in DeviceHub, older Xcodes ship Simulator.app.
HUB="$(xcode-select -p)/../Applications/DeviceHub.app"
if [ -n "${LANGBANG_NO_WINDOW:-}" ]; then
  echo "Recording without a window."
elif [ -d "$HUB" ]; then
  if ! pgrep -xq DeviceHub; then
    defaults write com.apple.dt.Devices lastSelectedDeviceIdentifier \
      -data "$(printf '"%s"' "$UDID" | xxd -p | tr -d '\n')"
  fi
  open -a "$HUB" 2>/dev/null || echo "DeviceHub did not open (no screen?); recording anyway."
  echo "If DeviceHub shows another device, pick $NAME in its sidebar."
else
  open -a Simulator --args -CurrentDeviceUDID "$UDID" 2>/dev/null || echo "Simulator did not open; recording anyway."
fi
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3

xcodebuild build-for-testing -project "$ROOT/LangBang.xcodeproj" -scheme LangBang \
  -destination "id=$UDID" -derivedDataPath "$ROOT/.derived" CODE_SIGNING_ALLOWED=NO -quiet

# The call needs the microphone, and a permission prompt would stop the take.
if [ "$TAKE" = "FullRun" ] || [ "$TAKE" = "Talk" ]; then
  xcrun simctl privacy "$UDID" grant microphone com.andreaskruszakin.LangBang
fi

RAW="/tmp/langbang-$TAKE-raw.mp4"
xcrun simctl io "$UDID" recordVideo --codec h264 --force "$RAW" >/dev/null 2>&1 &
REC=$!
stop_recording() {
  kill -INT "$REC" 2>/dev/null || true
  wait "$REC" 2>/dev/null || true
}
trap stop_recording EXIT
sleep 1
LOG="/tmp/langbang-$TAKE-test.log"
TEST_RUNNER_LANGBANG_RECORD=1 xcodebuild test-without-building -project "$ROOT/LangBang.xcodeproj" -scheme LangBang \
  -destination "id=$UDID" -derivedDataPath "$ROOT/.derived" CODE_SIGNING_ALLOWED=NO \
  -only-testing:"LangBangUITests/WalkthroughRecording/test$TAKE" 2>&1 | tee "$LOG"
trap - EXIT
stop_recording
grep -qE "Test Case .*test$TAKE.* passed" "$LOG" || { echo "Incomplete take: $LOG" >&2; exit 1; }

mkdir -p "$(dirname "$OUT")"
# The simulator can leave seconds between decode and presentation times after boot.
# Keep the presentation clock, including the first frames of Welcome.
ffmpeg -loglevel error -y -fflags +igndts -i "$RAW" -fps_mode vfr \
  -c:v libx264 -profile:v high -crf 16 -pix_fmt yuv420p -movflags +faststart "$OUT"
echo "$OUT"
