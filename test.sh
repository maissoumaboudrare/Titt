#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -module-cache-path build/cache Sources/Core.swift Tests/main.swift -o build/tests
build/tests
plutil -lint Info.plist
if command -v node >/dev/null; then node Tests/deezer.js; fi
bash Tests/terminal.sh
