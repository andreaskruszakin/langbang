#!/bin/bash
# Sends LangBang to TestFlight, or checks that it would archive.
#   scripts/langbang-testflight.sh check    archives for a real iPhone unsigned and prints what Apple
#                                           reads from it; needs no Apple account
#   scripts/langbang-testflight.sh upload   archives signed for distribution and uploads the build
# Run it anywhere: on the devbox it copies this tree to the Mac's test account and runs itself there.
# Upload archives unsigned, then signs while exporting with a distribution certificate Apple keeps in
# its cloud, reached through an App Store Connect API key with Admin access. No certificate or
# private key lives on the Mac, so it runs over ssh in the test account, whose keychain stays locked
# there. It reads four things, never stored in the repo:
#   LANGBANG_TEAM      the ten-character team id of the paid developer account
#   ASC_KEY_ID         the API key's id
#   ASC_ISSUER_ID      the issuer id shown above the keys in App Store Connect
#   ASC_KEY_FILE       path on the Mac to the key's .p8 file (default ~/.config/langbang/AuthKey_<id>.p8)
# On the devbox the first three can live in ~/.config/langbang/env, which the script reads if it exists.
# The build number is the time of the upload, so every upload is newer than the last. The app's
# record for com.andreaskruszakin.LangBang has to exist in App Store Connect before the first upload.
# LANGBANG_MAC_HOST is the ssh host (default mac-agent), LANGBANG_MAC_DIR where the tree goes there.
set -euo pipefail
MODE="${1:?usage: langbang-testflight.sh check|upload}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if [ "$(uname)" != "Darwin" ]; then
  [ -f "$HOME/.config/langbang/env" ] && { set -a; . "$HOME/.config/langbang/env"; set +a; }
  HOST="${LANGBANG_MAC_HOST:-mac-agent}"
  DIR="${LANGBANG_MAC_DIR:-Developer/langbang-testflight}"
  ssh "$HOST" "mkdir -p \"\$HOME/$DIR\""
  rsync -a --delete --exclude .git --exclude exports --exclude '.derived*' --exclude '.archive' "$ROOT/" "$HOST:$DIR/"
  exec ssh "$HOST" "LANGBANG_TEAM='${LANGBANG_TEAM:-}' ASC_KEY_ID='${ASC_KEY_ID:-}' ASC_ISSUER_ID='${ASC_ISSUER_ID:-}' ASC_KEY_FILE='${ASC_KEY_FILE:-}' \"\$HOME/$DIR/scripts/langbang-testflight.sh\" $MODE"
fi

OUT="$ROOT/.archive"
ARCHIVE="$OUT/LangBang.xcarchive"
BUILD="$(date +%Y%m%d%H%M)"
rm -rf "$OUT"; mkdir -p "$OUT"
COMMON=(-project "$ROOT/LangBang.xcodeproj" -scheme LangBang -configuration Release
  -destination "generic/platform=iOS" -archivePath "$ARCHIVE" -derivedDataPath "$ROOT/.derived-archive"
  CURRENT_PROJECT_VERSION="$BUILD" -quiet)

case "$MODE" in
  check)
    xcodebuild archive "${COMMON[@]}" CODE_SIGNING_ALLOWED=NO
    PLIST="$ARCHIVE/Products/Applications/LangBang.app/Info.plist"
    for key in CFBundleIdentifier CFBundleShortVersionString CFBundleVersion MinimumOSVersion \
               ITSAppUsesNonExemptEncryption NSMicrophoneUsageDescription; do
      echo "$key: $(/usr/libexec/PlistBuddy -c "Print :$key" "$PLIST" 2>/dev/null || echo MISSING)"
    done
    echo "icon: $(/usr/libexec/PlistBuddy -c "Print :CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName" "$PLIST" 2>/dev/null || echo MISSING)"
    echo "architectures: $(lipo -archs "$ARCHIVE/Products/Applications/LangBang.app/LangBang")"
    echo "size: $(du -sh "$ARCHIVE/Products/Applications/LangBang.app" | cut -f1)"
    echo "langbang-testflight: check done"
    ;;
  upload)
    : "${LANGBANG_TEAM:?set LANGBANG_TEAM}" "${ASC_KEY_ID:?set ASC_KEY_ID}" "${ASC_ISSUER_ID:?set ASC_ISSUER_ID}"
    KEY="${ASC_KEY_FILE:-$HOME/.config/langbang/AuthKey_$ASC_KEY_ID.p8}"
    [ -f "$KEY" ] || { echo "No API key file at $KEY"; exit 1; }
    AUTH=(-allowProvisioningUpdates -authenticationKeyPath "$KEY" -authenticationKeyID "$ASC_KEY_ID"
      -authenticationKeyIssuerID "$ASC_ISSUER_ID")
    xcodebuild archive "${COMMON[@]}" CODE_SIGNING_ALLOWED=NO
    cat > "$OUT/export.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$LANGBANG_TEAM</string>
</dict></plist>
P
    caffeinate -dims xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath "$OUT/export" \
      -exportOptionsPlist "$OUT/export.plist" "${AUTH[@]}"
    echo "langbang-testflight: uploaded build $BUILD"
    ;;
  *) echo "usage: langbang-testflight.sh check|upload"; exit 64 ;;
esac
