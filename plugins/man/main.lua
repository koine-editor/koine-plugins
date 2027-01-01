local DEFAULT_HTML = "mandoc -T html {file}"
local DEFAULT_TEXT = "mandoc -T utf8 -O width=68 {file}"

koine.build.define(function(ctx)
  local html = koine.settings.get("html_command") or ""
  local text = koine.settings.get("text_command") or ""
  local continuous = koine.settings.get("continuous")
  if continuous == nil then
    continuous = true
  end
  if html == "" then
    html = DEFAULT_HTML
  end
  if text == "" then
    text = DEFAULT_TEXT
  end
  return {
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
end)
