#!/bin/sh
# Builds Subscription Tracker signed with your own Apple team and installs it in ~/Applications.
# Signed builds share the list with the widget through an App Group. Needs Xcode, XcodeGen (brew install xcodegen)
# and an Apple ID added in Xcode > Settings > Accounts (a free one is enough, but its signature lasts 7 days).
# Usage: ./scripts/install.sh [TEAM_ID]
set -eu
cd "$(dirname "$0")/.."
TEAM="${1:-$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null | sed -n 's/.*teamID = \([A-Z0-9]*\);.*/\1/p' | head -1)}"
if [ -z "$TEAM" ]; then
  echo "No Apple team found. Open Xcode > Settings > Accounts, add your Apple ID, then run this again." >&2
  exit 1
fi
xcodegen generate >/dev/null
xcodebuild -project SubscriptionTracker.xcodeproj -scheme SubscriptionTracker -configuration Release -derivedDataPath build/xcode \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM" CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)" build | grep -E "error|BUILD" || true
BUILT="build/xcode/Build/Products/Release/Subscription Tracker.app"
[ -d "$BUILT/Contents/PlugIns/SubscriptionTrackerWidgets.appex" ] || { echo "Build failed." >&2; exit 1; }
pkill -f "Subscription Tracker.app/Contents/MacOS/Subscription Tracker" 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/Subscription Tracker.app"
cp -R "$BUILT" "$HOME/Applications/"
# macOS keeps the old widget process and its cached description alive across an update. Stop it and register
# the new copy, or the desktop keeps drawing the previous version.
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREGISTER" -u "$BUILT" 2>/dev/null || true
"$LSREGISTER" -f "$HOME/Applications/Subscription Tracker.app"
pkill -f "SubscriptionTrackerWidgets.appex/Contents/MacOS/SubscriptionTrackerWidgets" 2>/dev/null || true
pluginkit -e use -i com.sezer.subscriptiontracker.widgets 2>/dev/null || true
open "$HOME/Applications/Subscription Tracker.app"
echo "Installed. Right-click the desktop > Edit Widgets and search for Subscription Tracker."
