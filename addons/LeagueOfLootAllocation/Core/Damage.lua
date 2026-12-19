-- Damage as gear improves (the Damage tab, G16): for each damage build, what WoWSims Forever makes of the best sets
-- LOLA finds at five steps of gear, and where a player's own gear stands among them. Generated/Damage.lua fills
-- CURVES, from the simulations kept in scripts/analysis. Pure.
--
--   Damage.CURVES = { [class] = { { name, spec, tree, build?, points = { { GearScore, score, dps at 180 s,
--                     dps at 300 s }, ... } }, ... } }   points from the weakest set to the strongest
local _, ns = ...

local Damage = { CURVES = {} }
ns.Damage = Damage

Damage.LENGTHS = { "180", "300" } -- the fights simulated, in seconds
local COLUMN = { ["180"] = 3, ["300"] = 4 }

-- Ref(build, scales) -> the default scale the build is scored with (Scales.DefaultRef), as its points are
function Damage.Ref(build, scales)
  return ns.Scales.DefaultRef(build.spec, build.tree, scales, build.build)
end

-- Score(scale, gear, worn, enchants, bonuses) -> a set's score with its enchants: gear = { [slot] = item },
-- worn = { [slot] = enchant's effect id }, enchants = LOLA_Data.enchants. The points and the player's gear are both
-- scored here, so they compare.
function Damage.Score(scale, gear, worn, enchants, bonuses)
  local total = ns.Gear.Score(scale, gear, bonuses)
  for slot, id in pairs(worn) do
    local e = enchants and enchants[id]
    if e and gear[slot] then
      total = total + ns.Enchants.Value(scale, e, gear[slot], slot)
    end
  end
  return total
end

-- Dps(point, length) -> the point's damage a second in a fight of that length
function Damage.Dps(point, length)
  return point[COLUMN[length]]
end

-- At(points, score, length) -> the damage a score points to: a straight line between two steps, the last step's past
-- it; nil below the first step, where nothing was simulated
function Damage.At(points, score, length)
  if score < points[1][2] then
    return nil
  end
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    if score <= b[2] then
      local from, to = Damage.Dps(a, length), Damage.Dps(b, length)
      return from + (to - from) * (score - a[2]) / (b[2] - a[2])
    end
  end
  return Damage.Dps(points[#points], length)
end

-- Axes(builds, length) -> x0, x1 (GearScore, in fifties) and y0, y1 (damage a second, in hundreds) around every point
function Damage.Axes(builds, length)
  local x0, x1, y0, y1 = math.huge, 0, math.huge, 0
  for _, b in ipairs(builds) do
    for _, p in ipairs(b.points) do
      local dps = Damage.Dps(p, length)
      x0, x1 = math.min(x0, p[1]), math.max(x1, p[1])
      y0, y1 = math.min(y0, dps), math.max(y1, dps)
    end
  end
  return math.floor((x0 - 1) / 50) * 50,
    math.ceil((x1 + 1) / 50) * 50,
    math.floor(y0 / 100) * 100,
    math.ceil(y1 / 100) * 100
end

return Damage
