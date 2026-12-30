-- What the raid had on before a pull: everyone's buffs (flasks, elixirs, food) and the oil or stone on their weapons.
-- A pull is judged by the last ready check or pull timer, when that was in the minute before it; without one it is not
-- checked. Each reads everyone's buffs when it starts and again when it ends, so what is drunk meanwhile counts.
-- Weapons need an inspect, one raider at a time and only in range, so that runs between the pulls of a raid, the bare
-- ones again as soon as a check starts. Ready.lua says what it all means.
--   ns.Prep.Of(at) -> what is known for a pull at GetTime() `at`, saved with the fight:
--     { check = { kind = "ready check" or "pull timer", ago, read, hidden, refused, away }, why = the first error,
--       raiders = { { name, class, buffs = { spell ids }, strength = { [food buff] = n }, ago,
--       weapons = { [slot] = { item, lines, enchants } }, weaponsAgo } } }
--     check: nil when there was none in that minute.
--     lines: the weapon's tooltip lines that end in a time, "Sharpened +8 (29 min)". enchants: your own weapon's
--     { id, seconds, type }, to compare those lines with. No buffs or weapons: not known, which is not "none".
--   ns.Prep.Status(prep) -> one line about a saved fight's check
local _, ns = ...
local Prep = {}
ns.Prep = Prep

local MOST_BUFFS = 60
local MINUTE = 60 -- seconds: a ready check or pull timer longer before the pull says nothing about it
local OLD = 600 -- the same for an oil or stone: it lasts half an hour
local AGAIN = 300 -- seconds until a raider's weapons are read again
local BARE = 45 -- the same for weapons without an oil or stone: they may put one on before the pull
local STEP = 2 -- seconds between two inspects: the game drops those that come faster
local WEAPONS = { 16, 17 } -- main hand, off hand

local seen = {} -- [name] = { weapons, weaponsAt }
local check -- the last ready check or pull timer: { kind, began, at = last read, count, buffs = { [name] = ... } }
local why
local asked -- the inspect going on: { unit, guid, at }
local tried = {} -- [name] = when we last asked, so one raider who never answers does not hold up the rest
local reader = 0 -- which reading of the weapons is the current one

local function known(name)
  seen[name] = seen[name] or {}
  return seen[name]
end

-- buffsOf(unit) -> the spell ids, and the strength of each food's buff; or nil, "hidden" or "refused"
local function buffsOf(unit)
  local out, strength = {}, {}
  for i = 1, MOST_BUFFS do
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
    if not ok then
      why = why or ns.Recorder.Plain(aura) and tostring(aura) or nil
      return nil, "refused"
    elseif ns.Recorder.Hidden(aura) then
      return nil, "hidden"
    elseif not aura then
      break
    end
    local spell = ns.Recorder.Plain(aura.spellId)
    if not spell then
      return nil, "hidden"
    end
    out[#out + 1] = spell
    if ns.Consumables.food[spell] then
      local points = ns.Recorder.Plain(aura.points)
      strength[spell] = points and ns.Recorder.Plain(points[1])
    end
  end
  return out, strength
end

-- look() reads everyone's buffs for the check going on; who can't be read now keeps what it read before
local function look()
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
    return
  end
  local read, n, now = ns.Recorder.Read, { read = 0, hidden = 0, refused = 0, away = 0 }, GetTime()
  for _, unit in ipairs(ns.Recorder.Units()) do
    local name = read(UnitName, unit)
    if not (read(UnitIsConnected, unit) and read(UnitIsVisible, unit)) then
      n.away = n.away + 1 -- too far off: the game may list no buffs for them
    else
      local list, more = buffsOf(unit)
      if list and name then
        check.buffs[name] = { list = list, strength = more, at = now }
        n.read = n.read + 1
      else
        local problem = not list and more or "hidden"
        n[problem] = n[problem] + 1
      end
    end
  end
  check.at, check.count = now, n
end

-- weapons ------------------------------------------------------------------------------------------------------------

-- timed(line) -> its text when it ends in a time and is not what the item does ("Use: ... (2 min)")
local function timed(line)
  local kinds, text = Enum.TooltipDataLineType or {}, ns.Recorder.Plain(line.leftText)
  local kind = ns.Recorder.Plain(line.type)
  if
    text
    and text:find("%(%d+[^()]*%)%s*$")
    and not (
      kind
      and (
        kind == kinds.ItemSpellTriggerOnUse
        or kind == kinds.ItemSpellTriggerOnEquip
        or kind == kinds.ItemSpellTriggerOnProc
      )
    )
  then
    return text
  end
end

local function weaponsOf(unit)
  local read, plain, out = ns.Recorder.Read, ns.Recorder.Plain, {}
  for _, slot in ipairs(WEAPONS) do
    local link = read(GetInventoryItemLink, unit, slot)
    local item = link and tonumber(link:match("item:(%d+)"))
    if item then
      local w = { item = item, lines = {} }
      local tip = read(C_TooltipInfo and C_TooltipInfo.GetInventoryItem, unit, slot)
      local lines = tip and plain(tip.lines) or {}
      w.tooltip = #lines
      for _, line in ipairs(lines) do
        w.lines[#w.lines + 1] = timed(line)
      end
      if unit == "player" or read(UnitIsUnit, unit, "player") then
        w.enchants = {}
        local which = slot == 16 and "MainHand" or "OffHand"
        local list = Enum.WeaponSlot and read(C_Item and C_Item.GetWeaponEnchantInfo, Enum.WeaponSlot[which])
        for _, e in ipairs(list or {}) do
          if plain(e.hasEnchant) then
            w.enchants[#w.enchants + 1] = { plain(e.enchantID), (plain(e.timeLeft) or 0) / 1000, plain(e.enchantType) }
          end
        end
      end
      out[slot] = w
    end
  end
  return next(out) and out or nil
end

local function keep(unit, name)
  local list = weaponsOf(unit)
  if list then
    local r = known(name)
    r.weapons, r.weaponsAt = list, GetTime()
  end
end

-- busy() -> whether an inspect now would get in the way: a fight, or you are inspecting somebody yourself
local function busy()
  return InCombatLockdown() or (InspectFrame and InspectFrame:IsShown())
end

-- due(name) -> when their weapons may be read again; bare ones at once when a check has started since
local function due(name)
  local r, wait = seen[name], AGAIN
  local began = check and check.began or 0
  if r and r.weapons then
    wait = r.weaponsAt < began and 0 or BARE
    for _, w in pairs(r.weapons) do
      wait = #w.lines > 0 and AGAIN or wait
    end
  end
  return math.max(
    r and r.weaponsAt and r.weaponsAt + wait or 0,
    tried[name] and tried[name] >= began and tried[name] + BARE or 0
  )
end

-- nextOne() -> the raider in range whose weapons have waited longest to be read
local function nextOne()
  local read, unit, who, oldest = ns.Recorder.Read, nil, nil, nil
  for _, u in ipairs(ns.Recorder.Units()) do
    local name = read(UnitName, u)
    if name and not read(UnitIsUnit, u, "player") and read(UnitIsConnected, u) and read(CanInspect, u) then
      local at = due(name)
      if GetTime() >= at and (not oldest or at < oldest) then
        unit, who, oldest = u, name, at
      end
    end
  end
  return unit, who
end

local function step(mine)
  local _, kind = IsInInstance()
  if mine ~= reader or kind ~= "raid" then
    return
  end
  if not busy() then
    local unit, name = nextOne()
    asked = nil
    if unit then
      asked, tried[name] = { unit = unit, name = name, guid = ns.Recorder.Read(UnitGUID, unit) }, GetTime()
      ns.Recorder.Read(NotifyInspect, unit)
    end
  end
  C_Timer.After(STEP, function()
    step(mine)
  end)
end

-- Weapons() reads the raid's weapons one by one for as long as you are in the raid
function Prep.Weapons()
  reader = reader + 1
  step(reader)
end

local function inspected(guid)
  local a = asked
  if a and guid and guid == a.guid and ns.Recorder.Read(UnitGUID, a.unit) == guid then
    keep(a.unit, a.name)
    asked = nil -- not ClearInspectPlayer: LOLA or another addon may still be reading them
  end
end

-- a pull ------------------------------------------------------------------------------------------------------------

function Prep.Of(at)
  local c = check and at - check.at <= MINUTE and check or nil
  local out = { why = why, raiders = {} }
  if c then
    out.check = { kind = c.kind, ago = math.floor(at - c.at + 0.5) }
    for what, n in pairs(c.count) do
      out.check[what] = n
    end
  end
  check, why = nil, nil -- the next pull needs a check of its own
  local read, now = ns.Recorder.Read, {}
  for _, unit in ipairs(ns.Recorder.Units()) do -- everyone, also those we know nothing of
    local name = read(UnitName, unit)
    if name then
      local r = known(name)
      now[name] = r
      local buffs, weapons = c and c.buffs[name], r.weaponsAt and at - r.weaponsAt or OLD
      buffs = buffs and at - buffs.at <= MINUTE and buffs or nil -- a long pull timer: read at its start only
      out.raiders[#out.raiders + 1] = {
        name = name,
        class = select(2, read(UnitClass, unit)),
        you = read(UnitIsUnit, unit, "player") or nil,
        buffs = buffs and buffs.list,
        strength = buffs and buffs.strength,
        ago = buffs and math.floor(at - buffs.at + 0.5),
        weapons = weapons < OLD and r.weapons or nil,
        weaponsAgo = weapons < OLD and math.floor(weapons + 0.5) or nil,
      }
    end
  end
  seen = now -- those who left are forgotten
  table.sort(out.raiders, function(a, b)
    return a.name < b.name
  end)
  return out
end

-- Pull() -> the same for a fight that starts now
function Prep.Pull()
  return Prep.Of(GetTime())
end

-- Status(p) -> a line about a saved fight's check
function Prep.Status(p)
  local c = p.check
  if not c then
    return "the last pull had no ready check or pull timer in the minute before it: consumables not checked."
  end
  local buffs, weapons, treated = 0, 0, 0
  for _, r in ipairs(p.raiders) do
    buffs = buffs + (r.buffs and 1 or 0)
    if r.weapons then
      weapons = weapons + 1
      for _, w in pairs(r.weapons) do
        if #w.lines > 0 then
          treated = treated + 1
          break
        end
      end
    end
  end
  local line = "the last pull's %s, %d seconds before it: "
    .. "buffs read for %d raiders, weapons for %d, %d with an oil or stone."
  return line:format(c.kind, c.ago, buffs, weapons, treated)
end

-- begin(kind): a ready check or a pull timer starts, and takes the place of the one before
local function begin(kind)
  check = { kind = kind, began = GetTime(), at = GetTime(), count = {}, buffs = {} }
  local me = ns.Recorder.Read(UnitName, "player")
  if me and not InCombatLockdown() then
    keep("player", me)
  end
  look()
  return check
end

-- finish(mine): it ends; read again, unless another took its place or the fight has begun
local function finish(mine)
  if mine and mine == check and not InCombatLockdown() then
    look()
  end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({
  "READY_CHECK",
  "READY_CHECK_FINISHED",
  "START_PLAYER_COUNTDOWN",
  "CANCEL_PLAYER_COUNTDOWN",
  "PLAYER_ENTERING_WORLD",
  "INSPECT_READY",
}) do
  pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, a, b)
  if event == "INSPECT_READY" then
    inspected(ns.Recorder.Plain(a))
  elseif event == "PLAYER_ENTERING_WORLD" then
    Prep.Weapons()
  elseif event == "READY_CHECK" then
    begin("ready check")
  elseif event == "READY_CHECK_FINISHED" then
    finish(check and check.kind == "ready check" and check)
  elseif event == "CANCEL_PLAYER_COUNTDOWN" then
    if check and check.kind == "pull timer" then
      check.off = true -- what it read at its start still counts
    end
  elseif event == "START_PLAYER_COUNTDOWN" then
    local mine = begin("pull timer")
    C_Timer.After(math.max(0, (ns.Recorder.Plain(b) or 0) - 2), function() -- just before it ends
      if not mine.off then
        finish(mine)
      end
    end)
  end
end)
