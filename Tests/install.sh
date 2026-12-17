#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
root="$(mktemp -d "$PWD/build/install-check.XXXXXX")"
mkdir -p "$root/release/test-target"
touch "$root/release/test-target/.fixture"
cp Installer.command "$root/release/"
ditto build/Titt.app "$root/release/Titt.app"
cd "$root/release"
target="$root/release/test-target/Titt.app"
bash Installer.command --test-staging
codesign --verify --strict "$target"
touch "$target/old-marker"
bash Installer.command --test-staging
test ! -e "$target/old-marker"
test -f ./test-target/*-backup.app/old-marker
echo "Installation et mise à jour OK"
touch "$target/restore-marker"
# A signed fixture deliberately returns a failed graphical check.
printf 'int main(void){return 13;}\n' > "$root/failure.c"
xcrun clang -arch arm64 "$root/failure.c" -o Titt.app/Contents/MacOS/Titt
codesign --force --sign - Titt.app
if bash Installer.command --test-staging; then exit 1; fi
test -f "$target/restore-marker"
cmp "$target/Contents/MacOS/Titt" ../../Titt.app/Contents/MacOS/Titt
echo "Restauration OK"
printf x >> Titt.app/Contents/MacOS/Titt
if bash Installer.command --test-staging; then exit 1; fi
test -f "$target/restore-marker"
echo "Rejet d’une signature endommagée OK"
