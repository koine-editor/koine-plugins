koine.language.define({
  format = function(action, selection)
    if action == "bold" then
      return { before = "{\\bf ", after = "}" }
    elseif action == "italic" then
      return { before = "{\\it ", after = "}" }
    end
    return nil
  end,
  symbol = function(item)
    if item.id and item.id:sub(1, 4) == "tpl." then
      return item.label or ""
    end
    if item.latex ~= nil and item.latex ~= "" then
      return item.latex
    end
    return item.label or ""
  end,
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert entry"),
          items = {
            { id = "article", label = T("Article"), glyph = "@", hint = "@article", template = "@article{${1},\n  author = {},\n  title = {},\n  journal = {},\n  year = {}\n}" },
            { id = "book", label = T("Book"), glyph = "@", hint = "@book", template = "@book{${1},\n  author = {},\n  title = {},\n  publisher = {},\n  year = {}\n}" },
            { id = "inproceedings", label = T("InProceedings"), glyph = "@", hint = "@inproceedings", template = "@inproceedings{${1},\n  author = {},\n  title = {},\n  booktitle = {},\n  year = {}\n}" },
          },
        },
      },
    }
  end,
})
