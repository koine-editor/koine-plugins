local SYMBOLS = koine.require("symbols")

koine.build.define(function(ctx)
  local html = koine.settings.get("html_command") or ""
  local text = koine.settings.get("text_command") or ""
  local continuous = koine.settings.get("continuous")
  if continuous == nil then
    continuous = true
  end
  local raw = (koine.settings.get("backend_path") or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local bin, dir = "mandoc", ""
  if raw ~= "" then
    local base = (raw:match("([^/\\]+)$") or ""):lower()
    if base == "mandoc" or base == "mandoc.exe" then
      bin = raw
      dir = raw:match("^(.*)[/\\][^/\\]+$") or ""
    else
      dir = raw
    end
  end
  if html == "" then
    html = bin .. " -T html {file}"
  end
  if text == "" then
    text = bin .. " -T utf8 -O width=68 {file}"
  end
  local spec = {
    cmd = html,
    stdout = "{out}/{stem}.html",
    artifact = "{out}/{stem}.html",
    timeout_secs = 60,
    watch_rebuild = continuous,
    previews = {
      { kind = "html", artifact = "{out}/{stem}.html" },
      {
        kind = "text",
        artifact = "{out}/{stem}.txt",
        cmd = text,
        stdout = "{out}/{stem}.txt",
      },
    },
  }
  if dir ~= "" then
    spec.env_prepend = { PATH = dir .. (koine.path_sep or ":") }
  end
  return spec
end)

koine.language.define({
  symbols = function()
    return SYMBOLS()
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
            { id = "tagged", label = T("Tagged paragraph"), glyph = "\u{25B8}", hint = ".TP", template = ".TP\n${1}\n{selection}" },
            { id = "list", label = T("Bulleted list"), glyph = "\u{2022}", hint = ".IP", template = ".IP \\(bu 2\n{selection}${1}" },
            { id = "code", label = T("Code block"), glyph = "</>", hint = ".nf", template = ".nf\n{selection}${1}\n.fi" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "link", label = T("Link"), glyph = "\u{2197}", hint = ".UR", template = ".UR ${1}\n{selection}\n.UE" },
          },
        },
      },
    }
  end,
})
