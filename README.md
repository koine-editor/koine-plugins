# Koine Plugins

Official Koine language plugins: Typst, LaTeX and Roff.

This repository is separate from the Koine editor repository. The editor ships
with no bundled plugins; install `.knx` packages from the editor's
Settings -> Plugins page, or point `KOINE_PLUGINS_DIR` at `plugins/` during
development.

## Layout

- `plugins/<id>/` - plugin source (`plugin.toml`, `main.lua`)
- `tools/pack-plugin.py` - pack, sign and verify `.knx` packages (Ed25519)
- `tools/make-latest.py` - generate `latest.json` from `release/*.knx`
- `tools/check-plugins.py` and `tools/check.sh` - manifest and package checks
- `compatibility.json` - host API and plugin version contract
- `latest.json` - update manifest served from the main branch
- `docs/plugins.md` - plugin format, API and tool documentation
- `.github/workflows/verify.yml` - CI running `tools/check.sh`

## Plugins

| id | extensions | notes |
|---|---|---|
| `typst` | `.typ` | command template setting, outline, format/symbol hooks |
| `latex` | `.tex` `.ltx` | renderer select + command override, `.log` diagnostics |
| `roff` | `.roff` `.man` `.ms` `.me` `.mom` `.1`-`.9` | macro package select + command override, groff PDF, troff hooks |

## Packaging

```sh
python3 tools/pack-plugin.py --new-key ~/koine-plugin-key.pem
python3 tools/pack-plugin.py plugins/latex --key ~/koine-plugin-key.pem
python3 tools/pack-plugin.py --verify release/latex-0.1.0.knx
python3 tools/make-latest.py --dir release
./tools/check.sh
```

The update manifest URL used by the plugins is:

`https://raw.githubusercontent.com/koine-editor/koine-plugins/main/latest.json`

See `docs/plugins.md` for the full format, API `v1.0`, trust rules and update
source schema.

## License

BSD-2-Clause.
