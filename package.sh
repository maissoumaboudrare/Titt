#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ -z "$(git status --porcelain)" ]] || { echo "Valider les sources avant la distribution."; exit 1; }
app=build/Titt.app
codesign --verify --strict "$app"
cmp Info.plist "$app/Contents/Info.plist"
folder="Titt-$version-arm64"
out="$(mktemp -d "$PWD/build/distribution.XXXXXX")"
release="$out/$folder"
mkdir -p "$release"
ditto --noextattr --noqtn "$app" "$release/Titt.app"
cp Installer.command README.md LICENSE CHANGELOG.md "$release/"
cp -R docs "$release/"
codesign --verify --strict "$release/Titt.app"
git archive --prefix=Titt/ -o "$out/Titt-Sources-$version.zip" HEAD
cd "$out"
ditto -c -k --noextattr --noqtn --keepParent "$folder" "$folder.zip"
unzip -tq "$folder.zip"
unzip -tq "Titt-Sources-$version.zip"
ditto -x -k "$folder.zip" extracted
codesign --verify --strict "extracted/$folder/Titt.app"
test -x "extracted/$folder/Installer.command"
echo "$out"
hdiutil create -quiet -volname "Titt $version" -fs HFS+ -srcfolder "$folder" -format UDZO "$folder.dmg"
hdiutil verify "$folder.dmg"
shasum -a 256 "$folder.zip" "$folder.dmg" "Titt-Sources-$version.zip" > SHA256SUMS
shasum -a 256 -c SHA256SUMS
