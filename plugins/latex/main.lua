local RENDERERS = {
  latexmk = {
    cmd = "latexmk -pdf -synctex=1 -interaction=nonstopmode -file-line-error -outdir={out} {name}",
    log = true,
  },
  xelatex = {
    cmd = "xelatex -synctex=1 -interaction=nonstopmode -file-line-error -output-directory={out} {name}",
    log = true,
  },
  pdflatex = {
    cmd = "pdflatex -synctex=1 -interaction=nonstopmode -file-line-error -output-directory={out} {name}",
    log = true,
  },
  tectonic = {
    cmd = "tectonic -X compile --outdir {out} {file}",
    log = false,
  },
}

koine.build.define(function(ctx)
  local override = koine.settings.get("command") or ""
  local renderer = koine.settings.get("renderer") or "latexmk"
  local selected = RENDERERS[renderer] or RENDERERS.latexmk
  local cmd = override
  if cmd == "" then
    cmd = selected.cmd
  end
  local spec = {
    cmd = cmd,
    artifact = "{out}/{stem}.pdf",
    timeout_secs = 180,
  }
  if selected.log then
    spec.log = "{out}/{stem}.log"
    spec.log_format = "latex"
  end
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
