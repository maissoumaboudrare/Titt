#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
out="$(mktemp -d "$PWD/build/clip.XXXXXX")"
swiftc -module-cache-path build/cache -target arm64-apple-macosx14.0 Sources/FileCore.swift Sources/Video.swift Tests/Video/Clip.swift -o build/video-test
build/video-test "$out"
