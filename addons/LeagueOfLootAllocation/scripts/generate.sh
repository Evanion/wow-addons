#!/usr/bin/env bash
# Write the files LOLA loads but does not commit: Generated/LootScales.lua, from the data and the default scales. Run
# it after a clone, and after either changes; CI and the release run it before the tests and the zip.
#   bash scripts/fetch-libs.sh && bash scripts/generate.sh && luacheck . && busted && stylua --check .
set -euo pipefail
cd "$(dirname "$0")/.."
lua=lua5.1
if ! command -v lua5.1 >/dev/null; then
  command -v wsl >/dev/null || { echo "needs lua5.1" >&2; exit 1; }
  lua="wsl lua5.1" # Git Bash on Windows
fi
mkdir -p Generated
$lua scripts/loot-scales.lua
echo "Generated/LootScales.lua: ok"
