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
ALLOWED_CAPABILITIES = {
    "build",
    "settings.own",
    "language",
    "synctex",
    "network.http",
    "document.read",
    "document.write",
    "ui.panel",
    "ui.notify",
    "data.own",
}
ALLOWED_KINDS = {"text", "number", "range", "toggle", "select", "directory", "file"}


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
        langs = plugin.get("langs", [])
        if langs:
            if not isinstance(langs, list) or len(langs) > 32:
                fail(f"{plugin_id}: langs must be a list of locale tags")
            for tag in langs:
                if not isinstance(tag, str) or not re.fullmatch(r"[A-Za-z][A-Za-z0-9_-]{0,19}", tag):
                    fail(f"{plugin_id}: invalid language tag {tag!r}")
            if "en" not in langs:
                fail(f"{plugin_id}: langs must include 'en' as fallback")
            lang_dir = manifest_path.parent / "lang"
            if lang_dir.is_dir():
                for lang_file in sorted(lang_dir.glob("*.toml")):
                    if lang_file.stem not in langs:
                        fail(f"{plugin_id}: lang/{lang_file.name} is not declared in langs")
                    try:
                        table = tomllib.loads(lang_file.read_text(encoding="utf-8"))
                    except Exception as error:
                        fail(f"{plugin_id}: invalid lang/{lang_file.name}: {error}")
                    for key, value in table.items():
                        if not isinstance(value, str):
                            fail(f"{plugin_id}: lang/{lang_file.name} key {key!r} must be a string")
                        if key not in ("name", "description"):
                            key_vars = sorted(re.findall(r"\{[a-zA-Z0-9_]+\}", key))
                            value_vars = sorted(re.findall(r"\{[a-zA-Z0-9_]+\}", value))
                            if key_vars != value_vars:
                                fail(f"{plugin_id}: lang/{lang_file.name} placeholder mismatch for {key!r}")
        lua_keys = set()
        for lua_path in sorted(manifest_path.parent.rglob("*.lua")):
            lua_text = lua_path.read_text(encoding="utf-8")
            lua_keys.update(re.findall(r'\bT\("([^"]+)"\)', lua_text))
        if lua_keys:
            for lang_file in sorted((manifest_path.parent / "lang").glob("*.toml")):
                if lang_file.stem == "en":
                    continue
                table = tomllib.loads(lang_file.read_text(encoding="utf-8"))
                missing_keys = sorted(key for key in lua_keys if key not in table)
                if missing_keys:
                    fail(f"{plugin_id}: lang/{lang_file.name} missing T() translations: {missing_keys}")
        if "syntax" in plugin:
            fail(f"{plugin_id}: [plugin].syntax is removed; use a root [syntax] table")
        if "language" not in plugin.get("capabilities", []):
            completion = plugin.get("completion")
            if completion:
                completion_path = manifest_path.parent / completion
                if not completion_path.is_file():
                    fail(f"{plugin_id}: missing completion file {completion!r}")
            for setting in data.get("settings", []):
                if setting.get("kind") not in ALLOWED_KINDS:
                    fail(f"{plugin_id}: bad setting kind {setting.get('kind')!r}")
                if setting.get("kind") == "select" and not setting.get("options"):
                    fail(f"{plugin_id}: select setting without options")
                if setting.get("kind") == "directory" and not setting.get("accept"):
                    fail(f"{plugin_id}: directory setting without accept extensions")
            if compat.get("plugin_api", {}).get(plugin_id) != plugin.get("api"):
                fail(f"{plugin_id}: compatibility.json plugin_api mismatch")
            if compat.get("plugins", {}).get(plugin_id) != plugin.get("version"):
                fail(f"{plugin_id}: compatibility.json version mismatch")
            continue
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
        syntax_data = tomllib.loads(syntax_path.read_text(encoding="utf-8"))
        rules = syntax_data.get("rules", [])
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
        newline_rules = syntax_data.get("newline", [])
        if not isinstance(newline_rules, list) or len(newline_rules) > 64:
            fail(f"{plugin_id}: syntax file {syntax_file!r} must define at most 64 newline rules")
        for rule in newline_rules:
            pattern = rule.get("pattern")
            insert = rule.get("insert")
            if not isinstance(pattern, str) or not pattern:
                fail(f"{plugin_id}: newline rule missing pattern")
            if not isinstance(insert, str) or not insert or len(insert) > 256 or "\n" in insert:
                fail(f"{plugin_id}: invalid newline insert {insert!r}")
            try:
                re.compile(pattern)
            except re.error as error:
                fail(f"{plugin_id}: invalid newline pattern {pattern!r}: {error}")
        for rule in syntax_data.get("indent", []):
            pattern = rule.get("pattern") if isinstance(rule, dict) else None
            if not isinstance(pattern, str) or not pattern:
                fail(f"{plugin_id}: indent rule missing pattern")
            try:
                re.compile(pattern)
            except re.error as error:
                fail(f"{plugin_id}: invalid indent pattern {pattern!r}: {error}")
        if len(syntax_data.get("indent", [])) > 32:
            fail(f"{plugin_id}: too many indent rules")
        environments = syntax_data.get("environment", [])
        if not isinstance(environments, list) or len(environments) > 8:
            fail(f"{plugin_id}: must define at most 8 environment rules")
        for rule in environments:
            for field in ("begin", "end"):
                pattern = rule.get(field) if isinstance(rule, dict) else None
                if not isinstance(pattern, str) or not pattern:
                    fail(f"{plugin_id}: environment rule missing {field}")
                try:
                    compiled = re.compile(pattern)
                except re.error as error:
                    fail(f"{plugin_id}: invalid environment {field} pattern {pattern!r}: {error}")
                if compiled.groups < 1:
                    fail(f"{plugin_id}: environment {field} pattern needs a capture group")
            prefix = rule.get("end_prefix")
            if prefix is not None:
                if not isinstance(prefix, str) or not prefix:
                    fail(f"{plugin_id}: invalid environment end_prefix {prefix!r}")
                try:
                    re.compile(prefix)
                except re.error as error:
                    fail(f"{plugin_id}: invalid environment end_prefix {prefix!r}: {error}")
        pairs = syntax_data.get("pair", [])
        if not isinstance(pairs, list) or len(pairs) > 16:
            fail(f"{plugin_id}: must define at most 16 delimiter pairs")
        for rule in pairs:
            op = rule.get("open") if isinstance(rule, dict) else None
            cl = rule.get("close") if isinstance(rule, dict) else None
            if not isinstance(op, str) or not isinstance(cl, str) or len(op) != 1 or len(cl) != 1 or op == cl:
                fail(f"{plugin_id}: invalid delimiter pair {rule!r}")
        word_chars = syntax_data.get("word_chars")
        if word_chars is not None and (not isinstance(word_chars, str) or len(word_chars.strip()) > 32 or any(c.isspace() for c in word_chars.strip())):
            fail(f"{plugin_id}: invalid word_chars {word_chars!r}")
        line_comment = syntax_data.get("line_comment")
        if line_comment is not None and (not isinstance(line_comment, str) or not line_comment.strip() or len(line_comment) > 8 or "\n" in line_comment):
            fail(f"{plugin_id}: invalid line_comment {line_comment!r}")
        completion = plugin.get("completion")
        if completion:
            completion_path = manifest_path.parent / completion
            if not completion_path.is_file():
                fail(f"{plugin_id}: missing completion file {completion!r}")
            tomllib.loads(completion_path.read_text(encoding="utf-8"))
        related = data.get("related", [])
        if not isinstance(related, list) or len(related) > 64:
            fail(f"{plugin_id}: related rules must be a list of at most 64 entries")
        for rule in related:
            pattern = rule.get("pattern") if isinstance(rule, dict) else None
            if not isinstance(pattern, str) or not pattern:
                fail(f"{plugin_id}: related rule missing pattern")
            try:
                compiled = re.compile(pattern)
            except re.error as error:
                fail(f"{plugin_id}: invalid related pattern {pattern!r}: {error}")
            group = rule.get("target_group", 1)
            if not isinstance(group, int) or isinstance(group, bool) or group < 1 or group > compiled.groups:
                fail(f"{plugin_id}: related target_group {group!r} out of range")
            prefix = rule.get("prefix_group")
            if prefix is not None and (not isinstance(prefix, int) or isinstance(prefix, bool) or prefix < 1 or prefix > compiled.groups):
                fail(f"{plugin_id}: related prefix_group {prefix!r} out of range")
            extension = rule.get("extension")
            if extension is not None and (not isinstance(extension, str) or not re.fullmatch(r"[A-Za-z0-9_-]{1,16}", extension)):
                fail(f"{plugin_id}: invalid related extension {extension!r}")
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
