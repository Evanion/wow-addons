-- What a finished trade is said as in raid chat (board "Loot in chat"). Pure.
--   side = { items = { { link, n, quality, id } }, money = copper }
--   Trades.Worth(mine, theirs) -> whether the raid should hear of it: gold, or an uncommon or better item
--   Trades.Lines(partner, mine, theirs) -> { line, ... }, each short enough for a chat message:
--     "I gave [A] to Velise."  "Velise gave me 500g."  "I traded [A] to Velise for 500g."
--     "Velise traded me [A] for 500g."
--   Trades.Money(copper) -> "12g 50s"
local _, ns = ...

local Trades = {}
ns.Trades = Trades

-- an award waits this long for its trade: later the item has gone another way (mail), and another copy in the bags
-- is not theirs
Trades.WAIT = 12 * 3600

-- Owed(awarded, player, now) -> the items awarded to a player and not handed over yet.
-- awarded = { { it = { id, award }, t }, ... }
function Trades.Owed(awarded, player, now)
  local out = {}
  for _, a in ipairs(awarded) do
    local award = a.it.award
    if award and award.p == player and not award.traded and now - a.t < Trades.WAIT then
      out[#out + 1] = a.it
    end
  end
  return out
end

-- Given(awarded, id, player, now): an item went to its winner from the boss's loot: no trade is waited for
function Trades.Given(awarded, id, player, now)
  for _, it in ipairs(Trades.Owed(awarded, player, now)) do
    if it.id == id then
      it.award.traded = true
      return
    end
  end
end

Trades.QUALITY = 2 -- uncommon: water, food and reagents that change hands are not news
Trades.MAX = 255 -- a chat message's length; a link cut in half is refused by the game

function Trades.Money(copper)
  local parts = {}
  for _, c in ipairs({ { 10000, "g" }, { 100, "s" }, { 1, "c" } }) do
    local n = math.floor(copper / c[1])
    copper = copper - n * c[1]
    if n > 0 then
      parts[#parts + 1] = n .. c[2]
    end
  end
  return table.concat(parts, " ")
end

function Trades.Worth(mine, theirs)
  for _, side in ipairs({ mine, theirs }) do
    if side.money > 0 then
      return true
    end
    for _, it in ipairs(side.items) do
      if (it.quality or 0) >= Trades.QUALITY then
        return true
      end
    end
  end
  return false
end

-- what one side gives, one text per thing
local function things(side)
  local out = {}
  for _, it in ipairs(side.items) do
    out[#out + 1] = it.link .. ((it.n or 1) > 1 and (" x" .. it.n) or "")
  end
  if side.money > 0 then
    out[#out + 1] = Trades.Money(side.money)
  end
  return out
end

-- "I gave ... to Velise.", as many lines as the length asks for
local function gave(lines, list, format)
  local room = Trades.MAX - #format("")
  local text
  for _, t in ipairs(list) do
    if text and #text + 2 + #t > room then
      lines[#lines + 1], text = format(text), nil
    end
    text = text and (text .. ", " .. t) or t
  end
  if text then
    lines[#lines + 1] = format(text)
  end
end

function Trades.Lines(partner, mine, theirs)
  local a, b = things(mine), things(theirs)
  if #a > 0 and #b > 0 then
    local ours, others = table.concat(a, ", "), table.concat(b, ", ")
    local line
    if #mine.items == 0 and #theirs.items > 0 then
      line = ("%s traded me %s for %s."):format(partner, others, ours)
    else
      line = ("I traded %s to %s for %s."):format(ours, partner, others)
    end
    if #line <= Trades.MAX then
      return { line }
    end
  end
  local lines = {}
  gave(lines, a, function(text)
    return ("I gave %s to %s."):format(text, partner)
  end)
  gave(lines, b, function(text)
    return ("%s gave me %s."):format(partner, text)
  end)
  return lines
end
