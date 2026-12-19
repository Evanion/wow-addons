#!/usr/bin/env bash
# Write the files LOLA loads but does not commit, from the data and the default scales: Generated/LootScales.lua, and
# Generated/Damage.lua, which also takes the simulations in scripts/analysis. Run it after a clone, and after any of
# them changes; CI and the release run it before the tests and the zip.
#   bash scripts/fetch-libs.sh && bash scripts/generate.sh && luacheck . && busted && stylua --check .
set -euo pipefail
cd "$(dirname "$0")/.."
lua=lua5.1
if ! command -v lua5.1 >/dev/null; then
  command -v wsl >/dev/null || { echo "needs lua5.1" >&2; exit 1; }
  lua="wsl lua5.1" # Git Bash on Windows
fi
mkdir -p Generated
$lua scripts/loot-scales.lua &
loot=$!
$lua scripts/damage-curves.lua
echo "Generated/Damage.lua: ok"
wait "$loot"
echo "Generated/LootScales.lua: ok"
