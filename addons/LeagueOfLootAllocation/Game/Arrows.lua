-- The upgrade arrow (the bags' own green arrow) on item buttons in the vendor, loot and auction house windows
-- (the Bags board). The bags have it in Game/Bags.lua.
local _, ns = ...

local Arrows = {}
ns.Arrows = Arrows

local function mark(button, id, link)
  if not button then
    return
  end
  local up = id and ns.Settings.Get("shopArrows") and ns.Bags.IsUpgrade(id, link) == true
  if up and not button.LOLAArrow then
    local t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetAtlas("bags-greenarrow", true)
    t:SetPoint("TOPLEFT", 1, -1)
    button.LOLAArrow = t
  end
  if button.LOLAArrow then
    button.LOLAArrow:SetShown(up)
  end
end

local function idOf(link)
  return link and C_Item.GetItemInfoInstant(link)
end

-- the vendor: ten item buttons a page
local function merchant()
  if not MerchantFrame or not MerchantFrame:IsShown() or MerchantFrame.selectedTab ~= 1 then
    return
  end
  local per = MERCHANT_ITEMS_PER_PAGE or 10
  for i = 1, per do
    local index = (MerchantFrame.page - 1) * per + i
    local link = GetMerchantItemLink(index)
    mark(_G["MerchantItem" .. i .. "ItemButton"], idOf(link), link)
  end
end

local function loot(_, frame)
  local link = frame.GetSlotIndex and GetLootSlotLink(frame:GetSlotIndex())
  mark(frame.Item, idOf(link), link)
end

local hooked = {} -- [a list's ScrollBox] = the list

-- A row of the auction house's lists is its number in the results; the list's getEntry gives what's for sale there.
local function auction(list, frame, index)
  local data = index and list.getEntry and list.getEntry(index)
  local link = data and data.itemLink
  local id = (data and data.itemKey and data.itemKey.itemID) or idOf(link)
  mark(frame, id, link)
end

local function hookList(list)
  local box = list and list.ScrollBox
  if box and not hooked[box] and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
    hooked[box] = list
    ScrollUtil.AddInitializedFrameCallback(box, function(_, frame, index)
      auction(list, frame, index)
    end, Arrows)
  end
end

local function auctionHouse()
  local ah = _G.AuctionHouseFrame
  if ah then
    hookList(ah.BrowseResultsFrame and ah.BrowseResultsFrame.ItemList)
    hookList(ah.ItemBuyFrame and ah.ItemBuyFrame.ItemList)
  end
end

-- Refresh(): again, after the gear or the sets changed
function Arrows.Refresh()
  merchant()
  local boxes = { _G.LootFrame and _G.LootFrame.ScrollBox }
  for box in pairs(hooked) do
    boxes[#boxes + 1] = box
  end
  for _, box in ipairs(boxes) do
    if box:IsVisible() then
      box:ForEachFrame(function(frame, index)
        if box == (_G.LootFrame and _G.LootFrame.ScrollBox) then
          loot(nil, frame)
        else
          auction(hooked[box], frame, index)
        end
      end)
    end
  end
end

function Arrows.Install()
  if MerchantFrame_UpdateMerchantInfo then
    hooksecurefunc("MerchantFrame_UpdateMerchantInfo", merchant)
  end
  if _G.LootFrame and _G.LootFrame.ScrollBox and ScrollUtil then
    ScrollUtil.AddInitializedFrameCallback(_G.LootFrame.ScrollBox, loot, Arrows)
  end
  auctionHouse()
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_LOADED") -- the auction house loads when first opened
  f:SetScript("OnEvent", function(_, _, name)
    if name == "Blizzard_AuctionHouseUI" then
      auctionHouse()
    end
  end)
end
