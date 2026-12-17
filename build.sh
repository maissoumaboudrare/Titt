#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
stage="$(mktemp -d "$PWD/build/compile.XXXXXX")"
app="$stage/Titt.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
cp Resources/Titt.icns "$app/Contents/Resources/"
xcrun clang -arch arm64 -mmacosx-version-min=14.0 -O2 -c Sources/PTY.c -o "$stage/pty.o"
xcrun clang -arch arm64 -mmacosx-version-min=14.0 -O2 -c Sources/Meter.c -o "$stage/meter.o"
swiftc -import-objc-header Sources/Bridge.h "$stage/meter.o" "$stage/pty.o" -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path "$PWD/build/cache" -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/Titt"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ -d build/Titt.app ]]; then mv build/Titt.app "$stage/previous.app"; fi
mv "$app" build/Titt.app
echo "build/Titt.app · Apple Silicon"
