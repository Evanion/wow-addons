-- The loot master's own roll window (board "RollForOwn"): when it opens, what it says, when it goes; and which items
-- a character can use without LOLA Data.
local ME, WREN = "Me Myself", "Wren Alder"

describe("The loot master's own roll", function()
  local ns, handlers, popup, sent, at, usable, saved, gargul, passes, report, later

  local function set(name, value)
    saved[name] = saved[name] or { _G[name] }
    _G[name] = value
  end

  before_each(function()
    saved, handlers, popup, sent, at, usable, gargul, passes = {}, {}, nil, {}, 1000, true, false, 0
    report, later = nil, {}
    local db = {}
    set("GetServerTime", function()
      return at
    end)
    set("C_Timer", {
      After = function(_, fn)
        later[#later + 1] = fn
      end,
    })
    set("C_Item", { GetItemInfo = function() end })
    set("IsInGroup", function() end)
    set("CreateFrame", function()
      return { SetScript = function() end, RegisterEvent = function() end }
    end)
    ns = require("spec.helpers.load")({ "Core/Loot/SoftRes.lua", "Core/Loot/Rolls.lua" })
    ns.Comm = {
      On = function(kind, fn)
        handlers[kind] = fn
      end,
      Send = function(kind, v, channel, to)
        sent[#sent + 1] = { kind, v, channel, to }
      end,
      Name = function(name)
        return name
      end,
    }
    ns.Loot = {
      Me = function()
        return ME
      end,
      DB = function()
        return db
      end,
      Usable = function()
        return usable
      end,
      Report = function()
        return report
      end,
      Held = function()
        return { { key = "a", id = 11, boss = "Anara" }, { key = "b", id = 12 } }
      end,
      Raid = function()
        return { ME, WREN }
      end,
      Say = function() end,
      Tell = function() end,
      HandOver = function() end,
    }
    ns.Countdown = { Start = function() end, Stop = function() end }
    ns.GargulBridge = {
      Award = function() end,
      Ready = function()
        return not gargul
      end,
      Loaded = function()
        return gargul
      end,
      Start = function() end,
      Stop = function() end,
    }
    ns.LootWindow = {
      Refresh = function() end,
      RollFor = function(r)
        popup = r
      end,
      RollForEnded = function(key)
        if popup and popup.own and (not key or popup.key == key) then
          popup = nil
        end
      end,
    }
    assert(loadfile("Game/Rolls.lua"))("LOLA", ns)
    local pass = ns.Rolls.Pass
    ns.Rolls.Pass = function(...)
      passes = passes + 1
      return pass(...)
    end
  end)

  after_each(function()
    for name, old in pairs(saved) do
      _G[name] = old[1]
    end
  end)

  it("opens with the roll, and again with Roll again", function()
    ns.LootRolls.Start("a")
    assert.same(
      { "a", 11, "Anara", ME, true, false, false },
      { popup.key, popup.id, popup.boss, popup.from, popup.own, popup.reserved, popup.tie }
    )
    assert.equal(1000 + ns.LootRolls.DB().rollTime, popup.closes)
    popup = nil
    ns.LootRolls.Start("a")
    assert.equal("a", popup.key)
  end)

  it("stays shut for an item you cannot use, and ends the roll before it", function()
    ns.LootRolls.Start("a")
    usable = false
    ns.LootRolls.Start("b")
    assert.is_nil(popup)
    assert.equal(2, #sent) -- the raid gets both
  end)

  it("still opens for a raider whatever the item, and says nothing of your own message", function()
    usable = false
    handlers.R({ k = "x", id = 5, s = 20 }, WREN)
    assert.same({ 5, WREN, false }, { popup.id, popup.from, popup.own })
    popup = nil
    handlers.R({ k = "x", id = 5, s = 20 }, ME)
    assert.is_nil(popup)
  end)

  it("says who reserved it, until it is open to all", function()
    ns.LootRolls.DB().sr = ns.SoftRes.FromBy({ [WREN] = { [11] = 1 } }, "x")
    local r = ns.LootRolls.Start("a")
    assert.same({ WREN }, r.reserved)
    assert.is_true(popup.others)
    ns.LootRolls.OpenToAll("a")
    assert.is_false(popup.others)
    ns.LootRolls.Start("a")
    assert.is_false(popup.others)
    assert.is_nil(sent[#sent][2].r)
  end)

  it("rolls for the raider a misspelled reserver is, and tells the loot master once", function()
    local said = {}
    set("print", function(line)
      said[#said + 1] = line
    end)
    set("IsInGroup", function()
      return true
    end)
    local db = ns.LootRolls.DB()
    db.sr = ns.SoftRes.FromBy({ ["Wren Adler"] = { [11] = 1 } }, "x")
    db.sr.mine, db.plus["Wren Adler"] = true, 2
    assert.same({ WREN }, ns.LootRolls.Start("a").reserved)
    ns.LootRolls.Start("a")
    assert.equal(1, #said)
    assert.truthy(said[1]:find('"Wren Adler" are Wren Alder', 1, true))
    assert.same({ [WREN] = 2 }, db.plus)
  end)

  it("names the reservers in the tooltip in a group, and alone while the list is from today", function()
    local group = true
    set("IsInGroup", function()
      return group
    end)
    ns.Loot.ClassOf = function() end
    local db = ns.LootRolls.DB()
    db.sr = ns.SoftRes.FromBy({ [WREN] = { [11] = 1 } }, "x")
    db.sr.at = at
    assert.equal("soft reserved by Wren Alder", ns.LootRolls.TipLine(11))
    assert.is_nil(ns.LootRolls.TipLine(12))
    group = false
    assert.equal("soft reserved by Wren Alder", ns.LootRolls.TipLine(11))
    at = at + 13 * 3600
    assert.is_nil(ns.LootRolls.TipLine(11))
    group = true
    assert.equal("soft reserved by Wren Alder", ns.LootRolls.TipLine(11))
  end)

  it("tells the loot master once, at a raid's first roll, that +1s are off", function()
    local printed, was = {}, _G.print
    _G.print = function(text)
      printed[#printed + 1] = text
    end
    ns.LootRolls.Start("a")
    assert.equal(0, #printed)
    ns.LootRolls.DB().plusOff = true
    at = at + 4 * 3600
    ns.LootRolls.Start("a")
    ns.LootRolls.Start("a")
    _G.print = was
    assert.equal(1, #printed)
    assert.truthy(printed[1]:find("+1s are off", 1, true))
  end)

  it("does not open again at Open to all once you have rolled or passed", function()
    ns.LootRolls.Start("a")
    ns.LootRolls.SendPass("a", ME)
    popup = nil
    ns.LootRolls.OpenToAll("a")
    assert.is_nil(popup)
  end)

  it("opens for a roll-off only when you are one of the tied", function()
    for _, case in ipairs({ { ME, true }, { "Selka Dunn", false } }) do
      local r = ns.LootRolls.Start("a")
      ns.Rolls.Add(r, WREN, 64, 1, 100)
      ns.Rolls.Add(r, case[1], 64, 1, 100)
      at = r.closes + 2
      popup = nil
      ns.LootRolls.RollOffTie("a")
      assert.equal(case[2], popup ~= nil and popup.tie)
      at = at + 100
    end
  end)

  it("takes your pass at once, and whispers a raider's to the loot master", function()
    local r = ns.LootRolls.Start("a")
    ns.LootRolls.SendPass("a", ME)
    assert.is_true(r.rolls[ME].pass)
    assert.equal(1, #sent)
    ns.LootRolls.SendPass("x", WREN)
    assert.same({ "X", { k = "x" }, "WHISPER", WREN }, sent[2])
    handlers.X({ k = "a" }, WREN)
    assert.is_true(r.rolls[WREN].pass)
    assert.equal(2, passes)
  end)

  it("goes at Close now and at the award", function()
    ns.LootRolls.Start("a")
    ns.LootRolls.CloseNow()
    assert.is_nil(popup)
    ns.LootRolls.Start("a")
    ns.LootRolls.Award("a", WREN)
    assert.is_nil(popup)
  end)

  describe("the upgrade beside a roll", function()
    local UP = { d = 62, dp = 5, r = 9, s = "frost", tr = 3, k = 4, of = 5, lv = 3, kg = true }

    it("goes to the loot master from a raider's LOLA, and yours is kept at once", function()
      report = UP
      handlers.R({ k = "x", id = 5, s = 20 }, WREN)
      assert.same({ { "U", { k = "x", r = UP }, "WHISPER", WREN } }, sent)
      local r = ns.LootRolls.Start("a")
      assert.equal(62, r.reports[ME].d)
    end)

    it("goes also when Gargul's window is the one that opens", function()
      report, gargul = UP, true
      handlers.R({ k = "x", id = 5, s = 20, g = true }, WREN)
      assert.is_nil(popup)
      assert.equal("U", sent[1][1])
    end)

    it("waits for the game to load the item, and is not sent for one you cannot use", function()
      handlers.R({ k = "x", id = 5, s = 20 }, WREN)
      assert.same({}, sent)
      report = UP
      later[1]()
      assert.equal(1, #sent)
      sent, usable, later = {}, false, {}
      handlers.R({ k = "x", id = 5, s = 20 }, WREN)
      while #later > 0 do -- it gives up
        table.remove(later, 1)()
      end
      assert.same({}, sent)
    end)

    it("is kept for the raid's players only, and without what LOLA does not know", function()
      local r = ns.LootRolls.Start("a")
      handlers.U({ k = "a", r = { d = 40, dp = "lots", tr = 2, kg = "yes", more = {} } }, WREN)
      assert.same({ d = 40, tr = 2 }, r.reports[WREN])
      handlers.U({ k = "a", r = { d = "40" } }, ME)
      handlers.U({ k = "a", r = UP }, "Selka Dunn")
      handlers.U({ k = "gone", r = UP }, WREN)
      handlers.U("junk", WREN)
      assert.is_nil(r.reports[ME])
      assert.is_nil(r.reports["Selka Dunn"])
    end)

    it("does not change the order of the rolls", function()
      local r = ns.LootRolls.Start("a")
      ns.Rolls.Add(r, WREN, 10, 1, 100)
      ns.Rolls.Add(r, ME, 90, 1, 100)
      ns.Rolls.Report(r, WREN, UP)
      assert.equal(ME, ns.Rolls.Order(r, {})[1].player)
    end)
  end)

  it("is the one window with Gargul on here: LOLA does not open Gargul's then", function()
    gargul = true
    ns.LootRolls.Start("a")
    assert.is_true(popup.own)
    assert.is_nil(sent[1][2].g)
  end)
end)

describe("What a character can use, from the game's item types", function()
  local ns = require("spec.helpers.load")({ "Core/Usable.lua" })
  local function can(class, equipLoc, classID, subclassID)
    local item = ns.Usable.FromGame(equipLoc, classID, subclassID)
    return (ns.Usable.Check(item, { class = class, level = 60 }))
  end

  it("knows armour, weapons, ranged weapons and relics", function()
    assert.is_true(can("DRUID", "INVTYPE_CHEST", 4, 2))
    assert.is_false(can("DRUID", "INVTYPE_CHEST", 4, 4))
    assert.is_true(can("MAGE", "INVTYPE_NECK", 4, 0))
    assert.is_true(can("WARRIOR", "INVTYPE_CLOAK", 4, 1))
    assert.is_false(can("DRUID", "INVTYPE_SHIELD", 4, 6))
    assert.is_true(can("DRUID", "INVTYPE_2HWEAPON", 2, 5))
    assert.is_false(can("ROGUE", "INVTYPE_2HWEAPON", 2, 5))
    assert.is_false(can("PRIEST", "INVTYPE_WEAPON", 2, 7))
    assert.is_true(can("PRIEST", "INVTYPE_RANGEDRIGHT", 2, 19))
    assert.is_false(can("PRIEST", "INVTYPE_RANGED", 2, 2))
    assert.is_true(can("DRUID", "INVTYPE_RELIC", 4, 8))
    assert.is_false(can("SHAMAN", "INVTYPE_RELIC", 4, 8))
  end)
end)
