#!/bin/sh
# Builds an unsigned (ad-hoc signed) "Subscription Tracker.app" with its widget, and packs it as a zip and a DMG in ./dist.
# This is what the GitHub release ships. It needs Xcode and XcodeGen (brew install xcodegen), but no Apple account.
# Usage: ./scripts/build-unsigned.sh [VERSION]
set -eu
cd "$(dirname "$0")/.."
VERSION="${1:-$(sed -n 's/.*MARKETING_VERSION: "\(.*\)"/\1/p' project.yml)}"
xcodegen generate >/dev/null
rm -rf build/unsigned dist
xcodebuild -project SubscriptionTracker.xcodeproj -scheme SubscriptionTracker -configuration Release \
  -derivedDataPath build/unsigned -destination 'generic/platform=macOS' \
  MARKETING_VERSION="$VERSION" ENTITLEMENTS_SUFFIX=-Unsigned APP_GROUP= ENABLE_HARDENED_RUNTIME=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
  build
APP="build/unsigned/Build/Products/Release/Subscription Tracker.app"
[ -d "$APP/Contents/PlugIns/SubscriptionTrackerWidgets.appex" ] || { echo "Build failed: no widget in the app." >&2; exit 1; }
codesign --verify --deep --strict "$APP"
codesign -d --entitlements - "$APP/Contents/PlugIns/SubscriptionTrackerWidgets.appex"
mkdir -p dist
NAME="Subscription-Tracker-$VERSION"
ditto -c -k --sequesterRsrc --keepParent "$APP" "dist/$NAME.zip"
STAGE=build/dmg
rm -rf "$STAGE" && mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Subscription Tracker" -srcfolder "$STAGE" -ov -format UDZO "dist/$NAME.dmg" >/dev/null
(cd dist && shasum -a 256 ./* > SHA256SUMS.txt)
ls -l dist
