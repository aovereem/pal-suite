-- The last auction house price of every item, newest wins, from:
--   your own full scan (the whole auction house in one request, once every 15
--   minutes, saved per realm and faction),
--   the hourly file the fetcher on your PC writes (ApiData.lua), so prices are
--   there before you ever open the auction house, and
--   guildies running CashPal, who share what they saw (Share.lua).
-- Each item is kept as one string "lowest,goingRate,quantity,seen,changed,source":
-- seen is when that price was last seen, changed is when it last moved (only
-- moved prices are shared), source is "s" (your scan), "f" (fetch) or a guildie's name.
local _, ns = ...
local U = ns.U
local P = {}
ns.P = P

local COOLDOWN = 15 * 60
local CHUNK = 1500 -- scan entries read per frame, so a big house does not freeze the game

-- The fetcher's houses, by faction, so an alt on the other side ignores them.
local FACTION_HOUSES = {
	Horde = { [113] = true, [114] = true, [120] = true, [124] = true, [115] = true },
	Alliance = { [110] = true, [111] = true, [119] = true, [123] = true, [112] = true },
}

function P.Now() return (GetServerTime and GetServerTime()) or time() end

local function Api()
	local d = CashPalApiData
	if not (d and d.items and d.t) then return nil end
	local mine = FACTION_HOUSES[UnitFactionGroup("player") or ""]
	if mine and not mine[d.house] then return nil end
	return d
end

local function Parse(s)
	local min, rate, qty, seen, changed, src = s:match("^(%d+),(%d+),(%d+),(%d+),(%d+),(.*)$")
	if not min then return nil end
	return { min = tonumber(min), rate = tonumber(rate), qty = tonumber(qty), t = tonumber(seen), c = tonumber(changed), src = src }
end
P.Parse = Parse

-- A real move, worth telling guildies about: a new lowest price, or a quarter more or fewer listed.
local function Moved(old, min, qty)
	if old.min ~= min then return true end
	return math.abs(qty - old.qty) > math.max(2, old.qty * 0.25)
end

-- Stores a price seen at time t, unless what we have is as new. Returns true when stored.
function P.Ingest(r, id, min, rate, qty, t, src)
	local s = r.prices[id]
	local old = s and Parse(s)
	if old and old.t >= t then return false end
	local c = (old and not Moved(old, min, qty)) and old.c or t
	r.prices[id] = ("%d,%d,%d,%d,%d,%s"):format(min, rate, qty, t, c, src)
	return true
end

-- Brings the old layout (one table per source) and a new fetch file into r.prices.
local function Merge(r)
	if r.items then -- before 1.2: r.items[id] = "min,rate,qty" from the scan at r.scanT
		for id, v in pairs(r.items) do
			local min, rate, qty = v:match("^(%d+),(%d+),(%d+)")
			if min then P.Ingest(r, id, tonumber(min), tonumber(rate), tonumber(qty), r.scanT or 0, "s") end
		end
		r.items = nil
		r.synced = math.max(r.synced or 0, r.scanT or 0)
	end
	local d = Api()
	if d and d.t > (r.apiT or 0) then
		for id, v in pairs(d.items) do
			local min, rate, qty = v:match("^(%d+),(%d+),(%d+)")
			if min then P.Ingest(r, id, tonumber(min), tonumber(rate), tonumber(qty), d.t, "f") end
		end
		r.apiT = d.t
		r.synced = math.max(r.synced or 0, d.t) -- a whole house as of d.t
	end
end

local realmCache
function P.Realm()
	local key = (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")
	local r = ns.db.realms[key]
	if not r then
		r = { lastRequest = 0, scanT = 0 }
		ns.db.realms[key] = r
	end
	r.prices = r.prices or {}
	if realmCache ~= r or (CashPalApiData and CashPalApiData.t ~= r.apiT) then
		realmCache = r
		Merge(r)
	end
	return r
end

-- When each source was last updated (nil when there is none).
function P.ScanTime() local t = P.Realm().scanT; return t and t > 0 and t or nil end
function P.ApiTime() local d = Api(); return d and d.t end

local SOURCES = { s = "your scan", f = "hourly update" }
local parsed = {} -- [string] = table, so repeat tooltips parse nothing
-- { min, rate, qty, t, source } for an item, nil when nothing was ever seen. A price
-- that is no longer listed stays: the last one seen is still the best guide there is.
function P.Last(id)
	local s = P.Realm().prices[id]
	if not s then return nil end
	local p = parsed[s]
	if not p then
		p = Parse(s)
		if not p then return nil end
		p.source = SOURCES[p.src] or ("guild: " .. p.src)
		parsed[s] = p
	end
	return p
end

---------------------------------------------------------------------------
-- The full scan
---------------------------------------------------------------------------

function P.CooldownLeft()
	return math.max(0, P.Realm().lastRequest + COOLDOWN - time())
end

function P.Scan()
	if not ns.atAH then U.Print("open the auction house first"); return end
	if P.busy then return end
	local left = P.CooldownLeft()
	if left > 0 then
		U.Print(("the full scan is allowed again in %dm %ds"):format(math.floor(left / 60), left % 60))
		return
	end
	if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
		U.Print("this client has no full scan (C_AuctionHouse.ReplicateItems)")
		return
	end
	P.Realm().lastRequest = time()
	P.requested = true
	if ns.ScanBar then ns.ScanBar.Set("CashPal", 0, "Waiting for the auction house to send its scan...") end
	C_AuctionHouse.ReplicateItems()
	U.Print("scanning the auction house...")
end

-- The list can arrive in more than one burst; read it once it has settled.
local settleTimer
function P.OnReplicate()
	if not P.requested then return end
	if settleTimer then settleTimer:Cancel() end
	settleTimer = C_Timer.NewTimer(2, function() U.Guard("reading the scan", P.Read) end)
end

function P.Read()
	settleTimer = nil
	if P.busy then return end
	P.requested, P.busy = false, true
	local total = C_AuctionHouse.GetNumReplicateItems()
	local byItem = {} -- itemID -> { { unitPrice, count }, ... }
	local bySuffix = {} -- "itemID:bonus" -> { lowest price, how many }, for gear only
	local getLink = C_AuctionHouse.GetReplicateItemLink
	local i = 0 -- the replicate list is indexed from zero

	local safe
	local function step()
		local last = math.min(i + CHUNK, total) - 1
		for idx = i, last do
			local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(idx)
			if itemID and buyout and buyout > 0 and count and count > 0 then
				local list = byItem[itemID]
				if not list then list = {}; byItem[itemID] = list end
				list[#list + 1] = { math.floor(buyout / count), count }
				if getLink and U.IsGear(itemID) then
					local ok, link = pcall(getLink, idx)
					local key = ok and U.SuffixKey(link)
					if key then
						local p, v = math.floor(buyout / count), bySuffix[key]
						if not v then bySuffix[key] = { p, count } else
							if p < v[1] then v[1] = p end
							v[2] = v[2] + count
						end
					end
				end
			end
		end
		i = last + 1
		P.progress = total > 0 and i / total or 1
		if ns.ScanBar then ns.ScanBar.Set("CashPal", P.progress) end
		if i < total then C_Timer.After(0, safe) else U.Guard("saving the scan", P.Finish, byItem, total, bySuffix) end
	end
	-- an error part way must not leave the bar up or the scan marked busy
	safe = function()
		local ok, err = pcall(step)
		if not ok then
			P.busy, P.progress = false, nil
			if ns.ScanBar then ns.ScanBar.Set("CashPal", nil) end
			U.Print("something went wrong reading the scan: " .. tostring(err))
		end
	end
	safe()
end

-- Saves lowest, going rate (half of everything on sale is cheaper) and quantity per item.
function P.Finish(byItem, total, bySuffix)
	local items, n = {}, 0
	for id, list in pairs(byItem) do
		table.sort(list, function(a, b) return a[1] < b[1] end)
		local qty = 0
		for _, l in ipairs(list) do qty = qty + l[2] end
		local cum, rate = 0, list[#list][1]
		for _, l in ipairs(list) do
			cum = cum + l[2]
			if cum >= qty * 0.5 then rate = l[1]; break end
		end
		items[id] = ("%d,%d,%d"):format(list[1][1], rate, qty)
		n = n + 1
	end
	local r, now = P.Realm(), P.Now()
	local from = r.synced or 0
	for id, v in pairs(items) do
		local min, rate, qty = v:match("^(%d+),(%d+),(%d+)")
		P.Ingest(r, id, tonumber(min), tonumber(rate), tonumber(qty), now, "s")
	end
	r.scanT = now
	-- each suffix's own lowest price, kept only for items listed with more than one suffix
	if bySuffix then
		local count = {}
		for key in pairs(bySuffix) do local id = key:match("^(%d+)"); count[id] = (count[id] or 0) + 1 end
		r.suffix, r.suffixBase = {}, {}
		for key, v in pairs(bySuffix) do
			local id = key:match("^(%d+)")
			if count[id] > 1 then r.suffix[key] = v[1] .. "," .. v[2]; r.suffixBase[tonumber(id)] = true end
		end
		r.suffixT = now
	end
	r.synced = math.max(r.synced or 0, now) -- you saw the whole house just now
	P.busy, P.progress = false, nil
	if ns.ScanBar then ns.ScanBar.Set("CashPal", nil) end
	if ns.Share then ns.Share.Push(from) end
	if ns.Bags then ns.Bags.Schedule() end
	U.Print(("scanned %d auctions: prices for %d items saved"):format(total, n))
end

-- The auction price of one exact suffix of a piece of gear, from your last scan:
--   { min, qty, t, src = "s", suffix = true }  this suffix was listed
--   { none = true, t }                          the item was listed, but not with this suffix
--   nil                                         not known (no scan yet, or not a suffix item)
function P.Suffix(link)
	local key = U.SuffixKey(link)
	local r = P.Realm()
	if not (key and r.suffixT and r.suffix) then return nil end
	local v = r.suffix[key]
	if v then
		local min, qty = v:match("^(%d+),(%d+)$")
		return { min = tonumber(min), qty = tonumber(qty), t = r.suffixT, src = "s", suffix = true }
	end
	if r.suffixBase and r.suffixBase[tonumber(key:match("^(%d+)"))] then return { none = true, t = r.suffixT } end
end

-- For other addons (DropPal's gold per kill): the lowest auction price last seen for an item, in copper,
-- and when it was seen. Nil when CashPal never saw it listed.
CashPalAPI = CashPalAPI or {}
function CashPalAPI.AuctionPrice(id)
	if not ns.db then return nil end
	local ok, p = pcall(P.Last, id)
	if ok and p and p.min and p.min > 0 then return p.min, p.t end
end
