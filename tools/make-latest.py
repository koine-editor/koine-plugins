#!/usr/bin/env python3
"""Build latest.json from packed .knx files in a release directory.

Usage:
    python3 tools/make-latest.py --dir release --base-url https://example.com/releases/latest/download
"""

from __future__ import annotations

import argparse
import datetime as _dt
import hashlib
import json
import tomllib
import zipfile
from pathlib import Path


def read_package_meta(path: Path) -> dict:
    with zipfile.ZipFile(path, "r") as archive:
        raw = archive.read("plugin.toml")
    data = tomllib.loads(raw.decode("utf-8"))
    plugin = data.get("plugin", {})
    return {
        "id": plugin.get("id", ""),
        "name": plugin.get("name", ""),
        "version": plugin.get("version", "0.0.0"),
        "api": plugin.get("api", ""),
        "notes": plugin.get("description", "") + "",
    }


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate latest.json for Koine plugin updates")
    parser.add_argument("--dir", type=Path, default=Path("release"))
    parser.add_argument("--base-url", default="https://raw.githubusercontent.com/koine-editor/koine-plugins/main/release")
    parser.add_argument("-o", "--output", type=Path, default=Path("latest.json"))
    parser.add_argument("--host-api", default="v1.0")
    args = parser.parse_args()

    plugins = []
    for path in sorted(args.dir.glob("*.knx")):
        meta = read_package_meta(path)
        if not meta["id"]:
            continue
        data = path.read_bytes()
        plugins.append(
            {
                "id": meta["id"],
                "name": meta["name"],
                "api": meta["api"],
                "version": meta["version"],
                "file": path.name,
                "size": len(data),
                "sha256": hashlib.sha256(data).hexdigest(),
                "url": args.base_url.rstrip("/") + "/" + path.name,
                "notes": path.stem + " release",
            }
        )
    latest = {
        "schema": 1,
        "repository": "koine-editor/koine-plugins",
        "host_api": args.host_api,
        "generated_at": _dt.datetime.now(_dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "plugins": plugins,
    }
    args.output.write_text(json.dumps(latest, indent=2, ensure_ascii=True) + "\n", encoding="utf-8")
    print(f"wrote {args.output} with {len(plugins)} plugins")


if __name__ == "__main__":
    main()
