local DEFAULT_COMMAND = "typst compile --root {dir} {file} {dir}/{stem}.pdf"
local DEFAULT_WATCH = "typst watch --root {dir} {file} {dir}/{stem}.pdf"

local SYMBOLS = koine.require("symbols")

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function backend()
  local raw = trim(koine.settings.get("backend_path") or "")
  local sep = koine.path_sep or ":"
  if raw == "" then return "typst", nil end
  local base = (raw:match("([^/\\]+)$") or ""):lower()
  local dir = raw:match("^(.*)[/\\][^/\\]+$") or ""
  if base == "typst" or base == "typst.exe" then
    return raw, dir ~= "" and { PATH = dir .. sep } or nil
  end
  return "typst", { PATH = raw .. sep }
end

local function with_bin(command, bin)
  if bin ~= "typst" and (command == DEFAULT_COMMAND or command == DEFAULT_WATCH) then
    return bin .. command:sub(#"typst" + 1)
  end
  return command
end

local function build(ctx)
  local command = koine.settings.get("command") or ""
  if command == "" then
    command = DEFAULT_COMMAND
  end
  local bin, env = backend()
  local spec
  if koine.settings.get("continuous") and command == DEFAULT_COMMAND then
    spec = {
      cmd = with_bin(DEFAULT_WATCH, bin),
      artifact = "{dir}/{stem}.pdf",
      timeout_secs = 180,
      watch = true,
    }
  else
    spec = {
      cmd = with_bin(command, bin),
      artifact = "{dir}/{stem}.pdf",
      timeout_secs = 180,
    }
  end
  if env then spec.env_prepend = env end
  return spec
end

local function parse_typst_log(text)
  local out = {}
  local message = ""
  local severity = "error"
  for raw in (text .. "\n"):gmatch("(.-)\n") do
    raw = raw:gsub("\r$", "")
    local trimmed = trim(raw)
    if trimmed ~= "" then
      local head, rest = trimmed:match("^(error):%s*(.*)$")
      if not head then head, rest = trimmed:match("^(warning):%s*(.*)$") end
      if head then
        severity = head
        message = rest
      else
        local file, lno, col = trimmed:match("^\u{250C}\u{2500}%s+(.+):(%d+):(%d+)$")
        if file then
          out[#out + 1] = {
            severity = severity, kind = severity, file = file,
            line = tonumber(lno), column = tonumber(col),
            message = (message ~= "" and message or trimmed), raw = raw,
          }
          message = ""
        else
          local gfile, glno, gmsg = trimmed:match("^(.-):(%d+):%s+(.*)$")
          if gfile and gfile ~= "" then
            local sev = "info"
            local lower = gmsg:lower()
            if lower:find("error", 1, true) or gmsg:sub(1, 1) == "!" then sev = "error"
            elseif lower:find("warning", 1, true) then sev = "warning" end
            out[#out + 1] = {
              severity = sev, kind = sev, file = gfile,
              line = tonumber(glno), message = gmsg, raw = raw,
            }
          end
        end
      end
    end
  end
  return out
end

koine.build.define(build)

koine.build.diagnostics(function(log_text)
  return parse_typst_log(log_text or "")
end)


local function table_template(rows, cols)
  rows = math.max(1, math.min(6, tonumber(rows) or 3))
  cols = math.max(1, math.min(6, tonumber(cols) or 3))
  local lines = { "#table(", "  columns: " .. cols .. "," }
  for row = 1, rows do
    local cells = {}
    for col = 1, cols do
      if row == 1 and col == 1 then
        cells[col] = "[${1}]"
      else
        cells[col] = "[]"
      end
    end
    lines[#lines + 1] = "  " .. table.concat(cells, ", ") .. ","
  end
  lines[#lines + 1] = ")"
  return table.concat(lines, "\n")
end

koine.language.define({
  format = function(action, selection)
    if action == "heading" then
      return { line_prefix = "= " }
    elseif action == "bold" then
      return { before = "*", after = "*" }
    elseif action == "italic" then
      return { before = "_", after = "_" }
    elseif action == "code" then
      return { before = "`", after = "`" }
    elseif action == "math" then
      return { before = "$", after = "$" }
    elseif action == "list" then
      return { before = "- " }
    elseif action == "link" then
      return { before = '#link("', after = '")' }
    end
    return nil
  end,
  symbols = function()
    return SYMBOLS()
  end,
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "heading-1", label = T("Heading 1"), glyph = "\u{00A7}", hint = "= ", template = "= {selection}${1}" },
            { id = "heading-2", label = T("Heading 2"), glyph = "\u{00A7}", hint = "== ", template = "== {selection}${1}" },
          },
        },
        {
          label = T("Insert content"),
          items = {
            { id = "list", label = T("Bulleted list"), glyph = "\u{2022}", hint = "- ", template = "- {selection}${1}" },
            { id = "enum", label = T("Numbered list"), glyph = "1.", hint = "+ ", template = "+ {selection}${1}" },
            { id = "code", label = T("Code block"), glyph = "</>", hint = "```", template = "```\n{selection}${1}\n```" },
            { id = "figure", label = T("Figure"), glyph = "\u{25A3}", hint = "figure", template = "#figure(\n  image(\"${1}\"),\n  caption: [{selection}],\n)" },
            { id = "table", label = T("Table"), glyph = "\u{25A6}", picker = "grid", rows = { 1, 6 }, cols = { 1, 6 }, render = function(p) return table_template(p.rows, p.cols) end },
          },
        },
        {
          label = T("Insert math"),
          items = {
            { id = "inline-math", label = T("Inline math"), glyph = "$", hint = "$ x $", template = "$ {selection}${1} $" },
            { id = "block-math", label = T("Block equation"), glyph = "\u{2211}", hint = "$ ... $", template = "$\n  {selection}${1}\n$" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "reference", label = T("Citation / reference"), glyph = "@", hint = "@label", template = "@${selection}${1}" },
            { id = "label", label = T("Label"), glyph = "#", hint = "<label>", template = "<${selection}${1}>" },
            { id = "link", label = T("Link"), glyph = "\u{2197}", hint = "#link", template = '#link("${1}")[{selection}]' },
            { id = "footnote", label = T("Footnote"), glyph = "\u{2020}", hint = "footnote", template = "#footnote[{selection}${1}]" },
          },
        },
      },
    }
  end,
})
