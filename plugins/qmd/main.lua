koine.language.define({
  format = function(action, selection)
    if action == "heading" then
      return { line_prefix = "# " }
    elseif action == "bold" then
      return { before = "**", after = "**" }
    elseif action == "italic" then
      return { before = "*", after = "*" }
    elseif action == "code" then
      return { before = "`", after = "`" }
    elseif action == "math" then
      return { before = "$", after = "$" }
    elseif action == "list" then
      return { line_prefix = "- " }
    elseif action == "link" then
      return { before = "[", after = "](url)" }
    end
    return nil
  end,
  symbol = function(item)
    if item.latex ~= nil and item.latex ~= "" then
      return "$" .. item.latex .. "$"
    end
    return item.label or ""
  end,
})
