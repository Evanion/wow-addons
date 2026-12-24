local load = require("spec.helpers.load")

local CORE = {
  "Core/Stats.lua",
  "Core/Raids.lua",
  "Core/Pawn.lua",
  "Core/Scales.lua",
  "Core/Items.lua",
  "Core/Procs.lua",
  "Core/Talents.lua",
  "Core/Gear.lua",
  "Core/Usable.lua",
  "Core/Recommend.lua",
  "Core/Specs.lua",
  "Core/Upgrade.lua",
  "Core/Lines.lua",
}

local function item(id, equipLoc, stats, extra)
  local out = { id = id, equipLoc = equipLoc, stats = stats or {} }
  for k, v in pairs(extra or {}) do
    out[k] = v
  end
  return out
end

local function plain(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

describe("Specs", function()
  local ns = load(CORE)

  it("reads a set's spec from its name, before any tree, and a talent group's from its tree", function()
    assert.equals(4, ns.Specs.For("DRUID", nil, "Resto"))
    assert.equals(3, ns.Specs.For("DRUID", nil, "Tank"))
    assert.equals(3, ns.Specs.For("DRUID", 2, "Bear"))
    assert.equals(2, ns.Specs.For("DRUID", nil, "Cat"))
    assert.equals(4, ns.Specs.For("DRUID", 3, "My gear")) -- no word: the assigned tree
    assert.is_nil(ns.Specs.For("DRUID", nil, "Fishing"))
    assert.equals(2, ns.Specs.For("DRUID", nil, "Bear", 2)) -- the player's pick wins
    assert.equals(2, ns.Specs.For("DRUID", 2)) -- a talent group: Feral counts as cat
    assert.equals(11, ns.Specs.For("ROGUE", nil, "Fishing")) -- one spec: every set
  end)
end)

describe("Upgrade", function()
  local ns = load(CORE)
  local healer = { weights = { healing = 1 } }
  local tank = { weights = { stamina = 1 } }
  local resto = {
    name = "Resto",
    spec = 4,
    scale = healer,
    worn = true,
    gear = { [3] = item(1, "INVTYPE_SHOULDER", { healing = 20 }) },
  }
  local bear = {
    name = "Bear",
    spec = 3,
    scale = tank,
    gear = { [3] = item(2, "INVTYPE_SHOULDER", { stamina = 10 }) },
    away = { [3] = true },
  }

  it("compares with every set under its own scale, the best change first", function()
    local tankPiece = item(3, "INVTYPE_SHOULDER", { stamina = 19 })
    local rows = ns.Upgrade.Evaluate(tankPiece, { resto, bear })
    assert.equals("Bear", rows[1].context.name)
    assert.equals(9, rows[1].delta)
    assert.equals(90, rows[1].pct)
    assert.equals(-20, rows[2].delta)
    assert.is_true(ns.Upgrade.IsUpgrade(tankPiece, { resto, bear }))
  end)

  it("leaves out a set that already holds the item, and says nil for an item with no slot", function()
    assert.equals(1, #ns.Upgrade.Evaluate(resto.gear[3], { resto, bear }))
    assert.is_nil(ns.Upgrade.IsUpgrade(item(9, "INVTYPE_BAG"), { resto, bear }))
  end)

  it("writes the tooltip lines: head, each set's change, a bank note", function()
    local tankPiece = item(3, "INVTYPE_SHOULDER", { stamina = 19 })
    local rows = ns.Upgrade.Evaluate(tankPiece, { resto, bear })
    local lines = ns.Lines.Build(tankPiece, rows, {
      linkOf = function(it)
        return "[item " .. it.id .. "]"
      end,
    })
    local text = {}
    for _, line in ipairs(lines) do
      text[#text + 1] = plain(line.left) .. (line.right and (" | " .. line.right) or "")
    end
    assert.same({
      "LOLA · your equipment sets",
      "Set Bear: [item 2] | |A:bags-greenarrow:12:12|a +9.0 (90%)",
      "Its [item 2] is in your bank",
      "Set Resto: [item 1] | -20.0",
    }, text)
  end)

  describe("the set bonuses a swap breaks", function()
    -- set 9: healing with 2 pieces, something else with 3, both with 4
    local rows = { [9] = { [2] = { st = {} }, [3] = { x = true }, [4] = { st = {}, x = true } } }
    local bonuses = { [9] = { [2] = { stats = { healing = 5 } }, [4] = { stats = { healing = 7 } } } }
    local function piece(id, equipLoc)
      return item(id, equipLoc, { healing = 1 }, { setId = 9 })
    end
    local LOCS = { [3] = "INVTYPE_SHOULDER", [5] = "INVTYPE_CHEST", [7] = "INVTYPE_LEGS", [10] = "INVTYPE_HAND" }
    local function wearing(...)
      local gear = {}
      for _, slot in ipairs({ ... }) do
        gear[slot] = piece(slot, LOCS[slot])
      end
      return { name = "", spec = 4, scale = healer, worn = true, gear = gear, bonuses = bonuses }
    end
    local function lines(it, context)
      local out = {}
      for _, line in
        ipairs(ns.Lines.Build(it, ns.Upgrade.Evaluate(it, { context }), {
          linkOf = function()
            return "[x]"
          end,
          setName = function()
            return "Raiment"
          end,
          lost = function(row)
            return ns.Gear.Lost(context, it, row, rows)
          end,
        }))
      do
        out[#out + 1] = plain(line.left) .. (line.right and (" | " .. plain(line.right)) or "")
      end
      return { unpack(out, 3) } -- without the head and the score
    end
    local gloves = item(50, "INVTYPE_HAND", { healing = 20 })

    it("says a bonus is not scored, and names no bonus that stays", function()
      local up = plain(ns.Lines.UP_MARK)
      assert.same(
        { "Wearing: [x] | " .. up .. " +19.0 (1900%)", "Loses 3-piece Raiment | not scored" },
        lines(gloves, wearing(3, 7, 10))
      )
    end)

    it("says how much of the change is the bonus, or that part of it is not scored", function()
      local up = plain(ns.Lines.UP_MARK)
      assert.same(
        { "Wearing: [x] | " .. up .. " +14.0 (1400%)", "of which 2-piece Raiment | -5.0" },
        lines(gloves, wearing(3, 10))
      )
      assert.same(
        { "Wearing: [x] | " .. up .. " +12.0 (1200%)", "Loses 4-piece Raiment | partly scored" },
        lines(gloves, wearing(3, 5, 7, 10))
      )
    end)

    it("says nothing when no bonus goes", function()
      assert.equal(1, #lines(item(51, "INVTYPE_HEAD", { healing = 20 }), wearing(3, 7, 10))) -- an empty slot
      local other = lines(piece(52, "INVTYPE_HAND"), wearing(3, 7, 10)) -- the same set
      assert.same({ "Wearing: [x] | =", "Raiment, 3 with it" }, other)
    end)

    it("scores a bonus's effect for the builds it was measured for only", function()
      local measured = { [9] = { [2] = { x = true, dps = { ["10"] = 3 } } } }
      local context = wearing(3, 10)
      local row = ns.Upgrade.Evaluate(gloves, { context })[1]
      assert.is_true(ns.Gear.Lost(context, gloves, row, measured)[1].unscored)
      context.scale = { weights = { healing = 1 }, specId = 10 }
      assert.is_nil(ns.Gear.Lost(context, gloves, row, measured)[1].unscored)
    end)
  end)

  describe("what an item needs", function()
    local bonuses = { [9] = { [2] = { stats = { healing = 4 } }, [3] = { stats = { healing = 30 } } } }
    local context = {
      name = "Resto",
      spec = 4,
      scale = healer,
      bonuses = bonuses,
      gear = {
        [3] = item(1, "INVTYPE_SHOULDER", { healing = 20 }),
        [7] = item(2, "INVTYPE_LEGS", { healing = 20 }),
        [10] = item(3, "INVTYPE_HAND", { healing = 20 }),
      },
    }
    local gloves = item(11, "INVTYPE_HAND", { healing = 12 }, { setId = 9 })
    local legs = item(12, "INVTYPE_LEGS", { healing = 15 }, { setId = 9 })
    local shoulder = item(13, "INVTYPE_SHOULDER", { healing = 16 }, { setId = 9 })
    local pieces = { gloves, legs, shoulder }
    local function needs(it, gear, with)
      local ctx = setmetatable({ gear = gear or context.gear, bonuses = with }, { __index = context })
      return ns.Upgrade.Needs(it, ns.Upgrade.Evaluate(it, { ctx })[1], pieces)
    end

    it("names the pieces that make it worth it, and what it then adds", function()
      -- all three: 12 + 15 + 16 + the bonuses, 34, against the 60 worn; two pieces are not worth it
      assert.same({ pieces = 3, more = 2, delta = 17 }, needs(gloves))
    end)

    it("does not credit it with what the other pieces add on their own", function()
      local poor =
        { [3] = item(1, "INVTYPE_SHOULDER", { healing = 1 }), [7] = context.gear[7], [10] = context.gear[10] }
      -- worn 41; shoulder and legs without the gloves: 16 + 15 + 20 + 4 = 55; with them 77
      assert.same({ pieces = 3, more = 2, delta = 22 }, needs(gloves, poor))
    end)

    it("names the count it gains most with, and never two of a limited item", function()
      local two = { [9] = { [2] = { stats = { healing = 25 } }, [3] = { stats = { healing = 30 } } } }
      assert.equals(3, needs(gloves, nil, two).pieces) -- two pieces pay already
      local only = { gloves, legs, item(13, "INVTYPE_SHOULDER", { healing = 16 }, { setId = 9, limit = { 7, 1 } }) }
      legs.limit, pieces = { 7, 1 }, only
      assert.equals(2, needs(gloves, nil, two).pieces)
      legs.limit, pieces = nil, { gloves, legs, shoulder }
    end)

    it("says nothing when the bonus does not make up for the pieces, or there are too few", function()
      assert.is_nil(needs(gloves, nil, { [9] = { [3] = { stats = { healing = 16 } } } }))
      assert.is_nil(needs(gloves, nil, { [9] = { [4] = { stats = { healing = 99 } } } }))
    end)

    it("says when the bonus it completes is what makes it an upgrade", function()
      local two = { [3] = shoulder, [7] = legs, [10] = context.gear[10] }
      assert.same({ because = 3 }, needs(gloves, two))
      local good = item(14, "INVTYPE_HAND", { healing = 25 }, { setId = 9 })
      assert.is_nil(needs(good, two)) -- an upgrade anyway
    end)

    it("names Weaponmaster for a warrior without it, not for one who has it", function()
      local arms = ns.Scales.Default("16:arms")
      arms.specId = 16
      local mace = item(21, "INVTYPE_2HWEAPON", { strength = 40 }, { weaponType = 4, dps = 70, speed = 3.5 })
      local sword = item(22, "INVTYPE_2HWEAPON", { strength = 30 }, { weaponType = 9, dps = 70, speed = 3.5 })
      local warrior = { name = "Raid", spec = 16, scale = arms, gear = { [16] = mace } }
      local got = ns.Upgrade.Needs(sword, ns.Upgrade.Evaluate(sword, { warrior })[1], {})
      assert.equals("Weaponmaster", got.talent)
      assert.is_true(got.delta > 0)
      warrior.scale = ns.Talents.Apply(arms, { [1290261] = 1 })
      assert.is_nil(ns.Upgrade.Needs(sword, ns.Upgrade.Evaluate(sword, { warrior })[1], {}))
    end)

    it("writes it under the change in the tooltip", function()
      local function last(answer)
        local lines = ns.Lines.Build(gloves, ns.Upgrade.Evaluate(gloves, { context }), {
          linkOf = function()
            return "[x]"
          end,
          needs = function()
            return answer
          end,
        })
        local line = lines[#lines]
        return line.left, line.right
      end
      local left, right = last({ pieces = 3, more = 2, delta = 17 })
      assert.equals("Needs 3 pieces: 2 more", left)
      assert.equals("then |A:bags-greenarrow:12:12|a +17.0", right)
      assert.equals("Needs the Weaponmaster talent", (last({ talent = "Weaponmaster", delta = 5 })))
      assert.equals("Its 3-piece bonus makes it an upgrade", (last({ because = 3 })))
    end)
  end)

  it("shows one scale's score, and an empty off hand for a one-hander against a staff", function()
    local staff = item(1, "INVTYPE_2HWEAPON", { healing = 40 })
    local context = { name = "", spec = 4, scale = healer, worn = true, gear = { [16] = staff } }
    local dirk = item(2, "INVTYPE_WEAPON", { healing = 17 }, { effects = { { on = "proc", chance = 0.05 } } })
    local lines = ns.Lines.Build(dirk, ns.Upgrade.Evaluate(dirk, { context }), {
      linkOf = function(it)
        return "[item " .. it.id .. "]"
      end,
    })
    local text = {}
    for _, line in ipairs(lines) do
      text[#text + 1] = plain(line.left) .. (line.right and (" | " .. line.right) or "")
    end
    assert.same({
      "LOLA · Restoration",
      "Score | 17.0",
      "Wearing: [item 1] | -23.0",
      "With an empty off hand",
      "Its effect is not scored",
    }, text)
  end)

  it("puts an off hand against a two-hander with the best main hand owned, or says it needs one", function()
    local staff = item(1, "INVTYPE_2HWEAPON", { healing = 40 })
    local rose = item(2, "INVTYPE_HOLDABLE", { healing = 22 })
    local mace = item(3, "INVTYPE_WEAPON", { healing = 30 })
    local wand = item(4, "INVTYPE_WEAPONMAINHAND", { healing = 10 })
    local function show(mains)
      local context = { name = "Resto", spec = 4, scale = healer, gear = { [16] = staff }, mains = mains }
      local lines = ns.Lines.Build(rose, ns.Upgrade.Evaluate(rose, { context }), {
        linkOf = function(it)
          return "[item " .. it.id .. "]"
        end,
      })
      local text = {}
      for _, line in ipairs(lines) do
        text[#text + 1] = plain(line.left) .. (line.right and (" | " .. line.right) or "")
      end
      return text
    end
    assert.same({
      "LOLA · Restoration",
      "Score | 22.0",
      "Set Resto: [item 1] | " .. plain(ns.Lines.UP_MARK) .. " +12.0 (30%)",
      "With your [item 3] in the main hand",
    }, show({ wand, mace }))
    assert.same({
      "LOLA · Restoration",
      "Score | 22.0",
      "Set Resto: [item 1] | needs a main hand",
    }, show({}))
  end)

  it("says why a weapon the build does not fight with is no upgrade", function()
    local dagger = item(1, "INVTYPE_WEAPON", { agility = 10 }, { weaponType = 2 })
    local sword = item(2, "INVTYPE_WEAPON", { agility = 50 }, { weaponType = 9 })
    local rogue = {
      name = "Raid",
      spec = 11,
      scale = { weights = { agility = 1 } },
      gear = { [16] = dagger },
      canDualWield = true,
    }
    assert.is_true(ns.Upgrade.IsUpgrade(sword, { rogue }))
    rogue.weapons = "daggers"
    assert.is_false(ns.Upgrade.IsUpgrade(sword, { rogue }))
    local lines = ns.Lines.Build(sword, ns.Upgrade.Evaluate(sword, { rogue }), {
      linkOf = function()
        return "[item]"
      end,
    })
    assert.equals("Mutilate needs daggers", plain(lines[3].right))
  end)

  it("still compares two-handers while one is worn, though the talents are for two weapons", function()
    local worn = item(1, "INVTYPE_2HWEAPON", { strength = 10 }, { weaponType = 1 })
    local better = item(2, "INVTYPE_2HWEAPON", { strength = 20 }, { weaponType = 1 })
    local axe = item(3, "INVTYPE_WEAPON", { strength = 5 }, { weaponType = 1 })
    local ctx =
      { name = "", spec = 16, scale = { weights = { strength = 1 } }, weapons = "pair", gear = { [16] = worn } }
    assert.is_true(ns.Upgrade.IsUpgrade(better, { ctx }))
    ctx.gear = { [16] = axe }
    assert.is_false(ns.Upgrade.IsUpgrade(better, { ctx }))
  end)
end)
