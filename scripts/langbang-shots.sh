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
# Onboarding, the thirteen steps in order (Docs/langbang/exercise-v1/ONBOARDING.md).
shot 01a-hello 3 -reset -muted
shot 01b-language 3 -reset -muted -onboardingStep 1
shot 01c-level 3 -reset -muted -onboardingStep 2
shot 01d-check 3 -reset -muted -onboardingStep 3 -seed 7
shot 01e-why 3 -reset -muted -onboardingStep 4
shot 01f-good-news 4 -reset -muted -onboardingStep 5
shot 01g-topics 3 -reset -muted -onboardingStep 6
shot 01h-daily 3 -reset -muted -onboardingStep 7
# Building moves on by itself about 3.6 seconds in, so its still is taken early.
shot 01i-building 2 -reset -muted -onboardingStep 8
shot 01j-result 4.5 -reset -muted -onboardingStep 9
shot 01k-reviews 3 -reset -muted -onboardingStep 10
shot 01l-reminder 3 -reset -muted -onboardingStep 11
shot 01m-ready 3 -reset -muted -onboardingStep 12
shot 02-new-word-card 4 -reset -muted -topics food,anime -seed 7
shot 03-portrait 5 -reset -muted -topics food,anime -jump clip -freezeAt 2.05
shot 03b-landscape 5 -reset -muted -topics food,anime -jump landscape -freezeAt 2.05
shot 03c-new-day 1.6 -reset -muted -topics food,anime -jump clip -freezeAt 2.05 -seedDays 4
shot 04-test 6 -reset -muted -topics food,anime -jump tests -seed 7
shot 05-round-end 4 -reset -muted -topics food,anime -jump end -seed 7
shot 06-dictionary 5 -reset -muted -topics food,anime -jump clip -freezeAt 2.05 -dictionary
shot 07-your-words 3 -reset -muted -topics food,anime -seedWords -seedAwards -words
shot 08-settings 3 -reset -muted -topics food,anime -settings
shot 08b-progress 3 -reset -muted -topics food,anime -seedWords -seedDays 4 -seedAwards -progress
shot 08c-days 3 -reset -muted -topics food,anime -seedDays 4 -days
shot 09-talk 3 -reset -muted -topics food -seedWords -talk -freezeAt 0
shot 10-sticker 7 -reset -muted -topics food,anime -jump clip -sticker tenInARow -count 10
