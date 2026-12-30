-- Restocking by crafting, with Azeroth Mercantile Exchange (AME) installed: what is ticked under Craft and short
-- goes on AME's craft queue. Without AME (or with one too old for it) the column and the row stay away.
--
--   Craft.On() -> true with an AME that has the craft queue in its API
--   Craft.Can(id) -> one of your characters knows a recipe for it
--   Craft.Short() -> rows { { id, units } } still to queue, waiting = how many short items the queue covers already
--   Craft.Queue()     puts them on AME's queue and says so
local _, ns = ...
local L = ns.L

local Craft = {}
ns.Craft = Craft

local function ame()
  local addon = _G.AzerothMercantileExchange
  local v1 = type(addon) == "table" and addon.API and addon.API.v1
  return v1 and v1.QueueCraft and v1.CanCraft and v1.GetQueued and v1 or nil
end

function Craft.On()
  return ame() ~= nil
end

function Craft.Can(id)
  local v1 = ame()
  return v1 ~= nil and v1.CanCraft(id) or false
end

function Craft.Short(have)
  local v1 = ame()
  if not v1 then
    return {}, 0
  end
  return ns.Stock.Crafts(ns.List.Items(), have or ns.Bags.Count(), Craft.Can, v1.GetQueued)
end

function Craft.Queue()
  local v1 = ame()
  local parts = {}
  for _, r in ipairs(Craft.Short()) do
    local units = v1.QueueCraft(r.id, r.units)
    if units then
      parts[#parts + 1] = L["%d × %s"]:format(units, ns.Items.Link(r.id))
    end
  end
  if #parts > 0 then
    ns.Print(L["queued %s in AME."]:format(table.concat(parts, ", ")))
  end
end

-- the queue or a known recipe changed: the window's Craft column and row follow
ns.On("ROSE_READY", function()
  local v1 = ame()
  if v1 and v1.RegisterForCrafting then
    v1.RegisterForCrafting("ReagentOrderingAndSupplyExchange", function()
      ns.Window:Refresh()
    end)
  end
end)
