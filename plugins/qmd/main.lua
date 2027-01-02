
local function table_template(rows, cols)
  rows = math.max(1, math.min(6, tonumber(rows) or 3))
  cols = math.max(1, math.min(6, tonumber(cols) or 3))
  local function row(cells)
    return "| " .. table.concat(cells, " | ") .. " |"
  end
  local header = {}
  local sep = {}
  for col = 1, cols do
    header[col] = (col == 1) and "${1}" or ""
    sep[col] = "---"
  end
  local lines = { row(header), row(sep) }
  for _ = 2, rows do
    local cells = {}
    for col = 1, cols do
      cells[col] = ""
    end
    lines[#lines + 1] = row(cells)
  end
  return table.concat(lines, "\n")
end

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
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "heading-1", label = T("Heading 1"), glyph = "#", hint = "# ", template = "# {selection}${1}" },
            { id = "heading-2", label = T("Heading 2"), glyph = "#", hint = "## ", template = "## {selection}${1}" },
          },
        },
        {
          label = T("Insert content"),
          items = {
            { id = "list", label = T("Bulleted list"), glyph = "\u{2022}", hint = "- ", template = "- {selection}${1}" },
            { id = "enum", label = T("Numbered list"), glyph = "1.", hint = "1. ", template = "1. {selection}${1}" },
            { id = "task", label = T("Task item"), glyph = "[ ]", hint = "- [ ]", template = "- [ ] {selection}${1}" },
            { id = "code", label = T("Code block"), glyph = "</>", hint = "```", template = "```\n{selection}${1}\n```" },
            { id = "image", label = T("Image"), glyph = "\u{25A3}", hint = "![alt](path)", template = "![{selection}](${1})" },
            { id = "table", label = T("Table"), glyph = "\u{25A6}", picker = "grid", rows = { 1, 6 }, cols = { 1, 6 }, render = function(p) return table_template(p.rows, p.cols) end },
          },
        },
        {
          label = T("Insert math"),
          items = {
            { id = "inline-math", label = T("Inline math"), glyph = "$", hint = "$...$", template = "${selection}${1}$" },
            { id = "display-math", label = T("Display math"), glyph = "\u{2211}", hint = "$$...$$", template = "$$\n{selection}${1}\n$$" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "cite", label = T("Citation"), glyph = "[1]", hint = "[@key]", template = "[@${selection}${1}]" },
            { id = "link", label = T("Link"), glyph = "\u{2197}", hint = "text", template = "[{selection}](${1})" },
            { id = "footnote", label = T("Footnote"), glyph = "\u{2020}", hint = "[^1]", template = "[^${1}]" },
          },
        },
      },
    }
  end,
})
