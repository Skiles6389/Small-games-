#!/bin/bash
# Looks inside a built 2048: Gem Merge archive and checks id, name, version, build,
# AdMob app id, export compliance, and icons.
#
#     check_archive.sh <Runner.xcarchive> <bundle id> <version> <build>
set -euo pipefail

archive="$1"; want_id="$2"; want_version="$3"; want_build="$4"
app="$archive/Products/Applications/Runner.app"
plist="$app/Info.plist"
[ -f "$plist" ] || { echo "::error::No app in $archive"; exit 1; }

value() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist" 2>/dev/null || true; }
failed=0
expect() {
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
# 2048: Gem Merge supports iPhone (1) and may also include iPad (2).
family0="$(value UIDeviceFamily:0)"
if [ "$family0" = "1" ] || [ "$family0" = "2" ]; then
  echo "ok   device family includes $family0"
else
  echo "::error::device family is '$family0', expected 1 (iPhone) or 2 (iPad)"; failed=1
fi
expect "launch screen" "$(value UILaunchStoryboardName)" "LaunchScreen"
case "$(value UISupportedInterfaceOrientations:0)" in
  UIInterfaceOrientationPortrait|UIInterfaceOrientationLandscapeLeft|UIInterfaceOrientationLandscapeRight)
    echo "ok   orientation $(value UISupportedInterfaceOrientations:0)" ;;
  *)
    echo "::error::Unexpected first orientation '$(value UISupportedInterfaceOrientations:0)'"; failed=1 ;;
esac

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
if [ -f "$app/Assets.car" ] && [ -n "$(value CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName)" ]; then
  echo "ok   app icon compiled in"
else
  echo "::error::No app icon in the app"; failed=1
fi
exit $failed
