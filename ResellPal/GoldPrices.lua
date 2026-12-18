-- What an item is worth to you, and where it sells best.
-- Auction prices, best source first:
--   1. ResellPal's hourly data (what items really SOLD for, and how many a day)
--   2. CashPal's lowest listing (your own scans, guild shares, the hourly update)
--   3. the farm data's own snapshot, taken when it was built (old, so marked as such)
-- The vendor price always comes from the farm data or the game.
local _, ns = ...
local U = ns.Gold.U
local P = {}
ns.Gold.Prices = P

P.CUT = 0.95            -- the auction house keeps 5%
P.SNAPSHOT_OLD = 3 * 86400

local decoded = {}
-- The farm data's record of an item: { name, quality, vendor, bop, snap, snapDay }
function P.Item(id)
	local d = decoded[id]
	if d ~= nil then return d or nil end
	local s = ns.GoldData.items and ns.GoldData.items[id]
	if not s then decoded[id] = false return nil end
	local name, q, v, bop, snap, day = strsplit("|", s)
	d = { name = name, quality = tonumber(q) or 1, vendor = tonumber(v) or 0, bop = bop == "1",
		snap = tonumber(snap), snapDay = tonumber(day) }
	decoded[id] = d
	return d
end

-- Names, quality and vendor price come from the game; GoldData only fills in
-- while the game is still loading an item (Forever changes items often).
function P.Name(id)
	local name = U.GetItemInfo(id)
	if not name and C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(id) end
	if not name then U.Ask(id) end
	return name or ("item " .. id)
end

function P.Quality(id)
	local _, _, q = U.GetItemInfo(id)
	if q then return q end
	local d = P.Item(id)
	return d and d.quality or 1
end

function P.Vendor(id)
	local v = tonumber((select(11, U.GetItemInfo(id))))
	if v then return v end
	local d = P.Item(id)
	return d and d.vendor or 0
end

-- ResellPal's line for an item: sold per day (week), sold median (week),
-- sold per day (last day), sold median (last day).
local function Resell(id)
	local data = rawget(_G, "ResellPalData")
	local s = type(data) == "table" and type(data.items) == "table" and data.items[id]
	if type(s) ~= "string" then return nil end
	local a, b, c, d = s:match("^([%d.]+),([%d.]+),([%d.]+),([%d.]+)")
	a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
	if not b or b <= 0 then return nil end
	-- the cautious one of the week and the last day, so a crashing market isn't priced at last week's level
	local price = (d and d > 0) and math.min(b, d) or b
	return price, a, (type(data.t) == "number" and data.t) or nil
end

local function Cash(id)
	local api = rawget(_G, "CashPalAPI")
	if type(api) ~= "table" or type(api.AuctionPrice) ~= "function" then return nil end
	local ok, price, seen = pcall(api.AuctionPrice, id)
	if ok and tonumber(price) and price > 0 then return tonumber(price), tonumber(seen) end
	return nil
end

-- { ah = copper you get per item after the cut (or nil), perDay = sales a day (or nil),
--   vendor = copper, bop = true when it can't be sold, src = "ResellPal"/"CashPal"/"snapshot", old = true }
local cache, cacheT = {}, 0
function P.Get(id)
	local now = GetTime and GetTime() or 0
	if now - cacheT > 30 then cache = {}; cacheT = now end
	local c = cache[id]
	if c then return c end
	local d = P.Item(id)
	c = { vendor = P.Vendor(id), bop = d and d.bop or false }
	if not c.bop then
		local price, perDay, t = Resell(id)
		if price then
			c.ah, c.perDay, c.src, c.t = price * P.CUT, perDay, "ResellPal", t
		else
			local cp, seen = Cash(id)
			if cp then
				c.ah, c.src, c.t = cp * P.CUT, "CashPal", seen
			elseif d and d.snap then
				c.ah, c.perDay, c.src, c.t = d.snap * P.CUT, d.snapDay, "snapshot", ns.GoldData.PRICES_AT
			end
		end
		if c.t and U.Now() - c.t > P.SNAPSHOT_OLD then c.old = true end
	end
	cache[id] = c
	return c
end

function P.Flush() cache = {} end

-- Worth of `units` items when you farm `perHour` of them an hour: the auction
-- house only takes so many a day, the rest goes to the vendor.
-- Returns copper, and a note when the market caps it.
P.SHARE = 0.5     -- of one day's sales you can expect to sell from an hour's farming
function P.Worth(id, perHour)
	local c = P.Get(id)
	local ah = c.ah or 0
	if ah <= c.vendor then return perHour * c.vendor, nil, "vendor" end
	if c.perDay and c.perDay > 0 then
		local room = math.max(1, c.perDay * P.SHARE)
		if perHour > room then
			return room * ah + (perHour - room) * c.vendor, room, "ah"
		end
	end
	return perHour * ah, nil, "ah"
end

-- The better place to sell one item: "ah" or "vendor" (or nil when it's worth nothing)
function P.Best(id)
	local c = P.Get(id)
	if c.ah and c.ah > c.vendor * 1.1 and c.ah >= 10 then return "ah", c.ah end
	if c.vendor > 0 then return "vendor", c.vendor end
	if c.ah then return "ah", c.ah end
	return nil, 0
end

function P.SourceText(c)
	if not c.src then return "no auction price known" end
	if c.src == "ResellPal" then return "sold price (ResellPal)" end
	if c.src == "CashPal" then return "lowest listing (CashPal)" end
	return "price from " .. (ns.GoldData.PRICES_AT and date and date("%b %d", ns.GoldData.PRICES_AT) or "an old snapshot")
end
