-- The upgrade arrow on vendor and loot item buttons
local load = require("spec.helpers.load")

describe("Arrows", function()
  local ns, hooks, shown
  local function button()
    return {
      CreateTexture = function()
        return {
          SetAtlas = function() end,
          SetPoint = function() end,
          SetShown = function(_, on)
            shown = on
          end,
        }
      end,
    }
  end

  before_each(function()
    hooks = {}
    _G.hooksecurefunc = function(name, fn)
      hooks[name] = fn
    end
    _G.MerchantFrame_UpdateMerchantInfo = function() end
    _G.MerchantFrame = {
      page = 1,
      selectedTab = 1,
      IsShown = function()
        return true
      end,
    }
    _G.GetMerchantItemLink = function(i)
      return i == 1 and "item:3" or nil
    end
    _G.C_Item = {
      GetItemInfoInstant = function(link)
        return tonumber(link:match("item:(%d+)"))
      end,
    }
    _G.CreateFrame = function()
      return { RegisterEvent = function() end, SetScript = function() end }
    end
    for i = 1, 10 do
      _G["MerchantItem" .. i .. "ItemButton"] = button()
    end
    _G.LOLA_DB = {}
    ns = load({ "Core/Settings.lua", "Game/Arrows.lua" })
    ns.Bags = {
      IsUpgrade = function(id)
        return id == 3
      end,
    }
    ns.Arrows.Install()
  end)

  it("marks a vendor's upgrade", function()
    hooks.MerchantFrame_UpdateMerchantInfo()
    assert.is_true(shown)
    assert.is_truthy(_G.MerchantItem1ItemButton.LOLAArrow)
    assert.is_nil(_G.MerchantItem2ItemButton.LOLAArrow) -- no arrow made where none is needed
  end)

  it("hides it with the setting off", function()
    hooks.MerchantFrame_UpdateMerchantInfo()
    ns.Settings.Set("shopArrows", false)
    hooks.MerchantFrame_UpdateMerchantInfo()
    assert.is_false(shown)
  end)

  describe("at the auction house", function()
    local function list(entries)
      local box = { frames = {} }
      function box:IsVisible()
        return true
      end
      function box:ForEachFrame(fn)
        for i, f in ipairs(self.frames) do
          fn(f, i)
        end
      end
      return {
        ScrollBox = box,
        getEntry = function(i)
          return entries[i]
        end,
      }
    end
    local browse, buy, init

    before_each(function()
      init = {}
      _G.ScrollUtil = {
        AddInitializedFrameCallback = function(box, fn, owner)
          init[box] = function(frame, index)
            fn(owner, frame, index)
          end
        end,
      }
      browse = list({ { itemKey = { itemID = 3 } }, { itemKey = { itemID = 4 } } })
      buy = list({ { itemLink = "item:3" } })
      _G.AuctionHouseFrame = { BrowseResultsFrame = { ItemList = browse }, ItemBuyFrame = { ItemList = buy } }
      ns.Arrows.Install()
    end)

    after_each(function()
      _G.ScrollUtil, _G.AuctionHouseFrame = nil, nil
    end)

    -- the game hands over a row's number in the results, not what's for sale
    it("marks the rows with an upgrade", function()
      local up, other, sale = button(), button(), button()
      init[browse.ScrollBox](up, 1)
      init[browse.ScrollBox](other, 2)
      init[buy.ScrollBox](sale, 1)
      assert.is_truthy(up.LOLAArrow)
      assert.is_nil(other.LOLAArrow)
      assert.is_truthy(sale.LOLAArrow)
    end)

    it("leaves a row alone whose listing isn't there yet", function()
      local row = button()
      init[browse.ScrollBox](row, 9)
      assert.is_nil(row.LOLAArrow)
    end)

    it("marks them again after a change", function()
      browse.ScrollBox.frames = { button(), button() }
      ns.Arrows.Refresh()
      assert.is_truthy(browse.ScrollBox.frames[1].LOLAArrow)
      assert.is_nil(browse.ScrollBox.frames[2].LOLAArrow)
    end)
  end)
end)
