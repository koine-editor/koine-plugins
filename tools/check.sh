#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
python3 tools/check-plugins.py
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
for dir in plugins/*/; do
  id="$(basename "$dir")"
  python3 tools/pack-plugin.py "$dir" -o "$TMP/$id.knx" >/dev/null
  python3 tools/pack-plugin.py --verify "$TMP/$id.knx"
done
echo "check: ok"
