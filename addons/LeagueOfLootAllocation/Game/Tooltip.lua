-- LOLA on item tooltips (the Tooltip board): the item level under the name, and LOLA's lines after the game's. On the
-- game's own tooltip and the one a clicked link opens; the item level on what you wear beside them too.
local _, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local function rgb(hex)
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local function addLine(tooltip, text, hex, indent)
  local r, g, b = rgb(hex)
  tooltip:AddLine(text, r, g, b, false, indent or 0)
end

local function nameOf(item)
  return item.link and item.link:match("|h%[(.-)%]|h") or C_Item.GetItemInfo(item.id) or ("item " .. item.id)
end

local function setName(setId)
  return C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setId) or nil
end

local setSizes = {} -- set id -> its pieces, counted once
local function setSize(setId)
  if not LOLA_Data then
    return nil
  end
  setSizes[setId] = setSizes[setId] or ns.Gear.SetSize(setId, LOLA_Data.items)
  return setSizes[setId] > 0 and setSizes[setId] or nil
end

-- the tooltips that show an item: true for those with LOLA's lines, false for the item level alone
local function kindOf(tooltip)
  if tooltip == GameTooltip or tooltip == ItemRefTooltip then
    return true
  end
  for _, name in ipairs({
    "ShoppingTooltip1",
    "ShoppingTooltip2",
    "ItemRefShoppingTooltip1",
    "ItemRefShoppingTooltip2",
  }) do
    if tooltip == _G[name] then
      return false
    end
  end
  return nil
end

-- no item level: bags, shirts, tabards, ammunition
local PLAIN = {
  [""] = true,
  INVTYPE_NON_EQUIP = true,
  INVTYPE_NON_EQUIP_IGNORE = true,
  INVTYPE_BAG = true,
  INVTYPE_QUIVER = true,
  INVTYPE_AMMO = true,
  INVTYPE_BODY = true,
  INVTYPE_TABARD = true,
}

-- LevelOf(data) -> the item level to show for a tooltip's item, or nil: not gear, or the game has written it itself
local function levelOf(data)
  local equipLoc = data and data.id and select(4, C_Item.GetItemInfoInstant(data.id))
  if not equipLoc or PLAIN[equipLoc] then
    return nil
  end
  local own = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemLevel
  for _, line in ipairs(own and data.lines or {}) do
    if line.type == own then
      return nil
    end
  end
  local level = C_Item.GetDetailedItemLevelInfo(data.hyperlink or data.id)
  return level and level > 0 and level or nil
end

local leveled = {} -- tooltip -> its item level is on it
local function addLevel(tooltip, data)
  local level = levelOf(data)
  if level then
    addLine(tooltip, (_G.ITEM_LEVEL or "Item Level %d"):format(level), ns.Lines.COLOR.yellow)
  end
end

-- the game has just written the item's name
local function onName(tooltip)
  if kindOf(tooltip) == nil or leveled[tooltip] or not ns.Settings.Get("itemTips") then
    return
  end
  local info = tooltip.GetProcessingTooltipInfo and tooltip:GetProcessingTooltipInfo()
  local data = info and info.tooltipData
  if data and data.type == Enum.TooltipDataType.Item then
    leveled[tooltip] = true
    addLevel(tooltip, data)
  end
end

local shiftable = {} -- tooltip -> it has lines that Shift adds to

local function onItem(tooltip, data)
  local kind, done = kindOf(tooltip), leveled[tooltip]
  leveled[tooltip], shiftable[tooltip] = nil, nil
  if kind == nil or not ns.Settings.Get("itemTips") then
    return
  end
  local id = data and data.id
  if not id then
    return
  end
  if not done then -- a name line the game did not mark as one
    addLevel(tooltip, data)
  end
  if not kind then
    return
  end
  -- loot by rolls: who reserved it (board "Loot in chat")
  local reserved = ns.LootRolls and ns.LootRolls.TipLine(id)
  local _, link = tooltip:GetItem()
  local item, rows = ns.State.Evaluate(id, link)
  local judged = item and #rows > 0
  if not reserved and not judged then
    return
  end
  tooltip:AddLine(" ")
  if reserved then
    addLine(tooltip, reserved, ns.Lines.COLOR.yellow)
  end
  if not judged then
    return
  end
  shiftable[tooltip] = true
  local lines = ns.Lines.Build(item, rows, {
    nameOf = nameOf,
    setName = setName,
    setSize = setSize,
    needs = function(row)
      return ns.State.Needs(item, row)
    end,
    lost = function(row)
      return ns.Gear.Lost(row.context, item, row, LOLA_Data and LOLA_Data.setBonuses)
    end,
    source = LOLA_Data and ns.Sources.First(item, LOLA_Data, ns.State.Character().faction),
    detail = IsShiftKeyDown(),
  })
  for _, line in ipairs(lines) do
    addLine(tooltip, line.text, line.color, line.indent)
  end
end

-- Shift pressed or let go: the tooltip is written again, with or without the details
local function onModifier(_, _, key)
  if key ~= "LSHIFT" and key ~= "RSHIFT" then
    return
  end
  if shiftable[GameTooltip] and GameTooltip:IsShown() and GameTooltip.RefreshDataNextUpdate then
    GameTooltip:RefreshDataNextUpdate()
  end
  if shiftable[ItemRefTooltip] and ItemRefTooltip:IsShown() and ItemRefTooltip.RefreshData then
    ItemRefTooltip:RefreshData()
  end
end

function Tooltip.Install()
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItem)
  local name = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemName
  if name and TooltipDataProcessor.AddLinePostCall then
    TooltipDataProcessor.AddLinePostCall(name, onName)
  end
  for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
    tooltip:HookScript("OnTooltipCleared", function(self)
      leveled[self], shiftable[self] = nil, nil
    end)
  end
  local frame = CreateFrame("Frame")
  frame:SetScript("OnEvent", onModifier)
  frame:RegisterEvent("MODIFIER_STATE_CHANGED")
end
