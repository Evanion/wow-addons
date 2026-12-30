#!/usr/bin/env bash
# Write the file Fight Review loads but does not commit: Generated/Consumables.lua. Run it after a clone; CI and the
# release run it before the tests and the zip.
#   bash scripts/fetch-libs.sh && bash scripts/generate.sh && luacheck . && busted && stylua --check .
set -euo pipefail
cd "$(dirname "$0")/.."
python=python3
"$python" -c "" 2>/dev/null || python=python # Git Bash on Windows
"$python" scripts/build-consumables.py
