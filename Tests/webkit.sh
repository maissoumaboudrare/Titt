#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -module-cache-path build/cache -target arm64-apple-macosx14.0 Sources/Deezer.swift Tests/WebKit/main.swift -o build/webkit-test
build/webkit-test
