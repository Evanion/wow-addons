-- The one money formatter: every amount of money ROSE shows goes through Kit.Money.
--
--   Kit.Money(copper) -> "1g 20s" with each unit in its coin's colour
local _, ns = ...

local Kit = ns.Kit

local function commas(n)
  local s = tostring(n)
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end

local function coin(n, unit, token)
  return "|cff" .. Kit.Hex("text") .. n .. "|r|cff" .. Kit.Hex(token) .. unit .. "|r"
end

-- "1g 20s", "17s", "3s 50c": zero lower units are left out; from 1,000 gold up, whole gold
function Kit.Money(copper)
  copper = math.floor((copper or 0) + 0.5)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  if g >= 1000 then
    return coin(commas(math.floor(copper / 10000 + 0.5)), "g", "gold")
  end
  local parts = {}
  if g > 0 then
    parts[#parts + 1] = coin(commas(g), "g", "gold")
  end
  if s > 0 then
    parts[#parts + 1] = coin(s, "s", "silver")
  end
  if c > 0 or #parts == 0 then
    parts[#parts + 1] = coin(c, "c", "copper")
  end
  return table.concat(parts, " ")
end
