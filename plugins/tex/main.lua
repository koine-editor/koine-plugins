local RENDERERS = {
  latexmk = {
    bin = "latexmk",
    base = { "-pdf" },
    input = "{name}",
    log = true,
    rerun = false,
    flags = true,
  },
  xelatex = {
    bin = "xelatex",
    base = {},
    input = "{name}",
    log = true,
    rerun = true,
    flags = true,
  },
  pdflatex = {
    bin = "pdflatex",
    base = {},
    input = "{name}",
    log = true,
    rerun = true,
    flags = true,
  },
  lualatex = {
    bin = "lualatex",
    base = {},
    input = "{name}",
    log = true,
    rerun = true,
    flags = true,
  },
  tectonic = {
    bin = "tectonic",
    base = { "-X", "compile", "--outdir", "{dir}" },
    input = "{file}",
    log = false,
    rerun = false,
    flags = false,
  },
}

local INTERACTIONS = {
  nonstopmode = true,
  errorstopmode = true,
  scrollmode = true,
  batchmode = true,
}

local TEMP_SUFFIXES = {
  ".aux", ".log", ".out", ".toc", ".lof", ".lot", ".fls",
  ".fdb_latexmk", ".bbl", ".blg", ".bcf", ".run.xml",
  ".nav", ".snm", ".vrb", ".xdv",
}

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function get_bool(key, fallback)
  local value = koine.settings.get(key)
  if type(value) == "boolean" then return value end
  return fallback
end

local function get_text(key, fallback)
  local value = koine.settings.get(key)
  if type(value) == "string" and value ~= "" then return value end
  return fallback
end

local function dirname(path)
  return path:match("^(.*)[/\\][^/\\]+$") or ""
end

local function generated_command(selected, bin)
  local parts = { bin }
  for _, arg in ipairs(selected.base) do parts[#parts + 1] = arg end
  if selected.flags then
    if get_bool("synctex", true) then parts[#parts + 1] = "-synctex=1" end
    if get_bool("file_line_error", true) then parts[#parts + 1] = "-file-line-error" end
    local interaction = get_text("interaction", "nonstopmode")
    if not INTERACTIONS[interaction] then interaction = "nonstopmode" end
    parts[#parts + 1] = "-interaction=" .. interaction
    if get_bool("shell_escape", false) then parts[#parts + 1] = "-shell-escape" end
  end
  local extra = trim(get_text("extra_args", ""))
  if extra ~= "" then parts[#parts + 1] = extra end
  parts[#parts + 1] = selected.input
  return table.concat(parts, " ")
end

koine.build.define(function(ctx)
  local renderer = get_text("renderer", "latexmk")
  local selected = RENDERERS[renderer] or RENDERERS.latexmk
  local custom = get_bool("custom_command", false)
  local override = trim(get_text("command", ""))
  local cmd = override
  local rerun = true
  local env = {}
  local sep = koine.path_sep or ":"
  if not custom then
    local path = trim(get_text(renderer .. "_path", ""))
    local bin = path ~= "" and path or selected.bin
    cmd = generated_command(selected, bin)
    rerun = selected.rerun
    local dirs, seen = {}, {}
    for _, name in ipairs({ "latexmk", "xelatex", "lualatex", "pdflatex", "tectonic" }) do
      local dir = dirname(trim(get_text(name .. "_path", "")))
      if dir ~= "" and not seen[dir] then
        seen[dir] = true
        dirs[#dirs + 1] = dir
      end
    end
    if #dirs > 0 then env.PATH = table.concat(dirs, sep) .. sep end
  end
  local spec = {
    cmd = cmd,
    artifact = "{dir}/{stem}.pdf",
    timeout_secs = 180,
    rerun = rerun,
  }
  if selected.log then
    spec.log = "{dir}/{stem}.log"
    spec.log_format = "latex"
  end
  if get_bool("clean_temp", true) then
    local cleanup = {}
    for _, suffix in ipairs(TEMP_SUFFIXES) do
      cleanup[#cleanup + 1] = "{dir}/{stem}" .. suffix
    end
    spec.cleanup = cleanup
  end
  if get_bool("inject_macro_path", true) then
    env.TEXINPUTS = "{macro_dir}//" .. sep
  end
  if next(env) ~= nil then spec.env_prepend = env end
  return spec
end)

koine.language.define({
  format = function(action, selection)
    if action == "heading" then
      return { before = "\\section{", after = "}" }
    elseif action == "bold" then
      return { before = "\\textbf{", after = "}" }
    elseif action == "italic" then
      return { before = "\\emph{", after = "}" }
    elseif action == "code" then
      return { before = "\\texttt{", after = "}" }
    elseif action == "math" then
      return { before = "$", after = "$" }
    elseif action == "list" then
      return { line_prefix = "\\item " }
    elseif action == "link" then
      return { before = "\\url{", after = "}" }
    end
    return nil
  end,
  symbol = function(item)
    if item.latex ~= nil and item.latex ~= "" then
      return item.latex
    end
    return item.label
  end,
})
