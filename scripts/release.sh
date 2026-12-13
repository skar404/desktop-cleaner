#!/usr/bin/env bash
# Собирает, подписывает Developer ID, нотаризует и упаковывает clean.app в zip для GitHub Release.
#
# Использование:
#   NOTARY_PROFILE=<профиль notarytool> scripts/release.sh
#
# Профиль создаётся один раз:
#   xcrun notarytool store-credentials <профиль> --apple-id <apple-id> --team-id <team-id>
set -euo pipefail

cd "$(dirname "$0")/.."

: "${NOTARY_PROFILE:?Задайте NOTARY_PROFILE — имя профиля xcrun notarytool}"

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

# Нотаризация: отправляем zip, затем прикрепляем тикет к .app.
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
