-- Listing deposits, one record per auction posted (Settings: guildAccounts; Core/Accounts.lua). You pay the deposit
-- with your own gold. When the auction sells its mail gives the deposit back to you; when it expires or is cancelled
-- the deposit is lost. For a guild's auction, what was paid and is not back is what the guild owes you, and the
-- guild's gold you hold (Accounts.Held) counts it.
--
--   AME_DB.accounts.deposits = { {
--     t, char = charKey, itemID, name, qty, hours, account (nil: your own),
--     left    units whose auction has not ended
--     amount  copper paid (nil: worked out, and the item's vendor price is not known yet)
--     back    copper the sales gave back
--     est     true: AME did not see it posted; the amount is worked out from the vendor price
--     ends  = { { t, kind = "refund" | "lost", qty, amount }, ... }
--   }, ... }
local _, ns = ...

local D = {}
ns.Deposits = D

local function list()
  local db = ns.Accounts.Db()
  db.deposits = db.deposits or {}
  return db.deposits
end

-- copper paid for a record and not back
local function owed(d)
  return (d.amount or 0) - (d.back or 0)
end

local function charge(d, sign)
  ns.Accounts.AddGold(d.account, d.char, -sign * owed(d))
end

-- a mail's subject names a stack "Fadeleaf (24)": the item's own name
function D.ItemName(name)
  return (name:gsub("%s*%(%d+%)$", ""))
end

-- an auction was posted and its deposit left your gold. p = { itemID, name, qty, hours, account }
function D.Paid(p, copper, t)
  local d = {
    t = t,
    char = ns.Trading.CharKey(),
    itemID = p.itemID,
    name = p.name,
    qty = p.qty or 1,
    left = p.qty or 1,
    hours = p.hours,
    account = p.account,
    amount = copper,
    back = 0,
    ends = {},
  }
  local l = list()
  l[#l + 1] = d
  charge(d, 1)
  return d
end

local function matches(d, itemID, name)
  if itemID and d.itemID == itemID then
    return true
  end
  d.name = d.name or (d.itemID and ns.ItemCache and ns.ItemCache.Name(d.itemID)) or nil
  return name ~= nil and d.name == name
end

-- The record an ending auction is: the same item and character, posted before it ended. One of the same account
-- first, then one of as many units, then the oldest.
local function pick(itemID, name, units, t, account, anyAccount)
  local char, best, score = ns.Trading.CharKey(), nil, nil
  for _, d in ipairs(list()) do
    if d.left > 0 and d.char == char and d.t <= t and matches(d, itemID, name) then
      local s = ((anyAccount or d.account == account) and 0 or 2) + (d.left == units and 0 or 1)
      if not score or s < score then
        best, score = d, s
      end
    end
  end
  return best
end

-- A sale's mail came (a ledger entry; deposit: what it gives back). -> true when AME saw the auction posted
function D.Sold(e)
  local units, copper = e.qty or 1, e.deposit or 0
  local found = false
  while units > 0 do
    -- (the mail's time is worked out from its days left, and can lie a little before the posting)
    local d = pick(e.itemID, e.name, units, e.t + ns.Trading.SAME_MAIL, e.account)
    if not d then
      break
    end
    found = true
    local n = math.min(units, d.left)
    local back = math.min(copper, owed(d))
    units, copper, d.left = units - n, copper - back, d.left - n
    if back > 0 then
      d.back = d.back + back
      ns.Accounts.AddGold(d.account, d.char, back)
      d.ends[#d.ends + 1] = { t = e.t, kind = "refund", qty = n, amount = back }
    end
  end
  return found
end

-- whose an auction was that AME did not see posted: the guild's when the character carries that item for it, or
-- when the guild's trades are the only ones the ledger has of it; else your own
function D.Whose(itemID, name)
  local A = ns.Accounts
  local guild = A.Guild()
  if not guild then
    return nil
  end
  if itemID and A.Carried(guild, ns.Trading.CharKey(), itemID) > 0 then
    return guild
  end
  local ledger, any = ns.Trading.ledger, false
  for _, e in ipairs(ledger and ledger.db.entries or {}) do
    if (name and e.name == name) or (itemID and e.itemID == itemID) then
      if e.account ~= guild then
        return nil
      end
      any = true
    end
  end
  return any and guild or nil
end

-- the amount of a record AME did not see posted, once the game knows the item's vendor price
local function workOut(d)
  if d.amount then
    return true
  end
  if not d.itemID and d.name then
    d.itemID = ns.Trading.NameResolver()(d.name)
    d.account = d.account or D.Whose(d.itemID, d.name) -- (what you carry for the guild goes by the item)
  end
  local vendor = d.itemID and ns.ItemCache.Get(d.itemID).sellPrice
  if not vendor then
    return false
  end
  d.amount = vendor > 0 and ns.Arbitrage.Deposit(vendor * d.qty, d.house or ns.Quote.HouseFor(), d.hours) or 0
  d.ends[1].amount, d.house = d.amount, nil
  charge(d, 1)
  return true
end

-- Units of an auction came back unsold (expired) or were cancelled: their share of the deposit is lost. Units of an
-- auction AME did not see posted get a record of their own, worked out from the vendor price.
--   listing = { hours, house }: how it was listed, when known
function D.Lost(itemID, name, units, t, listing)
  units = units or 1
  while units > 0 do
    local d = pick(itemID, name, units, t, nil, true)
    if not d then
      break
    end
    local n = math.min(units, d.left)
    local lost = 0
    for _, o in ipairs(d.ends) do
      lost = lost + (o.kind == "lost" and o.amount or 0)
    end
    units, d.left = units - n, d.left - n
    local share = d.left == 0 and owed(d) - lost or math.min(owed(d) - lost, math.floor(d.amount * n / d.qty + 0.5))
    d.ends[#d.ends + 1] = { t = t, kind = "lost", qty = n, amount = share }
  end
  if units > 0 then
    local l = list()
    local d = {
      t = t,
      char = ns.Trading.CharKey(),
      itemID = itemID,
      name = name,
      qty = units,
      left = 0,
      back = 0,
      est = true,
      account = D.Whose(itemID, name),
      hours = listing and listing.hours or ns.Settings:Get("listingHours"),
      house = listing and listing.house or nil,
      ends = { { t = t, kind = "lost", qty = units } },
    }
    l[#l + 1] = d
    workOut(d)
  end
end

-- the same mail read again while its items were taken: a moment later, with fewer items left in it
local function copy(m, seen)
  if m.units <= 0 then
    return true
  end
  for _, x in ipairs(seen) do
    if x ~= m and x.name == m.name and x.units > m.units and math.abs(x.t - m.t) <= 120 then
      return true
    end
  end
  return false
end

-- Expired auctions whose mail AME read without counting their deposits (before the setting was ticked, or before
-- AME followed lost deposits), and amounts that waited for a vendor price. Cheap when there is nothing to do.
function D.CatchUp()
  if not ns.Accounts.Guild() then -- (the guild's name arrives a moment after login)
    return
  end
  local seen, resolve = AME_DB.expiredMail or {}, nil
  for _, m in ipairs(seen) do
    if not m.counted then
      m.counted = true
      if not copy(m, seen) then
        resolve = resolve or ns.Trading.NameResolver()
        local name = D.ItemName(m.name)
        D.Lost(resolve(name), name, m.units, m.t)
      end
    end
  end
  for _, d in ipairs(list()) do
    workOut(d)
  end
end

-- a deposit counts for another account ("me" or nil: your own)
function D.Move(d, account)
  account = account ~= ns.Accounts.ME and account or nil
  if d.account == account then
    return false
  end
  charge(d, -1)
  d.account = account
  charge(d, 1)
  return true
end

-- listed units of an item became an account's (or, account nil, your own again): the deposits of their auctions
-- still running follow, up to that many units
function D.Follow(from, account, char, itemID, units)
  for _, d in ipairs(list()) do
    if d.left > 0 and d.left <= units and d.char == char and d.itemID == itemID and d.account == from then
      units = units - d.left
      D.Move(d, account)
    end
  end
end

-- Deposits as ledger moves: { t, kind = "fee" | "refund" | "lost", itemID, name, qty, amount, est, account, char,
-- deposit = the record }. account: a guild's: all of them; nil (everything) or "me": the lost ones alone.
function D.Moves(account, since, char)
  local out, A = {}, ns.Accounts
  local guild = account and account ~= A.ME
  local function add(d, t, kind, qty, amount)
    if t >= (since or 0) and amount and amount > 0 then
      out[#out + 1] = {
        t = t,
        kind = kind,
        itemID = d.itemID,
        name = d.name,
        qty = qty,
        amount = amount,
        est = d.est,
        account = d.account,
        char = d.char:gsub("^[^:]*:", ""),
        deposit = d,
      }
    end
  end
  for _, d in ipairs(list()) do
    if (not account or (d.account or A.ME) == account) and (not char or d.char:gsub("^[^:]*:", "") == char) then
      if guild and not d.est then
        add(d, d.t, "fee", d.qty, d.amount)
      end
      for _, o in ipairs(d.ends) do
        if guild or o.kind == "lost" then
          add(d, o.t, o.kind, o.qty, o.amount)
        end
      end
    end
  end
  return out
end

-- records are kept as long as the ledger's entries (what they came to stays in the account's gold)
function D.Prune(t)
  local keep = {}
  for _, d in ipairs(list()) do
    if d.t >= t - ns.Accounts.KEEP then
      keep[#keep + 1] = d
    end
  end
  ns.Accounts.Db().deposits = keep
end
