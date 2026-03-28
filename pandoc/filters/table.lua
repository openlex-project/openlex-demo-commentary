--- table.lua
--- Converts pandoc tables to De Gruyter supertabular format.

local function blocks_to_latex(blocks)
  return pandoc.write(pandoc.Pandoc(blocks), 'latex')
end

-- Convert cell blocks to LaTeX; wrap in \parbox when column width is known
local function cell_to_latex(blocks, col_width)
  local content = blocks_to_latex(blocks):gsub('%s+$', '')
  if col_width then
    return '\\parbox[t]{' .. string.format('%.4f', col_width) .. '\\textwidth}{' .. content .. '}'
  end
  return content
end

-- Convert footnotes AND unresolved Cite elements to inline parenthetical text
-- Strip Cite/Note elements entirely (for LOT short caption)
local function strip_citations(inlines)
  local result = pandoc.Inlines{}
  for _, il in ipairs(inlines) do
    if il.t ~= 'Note' and il.t ~= 'Cite' then
      result:insert(il)
    end
  end
  -- trim trailing spaces
  while #result > 0 and result[#result].t == 'Space' do result:remove(#result) end
  return result
end

local function defootnote(inlines)
  local result = pandoc.Inlines{}
  for _, il in ipairs(inlines) do
    if il.t == 'Note' then
      result:insert(pandoc.Str('('))
      for _, block in ipairs(il.content) do
        if block.t == 'Para' or block.t == 'Plain' then
          result:extend(defootnote(block.content))
        end
      end
      result:insert(pandoc.Str(')'))
    elseif il.t == 'Cite' then
      -- citeproc skips Cites in table captions. Unwrap Note, strip links.
      result:insert(pandoc.Space())
      result:insert(pandoc.Str('('))
      -- Cite.content is typically [Note[Para[inlines]]] for footnote-style CSL
      for _, c in ipairs(il.content) do
        if c.t == 'Note' then
          for _, block in ipairs(c.content) do
            if block.t == 'Para' or block.t == 'Plain' then
              result:extend(defootnote(block.content))
            end
          end
        else
          result:insert(c)
        end
      end
      result:insert(pandoc.Str(')'))
    elseif il.t == 'Link' then
      -- Strip hyperlinks (break LOT/aux) but keep content
      result:extend(il.content)
    else
      result:insert(il)
    end
  end
  return result
end

function Table(el)
  if not FORMAT:match('latex') then return nil end

  local ncols = #el.colspecs
  local align_map = {AlignLeft='l', AlignRight='r', AlignCenter='c', AlignDefault='l'}
  local cols = {}
  local widths = {}
  local has_widths = false
  for i, spec in ipairs(el.colspecs) do
    table.insert(cols, align_map[spec[1]] or 'l')
    local w = spec[2]
    if w and w ~= pandoc.ColWidthDefault and type(w) == 'number' then
      widths[i] = w
      has_widths = true
    end
  end
  -- Shrink parbox widths to account for \tabcolsep (2 per column)
  if has_widths then
    local raw_sum = 0
    for _, w in pairs(widths) do raw_sum = raw_sum + w end
    local available = 1.0 - (ncols - 1) * 0.025  -- @{\hspace{1em}} between columns
    if available < 0.5 then available = 0.5 end
    local scale = available / raw_sum
    for i, w in pairs(widths) do widths[i] = w * scale end
  end
  local colspec = table.concat(cols, '@{\\hspace{1em}}')

  -- Caption (defootnote converts citeproc footnotes to inline parenthetical)
  local caption_text = ''
  local caption_short = ''
  if el.caption and el.caption.long and #el.caption.long > 0 then
    local cap_blocks = pandoc.List{}
    local short_blocks = pandoc.List{}
    for _, block in ipairs(el.caption.long) do
      if (block.t == 'Para' or block.t == 'Plain') and block.content then
        cap_blocks:insert(pandoc.Plain(defootnote(block.content)))
        short_blocks:insert(pandoc.Plain(strip_citations(block.content)))
      else
        cap_blocks:insert(block)
        short_blocks:insert(block)
      end
    end
    caption_text = blocks_to_latex(cap_blocks):gsub('%s+$', '')
    caption_short = blocks_to_latex(short_blocks):gsub('%s+$', '')
  end

  -- Header
  local head_rows = el.head.rows
  local head_latex = ''
  if #head_rows > 0 then
    local cells = {}
    for i, cell in ipairs(head_rows[1].cells) do
      table.insert(cells, cell_to_latex(cell.contents, widths[i]))
    end
    head_latex = '\\toprule\n' .. table.concat(cells, ' & ') .. ' \\\\\n\\midrule'
  end

  -- Body rows
  local body_lines = {}
  for _, body in ipairs(el.bodies) do
    for _, row in ipairs(body.body) do
      local cells = {}
      for i, cell in ipairs(row.cells) do
        table.insert(cells, cell_to_latex(cell.contents, widths[i]))
      end
      table.insert(body_lines, table.concat(cells, ' & ') .. ' \\\\')
    end
  end
  -- Add \bottomrule after last row
  if #body_lines > 0 then
    body_lines[#body_lines] = body_lines[#body_lines] .. '\n\\bottomrule'
  end

  -- Assemble
  local latex = {}
  table.insert(latex, '\\bigskip')
  table.insert(latex, '\\begingroup')
  table.insert(latex, '\\tablefont')
  if caption_text ~= '' then
    if caption_short ~= caption_text then
      table.insert(latex, '\\topcaption[' .. caption_short .. ']{' .. caption_text .. '}')
    else
      table.insert(latex, '\\topcaption{' .. caption_text .. '}')
    end
  end
  table.insert(latex, '\\tablefirsthead{' .. head_latex .. '}')
  table.insert(latex, '\\tablehead{' .. head_latex .. '}')
  table.insert(latex, '\\tabletail{}')
  table.insert(latex, '\\tablelasttail{}')
  table.insert(latex, '\\begin{supertabular}{' .. colspec .. '}')
  table.insert(latex, table.concat(body_lines, '\n'))
  table.insert(latex, '\\end{supertabular}')
  table.insert(latex, '\\endgroup')
  table.insert(latex, '\\bigskip')

  return pandoc.RawBlock('latex', table.concat(latex, '\n'))
end

-- Strip pandoc-crossref's header-includes (subcaption conflicts with openlex.sty)
function Meta(meta)
  if meta['header-includes'] then
    local dominated = pandoc.List{}
    for _, item in ipairs(meta['header-includes']) do
      local dominated_item = true
      -- header-includes can be MetaBlocks (list of blocks) or MetaInlines
      local blocks = item
      if item.t == 'MetaBlocks' then blocks = item end
      local dominated_blocks = pandoc.List{}
      for _, block in ipairs(blocks) do
        local s = ''
        if block.t == 'RawBlock' then s = block.text
        else s = pandoc.utils.stringify(block) end
        if not s:match('subcaption') and not s:match('captionsetup') then
          dominated_blocks:insert(block)
        end
      end
      if #dominated_blocks > 0 then
        dominated:insert(pandoc.MetaBlocks(dominated_blocks))
      end
    end
    meta['header-includes'] = dominated
  end
  return meta
end
