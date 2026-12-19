-- LOLA's side of a measurement: for every build its scale, caps and best sets at five steps of gear, as JSON.
-- Run by measure.py from the addon's folder: lua5.1 scripts/calibrate/lola.lua <input file>. The input's first line
-- is the enchants the simulator knows; then one line a build: name|spec|tree|build|spell=rank ...
package.path = "./?.lua;" .. package.path
local files = {}
for line in io.lines("LeagueOfLootAllocation.toc") do
  local file = line:gsub("\r", ""):gsub("\\", "/")
  if file:match("^Core/[%w]+%.lua$") then
    files[#files + 1] = file
  end
end
_G.LOLA_Data = {}
for line in io.lines("LeagueOfLootAllocation_Data/LeagueOfLootAllocation_Data.toc") do
  local file = line:gsub("\r", ""):gsub("\\", "/")
  if file:match("^[%w_/]+%.lua$") then
    assert(loadfile("LeagueOfLootAllocation_Data/" .. file))("LeagueOfLootAllocation_Data", {})
  end
end
local ns = require("spec.helpers.load")(files)
local data = _G.LOLA_Data

local DAGGER, THROWN = 2, 4
-- name, LOLA's own step, item level cap
local STEPS = {
  { "ilvl50", "lowEffort", 50 },
  { "ilvl56", "lowEffort", 56 },
  { "preRaid", "preRaid", 999 },
  { "raid66", "raid", 66 },
  { "raid", "raid", 999 },
}
local items, byId = {}, {}
for id, row in pairs(data.items) do
  local item = ns.Items.FromData(id, row)
  if item then
    items[#items + 1], byId[id] = item, item
  end
end
table.sort(items, function(a, b)
  return a.id < b.id
end)

local lines = {}
for line in io.lines(arg[1]) do
  lines[#lines + 1] = line:gsub("\r", "")
end
local known = {}
for id in lines[1]:gmatch("%d+") do
  known[tonumber(id)] = true
end
for id in pairs(data.enchants) do
  if not known[id] then
    data.enchants[id] = nil
  end
end
local bonuses = ns.Gear.Bonuses(data)

-- What the build can use: the simulated rotation needs these weapons
local function usable(spec, tree, build, item)
  local slot = item.equipLoc or ""
  if spec == 5 and item.rangedType == THROWN then
    return false
  end
  if spec == 11 and tree == 1 and slot:find("WEAPON") and item.weaponType ~= DAGGER then
    return false
  end
  local twoWeapons = spec == 16 and tree == 2 or spec == 5 and tree == 3 and not build
  return not (twoWeapons and slot == "INVTYPE_2HWEAPON")
end

local function numbers(t)
  local out = {}
  for k, v in pairs(t or {}) do
    if type(v) == "number" then
      out[#out + 1] = ("%q:%.4g"):format(k, v)
    end
  end
  table.sort(out)
  return "{" .. table.concat(out, ",") .. "}"
end

local out = {}
for i = 2, #lines do
  local name, spec, tree, build, spells = lines[i]:match("^(.-)|(%d+)|(%d*)|(%a*)|(.*)$")
  spec, tree, build = tonumber(spec), tonumber(tree), build ~= "" and build or nil
  local ranks = {}
  for id, rank in spells:gmatch("(%d+)=(%d+)") do
    ranks[tonumber(id)] = tonumber(rank)
  end
  local ref = ns.Scales.DefaultRef(spec, tree, data.scales, build)
  local kind, key = ref:match("^(%w+):(.+)$")
  local scale = kind == "preset" and ns.Scales.Default(tonumber(key) or key) or ns.Scales.FromData(data.scales[key])
  local own = ns.Talents.Apply(scale, ranks)
  local steps = {}
  for _, step in ipairs(STEPS) do
    local pool = {}
    for _, item in ipairs(items) do
      if usable(spec, tree, build, item) and (item.ilvl or item.level or 0) <= step[3] then
        pool[#pool + 1] = item
      end
    end
    local loadout = ns.Loadouts.Preset(scale, pool, step[2], {
      class = ns.Scales.SPECS[spec].class,
      level = 60,
      phase = ns.Raids.PHASE,
      bonuses = bonuses,
      isBoP = function()
        return true
      end,
      professions = {},
      canDualWield = true,
      enchants = data.enchants,
    })
    local gear, slots, sum, n = {}, {}, 0, 0
    for at, slot in ipairs(ns.Loadouts.FROM_WOWSIMS) do
      local pick = loadout.slots[slot]
      if pick then
        local item = byId[pick.id]
        local hands = item.equipLoc == "INVTYPE_2HWEAPON" and 2 or 1
        gear[slot] = item
        sum, n = sum + (item.ilvl or item.level or 0) * hands, n + hands
        slots[#slots + 1] = ("[%d,%d,%d]"):format(at - 1, pick.id, pick.e or 0)
      end
    end
    steps[#steps + 1] = ('{"step":%q,"ilvl":%.1f,"score":%.1f,"items":[%s]}'):format(
      step[1],
      n > 0 and sum / n or 0,
      ns.Gear.Score(scale, gear, bonuses),
      table.concat(slots, ",")
    )
  end
  out[#out + 1] = ('%q:{"ref":%q,"weights":%s,"caps":%s,"gear":[%s]}'):format(
    name,
    ref,
    numbers(own.weights),
    numbers(ns.Scales.Caps(own)),
    table.concat(steps, ",")
  )
end
io.write("{", table.concat(out, ",\n"), "}\n")
