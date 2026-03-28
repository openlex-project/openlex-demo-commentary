--- xref.lua: Cross-reference filter for Pandoc
--- Syntax: [Linktext](#header-id){.xref}
--- LaTeX:  → Linktext, § 24 A., S. 21  (with \ref, \pageref)
--- HTML:   → <a href="#id">Linktext</a>

--- Replicate Pandoc's toLabel: ASCII alnum + hyphen stay, rest → uxHEX
local function to_latex_label(id)
  local result = {}
  for _, code in utf8.codes(id) do
    if (code >= 48 and code <= 57)
    or (code >= 65 and code <= 90)
    or (code >= 97 and code <= 122)
    or code == 45 then
      table.insert(result, utf8.char(code))
    else
      table.insert(result, string.format("ux%x", code))
    end
  end
  return table.concat(result)
end

--- First pass: map each header-id to its parent § (level-2) label
local parent_section = {}   -- label → parent §-level label
local current_section = nil -- label of the current ## heading

local function collect_headers(el)
  if el.level == 2 then
    current_section = to_latex_label(el.identifier)
  end
  if el.identifier ~= "" and current_section then
    parent_section[to_latex_label(el.identifier)] = current_section
  end
end

--- Build the \ref part: always include parent § when target is a subsection
local function ref_string(label)
  local parent = parent_section[label]
  if parent and parent ~= label then
    return string.format("\\ref{%s}\\,\\ref{%s}", parent, label)
  else
    return string.format("\\ref{%s}", label)
  end
end

--- Second pass: resolve xref links
local function resolve_link(el)
  local is_xref = el.classes:includes("xref")
  local is_inline = el.classes:includes("xref-inline")
  if not is_xref and not is_inline then return nil end

  local target = el.target:gsub("^#", "")
  local text = pandoc.utils.stringify(el.content)

  if FORMAT:match("latex") or FORMAT:match("pdf") then
    local label = to_latex_label(target)
    local refs = ref_string(label)
    if is_inline then
      return pandoc.RawInline("latex", string.format(
        "\\textbf{$\\to$~%s} (%s, S.\\,\\pageref{%s})",
        text, refs, label
      ))
    else
      return pandoc.RawInline("latex", string.format(
        "$\\to$~%s, %s, S.\\,\\pageref{%s}",
        text, refs, label
      ))
    end
  else
    local arrow = pandoc.Str("→ ")
    el.classes = {}
    if is_inline then
      return pandoc.Inlines({pandoc.Strong({arrow, el})})
    else
      return pandoc.Inlines({arrow, el})
    end
  end
end

return {
  { Header = collect_headers },
  { Link = resolve_link },
}
