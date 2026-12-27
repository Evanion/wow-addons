-- An award corrected on the Awards tab: who has it, how it was won, its +1; and an item its winner trades back.
describe("Correcting an award", function()
  local NAMES = { "GetServerTime", "C_Item", "CreateFrame", "InCombatLockdown", "print", "wipe" }
  local saved, ns, LR, db, now, said, opened, raid, a, told, held

  before_each(function()
    saved, now, said, opened, raid = {}, 100000, {}, nil, { "Finly", "Aldous", "Velise" }
    for _, n in ipairs(NAMES) do
      saved[n] = _G[n]
    end
    _G.GetServerTime = function()
      return now
    end
    _G.C_Item = { GetItemInfo = function() end }
    _G.CreateFrame = function()
      return { SetScript = function() end }
    end
    _G.InCombatLockdown = function()
      return false
    end
    _G.print = function() end
    _G.wipe = function(t)
      for k in pairs(t) do
        t[k] = nil
      end
    end
    local store, nothing = {}, function() end
    ns = require("spec.helpers.load")({ "Core/Loot/SoftRes.lua", "Core/Loot/Rolls.lua" })
    ns.Comm = { On = nothing, Send = nothing }
    ns.Countdown = { Stop = nothing }
    told, held = {}, {}
    ns.GargulBridge = {
      Stop = nothing,
      Award = function(award, roll, plus)
        told[#told + 1] = { "award", award.p, award.how, roll.key, plus[award.p] or 0 }
      end,
      Edited = function(award, roll)
        told[#told + 1] = { "edit", award.p, award.how, roll.key }
      end,
      Undone = function(award)
        told[#told + 1] = { "delete", award.p }
      end,
    }
    ns.Loot = {
      DB = function()
        return store
      end,
      Me = function()
        return "Wren"
      end,
      Raid = function()
        return raid
      end,
      Tell = function(text)
        said[#said + 1] = text
      end,
      HandOver = nothing,
      Held = function()
        return held
      end,
    }
    ns.LootWindow = {
      Refresh = nothing,
      RollForEnded = nothing,
      Added = function(key)
        opened = key
      end,
    }
    assert(loadfile("Game/Rolls.lua"))("LOLA", ns)
    LR = ns.LootRolls
    db = LR.DB()
    db.mode = "rolls"
    local r = ns.Rolls.New("k", 7, now - 60, now - 30, {}, "B")
    r.rolls = { Velise = { v = 97, max = 100 }, Dornhelm = { v = 71, max = 100 }, Kaelith = { v = 88, max = 99 } }
    db.rolls = { r }
    LR.Award("k", "Velise")
    a = db.awards[1]
    said = {}
  end)

  after_each(function()
    for _, n in ipairs(NAMES) do
      _G[n] = saved[n]
    end
  end)

  it("moves an item to someone else, by their roll, with the +1", function()
    assert.same({ Velise = 1 }, db.plus)
    LR.SetRecipient(a, "Dornhelm")
    assert.same({ Dornhelm = 1 }, db.plus)
    assert.same({ "Dornhelm", "ms", 71 }, { a.p, a.how, a.v })
    assert.equals("Dornhelm", db.rolls[1].award.p) -- the trade window puts it in for them
    assert.same({ "Corrected: item:7 goes to Dornhelm: MS 71, +1." }, said)
    LR.SetRecipient(a, "Kaelith")
    assert.same({}, db.plus)
    assert.equals("os", a.how)
    LR.SetRecipient(a, "Finly") -- never rolled
    assert.equals("free", a.how)
  end)

  it("keeps an item to disenchant that when the disenchanter was wrong", function()
    LR.SetHow(a, "de")
    assert.same({}, db.plus)
    LR.SetRecipient(a, "Dornhelm") -- who also rolled
    assert.same({ "Dornhelm", "de" }, { a.p, a.how })
    assert.same({}, db.plus)
  end)

  it("switches main and off spec, and the +1 on its own", function()
    LR.SetHow(a, "os")
    assert.same({}, db.plus)
    assert.equals("OS 97", ns.Rolls.How(a))
    LR.TogglePlus(a)
    assert.same({ Velise = 1 }, db.plus)
    LR.SetHow(a, "ms")
    assert.same({ Velise = 1 }, db.plus)
  end)

  it("leaves tonight's +1s alone for an award from before they were cleared", function()
    now = now + 10
    LR.ClearPlus()
    LR.AddPlus("Velise", 1)
    LR.SetRecipient(a, "Dornhelm")
    LR.TakeBack(a)
    assert.same({ Velise = 1 }, db.plus)
  end)

  it("gives more copies of an item from one roll, each with its own award", function()
    held = { { key = "other", id = 8 }, { key = "second", id = 7 } }
    local r = db.rolls[1]
    assert.equals("ms", LR.Order(r)[1].kind)
    LR.Award("k", "Dornhelm")
    held = {}
    LR.Award("k", "Finly", "free")
    LR.Award("k", "Kaelith", "de")
    local keys, who = {}, {}
    for i, roll in ipairs(db.rolls) do
      keys[i], who[i] = roll.key, roll.award.p .. " " .. roll.award.how
    end
    assert.same({ "k", "second", "k+2", "k+3" }, keys) -- the listed copy first
    assert.same({ "Velise ms", "Dornhelm ms", "Finly free", "Kaelith de" }, who)
    assert.equals(4, #db.awards)
    assert.same({ Velise = 1, Dornhelm = 1 }, db.plus)
    assert.same({ "award", "Dornhelm", "ms", "second", 0 }, told[2]) -- a roll log each
    local got, n = LR.Got(db.rolls[2])
    assert.equals(4, n)
    assert.is_true(got.Velise and got.Dornhelm and got.Finly)
    LR.TakeBack(db.awards[2]) -- the second alone
    assert.equals("Velise", db.rolls[1].award.p)
    assert.is_nil(db.rolls[2].award)
    assert.is_nil(r.back)
    assert.same({ Velise = 1 }, db.plus)
    for _, row in ipairs(LR.Order(db.rolls[2])) do
      assert.is_not_nil(row.out) -- each rolled has a copy, or it was taken back
    end
  end)

  it("gives a second reserver theirs as a reserve, then the rest by MS and OS", function()
    local r = ns.Rolls.New("s", 9, now - 60, now - 30, { "Velise", "Kaelith" }, "B")
    r.rolls = {
      Velise = { v = 50, max = 100 },
      Kaelith = { v = 40, max = 100 },
      Dornhelm = { v = 99, max = 100 },
    }
    db.rolls, db.plus = { r }, {}
    LR.Award("s", "Velise")
    LR.Award("s", "Kaelith")
    assert.equals("sr", db.rolls[2].award.how)
    assert.is_false(ns.Rolls.Reserved(r, (LR.Got(r))))
    LR.Award("s", "Dornhelm")
    assert.equals("ms", db.rolls[3].award.how)
    assert.same({ Dornhelm = 1 }, db.plus)
  end)

  it("leaves +1s out while they are off, and keeps the totals", function()
    LR.SetPlusOn(false)
    local r = ns.Rolls.New("p", 9, now - 60, now - 30, {}, "B")
    r.rolls = { Velise = { v = 50, max = 100 }, Dornhelm = { v = 40, max = 100 } }
    db.rolls[2] = r
    assert.equals("Velise", LR.Order(r)[1].player)
    LR.Award("p", "Velise")
    assert.is_nil(db.awards[2].plus)
    assert.same({ Velise = 1 }, db.plus)
    LR.SetPlusOn(true)
    r.award = nil
    assert.equals("Dornhelm", LR.Order(r)[1].player)
  end)

  it(
    "counts this raid's main spec wins when +1s are turned on, and says at its first roll that they are off",
    function()
      local printed = {}
      _G.print = function(text)
        printed[#printed + 1] = text
      end
      local function award(key, player, max)
        local r = ns.Rolls.New(key, 9, now, now, {}, "B")
        r.rolls = { [player] = { v = 50, max = max or 100 } }
        db.rolls[#db.rolls + 1] = r
        LR.Award(key, player)
      end
      LR.SetPlusOn(false)
      award("old", "Aldous") -- another raid
      now = now + 5 * 3600
      award("p", "Dornhelm")
      award("o", "Kaelith", 99) -- off spec
      award("s", "Finly") -- untick by hand stays so
      LR.TogglePlus(db.awards[#db.awards])
      LR.TogglePlus(db.awards[#db.awards])
      award("t", "Finly") -- taken back
      LR.TakeBack(db.awards[#db.awards])
      LR.SetPlusOn(true)
      assert.same({ Velise = 1, Dornhelm = 1 }, db.plus)
      assert.equals(1, #printed)
      assert.truthy(printed[1]:find("count too: Dornhelm$"))
      LR.SetPlusOn(false)
      LR.SetPlusOn(true) -- once only
      assert.same({ Velise = 1, Dornhelm = 1 }, db.plus)
      assert.equals(1, #printed)
    end
  )

  it("tells Gargul of the award, its corrections and its end", function()
    assert.same({ { "award", "Velise", "ms", "k", 0 } }, told) -- the +1s from before it
    LR.TogglePlus(a) -- not in Gargul's history
    LR.SetHow(a, "os")
    LR.SetRecipient(a, "Dornhelm")
    LR.TakeBack(a)
    LR.TakeBack(a)
    assert.same({
      { "edit", "Velise", "os", "k" },
      { "edit", "Dornhelm", "ms", "k" },
      { "delete", "Dornhelm" },
    }, { told[2], told[3], told[4] })
    assert.is_nil(told[5])
  end)

  it("lists those who rolled first, in order, then the raid", function()
    local names = {}
    for i, c in ipairs(LR.Recipients(a)) do
      names[i] = c.p .. (c.roll and (" " .. c.roll) or "")
    end
    -- Velise has it, so the others come first
    assert.same({ "Dornhelm MS 71", "Kaelith OS 88", "Velise MS 97", "Aldous", "Finly" }, names)
  end)

  it("opens the rolls of an item traded back, and gives it to nobody", function()
    assert.is_false(LR.Returned("Dornhelm", 7, true)) -- not theirs
    assert.is_false(LR.Returned("Velise", 8, true))
    assert.is_nil(opened)
    assert.is_true(LR.Returned("Velise", 7, true))
    assert.equals("k", opened)
    assert.is_true(a.undone)
    assert.is_nil(db.rolls[1].award)
    assert.equals("Dornhelm", ns.Rolls.Order(db.rolls[1], db.plus)[1].player)
    assert.same({}, db.plus)
    assert.same({}, said) -- the trade's line said it
  end)

  it("leaves the council's awards to its log", function()
    local c = { p = "Velise", id = 9, how = "council", entry = "e", t = now }
    LR.SetRecipient(c, "Dornhelm")
    LR.SetHow(c, "os")
    assert.same({ "Velise", "council" }, { c.p, c.how })
  end)
end)
