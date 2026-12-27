-- Loot scales: every spec has one, fixed, and its Pre-raid BiS to Raid BiS is worth 1000 points.
local load = require("spec.helpers.load")

local function loadData()
  _G.LOLA_Data = {}
  local toc = assert(io.open("LeagueOfLootAllocation_Data/LeagueOfLootAllocation_Data.toc")):read("*a")
  for file in toc:gmatch("\n([%w_\\]+%.lua)") do
    assert(loadfile("LeagueOfLootAllocation_Data/" .. file:gsub("\\", "/")))("LeagueOfLootAllocation_Data", {})
  end
  return _G.LOLA_Data
end

describe("LootScales", function()
  local D = loadData()
  local ns = load({
    "Core/Stats.lua",
    "Core/Raids.lua",
    "Core/Pawn.lua",
    "Core/Scales.lua",
    "Core/LootScales.lua",
    "Generated/LootScales.lua",
    "Core/Items.lua",
    "Core/Procs.lua",
    "Core/Talents.lua",
    "Core/Gear.lua",
    "Core/Usable.lua",
    "Core/Recommend.lua",
  })

  it("has a loot scale for every spec", function()
    for spec in pairs(ns.Scales.SPECS) do
      local scale = ns.LootScales.For(spec, nil, D)
      assert.is_table(scale, "spec " .. spec)
      assert.equals(ns.LootScales.VERSION, scale.loot)
    end
  end)

  it("makes Pre-raid BiS to Raid BiS worth 1000 points (run scripts/generate.sh when this fails)", function()
    local items = {}
    for id, row in pairs(D.items) do
      items[#items + 1] = ns.Items.FromData(id, row)
    end
    table.sort(items, function(a, b)
      return a.id < b.id
    end)
    local bonuses = ns.Gear.Bonuses(D)
    for _, c in ipairs({ { 4 }, { 6, 2 }, { 11, 2 }, { 16 }, { 5, 3, "weave" } }) do
      local spec = c[1]
      local scale = ns.LootScales.For(spec, c[2], D, c[3])
      local opts = {
        class = ns.Scales.SPECS[spec].class,
        level = 60,
        phase = ns.Raids.PHASE,
        bonuses = bonuses,
        isBoP = function()
          return true
        end,
        professions = {},
      }
      local pre = ns.Gear.Score(scale, ns.Recommend.Build(scale, items, "preRaid", opts), bonuses)
      local raid = ns.Gear.Score(scale, ns.Recommend.Build(scale, items, "raid", opts), bonuses)
      assert.near(1000, raid - pre, 1, scale.ref)
    end
  end)

  it("follows the character's talent tree, not what a raid tends to run", function()
    assert.equals("preset:11:combat", ns.LootScales.For(11, 2, D).ref)
    assert.equals("preset:11:subtlety", ns.LootScales.For(11, nil, D).ref)
    assert.equals("preset:6:fire", ns.LootScales.For(6, 2, D).ref)
    assert.equals("preset:18:discipline", ns.LootScales.For(18, 1, D).ref)
    assert.equals("preset:18:holy", ns.LootScales.For(18, 2, D).ref)
    assert.equals("preset:18:holy", ns.LootScales.For(18, nil, D).ref)
    assert.equals("preset:5:melee", ns.LootScales.For(5, 3, D).ref)
    assert.equals("preset:5:weave", ns.LootScales.For(5, 3, D, "weave").ref)
    assert.equals("preset:5:ranged", ns.LootScales.For(5, 3, D, "ranged").ref)
  end)

  it("says what an upgrade adds in damage, for damage specs only", function()
    local arms = ns.LootScales.For(16, 1, D)
    assert.is_true(arms.dps > 50 and arms.dps < 300)
    assert.near(arms.dps / 10, ns.LootScales.Damage(arms, 100), 0.051)
    assert.is_nil(ns.LootScales.Damage(arms, 0))
    assert.is_nil(ns.LootScales.Damage(arms, -20))
    assert.is_nil(ns.LootScales.Damage(ns.LootScales.For(4, nil, D), 100)) -- a healer
    assert.is_nil(ns.LootScales.Damage(ns.LootScales.For(17, nil, D), 100)) -- a tank
  end)

  it("counts a Restoration druid's Bloom: a crit legging is no upgrade over one with more spirit", function()
    local w = ns.LootScales.For(4, nil, D).weights
    assert.near(2.25, w.spirit / w.healing, 0.01)
    assert.near(0.99, w.intellect / w.healing, 0.01)
    local swap = 12 * w.healing + 2 * w.intellect + 28 * w.crit - 19 * w.spirit
    assert.is_true(swap < 0)
  end)

  it("counts a mage's intellect as simulated", function()
    for tree, want in ipairs({ 0.95, 0.76, 0.45 }) do -- Arcane, Fire, Frost
      local w = ns.LootScales.For(6, tree, D).weights
      assert.near(want, w.intellect / w.spellDamage, 0.01)
    end
  end)

  it("leaves the spec's own default scale as it is", function()
    local loot = ns.LootScales.For(4, nil, D)
    local factor = ns.LootScales.SCALES["preset:4"].factor
    assert.near(ns.Scales.Default(4).weights.healing * factor, loot.weights.healing, 1e-9)
    assert.equals(1, ns.Scales.Default(4).weights.healing)
  end)
end)
