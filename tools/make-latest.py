#!/usr/bin/env python3
"""Build latest.json from packed .knx files in a release directory.

Usage:
    python3 tools/make-latest.py --dir release --base-url https://example.com/releases/latest/download
"""

from __future__ import annotations

import argparse
import base64
import datetime as _dt
import hashlib
import json
import tomllib
import zipfile
from pathlib import Path


def read_package_meta(path: Path, catalog: dict, repo_root: Path) -> dict:
    with zipfile.ZipFile(path, "r") as archive:
        raw = archive.read("plugin.toml")
        names = archive.namelist()
        signature = None
        if "koine-signature.toml" in names:
            sig_data = tomllib.loads(archive.read("koine-signature.toml").decode("utf-8"))
            signature = sig_data.get("signature", {})
    data = tomllib.loads(raw.decode("utf-8"))
    plugin = data.get("plugin", {})
    plugin_id = plugin.get("id", "")
    extra = catalog.get("plugins", {}).get(plugin_id, {})
    icon = None
    icon_path = repo_root / "plugins" / plugin_id / "icon.svg"
    if icon_path.is_file():
        encoded = base64.b64encode(icon_path.read_bytes()).decode("ascii")
        icon = "data:image/svg+xml;base64," + encoded
    return {
        "id": plugin_id,
        "name": plugin.get("name", ""),
        "version": plugin.get("version", "0.0.0"),
        "api": plugin.get("api", ""),
        "notes": extra.get("description", {}).get("en") or plugin.get("description", ""),
        "description": extra.get("description")
        or {"en": plugin.get("description", ""), "zh": plugin.get("description", "")},
        "extensions": plugin.get("extensions", []),
        "icon": icon,
        "tools": extra.get("tools", []),
        "docs": catalog.get("docs"),
        "key_id": (signature or {}).get("key_id"),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate latest.json for Koine plugin updates")
    parser.add_argument("--dir", type=Path, default=Path("release"))
    parser.add_argument(
        "--base-url",
        default="https://raw.githubusercontent.com/koine-editor/koine-plugins/main/release",
    )
    parser.add_argument("-o", "--output", type=Path, default=Path("latest.json"))
    parser.add_argument("--host-api", default="v1.1")
    parser.add_argument("--catalog", type=Path, default=Path("catalog.json"))
    parser.add_argument("--repo-root", type=Path, default=Path("."))
    args = parser.parse_args()

    catalog = {}
    if args.catalog.is_file():
        catalog = json.loads(args.catalog.read_text(encoding="utf-8"))

    plugins = []
    for path in sorted(args.dir.glob("*.knx")):
        meta = read_package_meta(path, catalog, args.repo_root.resolve())
        if not meta["id"]:
            continue
        data = path.read_bytes()
        entry = {
            "id": meta["id"],
            "name": meta["name"],
            "api": meta["api"],
            "version": meta["version"],
            "file": path.name,
            "size": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "url": args.base_url.rstrip("/") + "/" + path.name,
            "notes": meta["notes"],
            "description": meta["description"],
            "extensions": meta["extensions"],
            "icon": meta["icon"],
            "tools": meta["tools"],
            "docs": meta["docs"],
        }
        if meta["key_id"]:
            entry["key_id"] = meta["key_id"]
        plugins.append(entry)
    latest = {
        "schema": 1,
        "repository": "koine-editor/koine-plugins",
        "host_api": args.host_api,
        "generated_at": _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "plugins": plugins,
    }
    args.output.write_text(json.dumps(latest, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"wrote {args.output} with {len(plugins)} plugins")


if __name__ == "__main__":
    main()
