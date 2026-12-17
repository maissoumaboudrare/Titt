#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
target="$HOME/Applications/Titt.app"
if [[ -d Titt.app ]]; then
 sourceApp=Titt.app
else
 bash test.sh
 bash build.sh
 sourceApp=build/Titt.app
fi
codesign --verify --strict "$sourceApp"
if [[ "$(uname -m)" != arm64 ]]; then echo "Mac Apple Silicon requis."; exit 1; fi
if [[ -e "$target" || -L "$target" ]]; then
 if [[ -L "$target" || "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$target/Contents/Info.plist")" != com.imiximik.titt ]]; then
 echo "Une autre application occupe la destination. Aucun changement.";exit 1
 fi
 if pgrep -x Titt >/dev/null; then echo "Quitte Titt avec le menu de l’œil avant la mise à jour.";exit 1;fi
fi
mkdir -p "$HOME/Applications"
stage="$(mktemp -d "$HOME/Applications/.Titt-stage.XXXXXX")"
ditto "$sourceApp" "$stage/Titt.app"
codesign --verify --strict "$stage/Titt.app"
if [[ -e "$target" ]]; then
 backup="$HOME/Applications/Titt-$(date +%Y%m%d-%H%M%S)-backup.app"
 [[ ! -e "$backup" ]] || exit 1
 mv "$target" "$backup"
 echo "Version précédente conservée dans $backup"
fi
if ! mv "$stage/Titt.app" "$target"; then
 if [[ -n "${backup:-}" ]];then mv "$backup" "$target";fi
 exit 1
fi
rmdir "$stage"
codesign --verify --strict "$target"
echo "Vérification de l’ouverture, du panneau et du repli…"
if ! "$target/Contents/MacOS/Titt" --verify-launch; then
 if [[ -n "${backup:-}" ]];then
  mv "$target" "$HOME/Applications/Titt-$(date +%Y%m%d-%H%M%S)-non-validee-$$.app"
  mv "$backup" "$target"
  echo "Le test graphique a échoué, version précédente restaurée."
 else
  echo "Le test graphique a échoué. L’application est conservée dans $target."
 fi
 exit 1
fi
open "$target"
