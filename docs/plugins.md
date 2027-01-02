# Koine Plugins

All language support in Koine comes from plugins: a Lua program plus a `plugin.toml` manifest. The editor ships no bundled plugins. This repository is the official plugin repository and contains the `typst`, `tex`, `roff`, `bibtex`, `asciidoc`, `qmd` and the `ai` assistant extension. During development Koine discovers them from a sibling checkout (`../plugins/plugins`) or `KOINE_PLUGINS_DIR`; checkout copies override installed copies with the same id, and release packages do not include them.

## Discovery

- User install directory: `~/.config/koine/plugins/<id>/` (macOS `~/Library/Application Support/koine/plugins/`, Windows `%APPDATA%\koine\plugins\`).
- Development directories: `KOINE_PLUGINS_DIR` (colon-separated), `plugins/` under the working directory, `../plugins/`, a sibling `plugins/plugins`, and an ancestor `plugins/plugins`; checkout copies override user-installed copies with the same id.
- Bookkeeping files: `~/.config/koine/plugins.toml` (install records), `~/.config/koine/plugin-settings/<id>.toml` (host-written settings), `~/.config/koine/trusted-keys.toml` (trust store).

## `.knx` package format

`.knx` is a ZIP with `plugin.toml` and the entry file at the root:

```
plugin.toml
main.lua
koine-signature.toml   # optional signature block; not part of the payload digest and not installed
```

Limits (same in `tools/pack-plugin.py` and `app/src-tauri/src/plugin_package.rs`):

| Item | Limit |
|---|---|
| Total extracted size | 32 MiB |
| Single file | 16 MiB |
| Entries | 2048 |
| Path length | 512 bytes |

Paths use `/`; absolute paths, `..`, `.`, empty segments, backslashes, colons and NUL are rejected.

### Signing and verification

- Algorithm: Ed25519 (`openssl` generates keys and signs; the host only verifies and never holds a private key).
- What is signed is the **payload digest**: non-signature files sorted by UTF-8 path bytes; each contributes `path bytes + 0x00 + sha256(content)`, then one final sha256.
- `koine-signature.toml`:

```toml
[signature]
algorithm = "ed25519"
key_id = "<hex of sha256(public_key)[..8]>"
public_key = "<base64 of 32-byte raw public key>"
signature = "<base64 of 64-byte signature>"
signed_at = "2026-12-31"
```

### Trust rules

- Installable states: `verified` (signer in local trust store), `unknown` (valid signature but unknown signer), `unsigned`.
- Koine does not ship trust with the app or with a package. Importing a signed plugin with an unknown signer leaves it in the `unknown` state until the user explicitly trusts the signer from the plugin card or the Trust tab.
- A failed signature verification is the only hard rejection; nothing is written to disk.
- TOFU / signer continuity: once a plugin id has a recorded signer, any later install or update must be signed by the same key; unsigned or differently signed replacements are rejected.
- The trust store maps `key_id -> { name, public_key, added_at }`. New trust records start unnamed ("Unnamed signer") and can be renamed or forgotten. Forgetting a signer returns affected plugins to "Unknown signer" without uninstalling them.

### Import / export

- Import (Settings -> Plugins -> Import `.knx...`): validates package, manifest, API version, signature and continuity, extracts into a temporary directory and swaps atomically; upgrades keep the settings file. Import never grants trust automatically: an unknown signer stays unknown until the user explicitly trusts it.
- Export: packs the installed plugin directory. If the recorded signature still matches the files the package keeps `koine-signature.toml` (kept); if files changed it is stripped (dropped); unsigned plugins stay unsigned (none).
- Enable/disable: disabling unloads the Lua state; enabling loads it again.
- Uninstall: user-installed plugins only; removes the plugin directory and keeps `plugin-settings/<id>.toml`.

## `plugin.toml`

```toml
[plugin]
id = "tex"               # lowercase letters, digits, . - _
name = "TeX"
version = "0.1.0"        # plugin's own version
api = "v1.4"             # plugin API version (vMAJOR.MINOR)
description = "..."
license = "BSD-2-Clause"
authors = ["Koine"]
entry = "main.lua"       # relative path inside the plugin directory
extensions = ["tex", "ltx"]
completion = "completions.toml"  # optional relative path to completion items
icon = "icon.svg"                # optional relative path (.svg / .png / .jpg / .webp)
capabilities = ["build", "settings.own", "language", "synctex"]

[syntax]
file = "syntax.toml"            # declarative highlighting rules shipped by the plugin
completion_trigger = "\\"      # optional trigger stripped before matching completion labels

[[settings]]
key = "renderer"
kind = "select"          # text / toggle / select / range / number
label = "Renderer"
help = "Tool used when the command override is empty."
options = ["latexmk", "xelatex", "pdflatex", "tectonic"]
default = "latexmk"

[[settings]]
key = "command"
kind = "text"
label = "Build command override"
placeholder = "latexmk -pdf -synctex=1 -interaction=nonstopmode -file-line-error {name}"
default_text = ""

[[outline]]
pattern = "^\\s*\\\\section\\*?\\s*\\{([^}]*)\\}"
level = 2
title_group = 1

[update]
manifest = "https://raw.githubusercontent.com/koine-editor/koine-plugins/main/latest.json"
```

Setting fields:

- `text`: `placeholder`, `secret`, `multiline`, `default_text`
- `toggle`: `default_on`
- `select`: `options`, `default` (must be one of the options)
- `range` / `number`: `min` / `max` / `step` / `unit`, `default` (numeric)
- `directory`: read-only Koine-owned directory for this plugin (`~/.config/koine/macros/<plugin-id>` on Linux), with `accept = ["sty"]` deciding which files can be imported; the host renders Open folder and Import buttons
- `file`: path to an external file such as a tool executable; the host renders a text input and a native Browse button (for example the TeX, Typst, Roff, Man and AsciiDoc `backend_path` settings)
- common: `key`, `kind`, `label`, `help`, `group` (optional section heading), `disabled_when = [{ key = "other_key", equals = true|"value"|number }]` (the host disables the control while any condition matches; the plugin build hook should also enforce the rule)

### Plugin localization

A plugin may declare the UI languages it supports:

```toml
[plugin]
langs = ["en", "zh-CN"]
```

- `langs` must include `en` as fallback. Missing translations fall back to the English source text.
- Translation tables live in `lang/<locale>.toml`. Keys are the exact English source strings used in `plugin.toml` (labels, help, placeholders, groups, options) and in Lua `T("...")` calls. Reserved keys `name` and `description` override the manifest plugin name and description.
- Lua plugins get `T(text)` and `koine.t(text)` for runtime strings; missing keys return the source text. The active language follows the Koine interface language.
- `lang/` files are included in `.knx` packages and validated by `tools/check-plugins.py` (TOML strings, placeholder consistency, and every `T("...")` key used by the Lua entry must exist in each non-English language pack).

Capabilities whitelist: `build`, `settings.own`, `language`, `synctex`, `network.http`, `document.read`, `document.write`, `ui.panel`, `ui.notify`, `data.own`; unknown capabilities reject the plugin at load time.

Extended host APIs (gated by capabilities):

- `network.http`: `koine.http.request(spec)` and `koine.http.stream(spec, on_chunk)`; HTTPS only, or HTTP for localhost/loopback; JSON/body request bodies, 2 MiB request limit, 8 MiB stream limit, 180 s timeout, SSE-friendly chunk callbacks.
- Build hooks may return `env_prepend = { TEXINPUTS = "{macro_dir}//:" }` to prepend values to environment variables for every build pass, rerun, watch and preview command; existing values are preserved with the platform path separator. `PATH` is prepended to the host child path (it can never be replaced); `HOME`, `USERPROFILE`, `SYSTEMROOT` and `WINDIR` cannot be changed. Build templates support `{file}`, `{name}`, `{stem}`, `{dir}`, `{out}` and `{macro_dir}` (the plugin macro directory); `koine.path_sep` exposes `:` or `;`.
- `document.read` / `document.write`: `koine.document.get_text()`, `get_path()`, `get_dirty()`, `get_selection()`, `replace_text(text)` (live editor transaction, undoable).
- `document.write`: `koine.diff.extract(text)` parses fenced `koine-diff` blocks into `{reply, patches}`; `koine.diff.apply(text, patches)` matches removed lines verbatim and fails atomically.
- `ui.panel`: `koine.ui.register_panel({ id, title, render = fn, commands = { ... } })`, `koine.ui.update_panel(id, blocks)` for streamed panel updates.
- `ui.panel`: `koine.ui.review_diff({ title?, text, diff?, accept? = { label, command }, reject? = { label, command } })` opens an in-editor review overlay with the proposed full document text and optional diff lines; `accept` / `reject` run panel commands on the same plugin panel.
- `ui.notify`: `koine.ui.notify(message, level)`.
- `koine.paths.koine_dir(name)` returns a Koine-owned per-plugin directory (`<config>/<name>/<plugin-id>`) and creates it; for example `koine.paths.koine_dir("macros")`.
- `data.own`: `koine.data.read(name)` and `koine.data.write(name, text)` in the plugin data directory (4 MiB limit, simple file names only).
- `koine.json.encode(value)` / `koine.json.decode(text)` are available to all plugins.

Panel content blocks (Nota-style declarative DSL): `heading`, `hero`, `text`, `fields`, `list`, `empty`, `separator`, `message`, `diff`, `buttons`, `input`.

- `text`: `{ text, tone? }` with tones `muted`, `warn`, `danger`, `success`.
- `fields`: `items = { { label, value, tone? } }`.
- `list`: `items = { { title, subtitle?, badge?, tone? } }`.
- `hero`: `{ title, subtitle? }` centered empty-state header.
- `message`: `{ from = "user" | "ai" | "error", text, copy?, streaming? }`; AI messages render Markdown, user messages render as chat bubbles.
- `diff`: `{ title?, lines = { { op = "-" | "+" | " ", text } } }`.
- `buttons`: `items = { { label, command, args?, style? = "primary" | "danger", disabled? } }`.
- `input`: `{ command, args?, placeholder?, submitLabel?, label?, value?, multiline?, hint?, chips?, disabled? }`; `chips` is a list of button items rendered inside the composer. Multiline inputs send with Ctrl/Cmd+Enter; single-line inputs send with Enter.
- `ui.show(panel_id)` focuses a panel, `ui.refresh(panel_id?)` asks the host to re-render, and `ui.open_settings()` opens this plugin's host-rendered settings page.

Plugin settings declared with `[[settings]]` are always edited in Settings -> Plugins -> plugin settings panel, not in the plugin sidebar; feature panels may call `koine.ui.open_settings()` to link there. `koine.settings.set(key, value)` (requires `settings.own`) validates and saves a declared setting programmatically and emits a settings-changed notification. Language-support plugins should not register panels; only feature plugins (assistant, tools, previews) use `ui.panel` and share the rightmost plugin panel through tabs. The host ignores panels declared by plugins with the `language` capability. `synctex` tells the host the plugin produces SyncTeX data so the forward/inverse search controls are shown for its documents (the TeX plugin declares it; its renderer commands pass `-synctex=1`).

Outline rule fields: `pattern` (regex), `level` or `level_group` + `level_offset`, `title_group` (default 1), `strip_marks`.

Related-file rule fields (`[[related]]`): `pattern` (regex), `target_group` (capture group, default 1), `prefix_group` (optional capture group prepended to the target, e.g. the directory argument of `\subimport`), `extension` (optional bare extension appended when the target has no extension). Koine uses these rules to list files referenced by the root or active document in the sidebar Files tab.

Plugin fields: `completion` points to a TOML file with `items = [{ label = "...", insert = "...", detail = "..." }]` (or `[[items]]` entries) loaded into the editor's completion popup; `syntax` points to a TOML file with declarative highlighting rules; `icon` points to an image (max 512 KiB) shown in plugin cards, settings and the language selector. All paths must be relative and stay inside the plugin directory. The host has no built-in language branches: highlighting, completion trigger handling and symbol/format hooks are supplied by plugins.

Syntax rule fields in `syntax.toml`:

```toml
[[rules]]
pattern = '^#set\\b'   # regular expression matched at the current position
token = "keyword"        # CodeMirror legacy token class (comment, keyword, string, number, atom, attribute, header, meta, operator, punctuation, url, link, strong, emphasis, ...)
sol = true               # optional: match only at the start of a line
```

Rules are tried in order; a plugin may define up to 512 rules (file limit 512 KiB). Patterns are validated by both the host and the plugin checker. Completion triggers are optional; when present, completions only open after the trigger and the trigger is stripped from the typed prefix before matching labels.

Enter-key continuations use `[[newline]]` rules (up to 64):

```toml
[[newline]]
pattern = '^[ \t]*\\item\b'   # matched against the current line before the cursor
insert = '\item '                # inserted after the newline and current indentation
```

The host keeps the current line's leading whitespace and inserts `insert` on the new line. The TeX plugin uses this for `\item` lines and for `\begin{itemize}` / `enumerate` / `description`.

Other optional editor behaviors in `syntax.toml`:

```toml
word_chars = '\@'          # extra characters treated as part of words (double-click selection)
line_comment = "%"          # line comment prefix for toggle-comment (Mod-/)

[[indent]]
pattern = '^[ \t]*%+[ \t]*' # prefix copied to the next line (otherwise leading whitespace is preserved)

[[environment]]
begin = '\\begin\{([^{}]+)\}'
end = '\\end\{([^{}]+)\}'
end_prefix = '\\end\{'   # typing this prefix auto-fills the innermost open environment

[[pair]]
open = "{"
close = "}"
```

`environment` rules let the host scan the document for unclosed environments: typing the `end_prefix` automatically inserts `{name}` for the innermost open environment, and typing inside `\end{...}` completes open environment names. `pair` rules enable double-click balanced selection and the `Mod-Shift-b` select-balanced-delimiters command. Up to 32 indent rules, 8 environment rules and 16 delimiter pairs are accepted.

## API `v1.4`

Host API is `v1.4`. `[plugin].api` uses `vMAJOR.MINOR`: a plugin must share the host major version and must not require a newer minor version; incompatible plugins are rejected before import or load. Backward-compatible additions bump the minor; renames, semantic changes or removed capabilities bump the major. `v1.0`, `v1.1`, `v1.2` and `v1.3` plugins remain valid on a `v1.4` host.

`v1.3` moves language policy out of the host:

- `koine.build.diagnostics(function(log, ctx) ... end)` returns an array of `{ severity, kind, file, line, column, message, raw }` tables (`severity` is `error`, `warning` or `info`; `kind` defaults to `severity`). `koine.build.rerun(function(log) ... end)` returns a boolean. The host passes at most 2 MiB of the build log; hook errors are ignored so the raw log is still shown.
- `log_format` is removed; the host no longer parses logs itself.
- `koine.language.define` accepts `symbols = function() ... end` returning `{ groups = { { id, label, items = { { id, label, insert, hint, template } } } } }`. The host renders the symbol panel from the active plugin's catalog; the old `symbol(item)` callback is removed.
- Insert actions are stateless: the host re-invokes the `insert` hook with the original context and resolves the requested item id instead of storing Lua closures between calls.
- `koine.require("name")` loads a bundled `name.lua` module from the plugin directory once and caches its return value (module names use letters, digits, `_` or `-`; 1 MiB limit). Global `require`, `load`, `loadfile` and `dofile` remain unavailable.

`v1.1` adds plugin language packs (`langs`, `lang/*.toml`, Lua `T()` / `koine.t()`), `directory` and `file` setting kinds, setting `group` / `disabled_when`, build `env_prepend` (including prepending `PATH`), `{macro_dir}`, `koine.path_sep` and `koine.paths.koine_dir()`.

`v1.2` adds plugin-declared insert menus. Language plugins may register `insert = function(ctx) ... end` in `koine.language.define`. The host renders the returned groups and items in the Insert menu, resolves the selected item template, and applies generic insertion; the editor has no built-in language items, and the Insert button is hidden when the active plugin does not declare `insert`.

```lua
koine.language.define({
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "section", label = T("Section"), glyph = "\u{00A7}", hint = "\\section",
              template = "\\section{{selection}${1}}" },
            { id = "table", label = T("Table"), glyph = "\u{25A6}", hint = "table",
              picker = "grid", rows = { 1, 6 }, cols = { 1, 6 },
              render = function(p) return "\\begin{tabular}{" .. string.rep("l", p.cols) .. "}${1}" end },
          },
        },
      },
    }
  end,
})
```

- `ctx` contains `selection`, `file`, `name`, `stem`, `ext` and `dir`; plugins can use it to adapt items to the current document.
- Each group has a `label` and `items`. Each item needs a unique `id` (letters, digits, `.`, `_`, `-`) and `label`; optional `hint` and `glyph` are shown beside it.
- An item declares exactly one of `template` (string) or `render` (function). Templates support `{selection}` (current selection) and `${1}` (cursor position, removed from the inserted text). Multi-line templates are indented to the current line when inserted.
- `picker = "grid"` adds a rows x columns picker; the item must use `render` and may declare `rows = { min, max }` and `cols = { min, max }` (1-6). The host calls `render` with `{ rows, cols }` and treats its returned string (or `{ text = "..." }`) as a template.
- Up to 12 groups and 64 items are accepted; labels and templates have size limits. Invalid declarations are reported as plugin errors when the menu is requested.
- Labels and hints are localized through the plugin language pack (`T()`); the host only supplies generic UI strings. Focused dynamic pickers for citations and labels are not part of `v1.4`; plugins can already expose citation/reference entries as templates.

The contract is recorded in `compatibility.json` (host API and minimum host version, per-plugin API and version) and enforced by `tools/check-plugins.py`; `latest.json` carries `host_api` and each package's `api`.

Lua 5.4 sandbox: one state per plugin, 64 MiB memory limit, 20,000,000 instruction budget per call, 1 MiB entry source limit; no `io`, `os`, `require`, `load`, `loadfile` or `dofile`.

Tables:

- Always available: `koine.api_version` (`"v1.4"`), `koine.version` (host version), `koine.plugin_id`, `koine.log.info/warn/error(msg)`, `koine.require(name)`
- `settings.own`: `koine.settings.get(key)`, `koine.settings.all()`
- `build`: `koine.build.define(function(ctx) ... end)` where `ctx = { file, name, stem, dir, out }`, returning:
  ```lua
  {
    cmd = "groff -Tpdf -Kutf8 -ms {file}",  -- string or array of strings
    artifact = "{dir}/{stem}.pdf",          -- default output: next to the source file
    log = "{dir}/{stem}.log",               -- optional
    stdout = "{out}/{stem}.pdf",            -- optional, redirects stdout to a file
    timeout_secs = 180,
    rerun = false,                          -- optional; requires koine.build.rerun, up to 4 passes
    watch = false,                          -- optional, true runs a persistent watch command
    watch_rebuild = false,                  -- optional, rerun a one-shot cmd when the source file changes (implies watch)
    cleanup = {                             -- optional, temporary files removed after the build
      "{dir}/{stem}.aux",
      "{dir}/{stem}.log",
    },
    previews = {                            -- optional; defaults to artifact as one PDF preview
      { kind = "html", artifact = "{out}/{stem}.html" },
      { kind = "text", artifact = "{out}/{stem}.txt", cmd = "mandoc -T utf8 {file}", stdout = "{out}/{stem}.txt" },
    },
  }
  ```
  Preview kinds are `pdf`, `html`, `text` and `terminal`. `artifact` without `previews` is treated as a single `pdf` preview for backward compatibility. A preview entry with `cmd` runs that command after the primary build succeeds; optional `stdout` redirects its stdout to a file (placeholders are expanded in both fields).
  When `watch = true` the host starts `cmd` once, streams its output to the build log, treats the artifact as a continuous build target and stops it when the document changes or the user cancels.
  The host expands placeholders: `{file} {name} {stem} {dir} {out}` (`{dir}` = source directory, `{out}` = `<dir>/.koine`). `cleanup` entries are expanded the same way, must stay inside `{dir}` or `{out}`, and never delete artifacts or preview outputs. Official PDF plugins write next to the source by default; the TeX plugin removes auxiliary files unless its `Delete temporary files` setting is disabled.
- `build` hooks: `koine.build.diagnostics(function(log, ctx) return { { severity, kind, file, line, column, message, raw }, ... } end)` and `koine.build.rerun(function(log) return boolean end)`
- `language`: `koine.language.define({ format = function(action, selection) ... end, symbols = function() ... end, insert = function(ctx) ... end })`
  - `format` returns `{ before, after }` or `{ line_prefix }`; `action` is `heading/bold/italic/code/math/list/link`
  - `symbols` returns `{ groups = { { id, label, items = { { id, label, insert, hint, template } } } } }`; `insert` is the text inserted for that language, `hint` is an optional search hint, and `template = true` marks template entries. Up to 16 groups and 512 items are accepted
  - `insert` returns a menu table as described under API `v1.2`; plugins should provide labels via `T()` and templates for their own language. Action lookups re-invoke the hook with the same context, so hooks must be deterministic

## Update source

A plugin may declare `[update] manifest = "..."`; it must be HTTPS (HTTP on `127.0.0.1` / `localhost` / `[::1]` is allowed for development). Manifest format (schema 1):

```json
{
  "schema": 1,
  "repository": "koine-editor/koine-plugins",
  "host_api": "v1.4",
  "generated_at": "2026-12-31T00:00:00Z",
  "plugins": [
    {
      "id": "tex",
      "name": "TeX",
      "api": "v1.4",
      "version": "0.1.5",
      "file": "tex-0.1.5.knx",
      "size": 1234,
      "sha256": "<64 hex characters>",
      "url": "https://.../tex-0.1.5.knx",
      "notes": "Release notes."
    }
  ]
}
```

The host offers an update only when the manifest version is strictly greater than the installed version; after download it checks SHA-256, then runs `.knx` signature verification, signer continuity, atomic replacement and reload. Settings are preserved. The official plugins currently point at `https://raw.githubusercontent.com/koine-editor/koine-plugins/main/latest.json`.

## Tools

- `tools/pack-plugin.py`: pack `.knx`, sign and verify with Ed25519
  ```sh
  python3 tools/pack-plugin.py --new-key ~/koine-plugin-key.pem
  python3 tools/pack-plugin.py plugins/tex --key ~/koine-plugin-key.pem
  python3 tools/pack-plugin.py --verify release/tex-0.1.5.knx
  ```
- `tools/make-latest.py`: scan `release/*.knx` and generate `latest.json`
- `tools/check-plugins.py`: verify manifests against `compatibility.json`
- `tools/check.sh`: compatibility checks + pack and verify every plugin
- `compatibility.json`: host API and plugin API/version contract
- `latest.json`: update manifest (generated by `make-latest.py` for releases)

## Official plugins

| id | extensions | notes |
|---|---|---|
| `typst` | `.typ` | command setting with continuous `typst watch` mode; Typst syntax/outline, diagnostics, format, symbols and insert hooks |
| `tex` | `.tex` `.ltx` | `renderer` select (latexmk / xelatex / lualatex / pdflatex / tectonic), custom command, macro folder (`.sty`) + macro search path; plugin-side `.log` diagnostics and rerun hooks |
| `roff` | `.roff` `.man` `.ms` `.me` `.mom` `.1`-`.9` | `macro` select (ms / me / mom / man), extra macro package, macro folder (`.tmac`) + command override; groff PDF output; troff syntax/outline/format/symbols/insert hooks |
| `bibtex` | `.bib` | BibTeX syntax, entry-key outline and entry insert templates (no build hook) |
| `asciidoc` | `.adoc` `.asciidoc` `.ad` | command override (default `asciidoctor-pdf`); AsciiDoc syntax, outline, format/symbols hooks |
| `qmd` | `.qmd` | Quarto Markdown syntax, outline, format/symbols hooks; `{{< include >}}` related files |
