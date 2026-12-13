#!/usr/bin/env bash
# Builds clean.app, signs it with Developer ID, notarizes it, and zips it for a GitHub Release.
#
# Usage:
#   NOTARY_PROFILE=<notarytool profile> scripts/release.sh
#
# Create the profile once:
#   xcrun notarytool store-credentials <profile> --apple-id <apple-id> --team-id <team-id>
set -euo pipefail

cd "$(dirname "$0")/.."

: "${NOTARY_PROFILE:?Set NOTARY_PROFILE to an xcrun notarytool profile name}"

VERSION=$(xcodebuild -project clean.xcodeproj -target clean -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/ MARKETING_VERSION /{print $2; exit}')
TEAM_ID=$(xcodebuild -project clean.xcodeproj -target clean -showBuildSettings 2>/dev/null \
  | awk -F' = ' '/ DEVELOPMENT_TEAM /{print $2; exit}')

BUILD=build/release
ARCHIVE="$BUILD/clean.xcarchive"
EXPORT="$BUILD/export"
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
</dict>
</plist>
EOF

xcodebuild -exportArchive -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$BUILD/ExportOptions.plist" -exportPath "$EXPORT"

APP="$EXPORT/clean.app"

# Notarize the zip, then staple the ticket to the .app.
ditto -c -k --keepParent "$APP" "$BUILD/notarize.zip"
xcrun notarytool submit "$BUILD/notarize.zip" --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$APP"
spctl --assess --type execute --verbose "$APP"

rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo
echo "version: $VERSION"
echo "zip:     $ZIP"
echo "sha256:  $(shasum -a 256 "$ZIP" | awk '{print $1}')"
