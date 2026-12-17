#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  --test-staging)
    # Strictly local fixture. No home folder, launcher or arbitrary destination.
    [[ "$PWD" == */build/install-check.??????/release && "$(pwd -P)" == "$PWD" ]] || exit 64
    [[ -d ./test-target && ! -L ./test-target && -f ./test-target/.fixture ]] || exit 64
    base="$PWD/test-target"
    ;;
  ""|--no-open) base="$HOME/Applications" ;;
  *) exit 64 ;;
esac
target="$base/Titt.app"
if [[ -d Titt.app ]]; then
  sourceApp=Titt.app
else
  bash test.sh
  bash build.sh
  sourceApp=build/Titt.app
fi
if [[ "$(uname -m)" != arm64 ]]; then echo "Mac Apple Silicon requis."; exit 1; fi
if (( $(sw_vers -productVersion | cut -d. -f1) < 14 )); then echo "macOS 14 minimum."; exit 1; fi
valid_name() {
  [[ ! -L "$1" && -d "$1" && "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$1/Contents/Info.plist")" == com.imiximik.titt ]]
}
valid_name "$sourceApp" || { echo "Source invalide."; exit 1; }
codesign --verify --strict "$sourceApp"
if [[ -e "$target" || -L "$target" ]]; then
  valid_name "$target" || { echo "Destination occupée. Aucun changement."; exit 1; }
  if [[ "${1:-}" != --test-staging ]] && pgrep -x Titt >/dev/null; then echo "Quitte Titt depuis le menu de l’œil."; exit 1; fi
fi
mkdir -p "$base"
stage="$(mktemp -d "$base/.Titt-stage.XXXXXX")"
backup=""
placed=0
restore() {
  local result=$?
  trap - EXIT INT TERM
  if [[ "$placed" == 1 && -d "$target" ]]; then
    mv "$target" "$stage/non-validee.app"
    echo "Copie non validée conservée dans $stage"
  fi
  if [[ -n "$backup" && -d "$backup" && ! -e "$target" ]]; then
    mv "$backup" "$target"
    echo "Version précédente restaurée."
  fi
  rmdir "$stage" 2>/dev/null || true
  exit "$result"
}
trap restore EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
ditto "$sourceApp" "$stage/Titt.app"
codesign --verify --strict "$stage/Titt.app"
if [[ -e "$target" ]]; then
  backup="$base/Titt-$(date +%Y%m%d-%H%M%S)-$$-backup.app"
  [[ ! -e "$backup" && ! -L "$backup" ]] || exit 1
  mv "$target" "$backup"
  echo "Sauvegarde dans $backup"
fi
mv "$stage/Titt.app" "$target"
placed=1
codesign --verify --strict "$target"
echo "Contrôle du démarrage, de l’ouverture et du repli…"
"$target/Contents/MacOS/Titt" --verify-launch
trap - EXIT INT TERM
rmdir "$stage"
echo "Installation validée dans $target"
if [[ -z "${1:-}" ]]; then open "$target"; fi
