-- Rolls together with Gargul, in game (the Guide's "Loot by rolls"; board "RollForGargul"): a roll the loot master
-- starts in LOLA opens Gargul's roll window for the raiders who run Gargul, and one started in Gargul opens LOLA's.
-- Both read the rolls themselves from chat. Core/Loot/Gargul.lua has the messages.
--   Bridge.Ready() -> whether rolls go out to Gargul     Bridge.Start(roll)   Bridge.Stop()
--   Bridge.Award(award, roll?, plus?)   an award, with who rolled what, into the award history of the raid's Gargul
--   Bridge.Edited(award, roll?)   Bridge.Undone(award)     that award corrected, or taken back
--   Bridge.Loaded() -> whether the player runs Gargul too: its window is the one they get
local _, ns = ...

local Bridge = {}
ns.GargulBridge = Bridge

local Comm, Gargul = ns.Comm, ns.Gargul
local joiner = Gargul.Joiner(function()
  return GetTime()
end)
local sent -- the roll Gargul shows now: { closes, to = { player, ... } or nil (everyone) }
local told = false

local function now()
  return GetServerTime and GetServerTime() or time()
end

local function libs()
  local serialize = LibStub and LibStub("LibSerialize", true)
  local deflate = LibStub and LibStub("LibDeflate", true)
  return serialize and deflate and { serialize = serialize, deflate = deflate } or nil
end

function Bridge.Loaded()
  return (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Gargul")) and true or false
end

-- Ready(): not with Gargul loaded here: it takes a roll its own player sent for one it started, and would announce
-- it, count it down and end it in raid chat a second time
function Bridge.Ready()
  if not (ns.Settings.Get("lootGargul") and IsInGroup() and libs()) then
    return false
  end
  if Bridge.Loaded() then
    if not told then
      told = true
      print(
        "|cff4fb477LOLA|r You run Gargul too, so this roll does not open Gargul's window for the raid. "
          .. "Turn Gargul off to roll from LOLA."
      )
    end
    return false
  end
  return true
end

local function send(message)
  Comm.SendChunks(Gargul.PREFIX, Gargul.Split(Gargul.Pack(message, libs())), "RAID")
end

-- Start(r): the roll to everyone; a roll-off to the tied only, so nobody else is asked to roll
function Bridge.Start(r)
  Bridge.Stop() -- one still open would close this one when its own time is up
  local note
  if r.only then
    note = "Tie: " .. table.concat(r.only, ", ") .. " roll again"
  elseif #r.reserved > 0 and not r.open then
    note = "Soft reserved by " .. table.concat(r.reserved, ", ") .. ": they roll first"
  end
  local roll = { id = r.id, secs = math.max(1, r.closes - now()), note = note }
  sent = { closes = r.closes, to = r.only }
  if not r.only then
    send(Gargul.Start(roll))
    return
  end
  for _, player in ipairs(r.only) do
    if player ~= ns.Loot.Me() then
      send(Gargul.Start(roll, player))
    end
  end
end

-- Stop(): closed before its time. Gargul closes it by itself at the end, and complains of a stop after that
function Bridge.Stop()
  local was = sent
  sent = nil
  if not was or was.closes - now() <= 1 or not IsInGroup() or not libs() then
    return
  end
  for _, player in ipairs(was.to or { false }) do
    if player ~= ns.Loot.Me() then
      send(Gargul.Stop(player or nil))
    end
  end
end

-- the awards go out with Gargul on here too: it only passes over what its own player sent
local function sendAward(op, award, roll)
  if ns.Settings.Get("lootGargul") and IsInGroup() and libs() then
    send(Gargul.Award(op, award, { roll = roll, plus = roll and roll.had, class = ns.Loot.ClassOf }))
    return true
  end
end

-- Gargul keeps an award under a key of 20 characters, which a correction and a take-back name
local function key(award)
  award.gargul = award.gargul or ("%010d%010d"):format(award.t % 1e10, math.random(0, 999999999))
end

-- plus: everyone's +1s before the award, kept with the roll for a later correction
function Bridge.Award(award, roll, plus)
  if roll then
    roll.had = {}
    for player in pairs(roll.rolls) do
      roll.had[player] = plus and plus[player] or nil
    end
  end
  key(award)
  if not sendAward("award", award, roll) then
    award.gargul = nil
  end
end

function Bridge.Edited(award, roll)
  key(award) -- never told of it: Gargul adds an award it does not know
  sendAward("edit", award, roll)
end

function Bridge.Undone(award)
  if award.gargul then
    sendAward("delete", award)
  end
end

local function onMessage(text, sender, channel)
  if channel ~= "RAID" and channel ~= "PARTY" then
    return
  end
  if sender == ns.Loot.Me() or not ns.Settings.Get("lootGargul") or Bridge.Loaded() then
    return
  end
  local whole = joiner:Add(sender, text)
  local with = whole and libs()
  local message = with and Gargul.Unpack(whole, with)
  if not message then
    return
  end
  local db = ns.Loot.DB()
  db.gargulBonus = db.gargulBonus or {} -- kept: Gargul sends the ranges again only when they change
  local r = Gargul.Read(message, ns.Loot.Me(), sender, db.gargulBonus)
  local window = ns.LootWindow
  if not r or not window then
    return
  end
  if r.kind == "stop" then
    window.RollForStopped(sender)
  elseif #r.buttons > 0 then
    window.RollFor({
      id = r.id,
      closes = now() + r.secs,
      from = sender,
      note = r.note,
      bonus = r.bonus,
      buttons = r.buttons,
      gargul = true,
    })
  end
end

function Bridge.Install()
  Comm.OnPrefix(Gargul.PREFIX, onMessage)
end
