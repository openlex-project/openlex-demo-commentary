--- split-bib.lua ----------------------------------------------------------
-- Splits citeproc bibliography into Literaturverzeichnis and
-- Rechtsprechungsverzeichnis, and auto-generates backmatter sections
-- (Stichwortverzeichnis, Abbildungsverzeichnis, Tabellenverzeichnis).
------------------------------------------------------------------------

local types = {}

local function load_types()
  local f = io.open("references.yaml", "r") or io.open("bib/references.yaml", "r")
  if not f then return end
  local content = f:read("*all")
  f:close()
  local current_id = nil
  for line in content:gmatch("[^\r\n]+") do
    local id = line:match("^%s*%-?%s*id:%s*([%w%_%-]+)")
    if id then current_id = id end
    local t = line:match("^%s*type:%s*([%w%_%-]+)")
    if t and current_id then types[current_id] = t end
  end
end

--- Create an unnumbered chapter heading via raw LaTeX.
--- Uses \chapter* + \addcontentsline for reliable TOC entry.
local function heading(title)
  return pandoc.RawBlock("latex",
    "\\chapter*{" .. title .. "}\n" ..
    "\\markboth{" .. title .. "}{" .. title .. "}")
end

function Pandoc(doc)
  load_types()

  -- Find and remove the citeproc #refs div
  local refs_div
  local body = pandoc.List()
  for _, block in ipairs(doc.blocks) do
    if block.identifier == "refs" then
      refs_div = block
    else
      body:insert(block)
    end
  end

  -- Split bibliography
  local lit, cases = pandoc.List(), pandoc.List()
  if refs_div then
    for _, entry in ipairs(refs_div.content) do
      local id = entry.identifier:gsub("^ref%-", "")
      if types[id] == "legal_case" then
        cases:insert(entry)
      else
        lit:insert(entry)
      end
    end
  end

  -- Append backmatter sections
  if #lit > 0 then
    body:insert(heading("Literaturverzeichnis"))
    body:insert(pandoc.Div(lit, { id = "refs-literature", class = "csl-bib-body" }))
  end

  if #cases > 0 then
    body:insert(heading("Rechtsprechungsverzeichnis"))
    body:insert(pandoc.Div(cases, { id = "refs-cases", class = "csl-bib-body" }))
  end

  -- Abbildungsverzeichnis / Tabellenverzeichnis (only if entries exist)
  -- table.lua converts Table→RawBlock before this filter runs,
  -- so we check for supertabular/longtable in raw LaTeX blocks
  local has_figure, has_table = false, false
  for _, b in ipairs(body) do
    if b.t == "Table" then has_table = true end
    if b.t == "Figure" then has_figure = true end
    if b.t == "RawBlock" and b.format == "latex" then
      if b.text:match("supertabular") or b.text:match("longtable") then has_table = true end
      if b.text:match("\\includegraphics") then has_figure = true end
    end
    if b.t == "Div" and b.content then
      for _, inner in ipairs(b.content) do
        if inner.t == "Table" then has_table = true end
        if inner.t == "Figure" then has_figure = true end
      end
    end
  end

  if has_figure then
    body:insert(pandoc.RawBlock("latex",
      "\\renewcommand{\\listfigurename}{Abbildungsverzeichnis}\n\\listoffigures"))
  end
  if has_table then
    body:insert(pandoc.RawBlock("latex",
      "\\renewcommand{\\listtablename}{Tabellenverzeichnis}\n\\listoftables"))
  end

  -- Stichwortverzeichnis (always — empty index simply won't print)
  body:insert(pandoc.RawBlock("latex",
    "\\renewcommand{\\indexname}{Stichwortverzeichnis}\n\\printindex"))

  return pandoc.Pandoc(body, doc.meta)
end
