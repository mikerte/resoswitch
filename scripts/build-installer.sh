#!/bin/sh
set -eu

APP_NAME="$1"
VERSION="$2"
APP_DIR="$3"
PKG_PATH="$4"

DIST_DIR="$(dirname "$PKG_PATH")"
PACKAGE_ROOT="build/installer-root-$VERSION"
PKG_WORK_DIR="build/pkg-work"
APPLICATIONS_DIR="$PACKAGE_ROOT/Applications"
APP_INSTALL_DIR="$APPLICATIONS_DIR/$APP_NAME"
UNINSTALLER_SOURCE="scripts/uninstall.sh"
UNINSTALLER_NAME="$APP_NAME Uninstaller.command"
COMPONENT_PKG="$PKG_WORK_DIR/$APP_NAME-component.pkg"
COMPONENT_PLIST="$PKG_WORK_DIR/components.plist"
INSTALLER_RESOURCES="resources/installer"
SCRIPTS_DIR="scripts/pkg-scripts"

export COPYFILE_DISABLE=1

rm -rf "$PACKAGE_ROOT" "$PKG_WORK_DIR"
mkdir -p "$APP_INSTALL_DIR" "$DIST_DIR" "$PKG_WORK_DIR"

ditto --norsrc --noextattr "$APP_DIR" "$APP_INSTALL_DIR/$APP_NAME.app"
install -m 755 "$UNINSTALLER_SOURCE" "$APP_INSTALL_DIR/$UNINSTALLER_NAME"
xattr -cr "$PACKAGE_ROOT" 2>/dev/null || true
xattr -dr com.apple.provenance "$PACKAGE_ROOT" 2>/dev/null || true
find "$PACKAGE_ROOT" -exec xattr -d com.apple.provenance {} \; 2>/dev/null || true
find "$PACKAGE_ROOT" -name '._*' -type f -delete

pkgbuild --analyze --root "$PACKAGE_ROOT" "$COMPONENT_PLIST"
plutil -replace 0.BundleIsRelocatable -bool NO "$COMPONENT_PLIST"

pkgbuild \
  --root "$PACKAGE_ROOT" \
  --component-plist "$COMPONENT_PLIST" \
  --identifier "local.resoswitch" \
  --version "$VERSION" \
  --install-location "/" \
  --scripts "$SCRIPTS_DIR" \
  "$COMPONENT_PKG"

productbuild \
  --distribution "$INSTALLER_RESOURCES/Distribution.xml" \
  --resources "$INSTALLER_RESOURCES" \
  --package-path "$PKG_WORK_DIR" \
  "$PKG_PATH"

echo "Created $PKG_PATH"
