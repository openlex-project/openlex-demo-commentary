--- Geschützte Leerzeichen vor Ziffern bei juristischen Abkürzungen (nur LaTeX)
--- § 2 → §~2, Rn. 14 → Rn.~14, S. 3 → S.~3
if FORMAT:match 'latex' then
  function Inlines(inlines)
    for i = #inlines - 2, 1, -1 do
      if inlines[i].t == "Str"
        and inlines[i+1].t == "Space"
        and inlines[i+2].t == "Str"
        and inlines[i+2].text:match("^%d")
      then
        local s = inlines[i].text
        if s:match("§$") or s == "Rn." or s == "S." or s == "Abs." or s == "Art." or s == "Nr." then
          inlines[i+1] = pandoc.RawInline("latex", "~")
        end
      end
    end
    return inlines
  end
end
