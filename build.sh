#!/bin/zsh
# Builds Till.app into ./build and (optionally) installs it to /Applications.
set -euo pipefail
cd "$(dirname "$0")"

if [[ ! -f Resources/AppIcon.icns ]]; then
  swift Tools/MakeIcon.swift
  iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
  rm -rf Resources/AppIcon.iconset
fi

swift build -c release 2>&1 | tail -5

APP="build/Till.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/Till" "$APP/Contents/MacOS/Till"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
echo -n "APPL????" > "$APP/Contents/PkgInfo"
xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x Till 2>/dev/null || true
  sleep 1
  rm -rf "/Applications/Till.app"
  cp -R "$APP" "/Applications/Till.app"
  open "/Applications/Till.app"
  echo "Installed and launched /Applications/Till.app"
fi
