#!/bin/bash
# Builds LangBang and takes the hand-back stills on a simulator. Runs on a Mac with Xcode.
#   scripts/langbang-shots.sh [out-dir]
# LANGBANG_DEVICE names the simulator (default "LangBang iPhone 17 Pro", created if missing).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/shots}"
NAME="${LANGBANG_DEVICE:-LangBang iPhone 17 Pro}"
BUNDLE=com.andreaskruszakin.LangBang
mkdir -p "$OUT"
UDID=$(xcrun simctl list devices available | grep "$NAME (" | grep -oE "[0-9A-F-]{36}" | head -1 || true)
[ -z "$UDID" ] && UDID=$(xcrun simctl create "$NAME" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro)
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcodebuild build -project "$ROOT/LangBang.xcodeproj" -scheme LangBang -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath "$ROOT/.derived" CODE_SIGNING_ALLOWED=NO -quiet
xcrun simctl install "$UDID" "$ROOT/.derived/Build/Products/Debug-iphonesimulator/LangBang.app"

shot() { # name, wait seconds, launch args...
  local name=$1 wait=$2; shift 2
  xcrun simctl terminate "$UDID" $BUNDLE >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" $BUNDLE "$@" >/dev/null
  sleep "$wait"
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null 2>&1
  echo "$OUT/$name.png"
}
shot 01-welcome 3 -reset -muted
shot 01b-language 3 -reset -muted -onboardingStep 1
shot 01c-level 3 -reset -muted -onboardingStep 2
shot 01d-why 3 -reset -muted -onboardingStep 3
shot 01e-topics 3 -reset -muted -onboardingStep 4
shot 01f-goal 3 -reset -muted -onboardingStep 5
shot 01g-plan 3 -reset -muted -onboardingStep 6
shot 01h-reminder 3 -reset -muted -onboardingStep 7
shot 01i-try-it 4 -reset -muted -onboardingStep 8 -triedWord
shot 02-feed 5 -reset -muted -topics food,anime -freezeAt 2.05
shot 02b-new-day 1.6 -reset -muted -topics food,anime -freezeAt 2.05 -seedDays 4
shot 03-word-card 5 -reset -muted -topics food,anime -freezeAt 2.05 -openCard
shot 04-saved 3 -reset -muted -topics food,anime -seedSaved -seedDays 4 -seedAwards -tab saved
shot 05-settings 3 -reset -muted -topics food,anime -tab saved -settings
shot 04b-days 3 -reset -muted -topics food,anime -seedDays 4 -tab saved -days
shot 06-talk 3 -reset -muted -topics food -seedSaved -tab talk -freezeAt 0
shot 07-sticker 7 -reset -muted -topics food,anime -sticker tenInARow -count 10
