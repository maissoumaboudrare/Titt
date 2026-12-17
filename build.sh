#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/Titt.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
swiftc -swift-version 5 -target arm64-apple-macosx14.0 -module-cache-path "$PWD/build/cache" -O Sources/*.swift -o "$app/Contents/MacOS/Titt"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
