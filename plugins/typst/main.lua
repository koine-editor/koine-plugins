local DEFAULT_COMMAND = "typst compile --root {dir} {file} {dir}/{stem}.pdf"
local DEFAULT_WATCH = "typst watch --root {dir} {file} {dir}/{stem}.pdf"

local SYMBOLS = {
  ["accent.overbrace"] = "brace.t",
  ["accent.underbrace"] = "brace.b",
  ["arrow.Downarrow"] = "arrow.b.double",
  ["arrow.Leftarrow"] = "arrow.l.double",
  ["arrow.Leftrightarrow"] = "arrow.l.r.double",
  ["arrow.Longleftarrow"] = "arrow.l.double.long",
  ["arrow.Longleftrightarrow"] = "arrow.l.r.double.long",
  ["arrow.Longrightarrow"] = "arrow.r.double.long",
  ["arrow.Rightarrow"] = "arrow.r.double",
  ["arrow.Uparrow"] = "arrow.t.double",
  ["arrow.Updownarrow"] = "arrow.t.b.double",
  ["arrow.circlearrowleft"] = "arrow.ccw",
  ["arrow.circlearrowright"] = "arrow.cw",
  ["arrow.curvearrowleft"] = "arrow.ccw.half",
  ["arrow.curvearrowright"] = "arrow.cw.half",
  ["arrow.down"] = "arrow.b",
  ["arrow.downdownarrows"] = "arrows.bb",
  ["arrow.hookleftarrow"] = "arrow.l.hook",
  ["arrow.hookrightarrow"] = "arrow.r.hook",
  ["arrow.leadsto"] = "arrow.r.squiggly",
  ["arrow.left"] = "arrow.l",
  ["arrow.leftarrowtail"] = "arrow.l.tail",
  ["arrow.leftharpoondown"] = "harpoon.lb",
  ["arrow.leftharpoonup"] = "harpoon.lt",
  ["arrow.leftleftarrows"] = "arrows.ll",
  ["arrow.leftright"] = "arrow.l.r",
  ["arrow.leftrightarrows"] = "arrows.lr",
  ["arrow.leftrightharpoons"] = "harpoons.ltrb",
  ["arrow.longleft"] = "arrow.l.long",
  ["arrow.longleftarrow"] = "arrow.l.long",
  ["arrow.longleftrightarrow"] = "arrow.l.r.long",
  ["arrow.longmapsto"] = "arrow.r.long.bar",
  ["arrow.longrightarrow"] = "arrow.r.long",
  ["arrow.longto"] = "arrow.r.long",
  ["arrow.looparrowleft"] = "arrow.l.loop",
  ["arrow.looparrowright"] = "arrow.r.loop",
  ["arrow.mapsto"] = "arrow.r.bar",
  ["arrow.nLeftarrow"] = "arrow.l.double.not",
  ["arrow.nRightarrow"] = "arrow.r.double.not",
  ["arrow.nearrow"] = "arrow.tr",
  ["arrow.nleftarrow"] = "arrow.l.not",
  ["arrow.nrightarrow"] = "arrow.r.not",
  ["arrow.nwarrow"] = "arrow.tl",
  ["arrow.rightarrowtail"] = "arrow.r.tail",
  ["arrow.rightharpoondown"] = "harpoon.rb",
  ["arrow.rightharpoonup"] = "harpoon.rt",
  ["arrow.rightleftarrows"] = "arrows.rl",
  ["arrow.rightleftharpoons"] = "harpoons.rtlb",
  ["arrow.rightrightarrows"] = "arrows.rr",
  ["arrow.searrow"] = "arrow.br",
  ["arrow.swarrow"] = "arrow.bl",
  ["arrow.to"] = "arrow.r",
  ["arrow.twoheadleftarrow"] = "arrow.l.twohead",
  ["arrow.twoheadrightarrow"] = "arrow.r.twohead",
  ["arrow.up"] = "arrow.t",
  ["arrow.updownarrow"] = "arrow.t.b.double",
  ["arrow.upuparrows"] = "arrows.tt",
  ["delim.Downarrow"] = "arrow.b.double",
  ["delim.Uparrow"] = "arrow.t.double",
  ["delim.Updownarrow"] = "arrow.t.b.double",
  ["delim.Vert"] = "bar.v.double",
  ["delim.backslash"] = "backslash",
  ["delim.downarrow"] = "arrow.b",
  ["delim.lVert"] = "bar.v.double",
  ["delim.langle"] = "chevron.l",
  ["delim.lbrace"] = "brace.l",
  ["delim.lbracket"] = "bracket.l",
  ["delim.lceil"] = "ceil.l",
  ["delim.lfloor"] = "floor.l",
  ["delim.llbracket"] = "bracket.l.stroked",
  ["delim.llcorner"] = "corner.l.b",
  ["delim.lrcorner"] = "corner.r.b",
  ["delim.lvert"] = "bar.v",
  ["delim.rVert"] = "bar.v.double",
  ["delim.rangle"] = "chevron.r",
  ["delim.rbrace"] = "brace.r",
  ["delim.rbracket"] = "bracket.r",
  ["delim.rceil"] = "ceil.r",
  ["delim.rfloor"] = "floor.r",
  ["delim.rrbracket"] = "bracket.r.stroked",
  ["delim.rvert"] = "bar.v",
  ["delim.slash"] = "slash",
  ["delim.ulcorner"] = "corner.l.t",
  ["delim.uparrow"] = "arrow.t",
  ["delim.urcorner"] = "corner.r.t",
  ["delim.vert"] = "bar.v",
  ["greek.Alpha"] = "Alpha",
  ["greek.Beta"] = "Beta",
  ["greek.Chi"] = "Chi",
  ["greek.Delta"] = "Delta",
  ["greek.Epsilon"] = "Epsilon",
  ["greek.Eta"] = "Eta",
  ["greek.Gamma"] = "Gamma",
  ["greek.Iota"] = "Iota",
  ["greek.Kappa"] = "Kappa",
  ["greek.Lambda"] = "Lambda",
  ["greek.Mu"] = "Mu",
  ["greek.Nu"] = "Nu",
  ["greek.Omega"] = "Omega",
  ["greek.Omicron"] = "Omicron",
  ["greek.Phi"] = "Phi",
  ["greek.Pi"] = "Pi",
  ["greek.Psi"] = "Psi",
  ["greek.Rho"] = "Rho",
  ["greek.Sigma"] = "Sigma",
  ["greek.Tau"] = "Tau",
  ["greek.Theta"] = "Theta",
  ["greek.Upsilon"] = "Upsilon",
  ["greek.Xi"] = "Xi",
  ["greek.Zeta"] = "Zeta",
  ["greek.alpha"] = "alpha",
  ["greek.beta"] = "beta",
  ["greek.chi"] = "chi",
  ["greek.delta"] = "delta",
  ["greek.digamma"] = "digamma",
  ["greek.epsilon"] = "epsilon",
  ["greek.epsilon2"] = "epsilon.alt",
  ["greek.eta"] = "eta",
  ["greek.gamma"] = "gamma",
  ["greek.iota"] = "iota",
  ["greek.kappa"] = "kappa",
  ["greek.lambda"] = "lambda",
  ["greek.mu"] = "mu",
  ["greek.nu"] = "nu",
  ["greek.omega"] = "omega",
  ["greek.phi"] = "phi",
  ["greek.phi2"] = "phi.alt",
  ["greek.pi"] = "pi",
  ["greek.pi2"] = "pi.alt",
  ["greek.psi"] = "psi",
  ["greek.rho"] = "rho",
  ["greek.rho2"] = "rho.alt",
  ["greek.sigma"] = "sigma",
  ["greek.sigma2"] = "sigma.alt",
  ["greek.tau"] = "tau",
  ["greek.theta"] = "theta",
  ["greek.theta2"] = "theta.alt",
  ["greek.upsilon"] = "upsilon",
  ["greek.varTheta"] = "Theta.alt",
  ["greek.varkappa"] = "kappa.alt",
  ["greek.xi"] = "xi",
  ["greek.zeta"] = "zeta",
  ["math.Im"] = "Im",
  ["math.Re"] = "Re",
  ["math.angle"] = "angle",
  ["math.approx"] = "approx",
  ["math.ast"] = "ast.op",
  ["math.asymp"] = "asymp",
  ["math.backprime"] = "prime.rev",
  ["math.because"] = "because",
  ["math.bigcap"] = "inter.big",
  ["math.bigcup"] = "union.big",
  ["math.bigodot"] = "dot.o.big",
  ["math.bigoplus"] = "plus.o.big",
  ["math.bigotimes"] = "times.o.big",
  ["math.bigsqcup"] = "union.sq.big",
  ["math.bigtriangledown"] = "triangle.stroked.b",
  ["math.bigtriangleup"] = "triangle.stroked.t",
  ["math.biguplus"] = "union.plus.big",
  ["math.bigvee"] = "or.big",
  ["math.bigwedge"] = "and.big",
  ["math.bullet"] = "bullet",
  ["math.cap"] = "inter",
  ["math.cdot"] = "dot.c",
  ["math.circ"] = "circle.stroked.tiny",
  ["math.cong"] = "tilde.equiv",
  ["math.coprod"] = "product.co",
  ["math.cup"] = "union",
  ["math.dagger"] = "dagger",
  ["math.dashv"] = "tack.l",
  ["math.ddagger"] = "dagger.double",
  ["math.diamond"] = "diamond.stroked.small",
  ["math.div"] = "div",
  ["math.dots"] = "dots.h",
  ["math.dprime"] = "prime.double",
  ["math.ell"] = "ell",
  ["math.emptyset"] = "emptyset",
  ["math.equiv"] = "eq.triple",
  ["math.exists"] = "exists",
  ["math.forall"] = "forall",
  ["math.frown"] = "frown",
  ["math.geq"] = "gt.eq",
  ["math.gg"] = "gt.double",
  ["math.iiint"] = "integral.triple",
  ["math.iint"] = "integral.double",
  ["math.in"] = "in",
  ["math.infty"] = "infinity",
  ["math.int"] = "integral",
  ["math.leq"] = "lt.eq",
  ["math.ll"] = "lt.double",
  ["math.mathbb.C"] = "CC",
  ["math.mathbb.H"] = "HH",
  ["math.mathbb.N"] = "NN",
  ["math.mathbb.P"] = "PP",
  ["math.mathbb.Q"] = "QQ",
  ["math.mathbb.R"] = "RR",
  ["math.mathbb.Z"] = "ZZ",
  ["math.measuredangle"] = "angle.arc",
  ["math.mid"] = "divides",
  ["math.models"] = "tack.rr",
  ["math.mp"] = "minus.plus",
  ["math.nabla"] = "gradient",
  ["math.neg"] = "not",
  ["math.neq"] = "eq.not",
  ["math.nexists"] = "exists.not",
  ["math.ni"] = "in.rev",
  ["math.nmid"] = "divides.not",
  ["math.notin"] = "in.not",
  ["math.odot"] = "dot.o",
  ["math.oint"] = "integral.cont",
  ["math.ominus"] = "minus.o",
  ["math.oplus"] = "plus.o",
  ["math.oslash"] = "slash.o",
  ["math.otimes"] = "times.o",
  ["math.parallel"] = "parallel",
  ["math.partial"] = "partial",
  ["math.perp"] = "bot",
  ["math.pm"] = "plus.minus",
  ["math.prec"] = "prec",
  ["math.preceq"] = "prec.eq",
  ["math.prime"] = "prime",
  ["math.prod"] = "product",
  ["math.propto"] = "prop",
  ["math.setminus"] = "without",
  ["math.sim"] = "tilde.op",
  ["math.simeq"] = "tilde.eq",
  ["math.smile"] = "smile",
  ["math.sphericalangle"] = "angle.spheric",
  ["math.sqcap"] = "inter.sq",
  ["math.sqcup"] = "union.sq",
  ["math.sqsubset"] = "subset.sq",
  ["math.sqsubseteq"] = "subset.eq.sq",
  ["math.sqsupset"] = "supset.sq",
  ["math.sqsupseteq"] = "supset.eq.sq",
  ["math.star"] = "star.op",
  ["math.subset"] = "subset",
  ["math.subseteq"] = "subset.eq",
  ["math.succ"] = "succ",
  ["math.succeq"] = "succ.eq",
  ["math.sum"] = "sum",
  ["math.supset"] = "supset",
  ["math.supseteq"] = "supset.eq",
  ["math.therefore"] = "therefore",
  ["math.times"] = "times",
  ["math.triangleleft"] = "triangle.stroked.l",
  ["math.triangleright"] = "triangle.stroked.r",
  ["math.uplus"] = "union.plus",
  ["math.varnothing"] = "emptyset",
  ["math.vdash"] = "tack.r",
  ["math.vee"] = "or",
  ["math.wedge"] = "and",
  ["math.wp"] = "pee",
  ["math.wr"] = "wreath",
  ["misc.AA"] = "angstrom",
  ["misc.bigstar"] = "star.filled",
  ["misc.blacksquare"] = "square.filled",
  ["misc.bullet"] = "bullet",
  ["misc.cent"] = "cent",
  ["misc.check"] = "checkmark",
  ["misc.clubsuit"] = "suit.club.filled",
  ["misc.copyright"] = "copyright",
  ["misc.cross"] = "crossmark",
  ["misc.currency"] = "currency",
  ["misc.dagger"] = "dagger",
  ["misc.ddagger"] = "dagger.double",
  ["misc.degree"] = "degree",
  ["misc.diamondsuit"] = "suit.diamond.stroked",
  ["misc.dotlessi"] = "dotless.i",
  ["misc.dotlessj"] = "dotless.j",
  ["misc.emdash"] = "dash.em",
  ["misc.emspace"] = "space.quad",
  ["misc.endash"] = "dash.en",
  ["misc.enspace"] = "space.en",
  ["misc.euro"] = "euro",
  ["misc.flat"] = "flat",
  ["misc.guillemotleft"] = "quote.chevron.l.double",
  ["misc.guillemotright"] = "quote.chevron.r.double",
  ["misc.heartsuit"] = "suit.heart.stroked",
  ["misc.ldots"] = "dots.h",
  ["misc.ldquo"] = "quote.l.double",
  ["misc.lozenge"] = "lozenge.stroked",
  ["misc.lsquo"] = "quote.l.single",
  ["misc.maltese"] = "maltese",
  ["misc.natural"] = "natural",
  ["misc.nbsp"] = "space.nobreak",
  ["misc.number"] = "numero",
  ["misc.paragraph"] = "pilcrow",
  ["misc.perthousand"] = "permille",
  ["misc.pound"] = "pound",
  ["misc.rdquo"] = "quote.r.double",
  ["misc.registered"] = "trademark.registered",
  ["misc.rsquo"] = "quote.r.single",
  ["misc.section"] = "section",
  ["misc.sharp"] = "sharp",
  ["misc.spadesuit"] = "suit.spade.filled",
  ["misc.squarebox"] = "square.stroked",
  ["misc.star"] = "star.stroked",
  ["misc.thinspace"] = "space.thin",
  ["misc.trademark"] = "trademark",
  ["misc.triangle"] = "triangle.stroked.t",
  ["misc.yen"] = "yen",
}

local ACCENTS = {
  ["accent.hat"] = "hat()",
  ["accent.widehat"] = "hat()",
  ["accent.bar"] = "macron()",
  ["accent.overline"] = "overline()",
  ["accent.tilde"] = "tilde()",
  ["accent.widetilde"] = "tilde()",
  ["accent.vec"] = "arrow()",
  ["accent.dot"] = "dot()",
  ["accent.ddot"] = "diaer()",
  ["accent.acute"] = "acute()",
  ["accent.grave"] = "grave()",
  ["accent.breve"] = "breve()",
  ["accent.check"] = "caron()",
  ["accent.mathring"] = "circle()",
  ["accent.underline"] = "underline()",
  ["accent.overrightarrow"] = "arrow()",
  ["accent.overleftarrow"] = "arrow.l()",
  ["accent.overbrace"] = "overbrace()",
  ["accent.underbrace"] = "underbrace()",
}

local SYMBOL_SPECIAL = {
  ["math.aleph"] = "#sym.aleph ",
  ["math.beth"] = "#sym.beth ",
  ["math.gimel"] = "#sym.gimel ",
  ["math.daleth"] = "#sym.daleth ",
  ["math.hbar"] = "#sym.planck ",
  ["math.amalg"] = "#sym.product.co ",
  ["math.sqrt"] = "sqrt()",
  ["misc.micro"] = "#sym.mu ",
  ["misc.half"] = "frac(1, 2)",
  ["misc.quarter"] = "frac(1, 4)",
  ["misc.threequarters"] = "frac(3, 4)",
  ["misc.square"] = "#super[2]",
  ["misc.cube"] = "#super[3]",
}

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function backend()
  local raw = trim(koine.settings.get("backend_path") or "")
  local sep = koine.path_sep or ":"
  if raw == "" then return "typst", nil end
  local base = (raw:match("([^/\\]+)$") or ""):lower()
  local dir = raw:match("^(.*)[/\\][^/\\]+$") or ""
  if base == "typst" or base == "typst.exe" then
    return raw, dir ~= "" and { PATH = dir .. sep } or nil
  end
  return "typst", { PATH = raw .. sep }
end

local function with_bin(command, bin)
  if bin ~= "typst" and (command == DEFAULT_COMMAND or command == DEFAULT_WATCH) then
    return bin .. command:sub(#"typst" + 1)
  end
  return command
end

local function build(ctx)
  local command = koine.settings.get("command") or ""
  if command == "" then
    command = DEFAULT_COMMAND
  end
  local bin, env = backend()
  local spec
  if koine.settings.get("continuous") and command == DEFAULT_COMMAND then
    spec = {
      cmd = with_bin(DEFAULT_WATCH, bin),
      artifact = "{dir}/{stem}.pdf",
      timeout_secs = 180,
      watch = true,
    }
  else
    spec = {
      cmd = with_bin(command, bin),
      artifact = "{dir}/{stem}.pdf",
      timeout_secs = 180,
    }
  end
  if env then spec.env_prepend = env end
  return spec
end

local function symbol(item)
  local id = item.id or ""
  if id:sub(1, 4) == "tpl." then
    if item.typst ~= nil and item.typst ~= "" then
      return item.typst
    end
    return item.label or ""
  end
  local special = SYMBOL_SPECIAL[id] or ACCENTS[id]
  if special then
    return special
  end
  local name = SYMBOLS[id]
  if name then
    return "#sym." .. name .. " "
  end
  if item.typst ~= nil and item.typst ~= "" and item.typst ~= item.label then
    return item.typst
  end
  return item.label or ""
end

koine.build.define(build)


local function table_template(rows, cols)
  rows = math.max(1, math.min(6, tonumber(rows) or 3))
  cols = math.max(1, math.min(6, tonumber(cols) or 3))
  local lines = { "#table(", "  columns: " .. cols .. "," }
  for row = 1, rows do
    local cells = {}
    for col = 1, cols do
      if row == 1 and col == 1 then
        cells[col] = "[${1}]"
      else
        cells[col] = "[]"
      end
    end
    lines[#lines + 1] = "  " .. table.concat(cells, ", ") .. ","
  end
  lines[#lines + 1] = ")"
  return table.concat(lines, "\n")
end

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
      return { before = "- " }
    elseif action == "link" then
      return { before = '#link("', after = '")' }
    end
    return nil
  end,
  symbol = symbol,
  insert = function(ctx)
    return {
      groups = {
        {
          label = T("Insert sectioning"),
          items = {
            { id = "heading-1", label = T("Heading 1"), glyph = "\u{00A7}", hint = "= ", template = "= {selection}${1}" },
            { id = "heading-2", label = T("Heading 2"), glyph = "\u{00A7}", hint = "== ", template = "== {selection}${1}" },
          },
        },
        {
          label = T("Insert content"),
          items = {
            { id = "list", label = T("Bulleted list"), glyph = "\u{2022}", hint = "- ", template = "- {selection}${1}" },
            { id = "enum", label = T("Numbered list"), glyph = "1.", hint = "+ ", template = "+ {selection}${1}" },
            { id = "code", label = T("Code block"), glyph = "</>", hint = "```", template = "```\n{selection}${1}\n```" },
            { id = "figure", label = T("Figure"), glyph = "\u{25A3}", hint = "figure", template = "#figure(\n  image(\"${1}\"),\n  caption: [{selection}],\n)" },
            { id = "table", label = T("Table"), glyph = "\u{25A6}", picker = "grid", rows = { 1, 6 }, cols = { 1, 6 }, render = function(p) return table_template(p.rows, p.cols) end },
          },
        },
        {
          label = T("Insert math"),
          items = {
            { id = "inline-math", label = T("Inline math"), glyph = "$", hint = "$ x $", template = "$ {selection}${1} $" },
            { id = "block-math", label = T("Block equation"), glyph = "\u{2211}", hint = "$ ... $", template = "$\n  {selection}${1}\n$" },
          },
        },
        {
          label = T("Insert references"),
          items = {
            { id = "reference", label = T("Citation / reference"), glyph = "@", hint = "@label", template = "@${selection}${1}" },
            { id = "label", label = T("Label"), glyph = "#", hint = "<label>", template = "<${selection}${1}>" },
            { id = "link", label = T("Link"), glyph = "\u{2197}", hint = "#link", template = '#link("${1}")[{selection}]' },
            { id = "footnote", label = T("Footnote"), glyph = "\u{2020}", hint = "footnote", template = "#footnote[{selection}${1}]" },
          },
        },
      },
    }
  end,
})
