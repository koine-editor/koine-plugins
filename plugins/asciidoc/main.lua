koine.build.define(function(ctx)
  local raw = (koine.settings.get("backend_path") or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local bin, dir = "asciidoctor-pdf", ""
  if raw ~= "" then
    local base = (raw:match("([^/\\]+)$") or ""):lower()
    if base == "asciidoctor-pdf" or base == "asciidoctor-pdf.exe" then
      bin = raw
      dir = raw:match("^(.*)[/\\][^/\\]+$") or ""
    else
      dir = raw
    end
  end
  local command = (koine.settings.get("command") or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if command == "" then
    command = bin .. " -o {dir}/{stem}.pdf {file}"
  end
  local spec = {
    cmd = command,
    artifact = "{dir}/{stem}.pdf",
    timeout_secs = 180,
  }
  if dir ~= "" then
    spec.env_prepend = { PATH = dir .. (koine.path_sep or ":") }
  end
  return spec
end)


local function table_template(rows, cols)
  rows = math.max(1, math.min(6, tonumber(rows) or 3))
  cols = math.max(1, math.min(6, tonumber(cols) or 3))
  local lines = { "|===" }
  for row = 1, rows do
    local cells = {}
    for col = 1, cols do
      if row == 1 and col == 1 then
        cells[col] = "| ${1}"
      else
        cells[col] = "| "
      end
    end
    lines[#lines + 1] = table.concat(cells, " ")
  end
  lines[#lines + 1] = "|==="
  return table.concat(lines, "\n")
end

koine.language.define({
  format = function(action, selection)
    if action == "heading" then
      return { line_prefix = "== " }
    elseif action == "bold" then
      return { before = "*", after = "*" }
    elseif action == "italic" then
      return { before = "_", after = "_" }
    elseif action == "code" then
      return { before = "`", after = "`" }
    elseif action == "math" then
      return { before = "latexmath:[", after = "]" }
    elseif action == "list" then
      return { line_prefix = "* " }
    elseif action == "link" then
      return { before = "link:", after = "[]" }
    end
    return nil
  end,
  symbol = function(item)
    local id = item.id or ""
    local templates = {
      ["tpl.section"] = "= ",
      ["tpl.subsection"] = "== ",
      ["tpl.bold"] = "**",
      ["tpl.italic"] = "__",
      ["tpl.code"] = "``",
      ["tpl.itemize"] = "* ",
      ["tpl.bullet"] = "* ",
      ["tpl.enumerate"] = ". ",
      ["tpl.enum"] = ". ",
      ["tpl.matheq"] = "latexmath:[]",
      ["tpl.footnote"] = "footnote:[]",
      ["tpl.url"] = "link:[]",
      ["tpl.table"] = "|===\n|a |b\n|===\n",
    }
    if templates[id] then
      return templates[id]
    end
    local label = item.label or ""
    local out = {}
    for _, code in utf8.codes(label) do
      if code < 128 then
        out[#out + 1] = string.char(code)
      else
        out[#out + 1] = string.format("&#%d;", code)
      end
    end
    return table.concat(out)
  end,
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "section", label = T("Section"), glyph = "\u{00A7}", hint = "== ", template = "== {selection}${1}" },
            { id = "subsection", label = T("Subsection"), glyph = "\u{00A7}", hint = "=== ", template = "=== {selection}${1}" },
          },
        },
        {
          label = T("Insert content"),
          items = {
            { id = "list", label = T("Bulleted list"), glyph = "\u{2022}", hint = "* ", template = "* {selection}${1}" },
            { id = "enum", label = T("Numbered list"), glyph = "1.", hint = ". ", template = ". {selection}${1}" },
            { id = "image", label = T("Image"), glyph = "\u{25A3}", hint = "image::", template = "image::${1}[{selection}]" },
            { id = "table", label = T("Table"), glyph = "\u{25A6}", picker = "grid", rows = { 1, 6 }, cols = { 1, 6 }, render = function(p) return table_template(p.rows, p.cols) end },
            { id = "code", label = T("Code block"), glyph = "</>", hint = "----", template = "[source]\n----\n{selection}${1}\n----" },
          },
        },
        {
          label = T("Insert math"),
          items = {
            { id = "inline-math", label = T("Inline math"), glyph = "$", hint = "latexmath:[]", template = "latexmath:[{selection}${1}]" },
            { id = "block-math", label = T("Block equation"), glyph = "\u{2211}", hint = "[latexmath]", template = "[latexmath]\n++++\n{selection}${1}\n++++" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "ref", label = T("Cross-reference"), glyph = "\u{2192}", hint = "<<>>", template = "<<${1}>>" },
            { id = "link", label = T("Link"), glyph = "\u{2197}", hint = "link:", template = "link:${1}[{selection}]" },
            { id = "footnote", label = T("Footnote"), glyph = "\u{2020}", hint = "footnote:", template = "footnote:[{selection}${1}]" },
          },
        },
      },
    }
  end,
})
