#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/Titt.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
xcrun clang -arch arm64 -mmacosx-version-min=14.0 -c Sources/PTY.c -o build/pty.o
swiftc -import-objc-header Sources/PTY.h build/pty.o -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path "$PWD/build/cache" -O Sources/*.swift -o "$app/Contents/MacOS/Titt"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
