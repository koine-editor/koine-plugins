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
