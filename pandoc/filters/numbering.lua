--- numbering.lua ---------------------------------------------------------
-- Reads `numbering` from Pandoc metadata (schema name or explicit format)
-- and injects LaTeX \renewcommand lines for heading counters.
--
-- Schemas mirror the web pipeline (remark-numbering.ts SCHEMAS).
-- Format tokens: {A}=\Alph, {a}=\alph, {I}=\Roman, {i}=\roman, {1}=\arabic
------------------------------------------------------------------------

local schemas = {
  commentary = {
    format = {
      ["##"]    = "{A}.",
      ["###"]   = "{I}.",
      ["####"]  = "{1}.",
      ["#####"] = "{a})",
    },
    -- §§ reset per chapter (default LaTeX behaviour)
  },
  textbook = {
    format = {
      ["#"]     = "{1}.~Teil",
      ["##"]    = "§\\,{1}",
      ["###"]   = "{A}.",
      ["####"]  = "{I}.",
      ["#####"] = "{1}.",
    },
    -- §§ and footnotes run continuously (not reset per chapter)
    remove_from_reset = { "section", "footnote" },
  },
}

local counter_name = {
  [1] = "chapter",
  [2] = "section",
  [3] = "subsection",
  [4] = "subsubsection",
  [5] = "paragraph",
}

local token_to_latex = {
  ["{A}"] = "\\Alph",
  ["{a}"] = "\\alph",
  ["{I}"] = "\\Roman",
  ["{i}"] = "\\roman",
  ["{1}"] = "\\arabic",
}

local function format_to_latex(fmt, ctr)
  local result = fmt
  for token, cmd in pairs(token_to_latex) do
    result = result:gsub(
      token:gsub("([{}])", "%%%1"),
      cmd .. "{" .. ctr .. "}"
    )
  end
  return result
end

function Meta(meta)
  local val = meta.numbering
  if not val then return nil end

  local schema_name = pandoc.utils.stringify(val)
  local schema = schemas[schema_name]
  if not schema then return nil end

  local fmt = schema.format
  local lines = {}

  -- Remove counters from chapter reset if needed
  if schema.remove_from_reset then
    table.insert(lines, "\\makeatletter")
    for _, ctr in ipairs(schema.remove_from_reset) do
      table.insert(lines, "\\@removefromreset{" .. ctr .. "}{chapter}")
    end
    table.insert(lines, "\\makeatother")
  end

  -- Set counter formats
  for depth = 1, 5 do
    local key = string.rep("#", depth)
    local ctr = counter_name[depth]
    if not ctr then break end
    if fmt[key] then
      table.insert(lines,
        "\\renewcommand{\\" .. "the" .. ctr .. "}{" ..
        format_to_latex(fmt[key], ctr) .. "}")
    else
      table.insert(lines,
        "\\renewcommand{\\" .. "the" .. ctr .. "}{}")
    end
  end

  -- Compatibility with openlex.sty header marks
  if fmt["##"] then
    table.insert(lines, "\\let\\theinchapsection\\thesection")
    table.insert(lines, "\\def\\theplainsection{" ..
      format_to_latex(fmt["##"], "section") .. "}")
  end

  local latex = table.concat(lines, "\n")
  local includes = meta["header-includes"] or pandoc.MetaList({})
  includes:insert(pandoc.MetaBlocks({ pandoc.RawBlock("latex", latex) }))
  meta["header-includes"] = includes
  return meta
end
