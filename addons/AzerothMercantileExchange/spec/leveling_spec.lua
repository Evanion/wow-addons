-- Leveling guides and disenchant values, on a small made-up profession (prices in copper).
local addon = require("spec.helpers.addon")

describe("Leveling", function()
  local ns
  local CLOTH, BAND, KIT = 1, 2, 3
  local market

  before_each(function()
    ns = addon.load({ "Core/Init.lua", "Core/Crafting.lua", "Core/Leveling.lua", "Core/Disenchant.lua" })
    market = { [CLOTH] = { market = 100, avg30 = 100, sellRate = 1000 } }
  end)

  local function craft(over)
    local env = {
      market = function(id)
        return market[id]
      end,
      cut = 0.05,
    }
    for k, v in pairs(over or {}) do
      env[k] = v
    end
    return ns.Crafting.New(env)
  end

  -- a bandage (1 cloth, yellow 30, grey 60) known from the start; a heavy one (2 cloth) trained at 40
  local function recipes()
    return {
      {
        recipe = { id = 10, product = BAND, made = 1, reagents = { { CLOTH, 1 } } },
        yellow = 30,
        grey = 60,
        known = true,
      },
      {
        recipe = { id = 11, product = KIT, made = 1, reagents = { { CLOTH, 2 } } },
        yellow = 50,
        grey = 80,
        learnAt = 40,
      },
    }
  end

  it("uses the community skill-up chance: sure below yellow, falling to nothing at grey", function()
    local C = ns.Leveling.Chance
    assert.are.equal(1, C(10, 30, 60))
    assert.are.equal(1, C(30, 30, 60))
    assert.are.equal(0.5, C(45, 30, 60))
    assert.are.equal(0, C(60, 30, 60))
  end)

  it("switches recipes where the next one gets cheaper per skill point", function()
    local plan =
      ns.Leveling.Plan({ craft = craft(), recipes = recipes(), from = 1, to = 70, cap = 75, goal = "cheapest" })
    assert.is_true(plan.complete)
    assert.are.equal(2, #plan.steps)
    local a, b = plan.steps[1], plan.steps[2]
    assert.are.equal(10, a.entry.recipe.id)
    assert.are.same({ 1, 46 }, { a.from, a.to }) -- at 46 the bandage needs 2.14 crafts a point: 214 > 200
    assert.are.equal(11, b.entry.recipe.id)
    assert.are.same({ 46, 70 }, { b.from, b.to })
    assert.are.equal(100 * a.crafts + 200 * b.crafts, plan.cost)
    assert.are.equal(-plan.cost, plan.net) -- nothing to sell here
  end)

  it("adds a training step when the skill reaches its cap", function()
    local plan = ns.Leveling.Plan({ craft = craft(), recipes = recipes(), from = 70, to = 78, cap = 75 })
    local train
    for _, s in ipairs(plan.steps) do
      train = train or (s.train and s)
    end
    assert.are.equal("Journeyman", train.train)
    assert.are.equal(75, train.from)
  end)

  it("keeps an earlier step's results for a later step that needs them, and sells the rest the market takes", function()
    market[BAND] = { market = 150, avg30 = 150, sellRate = 2 } -- bandages sell, slowly
    local list = recipes()
    list[2].recipe.reagents = { { BAND, 1 } } -- the kit is made from a bandage
    local plan = ns.Leveling.Plan({ craft = craft(), recipes = list, from = 1, to = 70, cap = 75, goal = "recovery" })
    local a, b = plan.steps[1], plan.steps[2]
    assert.are.equal(11, b.entry.recipe.id)
    assert.is_true(a.results.keep > 0)
    assert.are.equal(math.min(a.crafts, b.crafts), a.results.keep)
    assert.is_true(a.results.sell <= 2 * ns.Leveling.HORIZON) -- 2 a day, 3 days
    assert.is_true(b.cost < 150 * b.crafts) -- the kept bandages were already paid for
  end)

  -- a bolt (2 cloth, yellow 25, grey 50) known from the start, and a robe of 3 bolts
  local BOLT, ROBE = 4, 5
  local function tailoring()
    return {
      {
        recipe = { id = 20, product = BOLT, made = 1, reagents = { { CLOTH, 2 } } },
        yellow = 25,
        grey = 50,
        known = true,
      },
      {
        recipe = { id = 21, product = ROBE, made = 1, reagents = { { BOLT, 3 } } },
        yellow = 45,
        grey = 70,
        known = true,
      },
    }
  end
  local function tailor(boltPrice, from, goal)
    market[BOLT] = { market = boltPrice, avg30 = boltPrice, sellRate = 0 }
    market[ROBE] = { market = 1000, avg30 = 1000, sellRate = 1000 }
    local list = tailoring()
    local c = craft({
      producers = function(id)
        return id == BOLT and { list[1].recipe } or nil
      end,
    })
    return ns.Leveling.Plan({ craft = c, recipes = list, from = from, to = 60, cap = 75, goal = goal })
  end

  it("makes the bolts its robes need first, and counts the skill they give", function()
    local plan = tailor(300, 10, "recovery") -- 200 in cloth
    local bolts, robes = plan.steps[1], plan.steps[2]
    assert.are.equal(2, #plan.steps)
    assert.are.equal(20, bolts.entry.recipe.id)
    assert.are.equal(10, bolts.from)
    assert.is_true(bolts.to > 30)
    assert.are.equal(bolts.to, robes.from)
    assert.is_true(math.abs(bolts.crafts - 3 * robes.crafts) <= 3)
    assert.is_true(robes.cost <= 3 * 200) -- its bolts are paid for in their own step
    assert.is_true(plan.complete)
  end)

  it("still makes the bolts when they give no skill any more", function()
    local plan = tailor(300, 52, "recovery")
    local bolts, robes = plan.steps[1], plan.steps[2]
    assert.are.same({ 52, 52 }, { bolts.from, bolts.to })
    assert.are.equal(3 * robes.crafts, bolts.crafts)
    assert.are.equal(3 * robes.crafts, bolts.results.keep)
    assert.are.equal(0, robes.cost)
  end)

  it("buys the bolts when that is cheaper, or for the fewest crafts", function()
    for _, plan in ipairs({ tailor(50, 52, "recovery"), tailor(300, 52, "fewest") }) do
      assert.are.equal(1, #plan.steps)
      assert.are.equal(21, plan.steps[1].entry.recipe.id)
    end
  end)

  it("stops where no recipe can be used", function()
    local list = recipes()
    list[1].known, list[1].learnAt = false, 10
    local plan = ns.Leveling.Plan({ craft = craft(), recipes = list, from = 1, to = 70, cap = 75 })
    assert.are.equal(1, plan.stuck)
    assert.is_false(plan.complete)
  end)

  it("charges a recipe item's price when the path learns it", function()
    local list = recipes()
    list[2].itemPrice = 500
    local plan = ns.Leveling.Plan({ craft = craft(), recipes = list, from = 1, to = 70, cap = 75, goal = "cheapest" })
    local b = plan.steps[#plan.steps]
    assert.are.equal(500, b.learn)
  end)
end)

describe("Disenchant", function()
  local D

  before_each(function()
    D = addon.load({ "Core/Init.lua", "Core/Disenchant.lua" }).Disenchant
  end)

  it("expects mostly dust from green armor and mostly essence from green weapons", function()
    local armor = D.Expected(18, 2, 4) -- item level 18: Strange Dust 2-3, Greater Magic Essence 1-2, a shard
    assert.are.same({ { 10940, 0.75 * 2.5 }, { 10939, 0.20 * 1.5 }, { 10978, 0.05 } }, armor)
    local weapon = D.Expected(18, 2, 2)
    assert.are.equal(0.20 * 2.5, weapon[1][2])
    assert.are.equal(0.75 * 1.5, weapon[2][2])
  end)

  it("lists what a disenchant can give, each with its chance and count range", function()
    assert.are.same(
      { { 10940, 0.75, 2, 3 }, { 10939, 0.20, 1, 2 }, { 10978, 0.05, 1, 1 } },
      D.Outcomes(18, 2, 4) -- green armor, item level 18
    )
    assert.are.same({ { 20725, 1, 1, 2 } }, D.Outcomes(65, 4, 2)) -- an epic weapon: 1-2 Nexus Crystals
    assert.is_nil(D.Outcomes(30, 1, 4))
  end)

  it("gives a shard for blues and Nexus Crystals for high epics, nothing for the rest", function()
    assert.are.same({ { 11084, 1 } }, D.Expected(30, 3, 4)) -- Large Glimmering Shard
    assert.are.same({ { 20725, 1 } }, D.Expected(58, 4, 2)) -- Nexus Crystal
    assert.is_nil(D.Expected(30, 2, 0)) -- a potion
    assert.is_nil(D.Expected(30, 1, 4)) -- white gear
  end)

  it("values a disenchant at its materials' prices", function()
    local price = function(id)
      return ({ [10940] = 100, [10939] = 1000, [10978] = 2000 })[id]
    end
    assert.are.equal(0.75 * 2.5 * 100 + 0.2 * 1.5 * 1000 + 0.05 * 2000, D.Value(18, 2, 4, price))
    assert.is_nil(D.Value(18, 2, 4, function()
      return nil
    end))
  end)
end)

describe("Leveling limits", function()
  local ns
  before_each(function()
    ns = require("spec.helpers.addon").load({ "Core/Init.lua", "Core/Crafting.lua", "Core/Leveling.lua" })
  end)
  local function craft()
    return ns.Crafting.New({
      market = function(id)
        return id == 1 and { market = 100, avg30 = 100 } or nil
      end,
      cut = 0,
    })
  end

  it("never plans a path on a recipe with a cooldown", function()
    local list = {
      {
        recipe = { id = 1, product = 5, reagents = { { 1, 1 } }, cooldown = 86400 },
        yellow = 30,
        grey = 60,
        known = true,
      },
    }
    local plan = ns.Leveling.Plan({ craft = craft(), recipes = list, from = 1, to = 10, cap = 75 })
    assert.are.equal(1, plan.stuck)
  end)

  it("charges a recipe item once, however many steps use the recipe", function()
    local list = {
      {
        recipe = { id = 1, product = 5, reagents = { { 1, 1 } } },
        yellow = 30,
        grey = 60,
        learnAt = 1,
        itemPrice = 500,
      },
      { recipe = { id = 2, product = 6, reagents = { { 1, 2 } } }, yellow = 20, grey = 25, known = true },
    }
    local plan = ns.Leveling.Plan({ craft = craft(), recipes = list, from = 1, to = 40, cap = 75, goal = "cheapest" })
    local charged = 0
    for _, st in ipairs(plan.steps) do
      charged = charged + (st.learn or 0)
    end
    assert.are.equal(500, charged)
  end)
end)

describe("Leveling.Candidates", function()
  local ns
  before_each(function()
    ns = require("spec.helpers.addon").load({
      "Core/Init.lua",
      "Core/Professions.lua",
      "Core/CraftingData.lua",
      "Core/Recipes.lua",
      "Core/Leveling.lua",
    })
    _G.AME_DB = {}
    ns.CraftingData:Use({
      recipes = {
        [1] = { 197, 10, 1, 60, 80, 2589, 1 }, -- known
        [2] = { 197, 11, 1, 60, 80, 2589, 1 }, -- a recipe item teaches it, listed today
        [3] = { 197, 12, 1, 100, 120, 2589, 1 }, -- a trainer's
        [4] = { 197, 13, 1, 20, 30, 2589, 1 }, -- grey already
        [5] = { 197, 14, 1, 60, 80, 2589, 1 }, -- its recipe item isn't listed
      },
      items = { [900] = { 197, 50, 2 }, [901] = { 197, 75, 5 } },
    })
  end)
  after_each(function()
    _G.AME_DB = nil
  end)

  it("lists known recipes, ones a listed recipe item teaches and trainer ones, never grey ones", function()
    local items = { [900] = { min = 700, qty = 1, day = 10 } }
    local out = ns.Leveling.Candidates(197, { skill = 40, learned = { [1] = true } }, items, 10)
    local by = {}
    for _, c in ipairs(out) do
      by[c.recipe.id] = c
    end
    assert.is_true(by[1].known)
    assert.are.equal(700, by[2].itemPrice)
    assert.are.equal(50, by[2].learnAt)
    assert.are.equal(900, by[2].recipeItem)
    assert.are.equal(80, by[3].learnAt) -- about 20 before it turns yellow
    assert.is_true(by[3].estimated)
    assert.is_nil(by[4])
    assert.is_nil(by[5])
  end)

  it("keeps a known grey recipe that makes a part of another", function()
    ns.CraftingData.data.recipes[6] = { 197, 2589, 1, 20, 30, 2590, 2 } -- the others' cloth
    local learned = { [1] = true, [4] = true, [6] = true }
    local by = {}
    for _, c in ipairs(ns.Leveling.Candidates(197, { skill = 40, learned = learned }, {}, 10)) do
      by[c.recipe.id] = c
    end
    assert.is_true(by[6].known)
    assert.is_nil(by[4]) -- grey, and nothing uses it
  end)
end)
