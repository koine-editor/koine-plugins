koine.build.define(function(ctx)
  local html = koine.settings.get("html_command") or ""
  local text = koine.settings.get("text_command") or ""
  local continuous = koine.settings.get("continuous")
  if continuous == nil then
    continuous = true
  end
  local path = (koine.settings.get("mandoc_path") or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local bin = path ~= "" and path or "mandoc"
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
  local dir = path:match("^(.*)[/\\][^/\\]+$")
  if dir and dir ~= "" then
    spec.env_prepend = { PATH = dir .. (koine.path_sep or ":") }
  end
  return spec
end)
