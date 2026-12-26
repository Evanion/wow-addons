-- Item facts for every module, by item key (see ns.ItemKey): class/subclass come from GetItemInfoInstant (always
-- available); name, link and quality from GetItemInfo once the client has the item cached. Warm() asks the client to
-- load names for many items in small batches so name search and quality filters cover the whole market.
--
-- Random-suffix variants (keyed by the auction house's item key suffix, see ns.ItemKey): class, quality, icon and
-- vendor price are the base item's. The client's GetItemInfo gives the base name, so a variant's full name ("Raider
-- Shortsword of Magic") and link come from C_TooltipInfo.GetItemKey (the item key's tooltip carries its hyperlink) or
-- from links that arrive together with an item key (bags, the sell slot, searches, your auctions). Each such pair also
-- teaches ns.suffixMap how links name that suffix, so any link (tooltips, chat) finds its variant. Names and the map
-- are saved (AME_DB.variants, AME_DB.suffixMap). WoW Forever's item key tooltip gives the item's plain name and one
-- generic link for every suffix (ns.GENERIC_BONUS): those are never learned. A variant's name then comes from its
-- suffix (Derive). At the auction house the game tells both itself, as its own window reads them: see FromAuction.
local _, ns = ...
local L = ns.L

local C = { info = {}, listeners = {}, variants = {}, byName = {}, keysOf = {}, tried = {}, tails = {}, samples = {} }
ns.ItemCache = C

local function api(name)
  return (C_Item and C_Item[name]) or _G[name]
end

-- saved variant names { [key] = "name" }, suffix map (see ns.suffixMap) and variant item strings
-- { [key] = "item:..." }; call at ADDON_LOADED
function C.Init(saved, map, strings)
  C.variants = saved or {}
  C.byName = {}
  for key, name in pairs(C.variants) do
    C.byName[name] = key
  end
  ns.suffixMap = map or ns.suffixMap or {}
  ns.itemStrings = strings or ns.itemStrings or {}
  C.tried, C.tails, C.samples = {}, {}, {}
  -- older versions learned the generic link: it named one suffix for all of them, also for plain items whose links
  -- carry that bonus ("Elixir of Greater Agility" became a variant of its own)
  C.genericSuffix = ns.suffixMap[ns.GENERIC_BONUS]
  for bonuses in pairs(ns.suffixMap) do
    if tostring(bonuses):match("[^:]*$") == ns.GENERIC_BONUS then
      ns.suffixMap[bonuses] = nil
    end
  end
  for key, name in pairs(C.variants) do
    C.sample(key, name)
  end
end

-- packed names and item strings as an older version saved them -> the same without the variants that had the
-- generic link, and without the plain items it made variants of: their names are the plain item's
local function withoutGeneric(names, strings)
  local mark = "::1:" .. ns.GENERIC_BONUS .. ":"
  local text = type(strings) == "string" and strings or ""
  if not (C.genericSuffix or text:find(mark, 1, true)) then
    return names, strings
  end
  local bad, known, kept = {}, {}, {}
  for key, s in text:gmatch("([^\t\n]+)\t([^\n]*)") do
    if s:find(mark, 1, true) then
      bad[key] = true
    else
      known[key] = true
      kept[#kept + 1] = key .. "\t" .. s
    end
  end
  local keptNames = {}
  for key, name in (names or ""):gmatch("([^\t\n]+)\t([^\n]*)") do
    local n = not bad[key] and not known[key] and tonumber(key:match("^#(%d+)$"))
    if n and select(2, ns.SplitKey(n)) == C.genericSuffix then
      bad[key] = true
    end
    if not bad[key] then
      keptNames[#keptNames + 1] = key .. "\t" .. name
    end
  end
  return table.concat(keptNames, "\n"), table.concat(kept, "\n")
end

-- Variant names and item strings saved packed (Core/Packed.lua): unpacked in the background after login, keeping
-- what was learned meanwhile. Until then a variant shows its base name; looking a key up by name waits for them.
function C.UnpackLater(names, strings)
  names, strings = withoutGeneric(names, strings)
  -- saved as they came unless something new is learned (Packed.Keep); a table that already holds entries (saved
  -- unpacked by an older version) isn't what the text says, so it's packed again
  for _, kt in ipairs({ { "variants", names, C.variants }, { "variantStrings", strings, ns.itemStrings } }) do
    if next(kt[3]) == nil then
      ns.Packed.Keep(kt[1], kt[2], kt[3])
    else
      ns.Packed.Touch(kt[1], kt[3])
    end
  end
  ns.Packed.Later("variants", names, C.variants, function(key, name)
    C.sample(key, name)
    if C.byName[name] == nil then
      C.byName[name] = key
    end
  end)
  ns.Packed.Later("variantStrings", strings, ns.itemStrings)
end

-- at logout: names, item strings, packed
function C.PackForSave()
  local names = ns.Packed.Text("variants", C.variants, "variants")
  return names, ns.Packed.Text("variantStrings", ns.itemStrings, "variantStrings")
end

-- a link that belongs to the auction item key (itemID, suffix): learn how links name that suffix, and the variant's
-- name and item string. Returns the item key.
function C.Pair(link, itemID, suffix)
  suffix = tonumber(suffix) or 0
  local key = ns.ItemKey(itemID, suffix)
  local id, field, bonuses, itemString = ns.ParseItemString(link)
  if not (id and id == itemID) or bonuses == ns.GENERIC_BONUS then
    return key
  end
  if field == 0 and bonuses then
    ns.suffixMap[id .. ":" .. bonuses] = suffix
    if ns.suffixMap[bonuses] == nil then
      ns.suffixMap[bonuses] = suffix
    end
  end
  if suffix ~= 0 then
    ns.itemStrings = ns.itemStrings or {}
    if ns.itemStrings[key] ~= itemString then
      ns.itemStrings[key] = itemString
      ns.Packed.Touch("variantStrings", ns.itemStrings)
    end
    C.setName(key, link:match("|h%[(.-)%]|h"))
  end
  return key
end

-- What a suffix adds to an item's name (" of the Wolf"), in the game's language: from any variant whose full name is
-- known, once the client has its base item's name. C.tails[suffix] = the text; C.samples[baseID] = { [suffix] = full
-- name } still waiting for that base name.
function C.sample(key, name)
  local id, suffix = ns.SplitKey(key)
  if suffix ~= 0 and not C.tails[suffix] then
    C.samples[id] = C.samples[id] or {}
    C.samples[id][suffix] = name
  end
end

-- the client has the base item's name: the suffixes its known variants tell
local function learnTails(id, base)
  local list = C.samples[id]
  if not (list and base) then
    return
  end
  C.samples[id] = nil
  local new
  for suffix, name in pairs(list) do
    if not C.tails[suffix] and #name > #base and name:sub(1, #base) == base then
      C.tails[suffix] = name:sub(#base + 1)
      new = new or {}
      new[suffix] = true
    end
  end
  if new then -- variants shown with their base name until now
    for key, e in pairs(C.info) do
      if new[select(2, ns.SplitKey(key))] and not C.variants[key] then
        e.name = nil
      end
    end
    C.NamesArrived()
  end
end

-- Derive(key, base) -> the variant's full name from its suffix, or nil: the base name with the suffix's text when
-- another variant told it, else the client's name for the item with the suffix's bonus
function C.Derive(key, base)
  local id, suffix = ns.SplitKey(key)
  local getInfo = api("GetItemInfo")
  base = base or (getInfo and getInfo(id))
  if not base then
    return nil
  end
  local name = C.tails[suffix] and base .. C.tails[suffix]
  if not name and getInfo then
    local s = ns.SuffixString(id, suffix)
    name = s and getInfo(s)
  end
  if type(name) == "string" and name ~= base then
    C.setName(key, name)
    return name
  end
end

-- FromAuction(itemKey) -> true when a listed variant's full name is known, false when the client doesn't have it yet
-- (ITEM_KEY_ITEM_INFO_RECEIVED says when it does). Asks what the game's own auction list asks: the item key's info for
-- the name, and a sample link (one of the listed items) for its bonus, which gives the tooltip its stats.
function C.FromAuction(itemKey)
  local key = ns.ItemKey(itemKey.itemID, itemKey.itemSuffix)
  local a = C_AuctionHouse
  if not (a and ns.IsVariant(key)) then
    return true
  end
  local known = ns.itemStrings and ns.itemStrings[key]
  if not known and a.GetItemKeySampleLink then
    local ok, link = pcall(a.GetItemKeySampleLink, itemKey)
    if ok and type(link) == "string" then
      C.Pair(link, itemKey.itemID, itemKey.itemSuffix)
    end
  end
  if not C.variants[key] and a.GetItemKeyInfo then
    local ok, info = pcall(a.GetItemKeyInfo, itemKey)
    if not (ok and info) then
      return not ok
    end
    C.setName(key, info.itemName)
  end
  return true
end

function C.setName(key, name)
  local getInfo = api("GetItemInfo")
  local base = getInfo and getInfo(ns.BaseID(key))
  if name == base then
    return false -- the plain item's name: whoever gave it doesn't know the suffix
  end
  if name and name ~= "" and C.variants[key] ~= name then
    C.variants[key], C.byName[name] = name, key
    ns.Packed.Touch("variants", C.variants)
    C.sample(key, name)
    learnTails(ns.BaseID(key), base)
    local e = C.info[key]
    if e then
      e.name = name
    end
    return true
  end
  return false
end

-- a variant's link from the game: the tooltip of its auction item key carries it (C_TooltipInfo.GetItemKey)
function C.Resolve(key)
  local tip = C_TooltipInfo and C_TooltipInfo.GetItemKey
  if not (tip and ns.IsVariant(key)) or C.tried[key] then
    return nil
  end
  C.tried[key] = true -- once per session (it can return nothing until the item's data is loaded: see OnItemData)
  local itemID, suffix = ns.SplitKey(key)
  local getInfo = api("GetItemInfo")
  local level = getInfo and select(4, getInfo(itemID)) or 0
  local ok, data = pcall(tip, itemID, level or 0, suffix)
  data = ok and type(data) == "table" and data or nil
  local line = data and data.lines and data.lines[1]
  local link = line and line.hyperlink or data and data.hyperlink
  if type(link) == "string" and not (_G.issecretvalue and _G.issecretvalue(link)) then
    C.Pair(link, itemID, suffix)
    return link
  end
  -- no link (WoW Forever's item key tooltips carry none): the first line still names the variant
  -- (only a real one: the base name plus a suffix, not "Retrieving item information" while it loads)
  local name = line and line.leftText
  local baseName = getInfo and getInfo(itemID)
  if
    type(name) == "string"
    and not (_G.issecretvalue and _G.issecretvalue(name))
    and baseName
    and #name > #baseName
    and name:sub(1, #baseName) == baseName
  then
    C.setName(key, name)
  end
  return nil
end

-- A variant's tooltip costs the game a few ms: looking up thousands at once (the market list's quality filter,
-- warming names after a rebuild) made 300 ms frames. Each frame resolves up to RESOLVE_MS right away - one item
-- on screen still gets its name at once - and the rest wait in a queue worked off the same way in the next frames
-- (names arriving refresh the window, like item data does).
--
-- While the names saved last time are still packed (Core/Packed.lua: it waits in a dungeon), nothing is asked: most
-- are in there. The keys wait in the queue, and the saved name is used once it's unpacked.
C.RESOLVE_MS = 4
local spentAt, spent = nil, 0
local queue, queued = {}, {}
local first = 1 -- the queue's next entry: taking it out with table.remove moved all the others (110 ms frames)
local driver

local function clock()
  return debugprofilestop and debugprofilestop() or nil
end

local function budgetLeft()
  local now = GetTime and GetTime() or 0
  if now ~= spentAt then
    spentAt, spent = now, 0
  end
  return spent < C.RESOLVE_MS
end

local function timed(key)
  local t0 = clock()
  C.Resolve(key)
  local t1 = clock()
  spent = spent + ((t0 and t1) and (t1 - t0) or 0)
  return C.variants[key] ~= nil
end

local function unpacking()
  return ns.Packed ~= nil and ns.Packed.Pending("variants")
end

-- the whole round counts toward the frame's time, not only the tooltips
local function drain()
  if unpacking() then
    return
  end
  local got, t0 = false, clock()
  while queue[first] and budgetLeft() do
    local key = queue[first]
    queue[first], queued[key] = nil, nil
    first = first + 1
    local e, name = C.info[key], C.variants[key]
    if name then
      if e and e.name ~= name then
        e.name, got = name, true
      end
    else
      got = C.Derive(key) ~= nil or timed(key) or got
    end
    if t0 and clock() - t0 >= C.RESOLVE_MS then
      break
    end
  end
  if got then
    C.NamesArrived()
  end
  if not queue[first] then
    queue, first = {}, 1
    if driver then
      driver:SetScript("OnUpdate", nil)
    end
  end
end

function C.ResolveSoon(key)
  if C.tried[key] or queued[key] then
    return
  end
  if not unpacking() and budgetLeft() then
    timed(key)
    return
  end
  queued[key] = true
  queue[#queue + 1] = key
  if not driver and CreateFrame then
    driver = CreateFrame("Frame")
  end
  if driver then
    driver:SetScript("OnUpdate", drain)
  end
end

-- remember a variant's name from its link; returns the key. Plain items need nothing (the client knows their name).
function C.Learn(link)
  local key = ns.ItemIDFrom(link)
  if key and ns.IsVariant(key) and not C.variants[key] then
    C.setName(key, type(link) == "string" and link:match("|h%[(.-)%]|h"))
  end
  return key
end

-- item key for a full item name (an invoice or chat line): a variant whose name was learned, else the client's item
-- ID for that name (plain items it has cached)
function C.KeyByName(name)
  if not name then
    return nil
  end
  ns.Packed.Ready("variants")
  local key = C.byName[name]
  if key then
    return key
  end
  local instant = api("GetItemInfoInstant")
  return instant and (instant(name)) or nil
end

-- item key for an item ID that came with its full name but no link (the old sell slot): the variant of that name
-- when it was learned, else the item ID
function C.KeyFor(itemID, name)
  ns.Packed.Ready("variants")
  local key = name and C.byName[name]
  if key and ns.BaseID(key) == itemID then
    return key
  end
  return itemID
end

-- item key of the item at an item location (bags, sell frames): the auction house's item key for it (with the
-- suffix), which also pairs its link with that suffix; else from its link
function C.KeyAt(location)
  local ok, key = pcall(function()
    local link = C_Item.GetItemLink and C_Item.GetItemLink(location)
    local ah = C_AuctionHouse and C_AuctionHouse.GetItemKeyFromItem
    local itemKey = ah and ah(location)
    if itemKey and itemKey.itemID then
      if link then
        return C.Pair(link, itemKey.itemID, itemKey.itemSuffix)
      end
      return ns.ItemKey(itemKey.itemID, itemKey.itemSuffix)
    end
    return link and C.Learn(link) or C_Item.GetItemID(location)
  end)
  return ok and key or nil
end

function C.Get(key)
  local e = C.info[key]
  if not e then
    e = {}
    local instant = api("GetItemInfoInstant")
    if instant then
      local _, _, _, equipLoc, _, classID, subClassID = instant(ns.BaseID(key))
      e.classID, e.subClassID = classID, subClassID
      e.equipLoc = equipLoc ~= "" and equipLoc or nil -- where it's worn ("INVTYPE_HEAD"), for armour's slots
    end
    C.info[key] = e
    if ns.IsVariant(key) then -- item data events name the base item
      local base = ns.BaseID(key)
      local list = C.keysOf[base] or {}
      C.keysOf[base] = list
      list[#list + 1] = key
    end
  end
  -- read until the client has it: a variant's name can arrive first (setName), its facts with GetItemInfo
  if not e.name or e.quality == nil then
    local getInfo = api("GetItemInfo")
    local name, quality, level, minLevel, icon, bind
    if getInfo then
      local n, _, q, lvl, req, _, _, _, _, tex, sell, _, _, b = getInfo(ns.BaseID(key))
      name, quality, level, minLevel, icon, bind = n, q, lvl, req, tex, b
      e.sellPrice = sell
    end
    learnTails(ns.BaseID(key), name)
    if name and ns.IsVariant(key) then
      if not C.variants[key] and (unpacking() or not C.Derive(key, name)) then
        C.ResolveSoon(key) -- ask the game for the variant's link and name
      end
      -- the base name until the variant's own is known
      name = C.variants[key] or name
    end
    if name then
      -- the client's facts, read once with the name: quality, item level, required level, icon, bind type (1: binds
      -- when picked up)
      e.name, e.quality, e.level, e.minLevel, e.icon, e.bind = name, quality, level, minLevel or 0, icon, bind
    end
  end
  return e
end

-- name, link, quality, icon of an item key straight from the client (nil until it has it cached); a variant has its
-- own name and link, the rest is its base item's
function C.Info(key)
  local itemID = ns.BaseID(key)
  local getInfo = api("GetItemInfo")
  if not getInfo then
    return nil
  end
  local name, link, quality, _, _, _, _, _, _, icon = getInfo(itemID)
  if not icon and C_Item and C_Item.GetItemIconByID then
    icon = C_Item.GetItemIconByID(itemID)
  end
  if name and ns.IsVariant(key) then
    name, link = C.Name(key) or name, C.Link(key) or link
  end
  return name, link, quality, icon
end

-- name / link straight from the client: nil until it has the item cached (one lookup for every module)
function C.Name(key)
  if not key then
    return nil
  end
  if ns.IsVariant(key) then
    return C.Get(key).name
  end
  local f = api("GetItemInfo")
  return f and (f(key)) or nil
end

-- the base item's link, with the variant's item string and name for a variant
function C.Link(key)
  local f = api("GetItemInfo")
  if not (f and key) then
    return nil
  end
  local _, link = f(ns.BaseID(key))
  if link and ns.IsVariant(key) then
    local name = C.Get(key).name or ""
    link = link:gsub("|H.-|h%[.-%]|h", "|H" .. ns.ItemString(key) .. "|h[" .. name:gsub("%%", "%%%%") .. "]|h", 1)
  end
  return link
end

function C.ClassName(classID)
  local f = api("GetItemClassInfo")
  return f and f(classID) or L["Class %d"]:format(classID)
end

function C.SubClassName(classID, subClassID)
  local f = api("GetItemSubClassInfo")
  return f and f(classID, subClassID) or L["Type %d"]:format(subClassID)
end

-- fn() runs (debounced) after names arrive
function C.OnNamesChanged(fn)
  C.listeners[#C.listeners + 1] = fn
end

local pendingNotify = false
local function notify()
  if pendingNotify then
    return
  end
  pendingNotify = true
  C_Timer.After(0.5, function()
    pendingNotify = false
    for _, fn in ipairs(C.listeners) do
      fn()
    end
  end)
end

-- names learned in the background (queued variant tooltips): the window refreshes as for item data
function C.NamesArrived()
  notify()
end

-- GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT: the payload is a base item ID; its variants fill in too
function C.OnItemData(itemID)
  if not itemID then
    return
  end
  local got = false
  local function fill(key)
    local e = C.info[key]
    if e and ns.IsVariant(key) and not C.variants[key] then
      C.tried[key] = nil -- the base item's data is here: its variants' tooltips can resolve now
      e.name = nil
    end
    if e and not e.name then
      C.Get(key)
      got = got or e.name ~= nil
    end
  end
  fill(itemID)
  for _, key in ipairs(C.keysOf[itemID] or {}) do
    fill(key)
  end
  if got then
    notify()
  end
end

-- request names for keys (array) in batches; C.warmDone / C.warmTotal track progress
function C.Warm(ids)
  local request = api("RequestLoadItemDataByID")
  local i = 0
  C.warmTotal, C.warmDone = #ids, 0
  local gen = (C.warmGen or 0) + 1
  C.warmGen = gen
  local function step()
    if gen ~= C.warmGen then
      return
    end
    local n = 0
    while i < #ids and n < 150 do
      i = i + 1
      local e = C.Get(ids[i])
      if not e.name and request then
        request(ns.BaseID(ids[i]))
      end
      n = n + 1
    end
    C.warmDone = i
    if i < #ids then
      C_Timer.After(0.1, step)
    else
      notify()
    end
  end
  step()
end

-- ------------------------------------------------------------------------------------------------ usable by you

-- Usable by you (the Auctions filter "Usable by you"): your character's level is at least the item's required level
-- and, for weapons, armour and recipes, the item's tooltip has no red line - the game colours red what you can't
-- use (a weapon or armour type, a class, a profession or its skill, a recipe you already know). Kept per item until
-- your level or skills change. nil while the client hasn't loaded the item (it isn't left out then).
C.usable = {}
local CHECK_TOOLTIP = { [2] = true, [4] = true, [9] = true } -- weapon, armour, recipe

local function red(c)
  return type(c) == "table" and (c.r or 0) > 0.9 and (c.g or 1) < 0.3 and (c.b or 1) < 0.3
end

local function redLine(itemID)
  local tip = C_TooltipInfo and C_TooltipInfo.GetItemByID
  if not tip then
    return false
  end
  local ok, data = pcall(tip, itemID)
  local lines = ok and type(data) == "table" and data.lines
  if type(lines) ~= "table" or #lines < 2 then
    return nil -- not loaded yet
  end
  for i = 2, #lines do
    local l = lines[i]
    if type(l) == "table" and (red(l.leftColor) or red(l.rightColor)) then
      return true
    end
  end
  return false
end

function C.Usable(key)
  local itemID = ns.BaseID(key)
  local known = C.usable[itemID]
  if known ~= nil then
    return known
  end
  local e = C.Get(key)
  if e.minLevel == nil then
    return nil
  end
  local mine = UnitLevel and UnitLevel("player") or 0
  local ok = e.minLevel <= mine
  if ok and CHECK_TOOLTIP[e.classID] then
    local isRed = redLine(itemID)
    if isRed == nil then
      return nil
    end
    ok = not isRed
  end
  C.usable[itemID] = ok
  return ok
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
  pcall(events.RegisterEvent, events, e)
end
-- what you can use changes with your level, skills and spells (weapon skills, professions, recipes learned)
local CHANGES = { "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB", "NEW_RECIPE_LEARNED" }
for _, e in ipairs(CHANGES) do
  pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, itemID)
  if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
    C.OnItemData(itemID)
  else
    C.usable = {}
  end
end)
