-- memo.lua: pandoc filter for the CBO-style memo HTML (render with render_memo.sh).
-- Presentation only: annexes become top-level sections (so the letter's footnotes print at the end of the letter),
-- table titles and source notes get classes, wide tables scroll horizontally on narrow screens.

local function starts_with(inlines, word)
  local s = pandoc.utils.stringify(inlines)
  return s:sub(1, #word) == word
end

local function para_is_table_title(b)
  return b.t == "Para" and #b.content >= 1 and b.content[1].t == "Strong" and starts_with(b.content[1].content, "Table ")
end

function Pandoc(doc)
  local out, in_annex = {}, false
  for _, b in ipairs(doc.blocks) do
    if b.t == "Header" and b.level == 2 and starts_with(b.content, "Annex") then in_annex = true end
    if b.t == "HorizontalRule" then
      -- dropped: the annex heading itself marks the break
    elseif b.t == "BlockQuote" and #out == 0 then
      table.insert(out, pandoc.Div(b.content, pandoc.Attr("", {"label-note"})))
    elseif b.t == "Header" and in_annex then
      b.level = b.level - 1
      if b.level == 1 then b.classes:insert("annex") end
      table.insert(out, b)
    elseif para_is_table_title(b) then
      table.insert(out, pandoc.Div({b}, pandoc.Attr("", {"table-title"})))
    elseif b.t == "Para" and (starts_with(b.content, "Source:") or starts_with(b.content, "Sources:")) then
      table.insert(out, pandoc.Div({b}, pandoc.Attr("", {"table-note"})))
    elseif b.t == "Table" then
      table.insert(out, pandoc.Div({b}, pandoc.Attr("", {"table-wrap"})))
    else
      table.insert(out, b)
    end
  end
  doc.blocks = out
  return doc
end
