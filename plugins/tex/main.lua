local SYMBOLS = koine.require("symbols")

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

local function backend_dir()
  local raw = trim(get_text("backend_path", ""))
  if raw == "" then return "" end
  local base = (raw:match("([^/\\]+)$") or ""):lower()
  for _, name in ipairs({ "latexmk", "xelatex", "lualatex", "pdflatex", "tectonic" }) do
    if base == name or base == name .. ".exe" then
      return dirname(raw)
    end
  end
  return raw
end

local function generated_command(selected)
  local parts = { selected.bin }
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
  local dir = backend_dir()
  if dir ~= "" then env.PATH = dir .. sep end
  if not custom then
    cmd = generated_command(selected)
    rerun = selected.rerun
  end
  local spec = {
    cmd = cmd,
    artifact = "{dir}/{stem}.pdf",
    timeout_secs = 180,
    rerun = rerun,
  }
  if selected.log then
    spec.log = "{dir}/{stem}.log"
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


local function each_line(text, fn)
  for raw in (text .. "\n"):gmatch("(.-)\n") do
    fn((raw:gsub("\r$", "")))
  end
end

local function severity_for(message)
  local lower = message:lower()
  if lower:find("error", 1, true) or message:sub(1, 1) == "!" then return "error" end
  if lower:find("warning", 1, true) then return "warning" end
  return "info"
end

local function input_line(message)
  local line = message:match("on input line%s+(%d+)")
    or message:match("in paragraph at lines?%s+(%d+)")
    or message:match("at lines?%s+(%d+)")
  return line and tonumber(line) or nil
end

local function package_warning(line)
  local sev, msg = line:match("^LaTeX%s+(Warning):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^LaTeX%s+(Error):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^LaTeX Font%s+(Warning):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^LaTeX Font%s+(Error):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^Package%s+%S+%s+(Warning):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^Package%s+%S+%s+(Error):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^Class%s+%S+%s+(Warning):%s*(.*)$")
  if sev then return sev, msg end
  sev, msg = line:match("^Class%s+%S+%s+(Error):%s*(.*)$")
  if sev then return sev, msg end
  return nil
end

local function tex_context(line)
  return line:match("%(([^()%s]+%.tex)") or line:match("%(([^()%s]+%.ltx)")
end

local function parse_latex_log(text, root_name)
  local out = {}
  local current_file = (root_name and root_name ~= "") and root_name or nil
  local pending = nil
  each_line(text, function(raw)
    local trimmed = raw:match("^%s*(.-)%s*$")
    if trimmed == "" then return end
    local context = tex_context(raw)
    if context then current_file = context end
    local file, lno, msg = trimmed:match("^(.-):(%d+):%s*(.*)$")
    if file and file ~= "" then
      local message = trim(msg)
      local sev = severity_for(message)
      out[#out + 1] = {
        severity = sev, kind = sev, file = file, line = tonumber(lno),
        message = message, raw = raw,
      }
      pending = nil
      return
    end
    local bang = trimmed:match("^!%s*(.*)$")
    if bang then
      out[#out + 1] = {
        severity = "error", kind = "error", file = current_file,
        message = trim(bang), raw = raw,
      }
      pending = #out
      return
    end
    local marker = trimmed:match("^l%.(%d+)")
    if marker then
      if pending then
        local entry = out[pending]
        if entry.line == nil then
          entry.line = tonumber(marker)
          entry.raw = entry.raw .. " | " .. trimmed
        end
        pending = nil
      end
      return
    end
    if trimmed:match("^Overfull%s+\\[hv]box") or trimmed:match("^Underfull%s+\\[hv]box") then
      out[#out + 1] = {
        severity = "warning", kind = "badbox", file = current_file,
        line = input_line(trimmed), message = trimmed, raw = raw,
      }
      pending = nil
      return
    end
    local sev_word, warning_msg = package_warning(trimmed)
    if sev_word then
      local sev = (sev_word == "Error") and "error" or "warning"
      out[#out + 1] = {
        severity = sev, kind = sev, file = current_file,
        line = input_line(warning_msg), message = warning_msg, raw = raw,
      }
      pending = nil
    end
  end)
  return out
end

local RERUN_MARKERS = {
  "rerun to get",
  "rerun latex",
  "label(s) may have changed",
  "citation(s) may have changed",
  "there were undefined references",
}

local function wants_rerun(log_text)
  local lower = tostring(log_text or ""):lower()
  for _, marker in ipairs(RERUN_MARKERS) do
    if lower:find(marker, 1, true) then return true end
  end
  return false
end

koine.build.diagnostics(function(log_text, ctx)
  local root = ctx and ctx.name or nil
  return parse_latex_log(log_text or "", root)
end)

koine.build.rerun(function(log_text)
  return wants_rerun(log_text)
end)

local function table_template(rows, cols)
  rows = math.max(1, math.min(6, tonumber(rows) or 3))
  cols = math.max(1, math.min(6, tonumber(cols) or 3))
  local lines = {
    "\\begin{table}[htbp]",
    "  \\centering",
    "  \\begin{tabular}{" .. string.rep("l", cols) .. "}",
    "    \\hline",
  }
  for row = 1, rows do
    local cells = {}
    for col = 1, cols do
      if row == 1 and col == 1 then
        cells[col] = "${1}"
      else
        cells[col] = ""
      end
    end
    lines[#lines + 1] = "    " .. table.concat(cells, " & ") .. " \\\\"
    if row == 1 then
      lines[#lines + 1] = "    \\hline"
    end
  end
  lines[#lines + 1] = "    \\hline"
  lines[#lines + 1] = "  \\end{tabular}"
  lines[#lines + 1] = "  \\caption{}"
  lines[#lines + 1] = "  \\label{tab:}"
  lines[#lines + 1] = "\\end{table}"
  return table.concat(lines, "\n")
end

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
  symbols = function()
    return SYMBOLS()
  end,
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "section", label = T("Section"), glyph = "\u{00A7}", hint = "\\section", template = "\\section{{selection}${1}}" },
            { id = "subsection", label = T("Subsection"), glyph = "\u{00A7}", hint = "\\subsection", template = "\\subsection{{selection}${1}}" },
            { id = "chapter", label = T("Chapter"), glyph = "\u{00A7}", hint = "\\chapter", template = "\\chapter{{selection}${1}}" },
          },
        },
        {
          label = T("Insert content"),
          items = {
            { id = "itemize", label = T("Itemized list"), glyph = "\u{2022}", hint = "itemize", template = "\\begin{itemize}\n  \\item {selection}${1}\n\\end{itemize}" },
            { id = "figure", label = T("Figure"), glyph = "\u{25A3}", hint = "figure", template = "\\begin{figure}[htbp]\n  \\centering\n  \\includegraphics[width=0.8\\linewidth]{${1}}\n  \\caption{}\n  \\label{fig:}\n\\end{figure}" },
            { id = "table", label = T("Table"), glyph = "\u{25A6}", picker = "grid", rows = { 1, 6 }, cols = { 1, 6 }, render = function(p) return table_template(p.rows, p.cols) end },
            { id = "code", label = T("Code block"), glyph = "</>", hint = "verbatim", template = "\\begin{verbatim}\n{selection}${1}\n\\end{verbatim}" },
          },
        },
        {
          label = T("Insert math"),
          items = {
            { id = "inline-math", label = T("Inline math"), glyph = "$", hint = "$...$", template = "${selection}${1}$" },
            { id = "display-math", label = T("Display math"), glyph = "\u{2211}", hint = "\\[...\\]", template = "\\[\n  {selection}${1}\n\\]" },
            { id = "align", label = T("Align environment"), glyph = "\u{2261}", hint = "align", template = "\\begin{align}\n  {selection}${1}\n\\end{align}" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "cite", label = T("Citation"), glyph = "[1]", hint = "\\cite", template = "\\cite{{selection}${1}}" },
            { id = "ref", label = T("Cross-reference"), glyph = "\u{2192}", hint = "\\ref", template = "\\ref{{selection}${1}}" },
            { id = "label", label = T("Label"), glyph = "#", hint = "\\label", template = "\\label{{selection}${1}}" },
            { id = "link", label = T("Link"), glyph = "\u{2197}", hint = "\\href", template = "\\href{${1}}{{selection}}" },
            { id = "footnote", label = T("Footnote"), glyph = "\u{2020}", hint = "\\footnote", template = "\\footnote{{selection}${1}}" },
          },
        },
      },
    }
  end,
})
