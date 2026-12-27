-- LOLA's settings (board "Settings"): what it adds to the game, each one on or off, and its look. Pure.
--   Settings.Get(key) -> on?   Settings.Set(key, on)   Settings.OnChange(fn): fn(key, on) after each Set
--   Settings.Chosen(key) -> has the player ever set it?
--   Settings.Bind(key, get, set): a setting another part of the addon keeps itself (the roll cards: Game/Launcher.lua)
local _, ns = ...

local Settings = {}
ns.Settings = Settings

Settings.DEFAULTS = {
  itemTips = true, -- LOLA's lines in item tooltips
  playerTips = true, -- GearScore and item level in player tooltips
  bagArrows = true, -- arrows in the bags (the game's or Baganator's)
  shopArrows = true, -- arrows at vendors, in loot and the auction house
  gsLines = true, -- GearScore on the character and inspect windows
  rollCards = true, -- cards instead of the game's roll frames; kept by the cards (GroupLoot/Rolls.lua)
  capsSheet = true, -- caps under the character window
  plates = true, -- GearScore beside players' health bars on nameplates (Plater's or the game's)
  inspect = true, -- inspect group members to read their GearScore
  minimap = false, -- the minimap button
  theme = "modern", -- the look: a key of the shared themes (Libs/EvanionUI/Themes.lua)
  lootAltClick = true, -- Alt-click an item in the bags adds it to the loot (Game/Rolls.lua)
  lootChat = true,
  lootPost = true, -- awards, trades and take-backs in raid chat
  lootGargul = true, -- rolls open Gargul's window for those who run it, and its rolls open LOLA's (Game/Gargul.lua)
}

local listeners, bound = {}, {}

local function store()
  local db = _G.LOLA_DB
  if not db then
    return nil
  end
  db.settings = db.settings or {}
  return db.settings
end

function Settings.Bind(key, get, set)
  bound[key] = { get = get, set = set }
end

function Settings.Get(key)
  if bound[key] then
    return bound[key].get()
  end
  local s = store()
  local v = s and s[key]
  if v == nil then
    return Settings.DEFAULTS[key]
  end
  return v
end

-- Chosen(key) -> whether the player has set it, to anything
function Settings.Chosen(key)
  local s = store()
  return s ~= nil and s[key] ~= nil
end

function Settings.Set(key, on)
  local s = store()
  if type(Settings.DEFAULTS[key]) ~= "string" then
    on = on and true or false
  end
  if bound[key] then
    bound[key].set(on)
  elseif s then
    s[key] = on
  end
  for _, fn in ipairs(listeners) do
    fn(key, on)
  end
end

function Settings.OnChange(fn)
  listeners[#listeners + 1] = fn
end
