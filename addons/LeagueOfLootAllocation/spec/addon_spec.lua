-- The addon as a whole: the TOC's files together, the one slash command, and who may touch the game's roll frames.
local wow = require("spec.grouploot.helpers.wow")

local function tocFiles()
  local files = {}
  for line in io.lines("LeagueOfLootAllocation.toc") do
    local file = line:gsub("\r", ""):gsub("\\", "/")
    if file:match("%.lua$") then
      files[#files + 1] = file
    end
  end
  return files
end

local function read(file)
  local f = assert(io.open(file, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end

describe("LOLA", function()
  local ns, names

  before_each(function()
    wow.install()
    _G.LOLA_Data = nil -- a test that needs it sets it
    names = {}
    local create = _G.CreateFrame
    _G.CreateFrame = function(kind, name, ...)
      if name then
        assert.is_nil(names[name], "two frames named " .. name)
        names[name] = true
      end
      return create(kind, name, ...)
    end
    _G.GetRealmName = _G.GetRealmName or function()
      return "Realm"
    end
    _G.hooksecurefunc = _G.hooksecurefunc or function() end
    ns = {}
    for _, file in ipairs(tocFiles()) do
      assert(loadfile(file))("LeagueOfLootAllocation", ns)
    end
  end)

  it("loads every file its TOC lists, with the roll cards in their own table", function()
    assert.is_table(ns.GroupLoot.Rolls)
    assert.is_table(ns.Window)
    assert.are_not.equal(ns.Rolls, ns.GroupLoot.Rolls) -- raid rolls by /roll, and the roll cards
    assert.are_not.equal(ns.Comm, ns.GroupLoot.Comm)
    assert.are_not.equal(ns.Comm.PREFIX, ns.GroupLoot.Protocol.PREFIX)
    assert.is_true(#ns.Comm.PREFIX <= 16 and #ns.GroupLoot.Protocol.PREFIX <= 16) -- the game's limit
  end)

  it("has one /lola: the cards' commands go to the cards, the rest to the window", function()
    local opened, looted = 0, 0
    ns.Window.Toggle = function()
      opened = opened + 1
    end
    ns.LootWindow.Toggle = function()
      looted = looted + 1
    end
    wow.fire("PLAYER_LOGIN")
    assert.equal("/lola", _G.SLASH_LOLA1)
    _G.SlashCmdList.LOLA("")
    assert.equal(1, opened)
    _G.SlashCmdList.LOLA(" Loot ")
    assert.equal(1, looted)
    _G.SlashCmdList.LOLA("off")
    assert.is_false(ns.GroupLoot.Rolls:Active())
    _G.SlashCmdList.LOLA("on")
    assert.is_true(ns.GroupLoot.Rolls:Active())
    wow.said = {}
    _G.SlashCmdList.LOLA("status")
    assert.truthy(wow.said[1]:find("Roll cards on.", 1, true))
    assert.equal(1, opened)
  end)

  it("keeps the rest of LOLA working when the roll cards fail or never loaded", function()
    local opened, printed, real = 0, {}, _G.print
    ns.Window.Toggle = function()
      opened = opened + 1
    end
    ns.GroupLoot.Command = function()
      error("boom")
    end
    _G.print = function(text)
      printed[#printed + 1] = text
    end
    local ok, err = pcall(_G.SlashCmdList.LOLA, "de")
    _G.print = real
    assert(ok, err)
    assert.truthy(printed[1]:find("boom", 1, true))
    ns.GroupLoot.Command, ns.GroupLoot.Rolls = nil, nil
    _G.SlashCmdList.LOLA("")
    assert.equal(1, opened)
    ns.Launcher.Install()
    assert.is_false(ns.Settings.Get("rollCards"))
    ns.Settings.Set("rollCards", true)
    assert.is_false(ns.Settings.Get("rollCards"))
  end)

  it("offers gear by what your class can wear without LOLA Data", function()
    _G.LOLA_Data = nil
    local plate = false
    _G.C_Item = {
      GetItemInfoInstant = function(id)
        return id, "Armor", "", "INVTYPE_CHEST", 1, 4, plate and 4 or 2
      end,
    }
    ns.State.Character = function()
      return { class = "DRUID", level = 60 }
    end
    assert.is_true(ns.Loot.Usable(1))
    plate = true
    assert.is_false(ns.Loot.Usable(1))
  end)

  it("opens every roll window in one place above the loot window, and takes your own away when you roll", function()
    local W, shown, points, strata = ns.LootWindow, nil, {}, nil
    _G.RandomRoll = function() end
    W.RenderRollFor = function() end
    local create = _G.CreateFrame
    _G.CreateFrame = function(kind, name, ...)
      local f = create(kind, name, ...)
      if name == "LOLARollFor" then
        function f.Show()
          shown = true
        end
        function f.Hide()
          shown = false
        end
        function f.SetPoint(_, ...)
          points[#points + 1] = { ... }
        end
        function f.SetFrameStrata(_, s)
          strata = s
        end
      end
      return f
    end
    W.RollFor({ key = "a", id = 1, closes = 0, from = "Me", own = true })
    assert.same({ "CENTER", 0, 160 }, points[#points])
    assert.equal("DIALOG", strata) -- the loot window's is HIGH
    local placed = #points
    W.rollForHandlers.rollMS()
    assert.is_false(shown)
    W.RollFor({ key = "b", id = 1, closes = 0, from = "Me", own = true })
    W.RollForEnded("a")
    assert.is_true(shown)
    W.RollForEnded("b")
    assert.is_false(shown)
    W.RollFor({ key = "c", id = 1, closes = 0, from = "Wren" })
    W.rollForHandlers.rollMS()
    assert.is_true(shown) -- a raider's says what they did
    assert.equal(placed, #points) -- one dragged elsewhere stays there
  end)

  it("says your own upgrade in the roll window, once the game knows the item", function()
    local W, report, drawn, height = ns.LootWindow, nil, nil, nil
    _G.GetServerTime = function()
      return 1000
    end
    ns.Loot.Usable = function()
      return true
    end
    ns.Loot.Report = function()
      return report
    end
    ns.Loot.ClassOf = function()
      return "MAGE"
    end
    W.rollForFrame = {
      Show = function() end,
      Hide = function() end,
      SetHeight = function(_, h)
        height = h
      end,
    }
    W.rollForRenderer = { Render = function() end }
    local layout = ns.LootUI.RollFor
    ns.LootUI.RollFor = function(f)
      drawn = f
      return layout(f)
    end
    W.RollFor({ key = "a", id = 1, closes = 1020, from = "Wren" })
    assert.is_nil(drawn.upgrade)
    assert.equal(ns.LootUI.RollForHeight(), height)
    report = { d = 74, dp = 7.2, tr = 3 }
    W.RenderRollFor()
    assert.truthy(drawn.upgrade:find("+74", 1, true) and drawn.upgrade:find("~7 dps", 1, true))
    assert.truthy(drawn.upgrade:find("as Frost", 1, true))
    assert.equal(ns.LootUI.RollForHeight(nil, true), height)
  end)

  it("draws the loot window once more when a roll's time is up, and then rests", function()
    local W, open, drawn, tick = ns.LootWindow, {}, 0, nil
    ns.LootRolls.Open = function()
      return open
    end
    ns.Loot.Latest = function() end
    W.HookLinks = function() end
    W.councilFrame = {
      IsShown = function()
        return false
      end,
      Show = function() end,
      SetScript = function(_, _, fn)
        tick = fn
      end,
    }
    W.Toggle()
    W.Refresh = function()
      drawn = drawn + 1
    end
    tick(W.councilFrame, 1.1)
    assert.equal(1, drawn)
    open = nil -- the closing second passes
    tick(W.councilFrame, 1.1)
    assert.equal(2, drawn)
    tick(W.councilFrame, 1.1)
    assert.equal(2, drawn)
    -- a council offer the same way
    _G.GetServerTime = function()
      return 1000
    end
    local offer = { owner = ns.Loot.Me(), closes = GetServerTime() + 60, t = GetServerTime() }
    ns.Loot.Latest = function()
      return offer
    end
    tick(W.councilFrame, 1.1)
    offer.closes = GetServerTime() - 5
    tick(W.councilFrame, 1.1)
    assert.equal(4, drawn)
    tick(W.councilFrame, 1.1)
    assert.equal(4, drawn)
  end)

  it("says who a rolled item is for, and turns the roll of another role red", function()
    local W, LR = ns.LootWindow, ns.LootRolls
    local shown, drawn
    local classes =
      { Kaelith = "MAGE", Velise = "PRIEST", Selka = "ROGUE", Wren = "DRUID", Orwyn = "PRIEST", Finly = "WARRIOR" }
    _G.GetServerTime = function()
      return 1100
    end
    _G.C_Item = { GetItemInfo = function() end }
    _G.LOLA_Data, _G.LOLA_DB = {}, {}
    ns.State.Item = function(id)
      return { id = id, equipLoc = "INVTYPE_CHEST", stats = { healing = 33, spellDamage = 11 } }
    end
    ns.LootScales.For = function() end
    ns.Loot.ClassOf = function(p)
      return classes[p]
    end
    ns.Loot.Raid = function()
      return {}, {}
    end
    local function roll(v)
      return { v = v, max = 100 }
    end
    local db = LR.DB()
    db.mode = "rolls"
    db.rolls = {
      {
        key = "a",
        id = 1,
        t = 1000,
        closes = 1020,
        boss = "B",
        reserved = {},
        rolls = {
          Kaelith = roll(90),
          Velise = roll(80),
          Wren = roll(70),
          Selka = { pass = true },
          Orwyn = { v = 60, max = 99 },
          Finly = { v = 50, max = 99 },
        },
        reports = { Velise = { d = 10, tr = 2, s = 18 }, Orwyn = { d = 0, tr = 3, s = 10 } },
      },
    }
    W.councilFrame = {
      IsShown = function()
        return true
      end,
    }
    W.councilRenderer = { Render = function() end }
    local layout = ns.LootUI.Council
    ns.LootUI.Council = function(c)
      shown, drawn = c.rolls, layout(c)
      assert.same({}, ns.Layout.Validate(drawn))
    end
    W.tab, W.picked = "rolls", "a"
    W.Refresh()
    assert.equal("Healer", shown.role)
    local got = {}
    for i, row in ipairs(shown.rows) do
      got[i] = ("%s %s %s"):format(row.player, row.role, tostring(row.fits))
    end
    assert.same({
      "Kaelith Caster no",
      "Velise Healer yes",
      "Wren Healer? maybe",
      "Orwyn Caster no",
      "Finly Tank/Melee no",
      "Selka Melee no",
    }, got)
    local colors = {}
    local function walk(node)
      if node.id == "r.table" then
        for i, row in ipairs(node.props.rows) do
          colors[i] = row.cells[3].color
        end
      end
      for _, kid in ipairs(node.children or {}) do
        walk(kid)
      end
    end
    walk(drawn)
    assert.same({ "down", "text", "text", "text", "down", "dim" }, colors) -- a shadow priest may roll off spec
  end)

  it("readies the Rolls tab for the next step when a roll's time is up", function()
    local W, LR, now = ns.LootWindow, ns.LootRolls, 1000
    local shown
    _G.GetServerTime = function()
      return now
    end
    _G.C_Item = _G.C_Item or {}
    _G.LOLA_DB = {}
    local roll = { key = "a", id = 1, t = 1000, closes = 1020, rolls = {}, reserved = {}, boss = "B" }
    local db = LR.DB()
    db.rolls = { roll }
    ns.Loot.Held = function()
      return { { key = "b", id = 2, boss = "B" } }
    end
    ns.Loot.Raid = function()
      return { "Kaelith" }
    end
    ns.Loot.ClassOf = function() end
    db.disenchanter = "Kaelith"
    LR.Mode = function()
      return "rolls"
    end
    W.councilFrame = {
      IsShown = function()
        return true
      end,
    }
    W.councilRenderer = { Render = function() end }
    local layout = ns.LootUI.Council
    ns.LootUI.Council = function(c)
      shown = c.rolls
      assert.same({}, ns.Layout.Validate(layout(c)))
    end
    W.tab, W.picked = "rolls", "a"
    W.Refresh()
    assert.equal("0:20", shown.closes)
    assert.is_true(shown.startOff and not shown.closeOff)
    assert.truthy(shown.deOff)
    -- each roller's upgrade beside the roll, as the council sees it
    ns.Loot.ClassOf = function()
      return "MAGE"
    end
    roll.rolls = { Kaelith = { v = 90, max = 100 }, Wren = { v = 12, max = 100 }, Orwyn = { v = 5, max = 99 } }
    ns.Rolls.Report(roll, "Kaelith", { d = 74, dp = 7.2, r = 9, tr = 3, k = 4, of = 5, kg = true })
    ns.Rolls.Report(roll, "Wren", { d = -12, tr = 3 })
    W.Refresh()
    local best, worse, none = shown.rows[1], shown.rows[2], shown.rows[3]
    assert.same({ "+74", "up", "~7 dps", 9, "kill gear" }, {
      best.upgrade,
      best.upgradeColor,
      best.damage,
      best.replaces,
      best.checked,
    })
    assert.truthy(best.spec:find("^Frost") and best.spec:find("4 of 5", 1, true))
    assert.same({ "-12", "dim", "their LOLA" }, { worse.upgrade, worse.upgradeColor, worse.checked })
    assert.is_nil(worse.damage)
    assert.same({ "\226\128\148", "no report" }, { none.upgrade, none.checked })
    roll.rolls = {}
    ns.Loot.ClassOf = function() end
    now = 1021
    W.Refresh()
    assert.is_nil(shown.closes)
    assert.is_true(shown.closeOff and shown.again)
    assert.is_false(shown.startOff) -- Roll again
    assert.falsy(shown.deOff)
    W.picked = "b"
    W.Refresh()
    assert.is_false(shown.again) -- Roll
    assert.is_false(shown.startOff)
    W.picked = nil
    W.Refresh()
    assert.is_true(shown.startOff and shown.deOff)
  end)

  it("lists the raid on the Soft reserves tab: those without one first, a player's own items, the paste box", function()
    local W, LR, shown = ns.LootWindow, ns.LootRolls, nil
    local said = {}
    _G.date = os.date
    _G.C_Item, _G.LOLA_DB, _G.LOLA_Data = _G.C_Item or {}, {}, nil
    _G.IsInGroup = function()
      return true
    end
    _G.C_Timer = {
      After = function(_, fn)
        fn()
      end,
    }
    local raid = { "Wren Alder", "Aldous Fenn" }
    for i = 1, 20 do
      raid[#raid + 1] = ("Raider%02d Example"):format(i)
    end
    ns.Loot.Raid = function()
      return raid
    end
    ns.Loot.ClassOf = function() end
    ns.Loot.Say = function(line)
      said[#said + 1] = line
    end
    LR.Mode = function()
      return "rolls"
    end
    W.councilFrame = {
      IsShown = function()
        return true
      end,
    }
    W.councilRenderer = { Render = function() end }
    local layout = ns.LootUI.Council
    ns.LootUI.Council = function(c)
      shown = c.sr
      assert.same({}, ns.Layout.Validate(layout(c)))
    end
    local on = W.councilHandlers
    W.tab = "sr"
    W.Refresh()
    assert.is_false(shown.has)
    local db = LR.DB()
    db.sr = ns.SoftRes.FromBy(
      { ["Wren Alder"] = { [11] = 1, [12] = 1 }, ["Selka Dunn"] = { [12] = 1 } },
      "abc12",
      "https://softres.it/raid/abc12",
      {}
    )
    db.plus["Wren Alder"] = 2
    W.Refresh()
    assert.are.equal(21, shown.missing)
    assert.are.equal(22, shown.total)
    assert.are.equal(14, #shown.raid)
    assert.are.equal("Aldous Fenn", shown.raid[1].name)
    assert.are.equal(2, #shown.rows)
    on.srRaidScroll({ delta = -10 }) -- to the end: the one who reserved, and who is not here
    assert.are.equal("Selka Dunn", shown.raid[14].name)
    assert.is_truthy(shown.raid[13].section)
    assert.are.equal("Wren Alder", shown.raid[12].name)
    assert.are.equal(2, shown.raid[12].plus)
    assert.are.equal(2, shown.raid[12].n)
    on.srPick("Selka Dunn")
    assert.are.equal(1, #shown.rows)
    assert.is_true(shown.raid[14].picked)
    on.srPick("Aldous Fenn")
    assert.are.equal("Aldous Fenn has not reserved anything.", shown.empty)
    on.srPick("Aldous Fenn")
    assert.are.equal(2, #shown.rows)
    on.srPaste()
    assert.are.equal(9, #shown.raid)
    on.srPaste()
    on.pageSR()
    assert.are.same({ "Reserve here: https://softres.it/raid/abc12" }, said)
    on.remindSR()
    assert.is_truthy(shown.reminded)
  end)

  it("says what is missing on the three tabs that need LOLA Data, and scores nothing without it", function()
    _G.LOLA_Data, ns.GearScoreLive = nil, nil
    for _, tab in ipairs({ "bis", "compare", "scales" }) do
      ns.Window.tab = tab
      local tree = ns.Window.Tree()
      assert.same({}, ns.Layout.Validate(tree))
      assert.equal("nodata", tree.children[3].children[1].id)
      assert.equal("LOLA Data: not installed", tree.children[4].props.right)
    end
    for _, tab in ipairs({ "guide", "settings" }) do
      ns.Window.tab = tab
      assert.are_not.equal("nodata", ns.Window.Tree().children[3].children[1].id)
    end
    assert.is_false(ns.State.Evaluate(1))
    assert.is_false(ns.Bags.IsUpgrade(1))
  end)
end)

describe("Settings", function()
  it("turns the roll cards on and off with the cards' own switch", function()
    local ns = {}
    assert(loadfile("Core/Settings.lua"))("LOLA", ns)
    local on, heard = true, {}
    _G.LOLA_DB = {}
    ns.Settings.OnChange(function(key, value)
      heard[#heard + 1] = key .. "=" .. tostring(value)
    end)
    assert.is_true(ns.Settings.Get("rollCards"))
    ns.Settings.Bind("rollCards", function()
      return on
    end, function(value)
      on = value
    end)
    ns.Settings.Set("rollCards", false)
    assert.is_false(on)
    assert.is_false(ns.Settings.Get("rollCards"))
    assert.same({ "rollCards=false" }, heard)
    assert.is_nil(_G.LOLA_DB.settings and _G.LOLA_DB.settings.rollCards) -- kept in LOLA_DB.groupLoot.off alone
  end)
end)

describe("item names", function()
  it("are rare and epic in the same lighter colours on the cards, in the window and in LOLA's tooltip lines", function()
    local addon = {}
    for _, file in ipairs({ "GroupLoot/Log.lua", "GroupLoot/UI/Tokens.lua", "Core/UI/Tokens.lua", "Core/Lines.lua" }) do
      assert(loadfile(file))("LOLA", addon)
    end
    for q = 0, 5 do
      assert.equal(addon.GroupLoot.Tokens.quality[q], addon.Tokens.color["q" .. q])
    end
    local rest = "|Hitem:1|h[X]|h|r"
    for q, codes in pairs({ [3] = { "|cff0070dd", "|cnIQ3:" }, [4] = { "|cffa335ee", "|cnIQ4:" } }) do
      local want = "|cff" .. addon.Tokens.color["q" .. q]:sub(2) .. rest
      for _, code in ipairs(codes) do
        assert.equal(want, addon.Lines.Link(code .. rest))
      end
    end
    assert.equal("|cff1eff00" .. rest, addon.Lines.Link("|cff1eff00" .. rest))
    assert.equal("item 5", addon.Lines.Link("item 5"))
  end)
end)

describe("the addon's files", function()
  it("leave the game's roll frames to the roll cards", function()
    for _, file in ipairs(tocFiles()) do
      if not file:match("^GroupLoot/") then
        local text = read(file)
        assert.is_nil(text:find("GroupLootContainer", 1, true), file)
        assert.is_nil(text:find("GroupLootFrame", 1, true), file)
      end
    end
  end)
end)
