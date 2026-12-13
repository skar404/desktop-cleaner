#!/usr/bin/env bash
# Builds Desktop Cleaner.app, signs it with Developer ID, notarizes it, and zips it for a GitHub Release.
#
# Notarization uses the Apple ID signed in to Xcode (Settings → Accounts).
#
# Usage:
#   scripts/release.sh
set -euo pipefail

cd "$(dirname "$0")/.."

settings=$(xcodebuild -project clean.xcodeproj -target clean -showBuildSettings 2>/dev/null)
VERSION=$(awk -F' = ' '/ MARKETING_VERSION /{print $2; exit}' <<<"$settings")
TEAM_ID=$(awk -F' = ' '/ DEVELOPMENT_TEAM /{print $2; exit}' <<<"$settings")

BUILD=build/release
ARCHIVE="$BUILD/clean.xcarchive"
EXPORT="$BUILD/export"
APP="$EXPORT/Desktop Cleaner.app"
ZIP="dist/DesktopCleaner-$VERSION.zip"

rm -rf "$BUILD" && mkdir -p "$BUILD" dist

xcodebuild -project clean.xcodeproj -scheme clean -configuration Release \
  -destination 'generic/platform=macOS' -archivePath "$ARCHIVE" archive

cat > "$BUILD/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>developer-id</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>signingStyle</key><string>automatic</string>
  <key>destination</key><string>upload</string>
</dict>
</plist>
EOF

# Sign and upload to the notary service.
xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$BUILD/ExportOptions.plist" -exportPath "$BUILD/upload" \
  -allowProvisioningUpdates

# Wait for notarization, then export the stapled app.
for _ in $(seq 1 60); do
  if xcodebuild -exportNotarizedApp -archivePath "$ARCHIVE" -exportPath "$EXPORT" >"$BUILD/notarized.log" 2>&1; then
    break
  fi
  sleep 15
done
[[ -d "$APP" ]] || { cat "$BUILD/notarized.log"; echo "Notarization did not finish" >&2; exit 1; }

xcrun stapler validate "$APP"
spctl --assess --type execute --verbose "$APP"

rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo
echo "version: $VERSION"
echo "zip:     $ZIP"
echo "sha256:  $(shasum -a 256 "$ZIP" | awk '{print $1}')"
