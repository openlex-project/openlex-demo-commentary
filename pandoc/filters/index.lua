--- index.lua: Stichwortverzeichnis-Filter für Pandoc
--- Syntax:
---   [Text]{.idx}                          → \index{Text}Text
---   [Text]{.idx entry="Haupt!Unter"}      → \index{Haupt!Unter}Text
---   [Text]{.idx see="Anderer Begriff"}    → \index{Text|see{Anderer Begriff}}
---   [Text]{.idx sort="Aesthetik"}         → \index{Aesthetik@Text}Text

function Span(el)
  if not el.classes:includes("idx") then return nil end

  local text = pandoc.utils.stringify(el.content)
  local entry = el.attributes["entry"] or text
  local see = el.attributes["see"]
  local sort = el.attributes["sort"]

  if not (FORMAT:match("latex") or FORMAT:match("pdf")) then
    return el.content
  end

  local idx
  if see then
    idx = string.format("\\index{%s|see{%s}}", entry, see)
  elseif sort then
    idx = string.format("\\index{%s@%s}", sort, entry)
  else
    -- Auto-generate sort key for umlauts (makeindex sorts them after z)
    local auto_sort = entry:gsub("ä", "ae"):gsub("ö", "oe"):gsub("ü", "ue")
                           :gsub("Ä", "Ae"):gsub("Ö", "Oe"):gsub("Ü", "Ue")
                           :gsub("ß", "ss")
    if auto_sort ~= entry then
      idx = string.format("\\index{%s@%s}", auto_sort, entry)
    else
      idx = string.format("\\index{%s}", entry)
    end
  end

  local result = pandoc.List({pandoc.RawInline("latex", idx)})
  result:extend(el.content)
  return result
end
