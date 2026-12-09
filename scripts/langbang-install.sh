#!/bin/bash
# Builds LangBang and installs it on an iPhone. The phone has to be paired with the Mac, unlocked
# and near it, and someone has to be logged in on the Mac.
#   scripts/langbang-install.sh
# Run it anywhere:
#   - on the devbox it copies this tree to the Mac and runs itself there over ssh;
#   - over ssh on the Mac it hands itself to the logged-in desktop session and prints the log;
#   - in a terminal on the Mac it builds, installs and opens the app.
# Why the hand-over: signing needs the login keychain, and that is only unlocked inside the desktop
# session. Running there means no password is asked for and none is stored anywhere.
# LANGBANG_PHONE picks a phone by name (default: the first paired iPhone).
# LANGBANG_TEAM is the Apple developer team (default: the team on the Apple Development certificate).
# LANGBANG_MAC_DIR is where the tree goes on the Mac (default: Developer/Side Projects/langbang-phone).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLE="com.andreaskruszakin.LangBang"

if [ "$(uname)" != "Darwin" ]; then
  DIR="${LANGBANG_MAC_DIR:-Developer/Side Projects/langbang-phone}"
  ssh mac "mkdir -p \"\$HOME/$DIR\""
  rsync -a --delete --exclude .git --exclude exports --exclude '.derived*' "$ROOT/" "mac:$DIR/"
  exec ssh mac "LANGBANG_PHONE='${LANGBANG_PHONE:-}' LANGBANG_TEAM='${LANGBANG_TEAM:-}' \"\$HOME/$DIR/scripts/langbang-install.sh\""
fi

LOG="/tmp/langbang-install.log"
if [ -n "${SSH_CONNECTION:-}" ] && [ -z "${LANGBANG_IN_SESSION:-}" ]; then
  LABEL="com.andreaskruszakin.langbang-install"
  PLIST="/tmp/$LABEL.plist"
  SESSION="gui/$(id -u)"
  : > "$LOG"
  cat > "$PLIST" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$LABEL</string>
<key>ProgramArguments</key><array><string>/bin/bash</string><string>$ROOT/scripts/langbang-install.sh</string></array>
<key>EnvironmentVariables</key><dict>
<key>LANGBANG_IN_SESSION</key><string>1</string>
<key>LANGBANG_PHONE</key><string>${LANGBANG_PHONE:-}</string>
<key>LANGBANG_TEAM</key><string>${LANGBANG_TEAM:-}</string>
</dict>
<key>StandardOutPath</key><string>$LOG</string>
<key>StandardErrorPath</key><string>$LOG</string>
<key>RunAtLoad</key><true/>
</dict></plist>
P
  launchctl bootout "$SESSION/$LABEL" 2>/dev/null || true
  if ! launchctl bootstrap "$SESSION" "$PLIST"; then
    echo "Nobody is logged in on the Mac, so there is no desktop session to sign in. Log in and run this again."
    exit 1
  fi
  tail -f "$LOG" &
  TAIL=$!
  until grep -qE "^langbang-install: (done|failed)" "$LOG"; do sleep 1; done
  sleep 1
  kill "$TAIL" 2>/dev/null || true
  wait "$TAIL" 2>/dev/null || true
  launchctl bootout "$SESSION/$LABEL" 2>/dev/null || true
  grep -q "^langbang-install: done" "$LOG"
  exit
fi

trap 'echo "langbang-install: failed"' ERR
PHONES="$(xcrun devicectl list devices 2>/dev/null | grep physical | grep iPhone || true)"
if [ -n "${LANGBANG_PHONE:-}" ]; then PHONES="$(echo "$PHONES" | grep -F "$LANGBANG_PHONE" || true)"; fi
UDID="$(echo "$PHONES" | grep -oE "[0-9A-F]{8}-[0-9A-F]{16}" | head -1)"
if [ -z "$UDID" ]; then
  echo "No paired iPhone found. Unlock the phone, keep it near the Mac and run this again."
  false
fi
TEAM="${LANGBANG_TEAM:-$(security find-certificate -c "Apple Development" -p | openssl x509 -noout -subject -nameopt multiline | awk '/organizationalUnitName/ {print $3}')}"
echo "Building for the iPhone $UDID, team $TEAM."
xcodebuild build -project "$ROOT/LangBang.xcodeproj" -scheme LangBang -configuration Debug \
  -destination "id=$UDID" -derivedDataPath "$ROOT/.derived-phone" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM" -quiet
echo "Installing."
xcrun devicectl device install app --device "$UDID" "$ROOT/.derived-phone/Build/Products/Debug-iphoneos/LangBang.app"
xcrun devicectl device process launch --device "$UDID" "$BUNDLE" \
  || echo "Installed, but the app did not open. Unlock the phone and open LangBang."
echo "langbang-install: done"
