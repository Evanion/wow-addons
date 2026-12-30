-- The Soft reserves tab (boards "Soft reserves", "Soft reserves before the first paste"): the raid, those without a
-- reserve first, beside the reserved items; the paste box when there is nothing yet, or on New export. Raiders can
-- also reserve by whisper, and the loot master locks it all when the raid starts.
--   s = { has, paste, text, note?, missing, total, reminded?, remindOff, pageOff, from?,
--         raid = { { section } | { name, label, plus, n, picked } }, rows = { { id, boss, n, who } }, bosses, empty,
--         whisper = { open, locked, max, page, n } }
--   whisper: nil when the list is another's; locked: since when ("19:55"); page: softres.it said how many each; n: how
--   many raiders whispered
--   note: why a paste was not read
local _, ns = ...

local LootUI, Kit = ns.LootUI, ns.Kit

local function pasteBox(s)
  return {
    Kit.Label(
      "sr.help",
      "Paste the soft reserves from softres.it: its Gargul export, or its CSV. A new paste replaces the old; what raiders whispered stays.",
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

local function each(w)
  return {
    id = "sr.max",
    type = "segmented",
    props = {
      options = { { "1", "1" }, { "2", "2" }, { "3", "3" }, { "4", "4" } },
      selected = tostring(w.max),
      action = "srMax",
    },
  }
end

local function openButton()
  return { id = "sr.open", type = "button", props = { label = "Open whispers", variant = "primary", action = "openSR" } }
end

-- no list yet: the raid reserves by whisper alone
local function start(s)
  return {
    Kit.Label(
      "sr.or",
      "Or without softres.it: raiders whisper you !sr and link the items they want.",
      { h = 16 },
      { color = "soft" }
    ),
    {
      id = "sr.start",
      type = "row",
      props = { gap = 8, align = "center" },
      meta = { h = 24 },
      children = {
        Kit.Label("sr.each", "Items each", {}, { color = "text" }),
        each(s.whisper),
        { id = "sr.gap", type = "column", meta = { grow = 1 } },
        openButton(),
      },
    },
  }
end

-- the line under the buttons: whether raiders can reserve by whisper, and the lock
local function whispers(w)
  local text
  if w.locked then
    text = "Soft reserves are locked" .. Kit.Color("dim", " \194\183 since " .. w.locked)
  elseif w.open then
    text = "Reserves by whisper are open"
      .. Kit.Color("dim", (" \194\183 %d %s each"):format(w.max, w.max == 1 and "item" or "items"))
      .. Kit.Color("dim", w.page and ", as on softres.it" or "")
  else
    text = "Reserves by whisper are off"
  end
  if w.n > 0 then
    text = text .. Kit.Color("dim", (" \194\183 %d %s whispered"):format(w.n, w.n == 1 and "raider" or "raiders"))
  end
  local row = { Kit.Label("sr.wsum", text, { grow = 1 }, { color = "text" }) }
  if not (w.open or w.locked) then
    if not w.page then
      row[#row + 1] = Kit.Label("sr.each", "Items each", {}, { color = "dim" })
      row[#row + 1] = each(w)
    end
    row[#row + 1] = openButton()
    row[#row].props.variant = nil
  end
  row[#row + 1] =
    { id = "sr.lock", type = "button", props = { label = w.locked and "Unlock SRs" or "Lock SRs", action = "lockSR" } }
  return { id = "sr.whisper", type = "row", props = { gap = 8, align = "center" }, meta = { h = 24 }, children = row }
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
    local n = { text = tostring(r.n), color = "text" }
    items[i] = {
      cells = s.bosses and { { item = r.id }, { text = r.boss, color = "dim" }, n, who } or { { item = r.id }, n, who },
    }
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
          cols = s.bosses and { { "Item", 0 }, { "Drops from", 150 }, { "SRs", 40, "RIGHT" }, { "Reserved by", 260 } }
            or { { "Item", 0 }, { "SRs", 40, "RIGHT" }, { "Reserved by", 360 } },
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
    local first = pasteBox(s)
    for _, part in ipairs(start(s)) do
      first[#first + 1] = part
    end
    return first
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
          props = {
            label = s.paste and "Cancel" or "New export",
            action = "srPaste",
            off = not s.paste and s.whisper ~= nil and s.whisper.locked ~= nil,
          },
        },
        { id = "sr.clear", type = "button", props = { label = "Clear", action = "clearSR" } },
      },
    },
  }
  if s.whisper then
    body[#body + 1] = whispers(s.whisper)
  end
  if s.paste then
    for _, part in ipairs(pasteBox(s)) do
      body[#body + 1] = part
    end
  end
  body[#body + 1] = lists(s)
  return body
end
