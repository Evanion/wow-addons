-- The look picked in Settings (Look): Modern or Fantasy (Libs/EvanionUI/Themes.lua). Used when AME's settings load and,
-- at once, when the choice changes, in AME's window and its panels beside the game's.
--   Look.Use()      the colours and fonts for what is drawn from here on
--   Look.Change()   the choice changed: what is on screen is drawn again
--   Look.Offer()    LOLA's look picker can set AME's look too (Libs/EvanionUI/Looks.lua)
local _, ns = ...

local Look = {}
ns.Look = Look

function Look.Use()
  local name = ns.Settings:Get("look")
  ns.Kit.Use(name)
  ns.Kit.ApplyFonts()
  ns.Widgets.UseLook(name)
end

function Look.Change()
  Look.Use()
  ns.Kit.DressWindows()
  ns.Kit.DressPanels()
  ns.Kit.listeners = {} -- those of the widgets that go
  ns.Layout.Reset() -- a widget keeps the look it was made in: they are all made again
  if ns.UI and ns.UI.ApplyTheme then
    ns.UI.ApplyTheme()
  end
  if ns.App and ns.App.Redraw then
    ns.App:Redraw()
  end
end

function Look.Offer()
  ns.Looks.Offer("AME", function(name)
    ns.Settings:Set("look", name)
    Look.Change()
  end)
end
