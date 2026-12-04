#!/bin/zsh
# Builds a universal Till.app and zips it into dist/ for a GitHub release.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --arch arm64 --arch x86_64 2>&1 | tail -1

APP="dist/Till.app"
rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Till" "$APP/Contents/MacOS/Till"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
echo -n "APPL????" > "$APP/Contents/PkgInfo"
xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
ditto -c -k --sequesterRsrc --keepParent "$APP" dist/Till.zip
lipo -archs "$APP/Contents/MacOS/Till"
ls -lh dist/Till.zip
