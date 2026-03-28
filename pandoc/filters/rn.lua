--- rn.lua: Margin number filter for OpenLex
--- Converts []{.rn} spans to \rn{N} LaTeX commands.
--- Numbers are sequential per document.

local counter = 0

function Span(el)
  if not el.classes:includes("rn") then return nil end
  counter = counter + 1
  if FORMAT:match("latex") or FORMAT:match("pdf") then
    return pandoc.RawInline("latex", "\\rn{" .. counter .. "}")
  else
    return pandoc.Span(
      {pandoc.Str(tostring(counter))},
      pandoc.Attr("rn-" .. counter, {"rn"})
    )
  end
end
