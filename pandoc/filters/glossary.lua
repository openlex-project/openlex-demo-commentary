--- glossary.lua – Glossar-Integration für LaTeX (glossaries) und HTML/EPUB
-- Liest Einträge aus ::: {.glossary-entries} (Definitionsliste),
-- injiziert \newglossaryentry in header-includes,
-- ersetzt die Div durch \printglossary bzw. <dl>,
-- wandelt [Term]{.gls} → \gls{key}.

local entries = {}   -- {key, term, definition_inlines}
local FORMAT = FORMAT or ""

-- Hilfsfunktion: Term → key (lowercase, Umlaute ersetzen, Leerzeichen→Bindestrich)
local function to_key(s)
  s = s:gsub("Ä", "ae"):gsub("ä", "ae")
       :gsub("Ö", "oe"):gsub("ö", "oe")
       :gsub("Ü", "ue"):gsub("ü", "ue")
       :gsub("ß", "ss")
  s = s:lower()
  s = s:gsub("%s+", "-")
  s = s:gsub("[^%w%-]", "")
  return s
end

-- Inlines → plain text (für LaTeX \newglossaryentry description)
local function inlines_to_text(inlines)
  return pandoc.utils.stringify(inlines)
end

-- Pass 1: Einträge aus .glossary-entries extrahieren und Div ersetzen
function Div(el)
  if not el.classes:includes("glossary-entries") then return nil end

  -- DefinitionList im Div finden
  for _, block in ipairs(el.content) do
    if block.t == "DefinitionList" then
      for _, item in ipairs(block.content) do
        local term = pandoc.utils.stringify(item[1])
        local def_blocks = item[2][1] or {}
        local def_inlines = {}
        for _, b in ipairs(def_blocks) do
          if b.t == "Para" or b.t == "Plain" then
            if #def_inlines > 0 then
              table.insert(def_inlines, pandoc.Space())
            end
            for _, inl in ipairs(b.content) do
              table.insert(def_inlines, inl)
            end
          end
        end
        table.insert(entries, {
          key = to_key(term),
          term = term,
          definition = inlines_to_text(def_inlines),
          def_inlines = def_inlines
        })
      end
    end
  end

  -- Div ersetzen
  if FORMAT:match("latex") or FORMAT:match("pdf") then
    local lines = {}
    table.insert(lines, "\\chapter*{Glossar}")
    table.insert(lines, "\\markboth{Glossar}{Glossar}")
    table.insert(lines, "\\begin{description}")
    for _, e in ipairs(entries) do
      local desc = e.definition:gsub("\\", "\\textbackslash{}")
                                :gsub("&", "\\&"):gsub("%%", "\\%%")
      table.insert(lines, "\\item[" .. e.term .. "] " .. desc)
    end
    table.insert(lines, "\\end{description}")
    return pandoc.RawBlock("latex", table.concat(lines, "\n"))
  else
    -- HTML/EPUB: Definitionsliste rendern
    local items = {}
    for _, e in ipairs(entries) do
      table.insert(items, {
        {pandoc.Str(e.term)},
        {{pandoc.Plain(e.def_inlines)}}
      })
    end
    if #items > 0 then
      return pandoc.Div(
        {pandoc.Header(1, "Glossar", {class = "unnumbered"}),
         pandoc.DefinitionList(items)},
        pandoc.Attr("glossar")
      )
    end
  end
end

-- Pass 2: [Term]{.gls} Spans umwandeln
function Span(el)
  if not el.classes:includes("gls") then return nil end
  local term = pandoc.utils.stringify(el.content)
  local key = to_key(term)
  if FORMAT:match("latex") or FORMAT:match("pdf") then
    return pandoc.RawInline("latex", "\\gls{" .. key .. "}")
  else
    return el.content  -- HTML: Klartext
  end
end

-- Pass 3: no-op (glossary entries rendered inline, no \newglossaryentry needed)
function Meta(meta)
  return nil
end

-- Reihenfolge: Div zuerst (Einträge sammeln), dann Span, dann Meta
return {{Div = Div}, {Span = Span}, {Meta = Meta}}
