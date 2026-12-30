-- ROSE's public API for other addons (read only): what this character's list holds and what it is short of.
--
--   local rose = ReagentOrderingAndSupplyExchange and ReagentOrderingAndSupplyExchange.API
--     and ReagentOrderingAndSupplyExchange.API.v1
--
--   v1.GetVersion() -> 1
--   v1.GetList() -> { { item, keep, have, short, craft }, ... } in list order (a copy)
--        item: the item ID   have: units in the bags   short: units missing to keep   craft: ticked under Craft
--   v1.RegisterForUpdates(owner, callback) -> callback() whenever the list or the bags changed;
--        v1.UnregisterForUpdates(owner) ends it
local _, ns = ...

local v1 = {}
ns.API = { v1 = v1 }

function v1.GetVersion()
  return 1
end

function v1.GetList()
  local out = {}
  if not ns.char then
    return out
  end
  local have = ns.Bags.Count()
  for i, e in ipairs(ns.List.Items()) do
    out[i] = {
      item = e.id,
      keep = e.keep,
      have = have[e.id] or 0,
      short = ns.Stock.Short(e, have),
      craft = e.craft,
    }
  end
  return out
end

local listeners = {}

function v1.RegisterForUpdates(owner, callback)
  assert(owner ~= nil and type(callback) == "function", "RegisterForUpdates(owner, callback)")
  listeners[owner] = callback
end

function v1.UnregisterForUpdates(owner)
  listeners[owner] = nil
end

ns.On("ROSE_CHANGED", function()
  for _, fn in pairs(listeners) do
    pcall(fn) -- another addon's error must not stop ROSE
  end
end)

_G.ReagentOrderingAndSupplyExchange = { API = ns.API }
