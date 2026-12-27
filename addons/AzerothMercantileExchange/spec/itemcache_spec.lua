local addon = require("spec.helpers.addon")

describe("ItemCache with random-suffix variants", function()
  local ns, C, saved
  local magicLink = "|cff1eff00|Hitem:15211::::::1234::60:::::|h[Raider Shortsword of Magic]|h|r"

  before_each(function()
    saved = { C_Item = _G.C_Item, CreateFrame = _G.CreateFrame, C_Timer = _G.C_Timer }
    _G.C_Item = {
      GetItemInfo = function(id)
        if id == 15211 then
          return "Raider Shortsword",
            "|cff1eff00|Hitem:15211::::::::60:::::|h[Raider Shortsword]|h|r",
            2,
            nil,
            nil,
            nil,
            nil,
            nil,
            nil,
            135321,
            425
        end
        if type(id) == "number" and id < 1000000 then
          return "Item " .. id, nil, 1, nil, nil, nil, nil, nil, nil, 134400, 5
        end
        return nil -- the client knows nothing by a composite key
      end,
      GetItemInfoInstant = function(id)
        if id == "Linen Cloth" then
          return 2589
        end
        if type(id) == "number" and id < 1000000 then
          return id, "Weapon", "Swords", "", 135321, 2, 7
        end
      end,
    }
    _G.CreateFrame = function()
      return { RegisterEvent = function() end, SetScript = function() end }
    end
    _G.C_Timer = { After = function() end }
    ns = addon.load({ "Core/Init.lua", "Core/Packed.lua", "Core/ItemCache.lua" })
    C = ns.ItemCache
    C.Init({})
  end)

  after_each(function()
    for k, v in pairs(saved) do
      _G[k] = v
    end
  end)

  it("reads the client's facts once with the name: quality, item level, icon, bind type", function()
    local getInfo = _G.C_Item.GetItemInfo
    _G.C_Item.GetItemInfo = function(id)
      if id == 18832 then -- Brutality Blade: epic, item level 70, binds when picked up
        return "Brutality Blade", nil, 4, 70, nil, nil, nil, nil, nil, 135349, 21000, 2, 7, 1
      end
      return getInfo(id)
    end
    local e = C.Get(18832)
    assert.are.equal(4, e.quality)
    assert.are.equal(70, e.level)
    assert.are.equal(135349, e.icon)
    assert.are.equal(1, e.bind)
    -- a name that arrived without the facts (a variant's, from its link) is completed on the next look
    local v = ns.ItemKey(15211, 1234)
    C.info[v] = { name = "Raider Shortsword of Magic" }
    assert.are.equal(2, C.Get(v).quality)
  end)

  it("learns a variant's name from its link, and keeps the base item's facts", function()
    local key = C.Learn(magicLink)
    assert.are.equal(ns.ItemKey(15211, 1234), key)
    local e = C.Get(key)
    assert.are.equal("Raider Shortsword of Magic", e.name)
    assert.are.equal(2, e.classID) -- from the base item
    assert.are.equal(425, e.sellPrice)
    assert.are.equal(2, e.quality)
    assert.are.equal("Raider Shortsword of Magic", C.Name(key))
    local link = C.Link(key)
    assert.truthy(link:find("item:15211::::::1234", 1, true), link)
    assert.truthy(link:find("[Raider Shortsword of Magic]", 1, true), link)
    -- plain items are unchanged
    assert.are.equal(2589, C.Learn("|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r"))
    assert.are.equal("Item 2589", C.Name(2589))
  end)

  it("pairs a Forever link with its auction item key: names the variant and maps the link's bonus", function()
    local forever = "|cff1eff00|Hitem:15211::::::::1:1488:::1:12917::::::|h[Raider Shortsword of Magic]|h|r"
    local key = C.Pair(forever, 15211, 14324)
    assert.are.equal(ns.ItemKey(15211, 14324), key)
    assert.are.equal("Raider Shortsword of Magic", C.Get(key).name)
    assert.are.equal(key, ns.ItemIDFrom(forever)) -- any later link of it (tooltips, chat) finds the variant
    assert.are.equal("item:15211::::::::1:1488:::1:12917::::::", ns.ItemString(key))
  end)

  it("asks the game for a scanned variant's link through its item key's tooltip", function()
    _G.C_TooltipInfo = {
      GetItemKey = function(itemID, _, suffix)
        if itemID == 15211 and suffix == 14324 then
          local link = "|cff1eff00|Hitem:15211::::::::1:1488:::1:12917::::::|h[Raider Shortsword of Magic]|h|r"
          return { lines = { { hyperlink = link } } }
        end
      end,
    }
    local key = ns.ItemKey(15211, 14324)
    assert.are.equal("Raider Shortsword of Magic", C.Get(key).name)
    assert.are.equal(key, C.KeyByName("Raider Shortsword of Magic"))
    _G.C_TooltipInfo = nil
  end)

  it("names a scanned variant from its item key tooltip's first line when it carries no link (WoW Forever)", function()
    _G.C_TooltipInfo = {
      GetItemKey = function(itemID, _, suffix)
        if itemID == 15211 and suffix == 14399 then
          return { lines = { { leftText = "Raider Shortsword of Shadow Protection" } } }
        end
      end,
    }
    local key = ns.ItemKey(15211, 14399)
    assert.are.equal("Raider Shortsword of Shadow Protection", C.Get(key).name)
    _G.C_TooltipInfo = nil
  end)

  it("looks up thousands of variant tooltips a few ms per frame, not all in one", function()
    -- each tooltip costs 1 ms of a fake clock; a frame is one GetTime value
    local ms, frame, calls = 0, 1, 0
    local onUpdate
    local before = { _G.debugprofilestop, _G.GetTime, _G.C_TooltipInfo }
    finally(function()
      _G.debugprofilestop, _G.GetTime, _G.C_TooltipInfo = before[1], before[2], before[3]
    end)
    _G.debugprofilestop = function()
      return ms
    end
    _G.GetTime = function()
      return frame
    end
    _G.CreateFrame = function()
      return {
        SetScript = function(_, _, fn)
          onUpdate = fn
        end,
      }
    end
    _G.C_TooltipInfo = {
      GetItemKey = function(_, _, suffix)
        calls = calls + 1
        ms = ms + 1
        return { lines = { { leftText = "Item 15211 of " .. suffix } } }
      end,
    }
    _G.C_Item.GetItemInfo = function(id)
      return "Item " .. id, nil, 2
    end
    local names = 0
    C.OnNamesChanged(function()
      names = names + 1
    end)
    _G.C_Timer = {
      After = function(_, fn)
        fn()
      end,
    }
    local keys = {}
    for s = 1, 50 do
      keys[s] = ns.ItemKey(15211, 20000 + s)
      C.Get(keys[s])
    end
    assert.are.equal(C.RESOLVE_MS, calls) -- this frame's share; the rest wait
    assert.are.equal("Item 15211", C.Get(keys[50]).name) -- the base name meanwhile
    local frames = 0
    while onUpdate and calls < 50 and frames < 100 do
      frame, frames = frame + 1, frames + 1
      onUpdate()
    end
    assert.are.equal(50, calls)
    assert.are.equal(math.ceil((50 - C.RESOLVE_MS) / C.RESOLVE_MS), frames)
    assert.are.equal("Item 15211 of 20050", C.Get(keys[50]).name)
    assert.truthy(names > 0) -- the window hears the names arrived
  end)

  it("asks the game for no name while the saved ones are still packed, then uses those", function()
    local calls, onUpdate = 0, nil
    local before = _G.C_TooltipInfo
    finally(function()
      _G.C_TooltipInfo = before
    end)
    _G.CreateFrame = function()
      return {
        SetScript = function(_, _, fn)
          onUpdate = fn
        end,
      }
    end
    _G.C_TooltipInfo = {
      GetItemKey = function()
        calls = calls + 1
        return { lines = { { leftText = "Raider Shortsword of the Eagle" } } }
      end,
    }
    local known, other = ns.ItemKey(15211, 1234), ns.ItemKey(15211, 99)
    C.UnpackLater(ns.Packed.Pack({ [known] = "Raider Shortsword of Magic" }))
    assert.are.equal("Raider Shortsword", C.Get(known).name)
    assert.are.equal("Raider Shortsword", C.Get(other).name)
    onUpdate()
    assert.are.equal(0, calls)
    ns.Packed.Ready("variants")
    onUpdate()
    assert.are.equal(1, calls) -- only the one that wasn't saved
    assert.are.equal("Raider Shortsword of Magic", C.Get(known).name)
    assert.are.equal("Raider Shortsword of the Eagle", C.Get(other).name)
    assert.is_nil(onUpdate) -- the queue is empty: nothing runs each frame
  end)

  it("builds a variant's link from another item with the same suffix, or the suffix's learned bonus", function()
    local forever = "|cff1eff00|Hitem:15211::::::::1:1488:::1:12917::::::|h[Raider Shortsword of Magic]|h|r"
    C.Pair(forever, 15211, 14324)
    -- another item, same suffix: the same bonus, so its tooltip shows the suffix's stats
    assert.are.equal("item:2207::::::::1:1488:::1:12917::::::", ns.ItemString(ns.ItemKey(2207, 14324)))
    -- only the bonus known (from a link without a stored item string)
    ns.itemStrings = {}
    assert.are.equal("item:2207::::::::::::1:12917", ns.VariantString(ns.ItemKey(2207, 14324)))
    -- a suffix AME has never seen in a link: none, so tooltips use the auction house's item key
    assert.is_nil(ns.VariantString(ns.ItemKey(2207, 15000)))
    assert.is_nil(ns.VariantString(2207))
  end)

  -- WoW Forever answers every suffix's item key with this link and the plain name
  local function generic(id, name)
    return ("|cff1eff00|Hitem:%d::::::::60:1484:::1:3524::::::|h[%s]|h|r"):format(id, name)
  end

  it("does not take the game's generic link for a suffix's name, string or bonus", function()
    local key = ns.ItemKey(15211, 14306)
    assert.are.equal(key, C.Pair(generic(15211, "Raider Shortsword"), 15211, 14306))
    assert.is_nil(C.variants[key])
    assert.is_nil(ns.itemStrings[key])
    assert.is_nil(next(ns.suffixMap))
    assert.are.equal("item:15211::::::::::::1:12726", ns.ItemString(key)) -- the suffix's own bonus: its stats
  end)

  it("names a variant after its suffix, learned from another item", function()
    local shown = ns.ItemKey(2207, 14306)
    assert.are.equal("Item 2207", C.Get(shown).name) -- nothing known yet
    C.Pair("|Hitem:15211::::::::1:1488:::1:12726::::::|h[Raider Shortsword of the Wolf]|h", 15211, 14306)
    assert.are.equal("Item 2207 of the Wolf", C.Get(shown).name)
    assert.are.equal("Item 2208 of the Wolf", C.Name(ns.ItemKey(2208, 14306)))
    assert.are.equal(ns.ItemKey(2208, 14306), C.KeyByName("Item 2208 of the Wolf"))
  end)

  it("else asks the client for the item with the suffix's bonus", function()
    local getInfo = _G.C_Item.GetItemInfo
    _G.C_Item.GetItemInfo = function(id)
      if id == "item:15211::::::::::::1:12726" then
        return "Raider Shortsword of the Wolf"
      end
      return getInfo(id)
    end
    assert.are.equal("Raider Shortsword of the Wolf", C.Name(ns.ItemKey(15211, 14306)))
  end)

  it("drops the plain names and generic links an older version saved", function()
    local bad, good = ns.ItemKey(2207, 14306), ns.ItemKey(15211, 14306)
    local plain = ns.ItemKey(9187, 14309) -- a plain item the generic bonus made "of Intellect"
    local map = { ["2207:3524"] = 14306, ["3524"] = 14309, ["12726"] = 14306 }
    C.Init({}, map, {})
    assert.are.same({ ["12726"] = 14306 }, map)
    C.UnpackLater(
      ns.Packed.Pack({ [bad] = "Item 2207", [plain] = "Item 9187", [good] = "Raider Shortsword of the Wolf" }),
      ns.Packed.Pack({
        [bad] = "item:2207::::::::60:1484:::1:3524::::::",
        [good] = "item:15211::::::::24:1487::1:1:12726:1:28:5254:::::",
      })
    )
    ns.Packed.ReadyAll()
    assert.are.same({ [good] = "Raider Shortsword of the Wolf" }, C.variants)
    assert.is_nil(ns.itemStrings[bad])
    assert.is_nil(C.byName["Item 2207"])
    assert.is_nil(C.byName["Item 9187"])
    assert.are.equal(9187, ns.ItemIDFrom("item:9187::::::::60:1484:::1:3524::::::"))
    C.Get(good)
    assert.are.equal("Item 2207 of the Wolf", C.Get(bad).name)
  end)

  it("keys an item location by the auction house's item key for it", function()
    local link = "|cff1eff00|Hitem:15211::::::::1:1488:::1:12917::::::|h[Raider Shortsword of Magic]|h|r"
    _G.C_Item.GetItemLink = function()
      return link
    end
    _G.C_Item.GetItemID = function()
      return 15211
    end
    _G.C_AuctionHouse = {
      GetItemKeyFromItem = function()
        return { itemID = 15211, itemLevel = 25, itemSuffix = 14324 }
      end,
    }
    assert.are.equal(ns.ItemKey(15211, 14324), C.KeyAt({}))
    assert.are.equal(ns.ItemKey(15211, 14324), ns.ItemIDFrom(link)) -- learned on the way
    _G.C_AuctionHouse = nil
  end)

  it("shows the base name until a variant's own name is learned", function()
    local key = ns.ItemKey(15211, 1234)
    assert.are.equal("Raider Shortsword", C.Get(key).name)
    C.Learn(magicLink)
    assert.are.equal("Raider Shortsword of Magic", C.Get(key).name)
  end)

  it("finds a variant by its full name, and keeps learned names across reloads", function()
    local saved_ = {}
    C.Init(saved_)
    local key = C.Learn(magicLink)
    assert.are.equal(key, C.KeyByName("Raider Shortsword of Magic"))
    assert.are.equal(2589, C.KeyByName("Linen Cloth"))
    assert.are.equal(key, C.KeyFor(15211, "Raider Shortsword of Magic"))
    assert.are.equal(15211, C.KeyFor(15211, "Raider Shortsword of the Monkey")) -- not learned: the plain item
    assert.are.equal(2589, C.KeyFor(2589, "Raider Shortsword of Magic")) -- another item's name: ignored
    -- a reload
    ns.ItemCache.info = {}
    C.Init(saved_)
    assert.are.equal(key, C.KeyByName("Raider Shortsword of Magic"))
    assert.are.equal("Raider Shortsword of Magic", C.Get(key).name)
  end)
end)

describe("ItemCache: usable by you", function()
  local ns, C, saved
  local tips

  before_each(function()
    saved = {
      C_Item = _G.C_Item,
      CreateFrame = _G.CreateFrame,
      C_Timer = _G.C_Timer,
      C_TooltipInfo = _G.C_TooltipInfo,
      UnitLevel = _G.UnitLevel,
    }
    local items = {
      [1] = { "Low Cap", 2, 20, 10, 4 }, -- name, quality, item level, required level, class
      [2] = { "High Cap", 2, 50, 45, 4 },
      [3] = { "Plate Helm", 2, 30, 25, 4 },
      [4] = { "Linen Cloth", 1, 5, 0, 7 },
    }
    _G.C_Item = {
      GetItemInfo = function(id)
        local i = items[id]
        if i then
          return i[1], nil, i[2], i[3], i[4], nil, nil, nil, nil, 134400, 1
        end
      end,
      GetItemInfoInstant = function(id)
        local i = items[id]
        if i then
          return id, "", "", "", 134400, i[5], 0
        end
      end,
    }
    local red = { r = 1, g = 0.125, b = 0.125 }
    local white = { r = 1, g = 1, b = 1 }
    tips = {
      [1] = { lines = { { leftText = "Low Cap" }, { leftText = "Leather", leftColor = white } } },
      [3] = { lines = { { leftText = "Plate Helm" }, { leftText = "Head", rightText = "Plate", rightColor = red } } },
    }
    _G.C_TooltipInfo = {
      GetItemByID = function(id)
        return tips[id]
      end,
    }
    _G.UnitLevel = function()
      return 30
    end
    _G.CreateFrame = function()
      return { RegisterEvent = function() end, SetScript = function() end }
    end
    _G.C_Timer = { After = function() end }
    ns = addon.load({ "Core/Init.lua", "Core/Packed.lua", "Core/ItemCache.lua" })
    C = ns.ItemCache
    C.Init({})
  end)

  after_each(function()
    for k, v in pairs(saved) do
      _G[k] = v
    end
  end)

  it("your level must reach the required level, and gear's tooltip must show nothing in red", function()
    assert.is_true(C.Usable(1))
    assert.is_false(C.Usable(2)) -- requires 45
    assert.is_false(C.Usable(3)) -- Plate, in red
    assert.is_true(C.Usable(4)) -- not gear: no tooltip needed
    assert.equals(10, C.Get(1).minLevel)
  end)

  it("isn't known while the tooltip hasn't loaded, then is", function()
    tips[1] = nil
    assert.is_nil(C.Usable(1))
    tips[1] = { lines = { { leftText = "Low Cap" }, { leftText = "Leather" } } }
    assert.is_true(C.Usable(1))
  end)
end)

describe("ItemCache: what it asks the game for", function()
  local ns, C, saved, client, requests, timers, clock

  local function load(text, from, version)
    ns = addon.load({ "Core/Init.lua", "Core/Packed.lua", "Core/ItemCache.lua" })
    C = ns.ItemCache
    C.Init({})
    return C.InitFacts(text, from, "enUS", version or "1")
  end

  before_each(function()
    saved = { C_Item = _G.C_Item, CreateFrame = _G.CreateFrame, C_Timer = _G.C_Timer, GetTime = _G.GetTime }
    client, requests, timers, clock = {}, {}, {}, 0
    _G.C_Item = {
      IsItemDataCachedByID = function(id)
        return client[id] == true
      end,
      GetItemInfo = function(id)
        assert.is_true(client[id], "GetItemInfo asks the server for an item the client doesn't have")
        return "Item " .. id, "|Hitem:" .. id .. "|h[Item]|h", 2, 40, 35, nil, nil, nil, nil, 134400, 125, 2, 7, 1
      end,
      GetItemInfoInstant = function(id)
        return id, "Weapon", "Swords", "", 134400, 2, 7
      end,
      RequestLoadItemDataByID = function(id)
        requests[#requests + 1] = id
      end,
    }
    _G.GetTime = function()
      return clock
    end
    _G.CreateFrame = function()
      return { RegisterEvent = function() end, SetScript = function() end }
    end
    _G.C_Timer = {
      After = function(s, fn)
        timers[#timers + 1] = { at = clock + s, fn = fn }
      end,
    }
    load()
  end)

  after_each(function()
    for _, k in ipairs({ "C_Item", "CreateFrame", "C_Timer", "GetTime" }) do
      _G[k] = saved[k]
    end
  end)

  local function advance(s)
    clock = clock + s
    local due = {}
    for i = #timers, 1, -1 do
      if timers[i].at <= clock then
        table.insert(due, 1, table.remove(timers, i))
      end
    end
    for _, t in ipairs(due) do
      t.fn()
    end
  end

  local function answer(id)
    client[id] = true
    C.OnItemData(id)
  end

  it("knows an item from an earlier session without asking, and drops another language's names", function()
    answer(19260)
    local text = C.PackFacts()
    client = {}
    local from = load(text, { locale = "enUS", version = "1" })
    assert.are.same({ locale = "enUS", version = "1" }, from)
    assert.are.equal("Item 19260", C.Name(19260))
    local e = C.Get(19260)
    assert.are.same({ 2, 40, 35, 1, 125 }, { e.quality, e.level, e.minLevel, e.bind, e.sellPrice })
    advance(1)
    assert.are.same({}, requests)
    load(text, { locale = "deDE", version = "1" })
    assert.is_nil(C.Get(19260).name)
  end)

  it("looks a kept item up again, in the background, after the game was patched", function()
    answer(19260)
    local text = C.PackFacts()
    client = {}
    load(text, { locale = "enUS", version = "1" }, "2")
    assert.are.equal("Item 19260", C.Name(19260)) -- shown meanwhile
    advance(1)
    assert.are.same({ 19260 }, requests)
  end)

  it("asks for what's on screen at once, before a whole market of unknown items", function()
    for id = 1, 7000 do
      C.Get(id)
    end
    advance(1)
    assert.are.equal(C.QUEUE_MAX, #requests)
    assert.is_nil(C.Name(9001))
    assert.are.equal(9001, requests[#requests])
    local n = #requests
    for id = 1, C.QUEUE_MAX do
      answer(id)
    end
    advance(1)
    assert.are.equal(n, #requests) -- the queue waits for the name on screen
    answer(9001)
    advance(1)
    assert.are.equal(n + C.QUEUE_MAX, #requests)
    assert.are.equal("Item 9001", C.Name(9001))
    assert.are.equal(1, C.stats.answered)
    assert.are.equal(1, C.stats.longest)
  end)

  it("an item the game never answers for doesn't hold up the others for good", function()
    C.Name(404)
    C.Get(5)
    advance(1)
    assert.are.same({ 404 }, requests)
    for _ = 1, 20 do
      advance(1)
    end
    assert.are.equal(5, requests[#requests])
    for _ = 1, 40 do
      advance(1)
    end
    assert.are.same({ 404, 5 }, requests)
  end)

  it("tells who shows the name once it arrives, and reads what the game loaded itself without asking", function()
    local heard = {}
    C.OnNamesChanged(function(shown)
      heard[#heard + 1] = shown
    end)
    C.Get(7)
    answer(7) -- loaded by the game (a scan): nobody waited for it
    advance(C.SOON)
    assert.are.same({}, heard)
    advance(C.LATER)
    assert.are.same({ false }, heard)
    assert.are.same({}, requests)
    C.Name(8)
    answer(8)
    advance(C.SOON)
    assert.are.same({ false, true }, heard)
  end)
end)
