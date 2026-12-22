-- Finished trades said in raid chat by whoever hands out the loot (Settings, Raid loot: lootChat; board "Loot in
-- chat"). The window's contents are read each time a side accepts, as they are gone once the trade is done; the
-- game then says ERR_TRADE_COMPLETE. Core/Loot/Trades.lua writes the lines.
local _, ns = ...

local TradeLog = {}
ns.TradeLog = TradeLog

local SLOTS = 6 -- the seventh is shown for an enchant and stays its owner's
local trade -- { partner, mine, theirs, told }: the open trade, or the last one

local function side(getInfo, getLink, money)
  local s = { items = {}, money = money or 0 }
  for i = 1, SLOTS do
    local name, _, n, quality = getInfo(i)
    local link = name and getLink(i)
    if link then
      s.items[#s.items + 1] = { link = link, n = n, quality = quality, id = tonumber(link:match("item:(%d+)")) }
    end
  end
  return s
end

local function read()
  if not trade or trade.done then
    return
  end
  local mine = side(GetTradePlayerItemInfo, GetTradePlayerItemLink, GetPlayerTradeMoney())
  local theirs = side(GetTradeTargetItemInfo, GetTradeTargetItemLink, GetTargetTradeMoney())
  if #mine.items + #theirs.items > 0 or mine.money + theirs.money > 0 then
    trade.mine, trade.theirs = mine, theirs -- an emptied window is the trade ending, not its contents
  end
end

local function complete()
  if not (trade and trade.mine) or trade.done then
    return
  end
  trade.done = true
  if IsInRaid() and ns.LootRolls.CanAdd() and ns.Trades.Worth(trade.mine, trade.theirs) then
    for _, line in ipairs(ns.Trades.Lines(trade.partner, trade.mine, trade.theirs)) do
      ns.Loot.Tell(line)
    end
    trade.told = true
  end
  for _, it in ipairs(trade.theirs.items) do
    ns.LootRolls.Returned(trade.partner, it.id, trade.told) -- a won item, given back
  end
end

-- Told(id, player) -> whether the last trade's lines named this item, given to them
function TradeLog.Told(id, player)
  if trade and trade.told and trade.partner == player then
    for _, it in ipairs(trade.mine.items) do
      if it.id == id then
        return true
      end
    end
  end
  return false
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, _, text)
  if event == "TRADE_SHOW" then
    local partner = ns.Comm.UnitFull("NPC")
    trade = partner and { partner = partner } or nil
  elseif event == "TRADE_ACCEPT_UPDATE" then
    read()
  elseif event == "UI_INFO_MESSAGE" then
    if not (issecretvalue and issecretvalue(text)) and text == _G.ERR_TRADE_COMPLETE then
      complete()
    end
  end
end)

function TradeLog.Install()
  for _, e in ipairs({ "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "UI_INFO_MESSAGE" }) do
    frame:RegisterEvent(e)
  end
end
