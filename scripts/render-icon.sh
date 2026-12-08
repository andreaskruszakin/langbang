#!/bin/bash
# Renders the app icon's pictures from Docs/langbang/icon/bangs-picked-2026-12-08.svg
# (scripts/render-icon.mjs has what it writes). Runs on the devbox or the Mac; installs Playwright
# 1.65.2 once into ~/.cache/breinz-render-icon, shared with breinz, so the repo carries no Node package.
#
#   scripts/render-icon.sh
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
PLAYWRIGHT_DIR=${PLAYWRIGHT_DIR:-$HOME/.cache/breinz-render-icon}

if [ ! -d "$PLAYWRIGHT_DIR/node_modules/playwright" ]; then
  mkdir -p "$PLAYWRIGHT_DIR"
  npm install --prefix "$PLAYWRIGHT_DIR" --no-save --silent playwright@1.65.2
  npx --prefix "$PLAYWRIGHT_DIR" playwright install chromium
fi

PLAYWRIGHT_DIR="$PLAYWRIGHT_DIR" node "$ROOT/scripts/render-icon.mjs"
