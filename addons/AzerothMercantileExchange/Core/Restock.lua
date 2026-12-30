-- Restocking by crafting: what an item needs to go on the craft queue, by how many units you want of it, and what
-- ROSE (the restocking addon) keeps for this character. ROSE queues through AME's public API (Core/API.lua); the
-- frame beside the game's profession window reads ROSE's list the same way.
--
--   Restock.Recipe(item, profession) -> recipe ID, mine      a recipe one of your characters knows that makes the
--                                       item, this character's first. profession (skill line): only this character's
--                                       recipes of that profession
--   Restock.Queued(item) -> units the queued crafts will make
--   Restock.Queue(item, units, profession) -> units queued (whole crafts, so perhaps a few more), or nil, why
--   Restock.Rose() -> ROSE's API, or nil without ROSE
--   Restock.For(item) -> { have, keep, short, queued, left } for an item on ROSE's list, else nil
--                                       left: what is short and not queued yet
--   Restock.Rows(profession) -> { { item, have, keep, short, queued, left }, ... }  what this character can make of
--                                       ROSE's list in that profession and still has to queue
local _, ns = ...

local Restock = {}
ns.Restock = Restock

local function queue()
  if not (AME_DB and ns.CraftQueue) then
    return nil
  end
  AME_DB.craftQueue = AME_DB.craftQueue or {}
  return ns.CraftQueue.New(AME_DB.craftQueue)
end

function Restock.Recipe(item, profession)
  if not (AME_DB and ns.Recipes and ns.Trading) then
    return nil
  end
  local me, anyone = ns.Trading.CharKey(), nil
  for _, p in ipairs(ns.Recipes.Producers(item)) do
    local r = ns.Recipes.Get(p.recipe)
    if r and (not profession or r.profession == profession) then
      for _, crafter in ipairs(p.crafters or {}) do
        if crafter == me then
          return p.recipe, true
        end
        anyone = anyone or p.recipe
      end
    end
  end
  if anyone and not profession then
    return anyone, false
  end
  return nil
end

function Restock.Queued(item)
  local q, n = queue(), 0
  for _, e in ipairs(q and q.db.items or {}) do
    local r = ns.Recipes.Get(e.recipe)
    if r and r.product == item then
      n = n + e.count * (r.made or 1)
    end
  end
  return math.floor(n)
end

function Restock.Queue(item, units, profession)
  units = math.floor(tonumber(units) or 0)
  if units < 1 then
    return nil, "bad count"
  end
  local id = Restock.Recipe(item, profession)
  if not id then
    return nil, "none of your characters is recorded as knowing a recipe for it"
  end
  local made = math.max(1, ns.Recipes.Get(id).made or 1)
  local crafts = math.ceil(units / made)
  queue():Add(id, crafts)
  return math.floor(crafts * made)
end

function Restock.Rose()
  local rose = _G.ReagentOrderingAndSupplyExchange
  local v1 = type(rose) == "table" and rose.API and rose.API.v1
  return v1 and v1.GetList and v1 or nil
end

local function row(e)
  local queued = Restock.Queued(e.item)
  return {
    item = e.item,
    have = e.have,
    keep = e.keep,
    short = e.short,
    queued = queued,
    left = math.max(0, e.short - queued),
  }
end

-- ROSE's list; an error in the other addon leaves AME's frame without it
local function list()
  local rose = Restock.Rose()
  local ok, items = pcall(rose and rose.GetList or error)
  return ok and type(items) == "table" and items or {}
end

function Restock.For(item)
  for _, e in ipairs(item and list() or {}) do
    if e.item == item then
      return row(e)
    end
  end
  return nil
end

function Restock.Rows(profession)
  local out = {}
  for _, e in ipairs(profession and list() or {}) do
    if e.craft and e.short > 0 and Restock.Recipe(e.item, profession) then
      local r = row(e)
      if r.left > 0 then
        out[#out + 1] = r
      end
    end
  end
  return out
end
