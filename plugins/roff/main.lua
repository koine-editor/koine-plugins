koine.build.define(function(ctx)
  local override = koine.settings.get("command") or ""
  local macro = koine.settings.get("macro") or "ms"
  local cmd = override
  if cmd == "" then
    cmd = "groff -Tpdf -Kutf8 -" .. macro .. " {file}"
  end
  return {
    cmd = cmd,
    artifact = "{out}/{stem}.pdf",
    stdout = "{out}/{stem}.pdf",
    timeout_secs = 180,
  }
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
    return item.label
  end,
})
