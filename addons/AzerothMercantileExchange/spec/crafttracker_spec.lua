-- The materials tracker (Core/UI/CraftTracker.lua): what it counts from the craft queue's plan, when a craft is
-- ready, its tree, and the one chat line once everything is there.
local wow = require("spec.helpers.wow")
local addon = require("spec.helpers.addon")

describe("the materials tracker", function()
  local env, ns, T

  local GAUNTLET, BAR, ORE, CLOTH, VIAL, COIF = 7919, 3860, 3858, 4338, 3371, 7931
  local recipes = {
    [100] = { id = 100, product = GAUNTLET, made = 1, reagents = { { BAR, 6 }, { CLOTH, 4 } } },
    [200] = { id = 200, product = BAR, made = 1, reagents = { { ORE, 1 } } },
    [300] = { id = 300, product = COIF, made = 1, reagents = { { VIAL, 1 } } },
  }
  local held

  before_each(function()
    env = wow.install()
    ns = addon.load({
      "Core/Init.lua",
      "Core/Settings.lua",
      "Core/ItemCache.lua",
      "Core/CraftQueue.lua",
      "Libs/EvanionUI/Themes.lua",
      "Core/UI/Tokens.lua",
      "Libs/EvanionUI/Kit.lua",
      "Libs/EvanionUI/Skin.lua",
      "Core/UI/Kit.lua",
      "Core/UI/Layout.lua",
      "Core/UI/Widgets.lua",
      "Core/UI/DataTable.lua",
      "Core/UI/Parts/Primitives.lua",
      "Core/UI/Parts/Chrome.lua",
      "Core/UI/Parts/Table.lua",
      "Core/UI/Parts/Composites.lua",
      "Core/UI/CraftTracker.lua",
    })
    _G.AME_DB = { settings = {} }
    T = ns.CraftTracker
    held = {}
  end)

  after_each(function()
    env:restore()
  end)

  local function me(bags, bank)
    return { chars = { { name = "Me", me = true, bags = bags, bank = bank or 0 } } }
  end

  local function plan(items)
    return ns.CraftQueue.Plan({ items = items }, {
      me = "M:Me",
      recipe = function(id)
        return recipes[id]
      end,
      producers = function(item)
        return item == BAR and { { recipe = 200, crafters = { "M:Me" } } }
          or item == GAUNTLET and { { recipe = 100, crafters = { "M:Me" } } }
          or item == COIF and { { recipe = 300, crafters = { "M:Alt" } } }
          or {}
      end,
      held = function(item)
        return held[item] or { chars = {} }
      end,
      vendorBuy = function(item)
        return item == VIAL and 4 or nil
      end,
    })
  end

  local function build(items)
    return T.Build(plan(items), {
      recipe = function(id)
        return recipes[id]
      end,
      have = function(item)
        local c = held[item] and held[item].chars[1]
        return c and c.bags + c.bank or 0
      end,
    })
  end

  local function row(state, item)
    for _, r in ipairs(state.rows) do
      if r.item == item then
        return r
      end
    end
  end

  it("counts what the queue still needs, missing first, through the parts it makes", function()
    held = { [CLOTH] = me(20), [ORE] = me(1, 2) }
    local s = build({ { recipe = 100, count = 1 }, { recipe = 300, count = 2 } })
    -- six bars are made from ore: the ore is on the list, the bars are not
    assert.is_nil(row(s, BAR))
    local ore = row(s, ORE)
    assert.same({ 3, 6, "2 in the bank", false }, { ore.have, ore.need, ore.where, ore.ready })
    local vial = row(s, VIAL)
    assert.same({ 0, 2, "vendor", false }, { vial.have, vial.need, vial.where, vial.ready })
    local cloth = row(s, CLOTH)
    assert.same({ 20, 4, true }, { cloth.have, cloth.need, cloth.ready }) -- all you have, not only what it takes
    assert.equals(CLOTH, s.rows[#s.rows].item)
    assert.same({ 1, false }, { s.done, s.ready })
    -- the part (smelting) is not a line of its own; the coif is another character's
    assert.equals(2, #s.crafts)
    assert.same({ GAUNTLET, 1, false }, { s.crafts[1].item, s.crafts[1].count, s.crafts[1].ready })
    assert.equals("Alt", s.crafts[2].who)
  end)

  it("a part you carry some of asks for the rest of it in ore", function()
    held = { [BAR] = me(2), [CLOTH] = me(4) }
    local s = build({ { recipe = 100, count = 1 } })
    assert.same({ 2, 2, true }, { row(s, BAR).have, row(s, BAR).need, row(s, BAR).ready })
    assert.same({ 0, 4, false }, { row(s, ORE).have, row(s, ORE).need, row(s, ORE).ready })
    assert.is_false(s.crafts[1].ready) -- the ore for its bars is missing
    held[ORE] = me(4)
    s = build({ { recipe = 100, count = 1 } })
    assert.is_true(s.crafts[1].ready)
    assert.is_true(s.ready)
  end)

  it("draws a valid tree, also for a long queue, as tall as its lines", function()
    held = { [CLOTH] = me(20) }
    local s = build({ { recipe = 100, count = 1 }, { recipe = 300, count = 2 } })
    local function sum(tree)
      local h = 18
      for i, kid in ipairs(tree.children) do
        h = h + kid.meta.h + (i > 1 and 4 or 0)
      end
      return h
    end
    assert.same({}, ns.Layout.Validate(T.Tree(s)))
    assert.equals(sum(T.Tree(s)), T.Height(s))
    for i = 1, 20 do
      s.rows[#s.rows + 1] = { item = 1000 + i, have = 0, need = 1 }
      s.crafts[#s.crafts + 1] = { item = 2000 + i, count = 1 }
    end
    local tree = T.Tree(s)
    assert.same({}, ns.Layout.Validate(tree))
    assert.equals(sum(tree), T.Height(s))
    assert.equals("and 12 more", ns.Layout.Find(tree, "mats.moreRows").props.label)
    assert.equals("and 18 more", ns.Layout.Find(tree, "mats.moreCrafts").props.label)
    local root = CreateFrame("Frame", nil, UIParent)
    root:SetSize(T.W, T.Height(s))
    local r = ns.Layout.Renderer(root, ns.Layout.Context({}))
    r:Render(tree)
    assert.is_not_nil(r:Frame("mats.row1"))
  end)

  it("says once that everything is there, and again only for more queued", function()
    local said = {}
    local function at(need, ready)
      return T.Announce(said, { rows = { {} }, need = need, ready = ready })
    end
    assert.is_false(at(10, false))
    assert.is_true(at(10, true))
    assert.is_false(at(10, false)) -- a craft took its materials; the queue counts down a moment later
    assert.is_false(at(5, true))
    assert.is_false(at(20, false)) -- more queued
    assert.is_true(at(20, true))
    T.Announce(said, { rows = {} })
    assert.is_false(at(3, true)) -- there at the first look: nothing just happened
  end)
end)
