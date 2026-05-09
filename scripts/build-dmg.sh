#!/bin/sh
set -eu

APP_NAME="$1"
VERSION="$2"
PKG_PATH="$3"
DMG_PATH="$4"

DMG_ROOT="build/dmg-root"
VOLUME_NAME="$APP_NAME $VERSION"

rm -rf "$DMG_ROOT" "$DMG_PATH"
mkdir -p "$DMG_ROOT"

cp "$PKG_PATH" "$DMG_ROOT/"
cp README.md "$DMG_ROOT/README.txt"
cat > "$DMG_ROOT/Uninstall.txt" <<EOF
To uninstall ResoSwitch, run:

/Applications/ResoSwitch/ResoSwitch Uninstaller.command

The uninstaller removes the app, the installer receipt, and the login item registration.
It leaves preferences in place so favorites survive reinstalling.
EOF

hdiutil create \
  -volname "$VOLUME_NAME" \
  -srcfolder "$DMG_ROOT" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

echo "Created $DMG_PATH"
