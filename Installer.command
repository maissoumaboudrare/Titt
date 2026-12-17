#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
target="$HOME/Applications/Titt.app"
if [[ -e "$target" ]]; then
 echo "Titt existe déjà. Quitte Titt et déplace l’ancienne app dans la Corbeille avant de relancer."
 exit 1
fi
if [[ ! -d Titt.app ]]; then
 bash test.sh
 bash build.sh
 sourceApp=build/Titt.app
else
 sourceApp=Titt.app
fi
codesign --verify --strict "$sourceApp"
mkdir -p "$HOME/Applications"
ditto "$sourceApp" "$target"
codesign --verify --strict "$target"
open "$target"
