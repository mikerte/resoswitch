#!/bin/sh
set -u

APP_NAME="ResoSwitch"
APP_FOLDER="/Applications/$APP_NAME"
APP_PATH="$APP_FOLDER/$APP_NAME.app"
UNINSTALLER_PATH="$APP_FOLDER/$APP_NAME Uninstaller.command"
FLAT_APP_PATH="/Applications/$APP_NAME.app"
FLAT_UNINSTALLER_PATH="/Applications/$APP_NAME Uninstaller.command"
PACKAGE_ID="local.resoswitch"
OLD_APP_PATH="/Applications/MacResoHelper.app"
OLD_UNINSTALLER_PATH="/Applications/MacResoHelper Uninstaller.command"
OLD_PACKAGE_ID="local.macresohelper"

echo "Uninstalling $APP_NAME..."

osascript -e 'tell application "ResoSwitch" to quit' >/dev/null 2>&1 || true
osascript -e 'tell application "MacResoHelper" to quit' >/dev/null 2>&1 || true
pkill -x "$APP_NAME" >/dev/null 2>&1 || true
pkill -x "MacResoHelper" >/dev/null 2>&1 || true

if [ -x "$APP_PATH/Contents/MacOS/$APP_NAME" ]; then
  "$APP_PATH/Contents/MacOS/$APP_NAME" --unregister-login-item >/dev/null 2>&1 || true
elif [ -x "$FLAT_APP_PATH/Contents/MacOS/$APP_NAME" ]; then
  "$FLAT_APP_PATH/Contents/MacOS/$APP_NAME" --unregister-login-item >/dev/null 2>&1 || true
fi
if [ -x "$OLD_APP_PATH/Contents/MacOS/MacResoHelper" ]; then
  "$OLD_APP_PATH/Contents/MacOS/MacResoHelper" --unregister-login-item >/dev/null 2>&1 || true
fi

NEEDS_ADMIN=0

if { [ -d "$APP_FOLDER" ] || [ -d "$FLAT_APP_PATH" ] || [ -d "$OLD_APP_PATH" ]; } && [ ! -w "/Applications" ]; then
  NEEDS_ADMIN=1
fi

if [ "$NEEDS_ADMIN" -eq 0 ]; then
  if [ -d "$APP_FOLDER" ] || [ -d "$FLAT_APP_PATH" ] || [ -d "$OLD_APP_PATH" ]; then
    rm -rf "$APP_FOLDER" "$FLAT_APP_PATH" "$OLD_APP_PATH" 2>/dev/null || NEEDS_ADMIN=1
  fi
  if pkgutil --pkg-info "$PACKAGE_ID" >/dev/null 2>&1; then
    pkgutil --forget "$PACKAGE_ID" >/dev/null 2>&1 || NEEDS_ADMIN=1
  fi
  if pkgutil --pkg-info "$OLD_PACKAGE_ID" >/dev/null 2>&1; then
    pkgutil --forget "$OLD_PACKAGE_ID" >/dev/null 2>&1 || NEEDS_ADMIN=1
  fi
  if [ -f "$UNINSTALLER_PATH" ] || [ -f "$FLAT_UNINSTALLER_PATH" ] || [ -f "$OLD_UNINSTALLER_PATH" ]; then
    rm -f "$UNINSTALLER_PATH" "$FLAT_UNINSTALLER_PATH" "$OLD_UNINSTALLER_PATH" 2>/dev/null || NEEDS_ADMIN=1
  fi
fi

if [ "$NEEDS_ADMIN" -eq 1 ]; then
  echo "Administrator permission is needed to remove files from Applications."
  osascript <<EOF
do shell script "/bin/rm -rf '/Applications/ResoSwitch' '/Applications/ResoSwitch.app' '/Applications/ResoSwitch Uninstaller.command' '/Applications/MacResoHelper.app' '/Applications/MacResoHelper Uninstaller.command'; /usr/sbin/pkgutil --forget local.resoswitch >/dev/null 2>&1 || true; /usr/sbin/pkgutil --forget local.macresohelper >/dev/null 2>&1 || true" with administrator privileges
EOF
fi

echo "Uninstall complete."
echo "You can close this window."
