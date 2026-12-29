-- The recorder: saves every boss fight in a raid or dungeon, once the game lets addons read its damage meter (it hides
-- the numbers in combat). A saved fight (FightReviewDB.fights, the newest last) holds:
--   name, at, pulledAt, seconds, won, size, difficulty, place; mixed when trash got into the meter's fight
--   meter[type] = { total, seconds, by = { { raider, name, class, amount, spells, ... } } } for each of TYPES. A raider
--     is a number that holds for one fight. For each death also when, and the last hits before it (the death recap)
--   marks: the raid's debuffs during the fight, as far as the game lets addons read them (a check: who carries a boss's
--     mark?): { looks, read, hidden, refused = players it gave an error for, why, list = { { second, name, spell } } }
--   prep: what everyone had on before the pull: buffs, and oils or stones on weapons (a check: see Prep.lua)
--   you: class, level, talents, gear with enchants, buffs and stats at the pull; mana every 5 seconds
-- Everything stays on this computer: nothing is sent to anyone.
-- The game's own combat log (Logs\WoWCombatLog*.txt) can be started and stopped with the raid: /fights log
--   ns.Recorder.Fights(), .Clear(), .Last(), .Status(), .ToggleLog(), .Problem() -> why fights can't be saved, or nil
--   ns.Recorder.OnSave: called after each fight is saved
local _, ns = ...
local Recorder = {}
ns.Recorder = Recorder

local KEEP = 60 -- fights, about 3 raids; the oldest go first
Recorder.KEEP = KEEP
local TOP = 15 -- spells saved for each raider and type
local MANA_EVERY = 5 -- seconds between two readings of your mana
local WAIT = 180 -- seconds to wait for the numbers after a fight
local NEAR = 3 -- seconds the meter's fight may differ from the boss fight before we say it is not the same
local MANA = 0 -- Enum.PowerType.Mana

local frame = CreateFrame("Frame")
local fight -- the boss fight going on
local before -- your stats, read outside combat
local waiting = {} -- fights whose numbers are not read yet

local function say(text)
  print("|cffa080e8Fight Review|r " .. text)
end

local function fights()
  FightReviewDB = FightReviewDB or {}
  FightReviewDB.fights = FightReviewDB.fights or {}
  return FightReviewDB.fights
end

local function hidden(v)
  return issecretvalue ~= nil and issecretvalue(v)
end

-- plain(v) -> v, or nil for a value the game hides from addons. A hidden value must not be tested or saved.
local function plain(v)
  if hidden(v) then
    return nil
  end
  return v
end

-- read(fn, ...) -> fn's first eight results, the hidden ones nil; nothing when fn is missing or fails
local function read(fn, ...)
  if not fn then
    return nil
  end
  local r = { pcall(fn, ...) }
  if not r[1] then
    return nil
  end
  return plain(r[2]), plain(r[3]), plain(r[4]), plain(r[5]), plain(r[6]), plain(r[7]), plain(r[8]), plain(r[9])
end

-- you --------------------------------------------------------------------------------------------------------------

-- gear() -> { [slot] = "itemID:enchantID" }
local function gear()
  local out = {}
  for slot = 1, 18 do
    local link = read(GetInventoryItemLink, "player", slot)
    local id, enchant = (link or ""):match("item:(%d+):(%d*)")
    if id then
      out[slot] = id .. ":" .. (enchant ~= "" and enchant or "0")
    end
  end
  return out
end

-- talents() -> { [spellID] = rank }: Forever's talents are traits
local function talents()
  local out = {}
  local group = read(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup) or 1
  local config = read(C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup, group)
  local info = config and C_Traits and read(C_Traits.GetConfigInfo, config)
  local tree = info and info.treeIDs and info.treeIDs[1]
  for _, id in ipairs(tree and read(C_Traits.GetTreeNodes, tree) or {}) do
    local node = read(C_Traits.GetNodeInfo, config, id)
    local entry = node and (node.activeRank or 0) > 0 and node.activeEntry
    local e = entry and read(C_Traits.GetEntryInfo, config, entry.entryID)
    local def = e and e.definitionID and read(C_Traits.GetDefinitionInfo, e.definitionID)
    if def and def.spellID then
      out[def.spellID] = node.activeRank
    end
  end
  return out
end

-- stats() -> your stats as the character sheet has them: buffs on you are in them
local function stats()
  local out = { mana = read(UnitPowerMax, "player", MANA), health = read(UnitHealthMax, "player") }
  out.stats = {}
  for i = 1, 5 do -- strength, agility, stamina, intellect, spirit
    out.stats[i] = select(2, read(UnitStat, "player", i))
  end
  out.regen, out.regenCasting = read(GetManaRegen)
  out.attackPower = { read(UnitAttackPower, "player") }
  out.rangedAttackPower = { read(UnitRangedAttackPower, "player") }
  out.crit, out.rangedCrit = read(GetCritChance), read(GetRangedCritChance)
  out.hit, out.spellHit = read(GetHitModifier), read(GetSpellHitModifier)
  out.healing = read(GetSpellBonusHealing)
  out.spellDamage, out.spellCrit = {}, {}
  for school = 2, 7 do -- holy, fire, nature, frost, shadow, arcane
    out.spellDamage[school] = read(GetSpellBonusDamage, school)
    out.spellCrit[school] = read(GetSpellCritChance, school)
  end
  return out
end

-- buffs() -> the spell ids of the buffs on you
local function buffs()
  local out = {}
  for i = 1, 60 do
    local aura = read(C_UnitAuras and C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
    if not aura then
      break
    end
    out[#out + 1] = plain(aura.spellId)
  end
  return out
end

-- raid() -> { { class, subgroup, role, level }, ... }: who is there, without names
local function raid()
  local out = {}
  for i = 1, read(IsInRaid) and read(GetNumGroupMembers) or 0 do
    local _, _, group, level, _, class, _, _ = read(GetRaidRosterInfo, i)
    out[#out + 1] = { class = class, group = group, level = level, role = read(UnitGroupRolesAssigned, "raid" .. i) }
  end
  return out
end

-- you() -> class, level, talents, gear, buffs and stats
local function you()
  local _, class = read(UnitClass, "player")
  local _, race = read(UnitRace, "player")
  local out = stats()
  out.class, out.race, out.level = class, race, read(UnitLevel, "player")
  out.gear, out.talents, out.buffs = gear(), talents(), buffs()
  return out
end

-- remember() reads you while nothing is hidden, so the pull has fresh numbers
local function remember()
  if not InCombatLockdown() then
    before = you()
  end
end

-- the game's damage meter --------------------------------------------------------------------------------------------

local TYPES = {
  "DamageDone",
  "HealingDone",
  "Absorbs",
  "DamageTaken",
  "AvoidableDamageTaken",
  "EnemyDamageTaken",
  "Interrupts",
  "Dispels",
  "Deaths",
}

-- meter() -> whether the meter can be read, and why not
local function meter()
  if not (C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions and Enum.DamageMeterType) then
    return false, "this client has no damage meter for addons"
  end
  local ok, why = read(C_DamageMeter.IsDamageMeterAvailable)
  if not ok then
    return false, "the game says it is not available: " .. tostring(why)
  end
  if C_CVar and read(C_CVar.GetCVar, "damageMeterEnabled") == "0" then
    return false, "it is turned off: turn on Damage Meter in the game's options"
  end
  return true
end

-- sessions() -> { { id, name, seconds }, ... }: the fights in the damage meter
local function sessions()
  local out = {}
  for _, s in ipairs(read(C_DamageMeter and C_DamageMeter.GetAvailableCombatSessions) or {}) do
    local id = plain(s.sessionID)
    if id then
      out[#out + 1] = { id = id, name = plain(s.name), seconds = plain(s.durationSeconds) }
    end
  end
  return out
end

-- newest() -> the id of the newest fight in the meter
local function newest()
  local id
  for _, s in ipairs(sessions()) do
    id = math.max(id or 0, s.id)
  end
  return id
end

-- pick(f) -> the id of the boss fight f among the meter's fights, and those it chose from. The meter can open a
-- fight before the boss's pull is announced, and trash can follow it at once. So: the one by the boss's name, else
-- the one whose length is nearest the fight's. The meter marks a boss fight's name: "(!) Withermaw".
local function pick(f)
  local among, best, off = {}, nil, nil
  for _, s in ipairs(sessions()) do
    if s.id >= f.from then
      among[#among + 1] = s
      local away = math.abs((s.seconds or 0) - f.seconds) + ((s.name or ""):find(f.boss, 1, true) and 0 or 10000)
      if not off or away < off then
        best, off = s.id, away
      end
    end
  end
  return best, among
end

-- spells(id, kind, guid, creature) -> { { spellID, amount, overkill, target's class }, ... }: the source's top spells
local function spells(id, kind, guid, creature)
  local source = read(C_DamageMeter.GetCombatSessionSourceFromID, id, kind, guid, creature)
  local out = {}
  for _, s in ipairs(source and plain(source.combatSpells) or {}) do
    local spell, amount = plain(s.spellID), plain(s.totalAmount)
    if spell and amount and amount > 0 then
      local on = plain(s.combatSpellDetails)
      local over = plain(s.overkillAmount)
      out[#out + 1] = { spell, amount, over ~= 0 and over or nil, on and plain(on.unitClassFilename) or nil }
    end
  end
  table.sort(out, function(a, b)
    return a[2] > b[2]
  end)
  for i = #out, TOP + 1, -1 do
    out[i] = nil
  end
  return out
end

-- by(guid, who) -> who hit: "creature:ID", "raider:number", or only the kind of thing it was. Never the GUID itself.
local function by(guid, who)
  if type(guid) ~= "string" then
    return nil
  end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Player" then
    return "raider:" .. (who[guid] or "?")
  end
  return (kind == "Creature" or kind == "Vehicle") and "creature:" .. (id or "?") or kind
end

-- recap(id, who) -> the hits before a death, in the game's order, or `none`: why there are none. The game does not
-- document a hit's fields, so `fields` lists the names it has, and `hidden` those whose value it hides.
local function recap(id, who)
  id = plain(id)
  local out = { id = id }
  if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then
    out.none = "this client has no death recap for addons"
    return out
  elseif not id or id == 0 then
    out.none = "the death has no recap"
    return out
  end
  out.has = read(C_DeathRecap.HasRecapEvents, id)
  out.health = read(C_DeathRecap.GetRecapMaxHealth, id)
  local ok, events = pcall(C_DeathRecap.GetRecapEvents, id)
  if not ok then
    out.none = "the game gave an error"
  elseif hidden(events) then
    out.none = "hidden"
  elseif type(events) ~= "table" or #events == 0 then
    out.none = "empty"
  end
  if out.none then
    return out
  end
  local fields, secret = {}, {}
  for i, e in ipairs(events) do
    for key, v in pairs(e) do
      fields[key] = true
      secret[key] = secret[key] or hidden(v) or nil
    end
    out[i] = {
      event = plain(e.event),
      at = plain(e.timestamp),
      spell = plain(e.spellId) or plain(e.spellID),
      amount = plain(e.amount),
      overkill = plain(e.overkill),
      absorbed = plain(e.absorbed),
      school = plain(e.school),
      crit = plain(e.critical),
      health = plain(e.currentHP),
      by = by(plain(e.sourceGUID), who),
      from = plain(e.sourceName),
    }
  end
  out.fields, out.hidden = {}, {}
  for key in pairs(fields) do
    table.insert(secret[key] and out.hidden or out.fields, key)
  end
  table.sort(out.fields)
  table.sort(out.hidden)
  return out
end

-- lastHits(found) -> of the raid's deaths in these numbers: how many have an amount for a last hit, how many there
-- are, then the same two for your own
local function lastHits(found)
  local hits, deaths, yourHits, yourDeaths = 0, 0, 0, 0
  for _, s in ipairs(found and found.Deaths and found.Deaths.by or {}) do
    if s.recap then
      local got = 0
      for _, e in ipairs(s.recap) do
        got = e.amount and 1 or got
      end
      hits, deaths = hits + got, deaths + 1
      if s.you then
        yourHits, yourDeaths = yourHits + got, yourDeaths + 1
      end
    end
  end
  return hits, deaths, yourHits, yourDeaths
end

-- numbers(id) -> the fight's numbers by type, or nil while the game hides them. `who` gives each raider the same
-- number in every type; the GUID it stands for is not saved.
local function numbers(id)
  local out = { hidden = {} }
  local who, count = {}, 0
  for _, name in ipairs(TYPES) do
    local kind = Enum.DamageMeterType[name]
    local session = kind and read(C_DamageMeter.GetCombatSessionFromID, id, kind)
    if not session or hidden(session.totalAmount) or hidden(session.combatSources) then
      out.hidden[#out.hidden + 1] = name
    else
      local row = { total = session.totalAmount, seconds = plain(session.durationSeconds), by = {} }
      for _, s in ipairs(session.combatSources) do
        local guid, creature = plain(s.sourceGUID), plain(s.sourceCreatureID)
        if guid and not creature and not who[guid] then
          count = count + 1
          who[guid] = count
        end
        row.by[#row.by + 1] = {
          raider = guid and who[guid] or nil,
          name = plain(s.name),
          class = plain(s.classFilename),
          you = plain(s.isLocalPlayer) or nil,
          amount = plain(s.totalAmount),
          perSecond = plain(s.amountPerSecond),
          died = name == "Deaths" and plain(s.deathTimeSeconds) or nil,
          recap = name == "Deaths" and not creature and recap(s.deathRecapID, who) or nil,
          creature = creature,
          spells = (guid or creature) and spells(id, kind, guid, creature) or nil,
        }
      end
      out[name] = row
    end
  end
  if not out.DamageDone then
    return nil
  end
  return out
end

-- save(f, found) keeps the fight, with or without the meter's numbers
local function save(f, found)
  f.name, f.boss = f.boss, nil
  f.meter = found
  local list = fights()
  list[#list + 1] = f
  while #list > KEEP do
    local oldest = 1
    for i = #list - 1, 1, -1 do
      if (list[i].size or 0) <= 5 then
        oldest = i -- a dungeon's fights go before any raid's
      end
    end
    table.remove(list, oldest)
  end
  local length = found and found.DamageDone.seconds
  f.mixed = length and f.seconds and not f.test and math.abs(length - f.seconds) > NEAR or nil
  say(
    ("%s, %s%s. /fights to look at it."):format(
      f.name,
      f.test and "a test" or f.won and "a kill" or "a wipe",
      not found and ": the game's damage meter gave no numbers"
        or f.seconds and (" after %d:%02d"):format(math.floor(f.seconds / 60), math.floor(f.seconds) % 60)
        or ""
    )
  )
  if Recorder.OnSave then
    Recorder.OnSave()
  end
end

-- tick() saves the waiting fights whose numbers can be read now
local function tick()
  for i = #waiting, 1, -1 do
    local f = waiting[i]
    local id, among
    if not InCombatLockdown() then
      id, among = pick(f)
    end
    local found = id and numbers(id)
    if found or GetTime() > f.giveUp then
      table.remove(waiting, i)
      f.giveUp, f.from = nil, nil
      f.session, f.sessions = id, among
      save(f, found or nil)
    end
  end
  if #waiting > 0 then
    C_Timer.After(2, tick)
  end
end

-- a boss fight -------------------------------------------------------------------------------------------------------

local function mana(f)
  if fight ~= f then
    return
  end
  local now = read(UnitPower, "player", MANA)
  if now then
    f.mana[#f.mana + 1] = { math.floor(GetTime() - f.started + 0.5), now }
  else
    f.manaHidden = (f.manaHidden or 0) + 1
  end
  C_Timer.After(MANA_EVERY, function()
    mana(f)
  end)
end

-- units() -> everyone's unit: the raid's, the party's and you, or you alone
local function units()
  local out, n = {}, read(GetNumGroupMembers) or 0
  if read(IsInRaid) then
    for i = 1, n do
      out[i] = "raid" .. i
    end
    return out
  end
  out[1] = "player"
  for i = 1, n - 1 do
    out[#out + 1] = "party" .. i
  end
  return out
end

Recorder.Hidden, Recorder.Plain, Recorder.Read, Recorder.Units = hidden, plain, read, units

local MOST_DEBUFFS, MOST_MARKS = 16, 600

-- marks(f) looks at everyone's debuffs once a second until the fight is over; each is listed when it first shows
local function marks(f, on)
  if fight ~= f then
    return
  end
  local m, now = f.marks, {}
  m.looks = m.looks + 1
  for _, unit in ipairs(units()) do
    local name = read(UnitName, unit) or unit
    for i = 1, MOST_DEBUFFS do
      local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
      if not ok then
        m.refused, m.why = m.refused + 1, m.why or not hidden(aura) and tostring(aura) or nil
        break
      elseif hidden(aura) then
        m.hidden = m.hidden + 1
        break
      elseif not aura then
        break
      end
      local spell = plain(aura.spellId)
      if spell then
        m.read = m.read + 1
        local key = name .. ":" .. spell
        now[key] = true
        if not on[key] and #m.list < MOST_MARKS then
          m.list[#m.list + 1] = { math.floor(GetTime() - f.started + 0.5), name, spell }
        end
      else
        m.hidden = m.hidden + 1
      end
    end
  end
  C_Timer.After(1, function()
    marks(f, now)
  end)
end

local function pull(id, name, difficulty, size)
  remember()
  fight = {
    id = plain(id),
    boss = plain(name) or "a boss",
    difficulty = plain(difficulty),
    size = plain(size),
    at = date("%Y-%m-%d %H:%M"),
    started = GetTime(),
    pulledAt = GetServerTime(),
    place = read(GetInstanceInfo),
    from = newest() or 0,
    you = before,
    raid = raid(),
    combatLog = read(LoggingCombat) or false,
    mana = {},
    prep = ns.Prep and ns.Prep.Pull(),
  }
  mana(fight)
  if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
    fight.marks = { looks = 0, read = 0, hidden = 0, refused = 0, list = {} }
    marks(fight, {})
  end
end

local function over(won)
  local f = fight
  if not f then
    return
  end
  fight = nil
  f.seconds = math.floor(GetTime() - f.started + 0.5)
  f.started = nil
  f.won = plain(won) == 1
  f.giveUp = GetTime() + WAIT
  waiting[#waiting + 1] = f
  if #waiting == 1 then
    C_Timer.After(2, tick)
  end
end

-- the game's combat log ----------------------------------------------------------------------------------------------

-- FightReviewDB.startedLog: we turned it on, so we turn it off. Saved, as a /reload in the raid leaves the log running.

-- logging() starts the combat log in a raid or dungeon and stops it outside, when you asked for that (/fights log)
local function logging()
  if not LoggingCombat then
    return
  end
  local _, kind = IsInInstance()
  local inside = kind == "raid" or kind == "party"
  if inside and FightReviewDB.combatLog and not read(LoggingCombat) then
    read(LoggingCombat, true)
    FightReviewDB.startedLog = true
    local _, advanced = read(C_ChatInfo and C_ChatInfo.IsLoggingCombat)
    say(
      "the combat log is on."
        .. (advanced and "" or " Turn on Advanced Combat Logging in the game's options: it adds health, mana and gear.")
    )
  elseif not (inside and FightReviewDB.combatLog) and FightReviewDB.startedLog then
    read(LoggingCombat, false)
    FightReviewDB.startedLog = nil
    say("the combat log is off again.")
  end
end

-- commands -----------------------------------------------------------------------------------------------------------

local function status()
  local ok, why = meter()
  local log, advanced = read(C_ChatInfo and C_ChatInfo.IsLoggingCombat)
  say(
    ("%d fights saved. The game's damage meter: %s. Its combat log: %s. Advanced Combat Logging: %s."):format(
      #fights(),
      ok and "on" or why,
      log and "on" or "off",
      advanced and "on" or "off"
    )
  )
  local list = fights()
  local m = list[#list] and list[#list].marks
  if m then
    say(
      ("the raid's debuffs in the last boss fight: %d read, %d hidden by the game, %d refused."):format(
        m.read,
        m.hidden,
        m.refused
      )
    )
  end
  local p = list[#list] and list[#list].prep
  if p then
    say(ns.Prep.Status(p))
  end
  local sum = { 0, 0, 0, 0 }
  for _, f in ipairs(fights()) do
    for i, n in ipairs({ lastHits(f.meter) }) do
      sum[i] = sum[i] + n
    end
  end
  if sum[2] > 0 then
    say(("last hits known for %d of %d deaths; of your own, %d of %d."):format(unpack(sum)))
  end
end

local function last()
  local ok, why = meter()
  if not ok then
    return say("cannot read the damage meter: " .. why .. ".")
  end
  if InCombatLockdown() then
    return say("wait until you are out of combat.")
  end
  local id = newest()
  if not id then
    return say("the damage meter has no fights yet: fight something first.")
  end
  local found = numbers(id)
  if not found then
    return say("the game still hides the numbers of the latest fight from addons.")
  end
  remember()
  save({
    boss = "a test fight",
    test = true,
    at = date("%Y-%m-%d %H:%M"),
    seconds = found.DamageDone.seconds,
    you = before,
    mana = {},
  }, found)
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("ENCOUNTER_START")
frame:RegisterEvent("ENCOUNTER_END")
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then
    FightReviewDB = FightReviewDB or {}
    local ok, why = meter()
    if not ok then
      say("cannot save fights: " .. why .. ".")
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    logging()
  elseif event == "ENCOUNTER_START" then
    pull(...)
  elseif event == "ENCOUNTER_END" then
    over((select(5, ...)))
  elseif not fight then
    remember()
  end
end)

function Recorder.Fights()
  return fights()
end

function Recorder.Problem()
  local ok, why = meter()
  return not ok and why or nil
end

function Recorder.Clear()
  FightReviewDB.fights = {}
end

function Recorder.ToggleLog()
  FightReviewDB.combatLog = not FightReviewDB.combatLog or nil
  say(
    FightReviewDB.combatLog and "the game's combat log will run while you are in a raid or dungeon."
      or "the game's combat log is left alone."
  )
  logging()
end

Recorder.Last, Recorder.Status, Recorder.Say = last, status, say
