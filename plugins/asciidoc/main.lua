koine.build.define(function(ctx)
  return {
    cmd = koine.settings.get("command"),
    artifact = "{dir}/{stem}.pdf",
    timeout_secs = 180,
  }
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
