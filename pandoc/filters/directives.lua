--- directives.lua: Fenced div filter for OpenLex
--- Author source priority: 1. ::: author in content  2. toc.yaml  3. none
--- Reads toc.yaml + meta.yaml for ORCID registry.

local authors = {}
local orcid_map = {}
local affiliation_map = {}
local seen = {}
local toc_authors = {} -- file → author name from toc.yaml

-- Load toc.yaml and meta.yaml to build ORCID/affiliation registry + file→author map
local function load_metadata()
  -- toc.yaml
  local f = io.open("toc.yaml", "r")
  if f then
    local content = f:read("*all")
    f:close()
    local current_file, current_name, current_orcid, current_affil
    for line in content:gmatch("[^\r\n]+") do
      local file = line:match("^%s*%-?%s*file:%s*(.+)$")
      if file then
        current_file = file:match("^%s*(.-)%s*$")
        current_name = nil
        current_orcid = nil
        current_affil = nil
      end
      -- author: Name (short form, same line)
      local short = line:match("^%s*author:%s*([^{%s].+)$")
      if short and current_file then
        toc_authors[current_file] = short:match("^%s*(.-)%s*$")
      end
      -- author:\n  name: ...\n  orcid: ...\n  affiliation: ... (long form)
      local name = line:match("^%s*name:%s*(.+)$")
      if name then current_name = name:match("^[\"']?(.-)[\"']?%s*$") end
      local orcid = line:match("^%s*orcid:%s*[\"']?([%d%-]+)[\"']?%s*$")
      if orcid then current_orcid = orcid end
      local affil = line:match("^%s*affiliation:%s*(.+)$")
      if affil then current_affil = affil:match("^[\"']?(.-)[\"']?%s*$") end
      -- when we have name under an author block
      if current_file and current_name then
        toc_authors[current_file] = current_name
        if current_orcid then orcid_map[current_name] = current_orcid end
        if current_affil then affiliation_map[current_name] = current_affil end
      end
    end
  end
  -- meta.yaml editors for ORCID/affiliation fallback
  f = io.open("meta.yaml", "r")
  if f then
    local content = f:read("*all")
    f:close()
    local current_name
    for line in content:gmatch("[^\r\n]+") do
      local name = line:match("^%s*%-?%s*name:%s*[\"']?(.-)[\"']?%s*$")
      if name and name ~= "" then current_name = name end
      local orcid = line:match("^%s*orcid:%s*[\"']?([%d%-]+)[\"']?%s*$")
      if orcid and current_name and not orcid_map[current_name] then
        orcid_map[current_name] = orcid
      end
      local affil = line:match("^%s*affiliation:%s*(.+)$")
      if affil and current_name and not affiliation_map[current_name] then
        affiliation_map[current_name] = affil:match("^[\"']?(.-)[\"']?%s*$")
      end
    end
  end
end

local function register_author(name)
  if name == "" then return end
  if not seen[name] then
    seen[name] = true
    table.insert(authors, {name = name, orcid = orcid_map[name] or ""})
  end
end

local function parse_author_div(el)
  local text = pandoc.utils.stringify(el.content)
  local lines = {}
  for line in text:gmatch("[^\n]+") do
    local trimmed = line:match("^%s*(.-)%s*$")
    if trimmed ~= "" then table.insert(lines, trimmed) end
  end
  local name, orcid = "", ""
  for _, line in ipairs(lines) do
    local k, v = line:match("^(%w+):%s*(.+)$")
    if k == "name" and v then name = v:match("^%s*(.-)%s*$")
    elseif k == "orcid" and v then orcid = v:match("^%s*(.-)%s*$")
    elseif name == "" then name = line
    end
  end
  if orcid ~= "" then orcid_map[name] = orcid end
  return name
end

-- Track current file via chapter headings matching toc entries
local current_file_author = nil
local toc_files = {} -- ordered list of {file, title} for matching

local function init_toc_files()
  local f = io.open("toc.yaml", "r")
  if not f then return end
  local content = f:read("*all")
  f:close()
  for file, title in content:gmatch("file:%s*(%S+).-title:%s*[\"']?(.-)[\"']?%s*\n") do
    table.insert(toc_files, {file = file, title = title})
  end
end

function Pandoc(doc)
  load_metadata()

  if not (FORMAT:match("latex") or FORMAT:match("pdf")) then return nil end

  local new = pandoc.List()
  local file_idx = 0

  for _, el in ipairs(doc.blocks) do
    if el.t == "Header" and el.level == 1 then
      file_idx = file_idx + 1
      new:insert(el)
      -- reset footer
      new:insert(pandoc.RawBlock("latex", "\\def\\@oddfoot{}\\def\\@evenfoot{}"))
      -- find toc author for this chapter
      local i = 0
      current_file_author = nil
      for file, name in pairs(toc_authors) do
        i = i + 1
      end
      -- match by index (chapters appear in toc order)
      local idx = 0
      local f = io.open("toc.yaml", "r")
      if f then
        local content = f:read("*all")
        f:close()
        for file in content:gmatch("file:%s*(%S+)") do
          idx = idx + 1
          if idx == file_idx then
            current_file_author = toc_authors[file]
            break
          end
        end
      end
      -- set footer from toc.yaml author (may be overridden by ::: author below)
      if current_file_author then
        register_author(current_file_author)
        new:insert(pandoc.RawBlock("latex",
          "\\def\\@oddfoot{\\hfil\\textit{" .. current_file_author .. "}\\hfil}" ..
          "\\def\\@evenfoot{\\hfil\\textit{" .. current_file_author .. "}\\hfil}"))
      end
    elseif el.t == "Header" and el.level == 2 then
      new:insert(el)
      -- reset footer for ## (no inheritance)
      new:insert(pandoc.RawBlock("latex", "\\def\\@oddfoot{}\\def\\@evenfoot{}"))
      -- re-apply current file author
      if current_file_author then
        new:insert(pandoc.RawBlock("latex",
          "\\def\\@oddfoot{\\hfil\\textit{" .. current_file_author .. "}\\hfil}" ..
          "\\def\\@evenfoot{\\hfil\\textit{" .. current_file_author .. "}\\hfil}"))
      end
    elseif el.t == "Div" and el.classes:includes("author") then
      -- ::: author overrides toc.yaml
      local name = parse_author_div(el)
      if name ~= "" then
        register_author(name)
        current_file_author = name
        new:insert(pandoc.RawBlock("latex",
          "\\def\\@oddfoot{\\hfil\\textit{" .. name .. "}\\hfil}" ..
          "\\def\\@evenfoot{\\hfil\\textit{" .. name .. "}\\hfil}"))
      end
    elseif el.t == "Div" and el.classes:includes("note") then
      new:insert(pandoc.RawBlock("latex", "\\begin{legaltext}"))
      new:insert(el)
      new:insert(pandoc.RawBlock("latex", "\\end{legaltext}"))
    elseif el.t == "Div" and el.classes:includes("example") then
      new:insert(pandoc.RawBlock("latex", "\\begin{quote}"))
      new:insert(el)
      new:insert(pandoc.RawBlock("latex", "\\end{quote}"))
    elseif el.t == "Div" and el.classes:includes("warning") then
      new:insert(pandoc.RawBlock("latex", "\\begin{note}"))
      new:insert(el)
      new:insert(pandoc.RawBlock("latex", "\\end{note}"))
    else
      new:insert(el)
    end
  end

  -- Autorenverzeichnis
  if #authors > 0 then
    -- update orcids from registry
    for _, a in ipairs(authors) do
      if a.orcid == "" and orcid_map[a.name] then a.orcid = orcid_map[a.name] end
    end
    table.sort(authors, function(a, b) return a.name < b.name end)
    local lines = {"\\chapter*{Autorenverzeichnis}",
      "\\markboth{Autorenverzeichnis}{Autorenverzeichnis}",
      "\\begin{description}"}
    for _, a in ipairs(authors) do
      local entry = "\\item[" .. a.name .. "]"
      local parts = {}
      if affiliation_map[a.name] then
        table.insert(parts, affiliation_map[a.name])
      end
      if a.orcid ~= "" then
        table.insert(parts, "ORCID: \\href{https://orcid.org/" .. a.orcid .. "}{" .. a.orcid .. "}")
      end
      if #parts > 0 then entry = entry .. " " .. table.concat(parts, ". ") end
      table.insert(lines, entry)
    end
    table.insert(lines, "\\end{description}")
    new:insert(pandoc.RawBlock("latex", table.concat(lines, "\n")))
  end

  return pandoc.Pandoc(new, doc.meta)
end
