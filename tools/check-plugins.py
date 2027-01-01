#!/usr/bin/env python3
"""Static checks for the official plugins in plugins/ and compatibility.json."""

from __future__ import annotations

import json
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PLUGINS_DIR = ROOT / "plugins"
COMPAT = ROOT / "compatibility.json"
ALLOWED_CAPABILITIES = {"build", "settings.own", "language", "synctex"}
ALLOWED_KINDS = {"text", "number", "range", "toggle", "select"}


def fail(message: str) -> None:
    print(f"check-plugins: {message}", file=sys.stderr)
    raise SystemExit(1)


def main() -> None:
    compat = json.loads(COMPAT.read_text(encoding="utf-8"))
    host_api = compat["host"]["api"]
    seen_ids: dict[str, str] = {}
    for manifest_path in sorted(PLUGINS_DIR.glob("*/plugin.toml")):
        text = manifest_path.read_text(encoding="utf-8")
        data = tomllib.loads(text)
        plugin = data.get("plugin", {})
        plugin_id = plugin.get("id", "")
        if not plugin_id:
            fail(f"{manifest_path}: missing [plugin].id")
        if plugin_id in seen_ids:
            fail(f"duplicate plugin id {plugin_id} ({seen_ids[plugin_id]} and {manifest_path})")
        seen_ids[plugin_id] = str(manifest_path)
        if plugin.get("api") != host_api:
            fail(f"{plugin_id}: api {plugin.get('api')!r} does not match host {host_api!r}")
        for cap in plugin.get("capabilities", []):
            if cap not in ALLOWED_CAPABILITIES:
                fail(f"{plugin_id}: unknown capability {cap!r}")
        entry = plugin.get("entry", "main.lua")
        if not (manifest_path.parent / entry).is_file():
            fail(f"{plugin_id}: missing entry file {entry!r}")
        for setting in data.get("settings", []):
            if setting.get("kind") not in ALLOWED_KINDS:
                fail(f"{plugin_id}: bad setting kind {setting.get('kind')!r}")
            if setting.get("kind") == "select" and not setting.get("options"):
                fail(f"{plugin_id}: select setting without options")
        if compat.get("plugin_api", {}).get(plugin_id) != plugin.get("api"):
            fail(f"{plugin_id}: compatibility.json plugin_api mismatch")
        if compat.get("plugins", {}).get(plugin_id) != plugin.get("version"):
            fail(f"{plugin_id}: compatibility.json version mismatch")
    for plugin_id in compat.get("plugins", {}):
        if plugin_id not in seen_ids:
            fail(f"compatibility.json lists unknown plugin {plugin_id}")
    print(f"check-plugins: ok ({len(seen_ids)} plugin(s), host api {host_api})")


if __name__ == "__main__":
    main()
