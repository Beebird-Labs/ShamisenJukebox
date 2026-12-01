#!/bin/zsh
# Builds Shamisen Jukebox.app into ./build and signs it.
# Signing with your Apple Development identity (if present) keeps macOS
# permission grants (Music automation, Photos) across rebuilds.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP="build/Shamisen Jukebox.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/ShamisenJukebox "$APP/Contents/MacOS/"
cp Support/Info.plist "$APP/Contents/"

IDENTITY="${SIGN_IDENTITY:-$(security find-identity -p codesigning -v | awk -F'"' '/Apple Development/ {print $2; exit}')}"
IDENTITY="${IDENTITY:--}"
codesign --force --options runtime --entitlements Support/ShamisenJukebox.entitlements --sign "$IDENTITY" "$APP"

echo "Built $APP (signed with: $IDENTITY)"
if [[ "${1:-}" == "--run" ]]; then
    # Quit a running copy first, otherwise `open` just brings the old build forward.
    osascript -e 'tell application id "org.shamisen.jukebox" to quit' 2>/dev/null || true
    while pgrep -x ShamisenJukebox >/dev/null; do sleep 0.2; done
    open "$APP"
fi
