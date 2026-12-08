#!/bin/bash
# Looks inside a built Sudoku archive and checks that it is the app the
# App Store expects: the right id, name, version and build, the AdMob app
# id filled in, and everything Apple asks of an upload present.
#
#     check_archive.sh <Runner.xcarchive> <bundle id> <version> <build>
#
# Used by CI (on every pull request) and by the TestFlight workflow (just
# before uploading). It catches a setting that did not make it from
# lib/store_config.dart into the app, which only shows in a real build.
set -euo pipefail

archive="$1"; want_id="$2"; want_version="$3"; want_build="$4"
app="$archive/Products/Applications/Runner.app"
plist="$app/Info.plist"
[ -f "$plist" ] || { echo "::error::No app in $archive"; exit 1; }

value() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null || true; }
failed=0
expect() { # name, actual, wanted
  if [ "$2" = "$3" ]; then
    echo "ok   $1 = $2"
  else
    echo "::error::$1 is '$2', expected '$3'"; failed=1
  fi
}

expect "bundle id" "$(value CFBundleIdentifier)" "$want_id"
expect "version" "$(value CFBundleShortVersionString)" "$want_version"
expect "build" "$(value CFBundleVersion)" "$want_build"
expect "name under the icon" "$(value CFBundleDisplayName)" "$(sed -n 's/^APP_DISPLAY_NAME = //p' ios/Flutter/Store.xcconfig)"
expect "AdMob app id" "$(value GADApplicationIdentifier)" "$(sed -n 's/^ADMOB_APP_ID = //p' ios/Flutter/Store.xcconfig)"
expect "export compliance (uses no own encryption)" "$(value ITSAppUsesNonExemptEncryption)" "false"
expect "device family (1 = iPhone)" "$(value UIDeviceFamily:0)" "1"
expect "second device family" "$(value UIDeviceFamily:1)" ""
expect "launch screen" "$(value UILaunchStoryboardName)" "LaunchScreen"
expect "orientation" "$(value UISupportedInterfaceOrientations:0)" "UIInterfaceOrientationPortrait"

case "$(value GADApplicationIdentifier)" in
  ca-app-pub-*~*) ;;
  *) echo "::error::The AdMob app id did not reach the app (the ads SDK would stop the app at launch)"; failed=1 ;;
esac
if [ -z "$(value NSUserTrackingUsageDescription)" ]; then
  echo "::error::No tracking explanation (NSUserTrackingUsageDescription)"; failed=1
else
  echo "ok   tracking explanation present"
fi
networks=$(/usr/libexec/PlistBuddy -c "Print :SKAdNetworkItems" "$plist" 2>/dev/null | grep -c skadnetwork || true)
if [ "$networks" -ge 49 ]; then
  echo "ok   $networks ad networks listed (SKAdNetworkItems)"
else
  echo "::error::Only $networks SKAdNetworkItems"; failed=1
fi
# The icons are compiled into Assets.car; the app names them here.
if [ -f "$app/Assets.car" ] && [ -n "$(value CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName)" ]; then
  echo "ok   app icon compiled in"
else
  echo "::error::No app icon in the app"; failed=1
fi
exit $failed
