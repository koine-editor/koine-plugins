# Koine 插件

Koine 的语言支持全部由插件提供：一个插件 = 一个语言相关的 Lua 程序 + `plugin.toml` 清单。应用默认**不内置任何插件**；仓库根 `plugins/` 里是官方 `typst`、`latex`、`roff` 插件源码，开发态自动发现，发布包不包含它们。

## 目录与发现

- 用户安装目录：`~/.config/koine/plugins/<id>/`（macOS `~/Library/Application Support/koine/plugins/`，Windows `%APPDATA%\koine\plugins\`）。
- 开发态目录：环境变量 `KOINE_PLUGINS_DIR`（`:` 分隔多个）、当前目录 `plugins/`、上级 `plugins/`、可执行文件向上查找的 `plugins/`；同 id 时用户目录优先。
- 安装记录：`~/.config/koine/plugins.toml`；插件设置：`~/.config/koine/plugin-settings/<id>.toml`；信任库：`~/.config/koine/trusted-keys.toml`。

## `.knx` 包格式

`.knx` 是 ZIP，根目录必须含 `plugin.toml` 与入口文件：

```
plugin.toml
main.lua
koine-signature.toml   # 可选，签名块，不参与载荷摘要、安装后不落盘
```

限制（与 `tools/pack-plugin.py`、`src-tauri/src/plugin_package.rs` 一致）：

| 项目 | 限制 |
|---|---|
| 解压总大小 | 32 MiB |
| 单文件 | 16 MiB |
| 条目数 | 2048 |
| 单条路径长度 | 512 字节 |

路径必须使用 `/` 分隔，拒绝绝对路径、`..`、`.`、空段、反斜杠、冒号和 NUL。

### 签名与验签

- 算法：Ed25519（使用 `openssl` 生成与签名，宿主只验签，不持有私钥）。
- 签名对象是**载荷摘要**：非签名文件按 UTF-8 路径字节排序，每条 `路径字节 + 0x00 + sha256(内容)` 拼接后再 sha256。
- `koine-signature.toml`：

```toml
[signature]
algorithm = "ed25519"
key_id = "<sha256(public_key)[..8] 的十六进制>"
public_key = "<32 字节原始公钥 base64>"
signature = "<64 字节签名 base64>"
signed_at = "2026-12-31"
```

### 信任规则

- 三种可安装状态：`verified`（签名者在本地信任库）、`unknown`（签名有效但未知签名者，安装后可在界面点「信任签名者」）、`unsigned`（未签名）。
- 签名校验失败是唯一硬拒绝；不写磁盘。
- TOFU / 签名者连续性：某插件 id 一旦记录了签名者，后续安装或更新必须是同一把钥匙签名；未签名或换钥匙的替换会被拒绝。
- 信任库按 `key_id → { name, public_key, added_at }` 存储；新信任记录名称为空（显示「未命名签名者」），可在「信任」标签内重命名或忘记。忘记信任只把相关插件退回「未知签名者」，不卸载。

### 导入 / 导出

- 导入（设置 → 插件 → 导入 `.knx…`）：校验包、清单、API 版本、签名与连续性后，临时目录解压并原子替换；同 id 升级保留设置文件；安装后若为未知签名者会询问是否信任。
- 导出：打包已安装插件目录；若记录的签名仍与当前文件匹配则带 `koine-signature.toml`（kept），文件被改过则剥离（dropped），本来没签则无签名（none）。
- 启用/停用：停用会卸载 Lua state；重新启用重新加载。
- 卸载：仅用户安装的插件可卸载；删除插件目录，保留 `plugin-settings/<id>.toml`。

## `plugin.toml`

```toml
[plugin]
id = "latex"             # 小写字母、数字、. - _
name = "LaTeX"
version = "0.1.0"        # 插件自身版本
api = "v1.0"             # 宿主 API 版本
description = "..."
license = "BSD-2-Clause"
authors = ["Koine"]
entry = "main.lua"       # 插件目录内相对路径
syntax = "latex"         # 核心编辑器模式: typst / latex / roff / plain
extensions = ["tex", "ltx"]
capabilities = ["build", "settings.own", "language"]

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
placeholder = "latexmk -pdf -outdir={out} {name}"
default_text = ""

[[outline]]
pattern = "^\\s*\\\\section\\*?\\s*\\{([^}]*)\\}"
level = 2
title_group = 1

[update]
manifest = "https://raw.githubusercontent.com/koine-editor/koine-plugins/main/latest.json"
```

设置项字段：

- `text`：`placeholder`、`secret`、`multiline`、`default_text`
- `toggle`：`default_on`
- `select`：`options`、`default`（必须在 options 内）
- `range` / `number`：`min` / `max` / `step` / `unit`、`default`（数值）
- 通用：`key`、`kind`、`label`、`help`

能力（`capabilities`）白名单：`build`、`settings.own`、`language`；未知能力会拒绝加载。

大纲规则字段：`pattern`（正则）、`level` 或 `level_group` + `level_offset`、`title_group`（默认 1）、`strip_marks`。

## API `v1.0`

宿主 API 为 `v1.0`。插件 `api = "v1.0"` 必须与宿主 major 相同且 minor 不高于宿主 minor；不兼容在导入/加载前拒绝。新增向后兼容成员升 minor，改名/改语义/删能力升 major。

Lua 5.4 沙箱：每个插件独立 state、64 MiB 内存上限、每次调用 20,000,000 指令预算、入口源码上限 1 MiB；不提供 `io` / `os` / `require` / `load` / `loadfile` / `dofile`。

可用表：

- 始终：`koine.api_version`（`"v1.0"`）、`koine.version`（宿主版本）、`koine.plugin_id`、`koine.log.info/warn/error(msg)`
- `settings.own`：`koine.settings.get(key)`、`koine.settings.all()`
- `build`：`koine.build.define(function(ctx) ... end)`，`ctx = { file, name, stem, dir, out }`，返回：
  ```lua
  {
    cmd = "groff -Tpdf -Kutf8 -ms {file}",  -- 字符串或字符串数组
    artifact = "{out}/{stem}.pdf",
    log = "{out}/{stem}.log",               -- 可选
    stdout = "{out}/{stem}.pdf",            -- 可选，stdout 重定向到文件
    log_format = "latex",                   -- 可选，latex = 解析 .log 生成结构化诊断
    timeout_secs = 180,
  }
  ```
  占位符由宿主展开：`{file} {name} {stem} {dir} {out}`（`{out}` = `<dir>/.koine`）。
- `language`：`koine.language.define({ format = function(action, selection) ... end, symbol = function(item) ... end })`
  - `format` 返回 `{ before, after }` 或 `{ line_prefix }`，`action` 为 `heading/bold/italic/code/math/list/link`
  - `symbol` 返回插入字符串（`item = { id, label, latex, typst }`）

## 更新源

插件可通过 `[update] manifest = "..."` 声明更新清单，必须 HTTPS（`127.0.0.1` / `localhost` / `[::1]` 的 HTTP 仅开发用）。清单格式（schema 1）：

```json
{
  "schema": 1,
  "repository": "koine-editor/koine-plugins",
  "host_api": "v1.0",
  "generated_at": "2026-12-31T00:00:00Z",
  "plugins": [
    {
      "id": "latex",
      "name": "LaTeX",
      "api": "v1.0",
      "version": "0.1.1",
      "file": "latex-0.1.1.knx",
      "size": 1234,
      "sha256": "<64 位十六进制>",
      "url": "https://.../latex-0.1.1.knx",
      "notes": "Release notes."
    }
  ]
}
```

宿主只在版本严格小于清单版本时提示更新；下载后先校验 SHA-256，再走 `.knx` 验签、签名者连续性、原子替换并重载；设置保留。目前官方插件清单地址为 `https://raw.githubusercontent.com/koine-editor/koine-plugins/main/latest.json`。

## 工具

- `tools/pack-plugin.py`：打包 `.knx`、Ed25519 签名与验签
  ```sh
  python3 tools/pack-plugin.py --new-key ~/koine-plugin-key.pem
  python3 tools/pack-plugin.py plugins/latex --key ~/koine-plugin-key.pem
  python3 tools/pack-plugin.py --verify release/latex-0.1.0.knx
  ```
- `tools/make-latest.py`：扫描 `release/*.knx` 生成 `latest.json`
- `tools/check-plugins.py`：校验清单与 `compatibility.json` 一致
- `tools/check.sh`：兼容性检查 + 打包并验签全部插件
- `compatibility.json`：宿主 API 与各插件 API/版本契约
- `latest.json`：更新清单（发布时由 `make-latest.py` 生成）

## 官方插件

| id | 扩展名 | 说明 |
|---|---|---|
| `typst` | `.typ` | 命令模板设置；Typst 语法/大纲/格式/符号钩子 |
| `latex` | `.tex` `.ltx` | `renderer` 下拉（latexmk / xelatex / pdflatex / tectonic）+ 命令覆盖；`.log` 诊断 |
| `roff` | `.roff` `.man` `.ms` `.me` `.mom` `.1`-`.9` | `macro` 下拉（ms / me / mom / man）+ 命令覆盖；groff 输出 PDF；troff 语法/大纲/格式/符号钩子 |
