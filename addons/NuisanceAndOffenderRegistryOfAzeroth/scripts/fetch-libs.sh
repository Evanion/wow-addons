#!/usr/bin/env bash
# Put the embedded libraries into Libs/ for local development; tools/package.sh takes them from there.
#   bash scripts/fetch-libs.sh && luacheck . && busted && stylua --check .
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p Libs
# the look the addons share, from this repository: run this again after changing it (shared/README.md)
rm -rf Libs/EvanionUI
cp -r ../../shared/EvanionUI Libs/EvanionUI
echo "Libs/EvanionUI: ok"
