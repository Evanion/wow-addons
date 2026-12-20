-- The Soft reserves tab (boards "Soft reserves", "Soft reserves before the first paste"): the raid, those without a
-- reserve first, beside the reserved items; the paste box when there is nothing yet, or on New export.
--   s = { has, paste, text, note?, missing, total, reminded?, remindOff, pageOff, from?,
--         raid = { { section } | { name, label, plus, n, picked } }, rows = { { id, boss, who } }, bosses, empty }
--   note: why a paste was not read
local _, ns = ...

local LootUI, Kit = ns.LootUI, ns.Kit

local function pasteBox(s)
  return {
    Kit.Label(
      "sr.help",
      "Paste the soft reserves from softres.it: its Gargul export, or its CSV. A new paste replaces the old.",
      { h = 16 },
      { color = "soft" }
    ),
    {
      id = "sr.text",
      type = "textbox",
      props = { value = s.text, placeholder = "( softres.it, Gargul export: eNpt... )", change = "srText" },
      meta = { h = 64 },
    },
    {
      id = "sr.foot",
      type = "row",
      props = { gap = 8, align = "center" },
      meta = { h = 24 },
      children = {
        Kit.Label("sr.note", s.note or "", { grow = 1 }, { color = "down" }),
        { id = "sr.import", type = "button", props = { label = "Import", variant = "primary", action = "importSR" } },
      },
    },
  }
end

-- "8 of 25 have no reserve yet · reminded 19:42"
local function summary(s)
  local out
  if s.total == 0 then
    out = Kit.Color("dim", "You are not in a raid: its players are listed here when you are.")
  elseif s.missing == 0 then
    out = Kit.Color("text", "Everyone in the raid has reserved")
  else
    out = Kit.Color("down", ("%d of %d"):format(s.missing, s.total))
      .. Kit.Color("text", s.missing == 1 and " has no reserve yet" or " have no reserve yet")
  end
  if s.reminded then
    out = out .. Kit.Color("dim", " \194\183 reminded " .. s.reminded)
  end
  if s.from then
    out = out .. Kit.Color("dim", " \194\183 from " .. s.from .. "'s LOLA")
  end
  return out
end

local function lists(s)
  local raid, items = {}, {}
  for i, r in ipairs(s.raid) do
    raid[i] = r.section and r
      or {
        cells = {
          r.label,
          { text = r.plus > 0 and ("+" .. r.plus) or "0", color = r.plus > 0 and "text" or "dim" },
          { text = r.n > 0 and tostring(r.n) or "none", color = r.n > 0 and "text" or "down" },
        },
        action = "srPick",
        payload = r.name,
        picked = r.picked,
      }
  end
  for i, r in ipairs(s.rows) do
    local who = { text = r.who, color = "text" }
    items[i] =
      { cells = s.bosses and { { item = r.id }, { text = r.boss, color = "dim" }, who } or { { item = r.id }, who } }
  end
  return {
    id = "sr.cols",
    type = "row",
    props = { gap = 10 },
    meta = { grow = 1 },
    children = {
      {
        id = "sr.raid",
        type = "datatable",
        props = {
          cols = { { "Player", 0 }, { "+1", 40, "RIGHT" }, { "SR", 50, "RIGHT" } },
          rows = raid,
          empty = "Nobody.",
          wheel = "srRaidScroll",
        },
        meta = { w = 330 },
      },
      {
        id = "sr.table",
        type = "datatable",
        props = {
          cols = s.bosses and { { "Item", 0 }, { "Drops from", 150 }, { "Reserved by", 260 } }
            or { { "Item", 0 }, { "Reserved by", 360 } },
          rows = items,
          empty = s.empty,
          wheel = "srScroll",
        },
      },
    },
  }
end

function LootUI.SoftResBody(s)
  if not s.has then
    return pasteBox(s)
  end
  local body = {
    {
      id = "sr.tools",
      type = "row",
      props = { gap = 8, align = "center" },
      meta = { h = 24 },
      children = {
        Kit.Label("sr.sum", summary(s), { grow = 1 }),
        {
          id = "sr.remind",
          type = "button",
          props = {
            label = "Post missing SRs",
            variant = not s.paste and "primary" or nil,
            action = "remindSR",
            off = s.remindOff,
          },
        },
        { id = "sr.page", type = "button", props = { label = "Post the page", action = "pageSR", off = s.pageOff } },
        {
          id = "sr.new",
          type = "button",
          props = { label = s.paste and "Cancel" or "New export", action = "srPaste" },
        },
        { id = "sr.clear", type = "button", props = { label = "Clear", action = "clearSR" } },
      },
    },
  }
  if s.paste then
    for _, part in ipairs(pasteBox(s)) do
      body[#body + 1] = part
    end
  end
  body[#body + 1] = lists(s)
  return body
end
