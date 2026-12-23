-- An award corrected on the Awards tab: who has it, how it was won, its +1; and an item its winner trades back.
describe("Correcting an award", function()
  local NAMES = { "GetServerTime", "C_Item", "CreateFrame", "InCombatLockdown", "print", "wipe" }
  local saved, ns, LR, db, now, said, opened, raid, a, told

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
    told = {}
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
    -- Velise has the +1 now, so Dornhelm comes before them
    assert.same({ "Dornhelm MS 71", "Velise MS 97", "Kaelith OS 88", "Aldous", "Finly" }, names)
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
