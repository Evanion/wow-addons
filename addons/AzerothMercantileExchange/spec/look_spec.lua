-- AME in the Fantasy look: the real addon in the stubbed client, with the game's window art there
local wow = require("spec.helpers.wow")

local haveLibs = io.open("Libs/LibDeflate/LibDeflate.lua", "r")
if haveLibs then
  haveLibs:close()
end

describe("the look", function()
  if not haveLibs then
    pending("Libs missing; run scripts/fetch-libs.sh")
    return
  end

  local env, ns, kept

  local function stub(name, value)
    kept[#kept + 1] = { name, _G[name] }
    _G[name] = value
  end

  local function boot(look)
    kept = {}
    env = wow.install()
    stub("CreateColor", function(...)
      return { ... }
    end)
    stub("NineSliceUtil", {
      GetLayout = function(name)
        return name
      end,
      -- the game's: a texture for each piece, as fields of the frame
      ApplyLayout = function(frame)
        for _, name in ipairs({
          "TopLeftCorner",
          "TopRightCorner",
          "BottomLeftCorner",
          "BottomRightCorner",
          "TopEdge",
          "BottomEdge",
          "LeftEdge",
          "RightEdge",
          "Center",
        }) do
          frame[name] = frame:CreateTexture()
        end
      end,
    })
    stub("EvanionLooks", nil)
    ns = wow.loadAddon("AzerothMercantileExchange.toc", "AzerothMercantileExchange")
    if look then
      _G.AME_DB = { settings = { look = look } }
    end
    env:fire("ADDON_LOADED", "AzerothMercantileExchange")
    env:fire("PLAYER_LOGIN")
  end

  after_each(function()
    local reported = ns.AME.reported or {}
    ns.AME.reported = {}
    for i = #kept, 1, -1 do
      _G[kept[i][1]] = kept[i][2]
    end
    env:restore()
    assert.same({}, reported)
  end)

  it("is Modern until one is picked", function()
    boot()
    assert.equals("modern", ns.Kit.name)
    ns.App:Show()
    assert.is_nil((ns.Kit.Edge(ns.App.frame)))
    assert.is_true(ns.App.renderer:Frame("app.title").close:IsShown())
  end)

  it("draws every tab in Fantasy, with the name and the close button in the metal's strip", function()
    boot("fantasy")
    env.npcFaction = "Horde"
    env:fire("AUCTION_HOUSE_SHOW")
    ns.App:Show()
    for _, tab in ipairs({ "home", "market", "item", "crafting", "guild", "portfolio", "guide", "settings" }) do
      ns.App:Go(tab)
      env:advance(1)
      assert.equals(tab, ns.App:Current())
    end
    assert.is_not_nil((ns.Kit.Edge(ns.App.frame)))
    local title = ns.App.renderer:Frame("app.title")
    for _, part in ipairs({ "logo", "brand", "close", "mark" }) do
      assert.is_false(title[part]:IsShown(), part)
    end
  end)

  it("changes at once from Settings, both ways, and keeps the market's accent", function()
    boot()
    ns.App:Show()
    ns.App:Go("settings")
    env:advance(1)
    local before = ns.App.renderer:Frame("app.title")
    local panel = { unpack(ns.Kit.C("panel")) }
    local accent = { unpack(ns.Kit.Accent()) }
    local old = { unpack(ns.Widgets.COLORS.panel) }

    ns.Settings:Set("look", "fantasy")
    ns.SettingsScreen.EFFECTS.look()
    env:advance(1)
    assert.are_not.equal(before, ns.App.renderer:Frame("app.title"))
    assert.are_not.same(panel, ns.Kit.C("panel"))
    assert.are_not.same(old, ns.Widgets.COLORS.panel)
    assert.same(accent, ns.Kit.Accent())
    assert.is_not_nil((ns.Kit.Edge(ns.App.frame)))

    ns.Settings:Set("look", "modern")
    ns.SettingsScreen.EFFECTS.look()
    env:advance(1)
    assert.same(panel, ns.Kit.C("panel"))
    assert.same(old, ns.Widgets.COLORS.panel)
    assert.is_nil((ns.Kit.Edge(ns.App.frame)))
  end)

  it("can be set by another addon's look picker", function()
    boot()
    _G.EvanionLooks.AME("fantasy")
    assert.equals("fantasy", ns.Settings:Get("look"))
    assert.equals("fantasy", ns.Kit.name)
  end)
end)
