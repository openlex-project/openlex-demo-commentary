--- strip-urls.lua ---------------------------------------------------------
-- Remove URL field from legal_case references before citeproc renders them.
-- This prevents URLs from appearing in the printed bibliography.
------------------------------------------------------------------------

function Meta(meta)
  if meta.references then
    for _, ref in ipairs(meta.references) do
      if ref.type and pandoc.utils.stringify(ref.type) == "legal_case" then
        ref.URL = nil
      end
    end
  end
  return meta
end
