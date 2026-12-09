#!/bin/bash
# Builds LangBang and takes the hand-back stills on a simulator. Runs on a Mac with Xcode.
#   scripts/langbang-shots.sh [out-dir]
# LANGBANG_DEVICE names the simulator (default "LangBang iPhone 17 Pro", created if missing).
# LANGBANG_ONBOARDING_ONLY=1 stops after the onboarding stills.
# LANGBANG_DICTIONARY_ONLY=1 takes only the dictionary stills, one per tab.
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
# The dictionary, one still per tab. 高い has a pitch drop; 至高 has two kanji that are parts of
# others; 美味しい sits in the second of real-12's two lines; real-40 has three, the most any clip has.
dictionary_shots() {
  local base=(-reset -muted -topics food,anime -jump clip -freezeAt 2.05)
  shot dictionary-1-meaning 5 "${base[@]}" -dictionaryAt real-16:4 -dictionaryTab meaning
  shot dictionary-2-japanese 5 "${base[@]}" -dictionaryAt real-16:4 -dictionaryTab japanese
  shot dictionary-3-kanji 5 "${base[@]}" -dictionaryAt real-13:8 -dictionaryTab kanji
  shot dictionary-4-grammar 5 "${base[@]}" -dictionaryAt real-12:6 -dictionaryTab grammar
  shot dictionary-5-three-lines 5 "${base[@]}" -dictionaryAt real-40:11 -dictionaryTab grammar
}
if [ -n "${LANGBANG_DICTIONARY_ONLY:-}" ]; then dictionary_shots; exit 0; fi
# Onboarding, the fourteen steps in order (Docs/langbang/exercise-v1/ONBOARDING.md, plus How it works).
shot onboarding-01-hello 3 -reset -muted
shot onboarding-02-language 3 -reset -muted -onboardingStep 1
shot onboarding-03-level 3 -reset -muted -onboardingStep 2
shot onboarding-04-check 3 -reset -muted -onboardingStep 3 -seed 7
shot onboarding-05-why 3 -reset -muted -onboardingStep 4
shot onboarding-06-good-news 4 -reset -muted -onboardingStep 5
# How it works brings its three rows in 300 ms apart, so its still waits for all three.
shot onboarding-07-how-it-works 3 -reset -muted -onboardingStep 6
shot onboarding-08-topics 3 -reset -muted -onboardingStep 7
shot onboarding-09-daily 3 -reset -muted -onboardingStep 8
# Building moves on by itself about 3.6 seconds in, so its still is taken early.
shot onboarding-10-building 2 -reset -muted -onboardingStep 9
shot onboarding-11-result 4.5 -reset -muted -onboardingStep 10
shot onboarding-12-reviews 3 -reset -muted -onboardingStep 11
shot onboarding-13-reminder 3 -reset -muted -onboardingStep 12
shot onboarding-14-ready 3 -reset -muted -onboardingStep 13
# Hello's pills drift through glass Bang; three moments, so one has a word bent inside him.
for wait in 5 7 9; do shot "onboarding-01-hello-bent-$wait" "$wait" -reset -muted; done
# Picked rows, the longest bubble and Ready turned over need taps, so a UI test takes them.
xcrun simctl terminate "$UDID" $BUNDLE >/dev/null 2>&1 || true
TEST_RUNNER_LANGBANG_RECORD=1 TEST_RUNNER_LANGBANG_STILLS="$OUT" xcodebuild test -project "$ROOT/LangBang.xcodeproj" \
  -scheme LangBang -destination "id=$UDID" -derivedDataPath "$ROOT/.derived" CODE_SIGNING_ALLOWED=NO \
  -only-testing:LangBangUITests/WalkthroughRecording/testPickedStills 2>&1 | grep -E "Test Case .*(passed|failed)|error:" || true
[ -n "${LANGBANG_ONBOARDING_ONLY:-}" ] && exit 0
# The study flow, the seven steps of option F in proposals.html.
shot study-1-new-word 4 -reset -muted -topics food,anime -seed 7
shot study-2-clip 5 -reset -muted -topics food,anime -jump clip -freezeAt 2.05
shot study-3-dictionary 5 -reset -muted -topics food,anime -jump clip -freezeAt 2.05 -dictionary
shot study-4-more 5 -reset -muted -topics food,anime -jump clip -freezeAt 2.05 -more
shot study-5-test 6 -reset -muted -topics food,anime -jump tests -seed 7
shot study-6-round-end 4 -reset -muted -topics food,anime -jump end -seed 7
shot study-7-your-words 3 -reset -muted -topics food,anime -seedWords -seedAwards -words
# One clip of each shape, with the tab bar, the right rail and the progress line over the bar.
shot clip-portrait 5 -reset -muted -topics food,anime -jump clip -freezeAt 2.05
shot clip-landscape 5 -reset -muted -topics food,anime -jump landscape -freezeAt 2.05
shot new-day 1.6 -reset -muted -topics food,anime -jump clip -freezeAt 2.05 -seedDays 4
shot settings 3 -reset -muted -topics food,anime -settings
shot progress 3 -reset -muted -topics food,anime -seedWords -seedDays 4 -seedAwards -progress
shot days 3 -reset -muted -topics food,anime -seedDays 4 -days
shot talk 3 -reset -muted -topics food -seedWords -talk -freezeAt 0
shot sticker 7 -reset -muted -topics food,anime -jump clip -sticker tenInARow -count 10
