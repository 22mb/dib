#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
app=dist/dib.app

swift build -c release

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/"
cp .build/release/dib "$app/Contents/MacOS/"
cp icon/AppIcon.icns bin/dib "$app/Contents/Resources/"
codesign --force --sign - "$app"
