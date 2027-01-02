# Koine Plugins

Official Koine plugins: Typst, TeX, Roff, BibTeX, AsciiDoc, Quarto and the AI Assistant extension.

This repository is separate from the Koine editor repository. The editor ships
with no bundled plugins; install `.knx` packages from the editor's
Settings -> Plugins page, or point `KOINE_PLUGINS_DIR` at `plugins/` during
development.

## Layout

- `plugins/<id>/` - plugin source (`plugin.toml`, `main.lua`, `syntax.toml`, optional `completions.toml` and `icon.svg`)
- `tools/pack-plugin.py` - pack, sign and verify `.knx` packages (Ed25519)
- `tools/make-latest.py` - generate `latest.json` from `release/*.knx`
- `tools/check-plugins.py` and `tools/check.sh` - manifest and package checks
- `compatibility.json` - host API and plugin version contract
- `catalog.json` - catalog metadata (descriptions, tools, localized install guides)
- `latest.json` - generated, minified update manifest served from the main branch
- `docs/plugins.md` - plugin format, API and tool documentation
- `.github/workflows/verify.yml` - CI running `tools/check.sh`

## Plugins

| id | extensions | notes |
|---|---|---|
| `typst` | `.typ` | command template setting, continuous `typst watch` mode, outline, format/symbols/insert and diagnostics hooks |
| `tex` | `.tex` `.ltx` | renderer select (latexmk / xelatex / lualatex / pdflatex / tectonic), custom command, macro folder (`.sty`), `.log` diagnostics, rerun, symbols and insert hooks |
| `roff` | `.roff` `.ms` `.me` `.mom` | macro package select, extra macro, macro folder (`.tmac`) + command override, groff PDF, troff format/symbols/insert hooks |
| `man` | `.man` `.1`-`.9` | Roff man pages rendered with `mandoc` (HTML and terminal previews), symbols and insert hooks |
| `bibtex` | `.bib` | BibTeX syntax, entry-key outline, symbols and entry insert templates |
| `asciidoc` | `.adoc` `.asciidoc` `.ad` | command override (default `asciidoctor-pdf`), AsciiDoc syntax/outline/format/symbols/insert hooks |
| `qmd` | `.qmd` | Quarto Markdown syntax, heading outline, format/symbols/insert hooks and `{{< include >}}` related files |
| `ai` | — | OpenAI-compatible AI assistant panel: chat, presets, streaming, diffs with explicit apply and local chat history |

## Packaging

```sh
python3 tools/pack-plugin.py --new-key ~/koine-plugin-key.pem
python3 tools/pack-plugin.py plugins/tex --key ~/koine-plugin-key.pem
python3 tools/pack-plugin.py --verify release/tex-0.1.5.knx
python3 tools/make-latest.py --dir release
./tools/check.sh
```

The update manifest URL used by the plugins is:

`https://raw.githubusercontent.com/koine-editor/koine-plugins/main/latest.json`

See `docs/plugins.md` for the full format, API `v1.3`, trust rules and update
source schema.

## Icon sources

Plugin icons use the official project wordmarks and logos:

- Typst, Asciidoctor, GNU and OpenBSD: adapted from [Simple Icons](https://simpleicons.org/) (CC0 1.0).
- TeX and BibTeX: official logos from Wikimedia Commons.
- Quarto: official icon from the Quarto website assets (`quarto-dev/quarto-web`, `assets/images/quarto-icon.svg`).

All names and logos are trademarks of their respective projects.

## License

BSD-2-Clause.
