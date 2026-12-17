#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
xcrun clang -Wall -Wextra -arch arm64 -mmacosx-version-min=14.0 -c Sources/PTY.c -o build/pty-test.o
swiftc -target arm64-apple-macosx14.0 -module-cache-path build/cache -import-objc-header Sources/PTY.h build/pty-test.o Sources/Terminal.swift Tests/Terminal/main.swift -o build/terminal-test
build/terminal-test
