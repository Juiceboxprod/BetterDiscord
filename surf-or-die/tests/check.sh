#!/usr/bin/env bash
# Format check, strict type check, headless tests and place build.
# Needs on PATH: stylua, rojo, luau-lsp, luau, python3. Set ROBLOX_TYPES to luau-lsp's globalTypes.d.luau.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ROBLOX_TYPES:?set ROBLOX_TYPES to the path of globalTypes.d.luau}"
stylua --check src tests/*.spec.luau
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions="$ROBLOX_TYPES" --sourcemap=sourcemap.json src
python3 tests/run.py
mkdir -p build
rojo build -o build/SurfOrDie.rbxlx
