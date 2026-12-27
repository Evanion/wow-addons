-- The look, across the addons: each one that can change its look says how, so a player who picks one in the first
-- can have it in all of them. EvanionLooks is the one table they share; an addon reads it when it needs it, as the
-- others may load later.
--
--   Looks.Offer(name, set)   this addon can change its look: set(look) saves and draws it
--   Looks.Others()           the names of the other addons that can, in order: { "AME", "ROSE" }
--   Looks.SetOthers(look)    the look, in each of them
local _, ns = ...

local Looks = {}
ns.Looks = Looks

local mine

local function shared()
  _G.EvanionLooks = _G.EvanionLooks or {}
  return _G.EvanionLooks
end

function Looks.Offer(name, set)
  mine = name
  shared()[name] = set
end

function Looks.Others()
  local out = {}
  for name in pairs(shared()) do
    if name ~= mine then
      out[#out + 1] = name
    end
  end
  table.sort(out)
  return out
end

function Looks.SetOthers(look)
  for _, name in ipairs(Looks.Others()) do
    pcall(shared()[name], look) -- one that fails keeps its look, and stops nothing here
  end
end
