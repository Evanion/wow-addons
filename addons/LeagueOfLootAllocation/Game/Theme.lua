-- The theme picked in Settings (Look), put on everything LOLA draws: its windows, the roll cards, the box under the
-- character window. Applied when the addon loads and, at once, when the choice changes.
local _, ns = ...

local Theme = {}
ns.Theme = Theme

-- Use(): the colours and fonts for what is drawn from here on
function Theme.Use()
  local name = Theme.trying or ns.Settings.Get("theme")
  ns.Kit.Use(name)
  local cards = ns.GroupLoot
  if cards and cards.UseTheme then
    cards.UseTheme(name)
  end
end

-- Change(): the choice changed: every frame is made again, since a frame keeps the look it was made with
function Theme.Change()
  Theme.Use()
  ns.Layout.Reset()
  ns.Kit.DressWindows()
  ns.Window:Refresh()
  ns.Welcome.Refresh()
  ns.LootWindow.Redraw()
  ns.CharCaps.Refresh()
end

-- Try(name): LOLA in that look, without saving it (the look picker, until a look is used there)
function Theme.Try(name)
  Theme.trying = name
  Theme.Change()
end
