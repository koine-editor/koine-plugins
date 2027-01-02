koine.build.define(function(ctx)
  local override = koine.settings.get("command") or ""
  local macro = koine.settings.get("macro") or "ms"
  local raw = (koine.settings.get("backend_path") or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local bin, dir = "groff", ""
  if raw ~= "" then
    local base = (raw:match("([^/\\]+)$") or ""):lower()
    if base == "groff" or base == "groff.exe" then
      bin = raw
      dir = raw:match("^(.*)[/\\][^/\\]+$") or ""
    else
      dir = raw
    end
  end
  local cmd = override
  if cmd == "" then
    cmd = bin .. " -Tpdf -Kutf8 -M {macro_dir} -" .. macro
    local extra = (koine.settings.get("extra_macro") or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if extra:match("^[A-Za-z0-9_.-]+$") then
      cmd = cmd .. " -m" .. extra
    end
    cmd = cmd .. " {file}"
  end
  local spec = {
    cmd = cmd,
    artifact = "{dir}/{stem}.pdf",
    stdout = "{dir}/{stem}.pdf",
    timeout_secs = 180,
  }
  if dir ~= "" then
    spec.env_prepend = { PATH = dir .. (koine.path_sep or ":") }
  end
  return spec
end)

koine.language.define({
  format = function(action, selection)
    if action == "heading" then
      return { line_prefix = ".SH " }
    elseif action == "bold" then
      return { before = "\\fB", after = "\\fR" }
    elseif action == "italic" then
      return { before = "\\fI", after = "\\fR" }
    elseif action == "code" then
      return { before = "\\f[CR]", after = "\\fR" }
    elseif action == "math" then
      return { before = "\\fI", after = "\\fR" }
    elseif action == "list" then
      return { line_prefix = ".IP \\(bu 2\n" }
    elseif action == "link" then
      return { before = "\\fI", after = "\\fR" }
    end
    return nil
  end,
  symbol = function(item)
    local id = item.id or ""
    local templates = {
      ["tpl.section"] = ".SH ",
      ["tpl.subsection"] = ".SS ",
      ["tpl.bold"] = "\\fB\\fR",
      ["tpl.italic"] = "\\fI\\fR",
      ["tpl.code"] = "\\f[CR]\\fR",
      ["tpl.itemize"] = ".IP \\(bu 2\n",
      ["tpl.bullet"] = ".IP \\(bu 2\n",
      ["tpl.enumerate"] = ".IP 1. 2\n",
      ["tpl.enum"] = ".IP 1. 2\n",
    }
    if templates[id] then
      return templates[id]
    end
    local label = item.label or ""
    local count = 0
    local only = nil
    for _, code in utf8.codes(label) do
      count = count + 1
      only = code
    end
    if count == 1 and only and only >= 128 then
      return string.format("\\[u%04X]", only)
    end
    if item.latex ~= nil and item.latex ~= "" and count > 1 then
      -- combining forms do not have a single groff glyph
      return label
    end
    return label
  end,
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "section", label = T("Section"), glyph = "\u{00A7}", hint = ".SH", template = ".SH {selection}${1}" },
            { id = "subsection", label = T("Subsection"), glyph = "\u{00A7}", hint = ".SS", template = ".SS {selection}${1}" },
          },
        },
        {
          label = T("Insert content"),
          items = {
            { id = "paragraph", label = T("Paragraph"), glyph = "\u{00B6}", hint = ".PP", template = ".PP\n{selection}${1}" },
            { id = "list", label = T("Bulleted list"), glyph = "\u{2022}", hint = ".IP", template = ".IP \\(bu 2\n{selection}${1}" },
            { id = "enum", label = T("Numbered list"), glyph = "1.", hint = ".IP 1.", template = ".IP 1. 2\n{selection}${1}" },
            { id = "code", label = T("Code block"), glyph = "</>", hint = ".nf", template = ".nf\n{selection}${1}\n.fi" },
            { id = "quote", label = T("Quote"), glyph = "\u{201C}", hint = ".QS", template = ".QS\n{selection}${1}\n.QE" },
          },
        },
        {
          label = T("Insert math"),
          items = {
            { id = "equation", label = T("Equation"), glyph = "\u{2211}", hint = ".EQ", template = ".EQ\n{selection}${1}\n.EN" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "footnote", label = T("Footnote"), glyph = "\u{2020}", hint = ".FS", template = ".FS\n{selection}${1}\n.FE" },
          },
        },
      },
    }
  end,
})
