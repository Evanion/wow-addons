-- LOLA on item tooltips (Game/Tooltip.lua): the item level under the name, the block after the game's lines, Shift.
local load = require("spec.helpers.load")

describe("An item's tooltip", function()
  local ns, saved, tip, worn, shift, onName, onItem, onEvent, equipLoc, on, reserved, rows
  local NAME, OWN_LEVEL = 22, 31

  local function set(name, value)
    saved[name] = saved[name] or { _G[name] }
    _G[name] = value
  end

  local function tooltip()
    local t = { lines = {}, scripts = {}, refreshed = 0 }
    function t:AddLine(text)
      self.lines[#self.lines + 1] = text
    end
    function t:HookScript(name, fn)
      self.scripts[name] = fn
    end
    function t:GetProcessingTooltipInfo()
      return { tooltipData = self.data }
    end
    function t.GetItem()
      return "Robe", "link"
    end
    function t.IsShown()
      return true
    end
    function t:RefreshDataNextUpdate()
      self.refreshed = self.refreshed + 1
    end
    t.RefreshData = t.RefreshDataNextUpdate
    return t
  end

  -- the game writes a tooltip: its name, its other lines, then the calls after it
  local function show(t, marked, lines)
    t.lines, t.data = { "Robe" }, { type = 0, id = 7, hyperlink = "link", lines = lines or {} }
    if marked then
      onName(t, { type = NAME })
    end
    t.lines[#t.lines + 1] = "Binds when picked up"
    onItem(t, t.data)
    return t.lines
  end

  before_each(function()
    saved, shift, equipLoc, on, reserved, rows = {}, false, "INVTYPE_ROBE", true, nil, {}
    tip, worn = tooltip(), tooltip()
    set("GameTooltip", tip)
    set("ItemRefTooltip", tooltip())
    set("ShoppingTooltip1", worn)
    set("LOLA_Data", nil)
    set("IsShiftKeyDown", function()
      return shift
    end)
    set("ITEM_LEVEL", "Item Level %d")
    set("C_Item", {
      GetItemInfoInstant = function()
        return 7, "", "", equipLoc
      end,
      GetDetailedItemLevelInfo = function()
        return 63
      end,
    })
    set("Enum", { TooltipDataType = { Item = 0 }, TooltipDataLineType = { ItemName = NAME, ItemLevel = OWN_LEVEL } })
    set("TooltipDataProcessor", {
      AddTooltipPostCall = function(_, fn)
        onItem = fn
      end,
      AddLinePostCall = function(_, fn)
        onName = fn
      end,
    })
    set("CreateFrame", function()
      return {
        SetScript = function(_, _, fn)
          onEvent = fn
        end,
        RegisterEvent = function() end,
      }
    end)
    ns = load({ "Core/Lines.lua", "Game/Tooltip.lua" })
    ns.Settings = {
      Get = function()
        return on
      end,
    }
    ns.LootRolls = {
      TipLine = function()
        return reserved
      end,
    }
    ns.State = {
      Evaluate = function()
        return { id = 7 }, rows
      end,
      Character = function()
        return {}
      end,
      Needs = function() end,
    }
    ns.Gear = {
      Lost = function()
        return {}
      end,
      ItemScore = function()
        return 24, 0
      end,
    }
    ns.Specs = {
      Name = function()
        return "Restoration"
      end,
    }
    ns.Tooltip.Install()
  end)

  after_each(function()
    for name, value in pairs(saved) do
      _G[name] = value[1]
    end
  end)

  it("has the item level under the name, also on what you wear", function()
    assert.same({ "Robe", "Item Level 63", "Binds when picked up" }, show(tip, true))
    assert.same({ "Robe", "Item Level 63", "Binds when picked up" }, show(tip, true)) -- and once each time
    assert.same({ "Robe", "Item Level 63", "Binds when picked up" }, show(worn, true))
  end)

  it("has it after the game's lines when the name is not marked", function()
    assert.same({ "Robe", "Binds when picked up", "Item Level 63" }, show(tip, false))
  end)

  it("has none for a bag, when the game writes its own, on other tooltips, or with the setting off", function()
    local plain = { "Robe", "Binds when picked up" }
    assert.same(plain, show(tip, true, { { type = OWN_LEVEL } }))
    assert.same(plain, show(tooltip(), true))
    equipLoc = "INVTYPE_BAG"
    assert.same(plain, show(tip, true))
    equipLoc, on = "INVTYPE_ROBE", false
    assert.same(plain, show(tip, true))
  end)

  it("has LOLA's lines after a gap, who reserved it first, and none of them on what you wear", function()
    reserved = "Reserved by Wren"
    assert.same({ "Robe", "Item Level 63", "Binds when picked up", " ", "Reserved by Wren" }, show(tip, true))
    rows[1] = { context = { name = "Resto" }, delta = 6.8, replaced = {} }
    assert.same({ " ", "Reserved by Wren", "When Equipped", "+6.8 Resto" }, { unpack(show(tip, true), 4) })
    assert.equal(3, #show(worn, true))
  end)

  it("has the details while Shift is held, and is written again when Shift changes", function()
    show(tip, true)
    onEvent(nil, "MODIFIER_STATE_CHANGED", "LSHIFT")
    assert.equal(0, tip.refreshed) -- nothing of LOLA's that Shift adds to
    rows[1] = { context = { name = "Resto" }, delta = 6.8, replaced = {} }
    show(tip, true)
    onEvent(nil, "MODIFIER_STATE_CHANGED", "LCTRL")
    assert.equal(0, tip.refreshed)
    onEvent(nil, "MODIFIER_STATE_CHANGED", "LSHIFT")
    assert.equal(1, tip.refreshed)
    shift = true
    assert.same({ "Fills an empty slot", "Score 24.0 for Restoration" }, { unpack(show(tip, true), 7) })
  end)
end)
