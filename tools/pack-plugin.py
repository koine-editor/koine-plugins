#!/usr/bin/env python3
"""Pack, sign and verify .knx plugin packages for Koine.

This is the author-side tool. The Koine host only unpacks and verifies
packages; private signing keys never belong on an installed Koine machine.

Format constants here must match src-tauri/src/plugin_package.rs and
docs/plugins.md. The payload digest algorithm is:

    entries sorted by UTF-8 path bytes
    for each entry: path bytes + 0x00 + sha256(content)
    final sha256 of the concatenation

The signature block koine-signature.toml is attached to the package and is
not part of the payload digest.

Usage:
    python3 tools/pack-plugin.py --new-key ~/koine-plugin-key.pem
    python3 tools/pack-plugin.py plugins/latex --key ~/koine-plugin-key.pem
    python3 tools/pack-plugin.py plugins/roff -o release/roff-0.1.0.knx
    python3 tools/pack-plugin.py --verify release/roff-0.1.0.knx
"""

from __future__ import annotations

import argparse
import base64
import datetime as _dt
import hashlib
import os
import subprocess
import sys
import tempfile
import tomllib
import zipfile
from pathlib import Path

MANIFEST_FILE = "plugin.toml"
SIGNATURE_FILE = "koine-signature.toml"
PACKAGE_SUFFIX = ".knx"

TOTAL_LIMIT = 32 * 1024 * 1024
FILE_LIMIT = 16 * 1024 * 1024
ENTRY_LIMIT = 2048
PATH_LIMIT = 512

SKIP_NAMES = {"__pycache__", "node_modules"}
ED25519_SPKI_PREFIX = bytes.fromhex("302a300506032b6570032100")


def die(message: str) -> "NoReturn":
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


def validate_rel_path(name: str) -> None:
    if (
        not name
        or len(name.encode("utf-8")) > PATH_LIMIT
        or name.startswith("/")
        or "\\" in name
        or "\0" in name
        or ":" in name
    ):
        die(f"unsafe package path: {name!r}")
    for part in name.split("/"):
        if part in ("", ".", ".."):
            die(f"unsafe package path: {name!r}")


def payload_digest(files: list[tuple[str, bytes]]) -> bytes:
    hasher = hashlib.sha256()
    for path, content in sorted(files, key=lambda pair: pair[0].encode("utf-8")):
        hasher.update(path.encode("utf-8"))
        hasher.update(b"\0")
        hasher.update(hashlib.sha256(content).digest())
    return hasher.digest()


def raw_public_key(key_path: Path) -> bytes:
    result = subprocess.run(
        ["openssl", "pkey", "-in", str(key_path), "-pubout", "-outform", "DER"],
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        die(f"openssl could not read the key: {result.stderr.decode(errors='replace').strip()}")
    der = result.stdout
    if len(der) != len(ED25519_SPKI_PREFIX) + 32 or not der.startswith(ED25519_SPKI_PREFIX):
        die("key is not an Ed25519 private key")
    return der[len(ED25519_SPKI_PREFIX):]


def key_id_for(public_key: bytes) -> str:
    return hashlib.sha256(public_key).hexdigest()[:16]


def sign_digest(key_path: Path, digest: bytes) -> bytes:
    with tempfile.TemporaryDirectory() as tmp:
        digest_path = Path(tmp) / "digest.bin"
        sig_path = Path(tmp) / "sig.bin"
        digest_path.write_bytes(digest)
        result = subprocess.run(
            [
                "openssl",
                "pkeyutl",
                "-sign",
                "-inkey",
                str(key_path),
                "-rawin",
                "-in",
                str(digest_path),
                "-out",
                str(sig_path),
            ],
            capture_output=True,
            check=False,
        )
        if result.returncode != 0:
            die(f"openssl sign failed: {result.stderr.decode(errors='replace').strip()}")
        signature = sig_path.read_bytes()
        if len(signature) != 64:
            die("openssl returned a signature that is not 64 bytes")
        return signature


def verify_digest(public_key: bytes, digest: bytes, signature: bytes) -> bool:
    with tempfile.TemporaryDirectory() as tmp:
        digest_path = Path(tmp) / "digest.bin"
        sig_path = Path(tmp) / "sig.bin"
        pub_path = Path(tmp) / "pub.der"
        digest_path.write_bytes(digest)
        sig_path.write_bytes(signature)
        pub_path.write_bytes(ED25519_SPKI_PREFIX + public_key)
        result = subprocess.run(
            [
                "openssl",
                "pkeyutl",
                "-verify",
                "-pubin",
                "-keyform",
                "DER",
                "-inkey",
                str(pub_path),
                "-rawin",
                "-in",
                str(digest_path),
                "-sigfile",
                str(sig_path),
            ],
            capture_output=True,
            check=False,
        )
        return result.returncode == 0


def signature_block(
    public_key: bytes, signature: bytes, signed_at: str
) -> str:
    def b64(data: bytes) -> str:
        return base64.b64encode(data).decode("ascii")

    return (
        "[signature]\n"
        'algorithm = "ed25519"\n'
        f'key_id = "{key_id_for(public_key)}"\n'
        f'public_key = "{b64(public_key)}"\n'
        f'signature = "{b64(signature)}"\n'
        f'signed_at = "{signed_at}"\n'
    )


def read_manifest(plugin_dir: Path) -> dict:
    manifest_path = plugin_dir / MANIFEST_FILE
    if not manifest_path.is_file():
        die(f"{plugin_dir} has no {MANIFEST_FILE}")
    try:
        data = tomllib.loads(manifest_path.read_text(encoding="utf-8"))
    except Exception as error:
        die(f"invalid {manifest_path}: {error}")
    plugin = data.get("plugin")
    if not isinstance(plugin, dict):
        die(f"{manifest_path} is missing a [plugin] table")
    return plugin


def collect_files(plugin_dir: Path) -> list[tuple[str, bytes]]:
    files: list[tuple[str, bytes]] = []
    total = 0
    for root, dirs, names in os.walk(plugin_dir, followlinks=False):
        dirs[:] = sorted(
            d
            for d in dirs
            if not d.startswith(".") and d not in SKIP_NAMES
            and not (Path(root) / d).is_symlink()
        )
        for name in sorted(names):
            if name.startswith(".") or name == SIGNATURE_FILE:
                continue
            path = Path(root) / name
            if path.is_symlink() or not path.is_file():
                continue
            rel = path.relative_to(plugin_dir).as_posix()
            validate_rel_path(rel)
            size = path.stat().st_size
            if size > FILE_LIMIT:
                die(f"{path} is too large to package")
            data = path.read_bytes()
            total += len(data)
            if total > TOTAL_LIMIT:
                die("plugin directory exceeds the 32 MiB package limit")
            files.append((rel, data))
            if len(files) > ENTRY_LIMIT:
                die("plugin directory has too many files")
    if not any(name == MANIFEST_FILE for name, _ in files):
        die(f"{plugin_dir} has no {MANIFEST_FILE}")
    entry = str(read_manifest(plugin_dir).get("entry", "main.lua"))
    if not any(name == entry for name, _ in files):
        die(f"{plugin_dir} is missing its entry file {entry!r}")
    return files


def write_package(
    output: Path,
    files: list[tuple[str, bytes]],
    signature_text: str | None,
) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, "w", compression=zipfile.ZIP_DEFLATED) as archive:
        for name, data in files:
            archive.writestr(name, data)
        if signature_text is not None:
            archive.writestr(SIGNATURE_FILE, signature_text.encode("utf-8"))


def read_package(path: Path) -> tuple[list[tuple[str, bytes]], dict | None]:
    try:
        archive = zipfile.ZipFile(path, "r")
    except Exception as error:
        die(f"cannot open package: {error}")
    files: list[tuple[str, bytes]] = []
    signature: dict | None = None
    total = 0
    with archive:
        infos = archive.infolist()
        if len(infos) > ENTRY_LIMIT:
            die("package has too many entries")
        for info in infos:
            name = info.filename
            if info.is_dir():
                validate_rel_path(name.rstrip("/"))
                continue
            validate_rel_path(name)
            if info.file_size > FILE_LIMIT:
                die(f"package entry {name!r} is too large")
            data = archive.read(info)
            total += len(data)
            if total > TOTAL_LIMIT:
                die("package exceeds the 32 MiB extraction limit")
            if name == SIGNATURE_FILE:
                if signature is not None:
                    die("package contains duplicate signature blocks")
                try:
                    parsed = tomllib.loads(data.decode("utf-8"))
                    signature = parsed["signature"]
                except Exception as error:
                    die(f"invalid {SIGNATURE_FILE}: {error}")
            else:
                files.append((name, data))
    return files, signature


def verify_package(path: Path, verbose: bool = True) -> int:
    files, signature = read_package(path)
    if signature is None:
        if verbose:
            print(f"{path.name}: unsigned")
        return 0
    if signature.get("algorithm") != "ed25519":
        die(f"unsupported signature algorithm {signature.get('algorithm')!r}")
    try:
        public_key = base64.b64decode(signature["public_key"], validate=True)
        sig_bytes = base64.b64decode(signature["signature"], validate=True)
    except Exception as error:
        die(f"invalid signature base64: {error}")
    if len(public_key) != 32 or len(sig_bytes) != 64:
        die("signature block has wrong key or signature size")
    expected_key_id = key_id_for(public_key)
    if signature.get("key_id") != expected_key_id:
        die("signature key_id does not match public_key")
    digest = payload_digest(files)
    if not verify_digest(public_key, digest, sig_bytes):
        die("signature does not match the package payload")
    if verbose:
        print(f"{path.name}: verified (key_id {expected_key_id})")
    return 0


def command_new_key(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists():
        die(f"{path} already exists")
    result = subprocess.run(
        ["openssl", "genpkey", "-algorithm", "ED25519", "-out", str(path)],
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        die(f"openssl key generation failed: {result.stderr.decode(errors='replace').strip()}")
    try:
        os.chmod(path, 0o600)
    except OSError:
        pass
    public_key = raw_public_key(path)
    print(f"private key: {path}")
    print(f"key_id: {key_id_for(public_key)}")
    print("keep the private key out of source control and out of Koine machines")


def command_pack(plugin_dir: Path, key: Path | None, output: Path | None) -> None:
    plugin = read_manifest(plugin_dir)
    plugin_id = str(plugin.get("id", ""))
    version = str(plugin.get("version", "0.0.0"))
    if not plugin_id:
        die("plugin.toml is missing [plugin].id")
    files = collect_files(plugin_dir)
    signature_text = None
    if key is not None:
        public_key = raw_public_key(key)
        digest = payload_digest(files)
        signature = sign_digest(key, digest)
        signed_at = _dt.datetime.now(_dt.timezone.utc).date().isoformat()
        signature_text = signature_block(public_key, signature, signed_at)
    if output is None:
        output = plugin_dir.parent / f"{plugin_id}-{version}{PACKAGE_SUFFIX}"
    write_package(output, files, signature_text)
    state = "signed" if signature_text is not None else "unsigned"
    print(f"packed {output} ({state}, {len(files)} files)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Pack, sign and verify Koine .knx plugins")
    parser.add_argument("plugin_dir", nargs="?", help="plugin directory containing plugin.toml")
    parser.add_argument("--key", type=Path, help="Ed25519 private key (PEM) used to sign")
    parser.add_argument("-o", "--output", type=Path, help="output .knx path")
    parser.add_argument("--new-key", type=Path, help="generate a new Ed25519 private key")
    parser.add_argument("--verify", type=Path, help="verify an existing .knx package")
    args = parser.parse_args()
    if args.new_key is not None:
        command_new_key(args.new_key)
        return
    if args.verify is not None:
        verify_package(args.verify)
        return
    if args.plugin_dir is None:
        parser.error("plugin directory is required (or use --new-key / --verify)")
    command_pack(Path(args.plugin_dir), args.key, args.output)


if __name__ == "__main__":
    main()
