--- frontmatter.lua --------------------------------------------------------
-- Reads toc.yaml to find entries with `frontmatter: true`.
-- Extracts those chapters from the body into a template variable.
-- Heading is raw LaTeX (no TOC entry, no numbering).
------------------------------------------------------------------------

local function read_frontmatter_files()
  local f = io.open("toc.yaml", "r")
  if not f then return {} end
  local content = f:read("*all")
  f:close()
  local files = {}
  local current_file, is_fm = nil, false
  for line in content:gmatch("[^\r\n]+") do
    local file = line:match("^%s*%-?%s*file:%s*(%S+)")
    if file then
      if current_file and is_fm then files[current_file] = true end
      current_file = file
      is_fm = false
    end
    if line:match("frontmatter:%s*true") then is_fm = true end
  end
  if current_file and is_fm then files[current_file] = true end
  return files
end

function Pandoc(doc)
  local fm_files = read_frontmatter_files()
  if not next(fm_files) then return nil end

  local front = pandoc.List()
  local body = pandoc.List()
  local in_fm = false

  for _, block in ipairs(doc.blocks) do
    if block.t == "Header" and block.level == 1 then
      -- Check if this chapter's source file is frontmatter
      -- Headers from frontmatter files come first in document order
      local title = pandoc.utils.stringify(block.content)
      -- Match by checking if any frontmatter title matches
      in_fm = false
      for file, _ in pairs(fm_files) do
        -- file is e.g. "vorwort.md", title is e.g. "Vorwort"
        if title:lower():gsub("[%s%-_]", "") == file:gsub("%.md$", ""):lower():gsub("[%s%-_]", "") then
          in_fm = true
          -- Replace heading with raw LaTeX (no TOC, no numbering)
          front:insert(pandoc.RawBlock("latex",
            "{\\clearpage\\thispagestyle{plain}\\sffamily\\bfseries\\Huge " ..
            title .. "\\par\\bigskip\\normalfont\\normalsize}\n" ..
            "\\markboth{" .. title .. "}{" .. title .. "}"))
          fm_files[file] = nil  -- consumed
          break
        end
      end
      if not in_fm then
        body:insert(block)
      end
    else
      if in_fm then
        front:insert(block)
      else
        body:insert(block)
      end
    end
  end

  if #front > 0 then
    local latex = pandoc.write(pandoc.Pandoc(front, doc.meta), "latex")
    doc.meta["frontmatter-content"] = pandoc.MetaBlocks({
      pandoc.RawBlock("latex", latex)
    })
  end

  return pandoc.Pandoc(body, doc.meta)
end
