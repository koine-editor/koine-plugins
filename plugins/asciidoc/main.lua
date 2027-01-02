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
})
