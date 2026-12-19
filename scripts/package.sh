#!/bin/zsh
# Builds Kairo in Release mode and packages it for download:
#   dist/Kairo.dmg  – disk image with a drag-to-Applications shortcut
#   dist/Kairo.zip  – zipped app, as an alternative
# Usage: ./scripts/package.sh
set -euo pipefail

ROOT="${0:A:h:h}"
BUILD="$ROOT/build"
DIST="$ROOT/dist"

echo "Building Kairo (Release)…"
xcodebuild -project "$ROOT/Kairo.xcodeproj" -scheme Kairo -configuration Release \
  -derivedDataPath "$BUILD" build -quiet

APP="$BUILD/Build/Products/Release/Kairo.app"
rm -rf "$DIST" && mkdir -p "$DIST"
cp -R "$APP" "$DIST/"

echo "Creating Kairo.zip…"
(cd "$DIST" && ditto -c -k --keepParent Kairo.app Kairo.zip)

echo "Creating Kairo.dmg…"
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Kairo" -srcfolder "$STAGE" -ov -format UDZO "$DIST/Kairo.dmg" -quiet
rm -rf "$STAGE"

echo "Done:"
ls -lh "$DIST"
