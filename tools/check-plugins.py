#!/usr/bin/env python3
"""Static checks for the official plugins in plugins/ and compatibility.json."""

from __future__ import annotations

import json
import re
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
        if "syntax" in plugin:
            fail(f"{plugin_id}: [plugin].syntax is removed; use a root [syntax] table")
        syntax = data.get("syntax")
        if not isinstance(syntax, dict):
            fail(f"{plugin_id}: missing [syntax] declaration")
        syntax_file = syntax.get("file")
        if not isinstance(syntax_file, str) or not syntax_file:
            fail(f"{plugin_id}: [syntax].file is required")
        syntax_path = manifest_path.parent / syntax_file
        if not syntax_path.is_file():
            fail(f"{plugin_id}: missing syntax file {syntax_file!r}")
        if syntax_path.stat().st_size > 512 * 1024:
            fail(f"{plugin_id}: syntax file {syntax_file!r} is too large")
        trigger = syntax.get("completion_trigger")
        if trigger is not None and (not isinstance(trigger, str) or not trigger or len(trigger) > 8 or any(c.isspace() for c in trigger)):
            fail(f"{plugin_id}: invalid completion_trigger {trigger!r}")
        rules = tomllib.loads(syntax_path.read_text(encoding="utf-8")).get("rules", [])
        if not rules or len(rules) > 512:
            fail(f"{plugin_id}: syntax file {syntax_file!r} must define 1-512 rules")
        for rule in rules:
            pattern = rule.get("pattern")
            token = rule.get("token")
            if not isinstance(pattern, str) or not pattern:
                fail(f"{plugin_id}: syntax rule missing pattern")
            if not isinstance(token, str) or not re.fullmatch(r"[a-z0-9_-]+", token):
                fail(f"{plugin_id}: invalid syntax token {token!r}")
            if rule.get("sol") not in (None, True, False):
                fail(f"{plugin_id}: syntax rule sol must be boolean")
            try:
                re.compile(pattern)
            except re.error as error:
                fail(f"{plugin_id}: invalid syntax pattern {pattern!r}: {error}")
        completion = plugin.get("completion")
        if completion:
            completion_path = manifest_path.parent / completion
            if not completion_path.is_file():
                fail(f"{plugin_id}: missing completion file {completion!r}")
            tomllib.loads(completion_path.read_text(encoding="utf-8"))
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
