#!/bin/sh
# Draws the README pictures (docs/images) and the app icon (App/AppIcon.icns) from code, with made-up subscriptions.
# Runs on any Mac with Xcode; the GitHub workflow "Pictures" runs the same thing. Needs the internet for the logos.
set -eu
cd "$(dirname "$0")/.."
swift build -c release --product SubscriptionTrackerApp
BIN="$(swift build -c release --show-bin-path)/SubscriptionTrackerApp"
"$BIN" --render-examples docs/images --render-icon App/icon-1024.png
SET=build/AppIcon.iconset
rm -rf "$SET" && mkdir -p "$SET"
for s in 16 32 128 256 512; do
  sips -z $s $s App/icon-1024.png --out "$SET/icon_${s}x${s}.png" >/dev/null
  d=$((s * 2))
  sips -z $d $d App/icon-1024.png --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o App/AppIcon.icns
echo "Pictures in docs/images, icon in App/AppIcon.icns"
