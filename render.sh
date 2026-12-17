#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc -D DEBUG -module-cache-path build/cache Sources/*.swift -o build/layout
build/layout --smoke
