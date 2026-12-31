local function build(ctx)
  return {
    cmd = koine.settings.get("command"),
    artifact = "{out}/{stem}.pdf",
    timeout_secs = 180,
  }
end

koine.build.define(build)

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
      return { line_prefix = "- " }
    elseif action == "link" then
      return { before = '#link("', after = '")' }
    end
    return nil
  end,
  symbol = function(item)
    if item.typst ~= nil and item.typst ~= "" then
      return item.typst
    end
    return item.label
  end,
})
