-- Live listings from the auction house's full scan (C_AuctionHouse.ReplicateItems:
-- the whole house in one go, allowed once every 15 minutes). CashPal asks for the
-- same scan; when it does, ResellPal reads that one too instead of asking again.
-- Your own auctions are left out, so they never show up as cheap buys.
-- The live listings live only until you log out or reload.
local _, ns = ...
local U = ns.U
local S = {}
ns.Scan = S

local COOLDOWN = 15 * 60
local CHUNK = 1500 -- entries read per frame, so a big house does not freeze the game

S.live = nil -- { t = server time, items = { [id] = { {price, qty}, ... } cheapest first } }

function S.CooldownLeft()
	local last = S.LastRequest()
	return math.max(0, last + COOLDOWN - time())
end

-- CashPal's last request on this realm-faction, so the two never ask twice.
function S.CashPalLast()
	local key = (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")
	local db = rawget(_G, "CashPalDB")
	local r = type(db) == "table" and type(db.realms) == "table" and db.realms[key]
	return r and r.lastRequest or 0
end

function S.Request()
	if not ns.atAH then U.Print("open the auction house first"); return end
	if S.busy or S.requested then return end
	local left = S.CooldownLeft()
	if left > 0 then
		U.Print(("the auction house allows the next full scan in %dm %ds"):format(math.floor(left / 60), left % 60))
		return
	end
	if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
		U.Print("this client has no full scan (C_AuctionHouse.ReplicateItems)")
		return
	end
	ns.db.lastRequest = time()
	S.requested = true
	if ns.ScanBar then ns.ScanBar.Set("ResellPal", 0, "Waiting for the auction house to send its scan...") end
	C_AuctionHouse.ReplicateItems()
	U.Print("scanning the auction house...")
	if ns.Window then ns.Window.Refresh() end
end

-- Whether CashPal is about to ask for the scan itself when the AH opens.
function S.CashPalScans()
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("CashPal")) or (IsAddOnLoaded and IsAddOnLoaded("CashPal"))
	return loaded and CashPalDB and CashPalDB.settings and CashPalDB.settings.autoScan
end

-- The newest full-scan request, ours or CashPal's: each one is read once.
function S.LastRequest()
	return math.max(ns.db.lastRequest or 0, (CashPalDB and CashPalDB.realms and S.CashPalLast()) or 0)
end

-- The game fires REPLICATE_ITEM_LIST_UPDATE many times after one scan, as the details
-- of each auction arrive. Auctions whose details have not arrived yet are left out of
-- a read, so a scan is read again (quietly: no chat line, no "Scanning") while some
-- were missing, up to a few times. Once complete, later events are ignored.
local MAX_READS = 8
local settleTimer
function S.OnReplicate()
	if not ns.atAH or S.busy then return end
	local req = S.LastRequest()
	local l = S.live
	if l and l.req == req and ((l.missing or 0) == 0 or (l.reads or 1) >= MAX_READS) then return end
	if settleTimer then settleTimer:Cancel() end
	settleTimer = C_Timer.NewTimer(3, function() U.Guard("reading the scan", S.Read) end)
end

-- A request the server never answered (another addon used the cooldown) must not
-- leave the window saying "Scanning" forever.
function S.CheckStuck()
	if S.requested and not S.busy and time() - (ns.db.lastRequest or 0) > 60 then
		S.requested = false
		if ns.ScanBar then ns.ScanBar.Set("ResellPal", nil) end
		U.Print("the auction house didn't send a scan (another addon may have used the 15-minute scan). Try again in a few minutes.")
		return true
	end
end

function S.Read()
	settleTimer = nil
	if S.busy then return end
	local req = S.LastRequest()
	local again = S.live and S.live.req == req
	S.quiet = again and true or false
	if not again then S.progress = 0 end -- a new scan: progress starts over, then only goes up
	S.requested, S.busy = false, true
	local missing = 0
	local total = C_AuctionHouse.GetNumReplicateItems() or 0
	local me = UnitName("player")
	local data = ResellPalData and ResellPalData.items or {}
	local bases = ns.F.VariantBases()
	local getLink = C_AuctionHouse.GetReplicateItemLink
	local levels, vlevels, vlinks = {}, {}, {} -- id / variant key -> { [price] = qty }
	local i = 0
	local step
	local function safeStep()
		local ok, err = pcall(step)
		if not ok then
			S.busy = false
			S.progress = nil
			if ns.ScanBar then ns.ScanBar.Set("ResellPal", nil) end
			U.Print("something went wrong reading the scan: " .. tostring(err))
			if ns.Window then ns.Window.Refresh() end
		end
	end
	step = function()
		local last = math.min(i + CHUNK, total) - 1
		for idx = i, last do
			local _, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID, hasAll = C_AuctionHouse.GetReplicateItemInfo(idx)
			if hasAll == false or not itemID then missing = missing + 1 end
			if itemID and buyout and buyout > 0 and count and count > 0 and owner ~= me then
				local p = math.floor(buyout / count)
				if data[itemID] then
					local m = levels[itemID]
					if not m then m = {}; levels[itemID] = m end
					m[p] = (m[p] or 0) + count
				end
				if bases[itemID] and getLink then
					local ok, link = pcall(getLink, idx)
					local key = ok and ns.F.VariantKey(link)
					if not key and ok and link and not S.sampleLink then S.sampleLink = link end
					if key then
						local m = vlevels[key]
						if not m then m = {}; vlevels[key] = m; vlinks[key] = link end
						m[p] = (m[p] or 0) + count
					end
				end
			end
		end
		i = last + 1
		-- one steady number for the whole scan: the share of auctions read with all their
		-- details. Later passes pick up the ones still loading, so it never goes back.
		S.progress = math.max(S.progress or 0, total > 0 and (i - missing) / total or 1)
		S.Bar()
		if i < total then C_Timer.After(0, safeStep) else U.Guard("saving the scan", S.Finish, levels, total, vlevels, vlinks, req, missing, again and (S.live.reads or 1) + 1 or 1) end
	end
	safeStep()
end

local function Ladders(levels)
	local out, n = {}, 0
	for id, m in pairs(levels) do
		local l = {}
		for p, q in pairs(m) do l[#l + 1] = { p, q } end
		table.sort(l, function(a, b) return a[1] < b[1] end)
		out[id] = l
		n = n + 1
	end
	return out, n
end

-- Whether this scan is fully read (or will not be read again).
function S.Done()
	local l = S.live
	return not l or (l.missing or 0) == 0 or (l.reads or 1) >= MAX_READS
end

-- The bar over the auction house and the window's status line both show S.progress.
function S.Bar()
	if not ns.ScanBar then return end
	if S.progress then
		ns.ScanBar.Set("ResellPal", S.progress, ("Reading the auction house scan... %d%%"):format(math.floor(S.progress * 100)))
	else
		ns.ScanBar.Set("ResellPal", nil)
	end
end

function S.Finish(levels, total, vlevels, vlinks, req, missing, reads)
	local items, n = Ladders(levels)
	local variants = Ladders(vlevels or {})
	local quiet = S.quiet
	S.live = { t = quiet and S.live and S.live.t or U.Now(), items = items, variants = variants, vlinks = vlinks or {}, req = req, missing = missing or 0, reads = reads or 1 }
	S.busy, S.quiet = false, false
	if S.Done() then S.progress = nil
	else
		-- the rest should arrive within seconds; if the game goes quiet, stop showing progress
		local live = S.live
		C_Timer.After(20, function()
			if S.live == live and not S.busy and S.progress then
				S.progress = nil
				S.Bar()
				if ns.Window then ns.Window.Refresh() end
			end
		end)
	end
	S.Bar()
	if quiet then
		if ns.Window then ns.Window.Rebuild() end
		return
	end
	local nv = 0
	for _ in pairs(variants) do nv = nv + 1 end
	U.Print(("read %d auctions: live listings for %d tracked items and %d gear variants"):format(total, n, nv))
	if nv == 0 and next(ns.F.VariantBases()) then
		-- the gear page needs suffix ids in auction links; say what the links look like instead
		U.Print("gear deals: could not read suffixes from auction links" .. (S.sampleLink and (", e.g. " .. S.sampleLink:gsub("|", "||")) or " (no links)"))
	end
	if ns.Window then ns.Window.Rebuild() end
end

-- A suffix variant's listings: live when the scan is newer than the fetch (and saw
-- links), else the fetch's. Returns ladder, link or nil.
---------------------------------------------------------------------------
-- Checks from your own searches. When you search the auction house, the results say
-- the cheapest price of each item and suffix right now. A listing from the hourly
-- fetch or an older scan that is cheaper than that has sold or was pulled, so it is
-- dropped and the deal is worked out again (or disappears).
---------------------------------------------------------------------------
S.checked = {} -- [item id or variant key] = { t = server time, min = cheapest now or nil (none listed) }

local function Trim(ladder, key, sourceT)
	local c = S.checked[key]
	if not c or c.t < (sourceT or 0) then return ladder end
	local out = {}
	if c.min then for _, l in ipairs(ladder) do if l[1] >= c.min then out[#out + 1] = l end end end
	if #out < #ladder then S.trimmed[key] = true end
	return out
end
S.trimmed = {}

local baseKeys -- base item id -> its variant keys
-- Only items the game already has: asking for others here would load every item in
-- a search's results (the game itself loads only the rows you can see).
local function Cached(id)
	local f = C_Item and C_Item.IsItemDataCachedByID
	if type(f) ~= "function" then return false end
	local ok, yes = pcall(f, id)
	return ok and yes == true
end
S.Cached = Cached

local function VariantName(key)
	local saved = U.SavedName and (U.SavedName(key))
	if saved then return saved end
	local id = tonumber(key:match("^(%d+)"))
	if not (id and Cached(id)) then return nil end
	return (U.GetItemInfo(ns.F.VariantString(key) or ""))
end

function S.OnBrowse()
	local AH = C_AuctionHouse
	if not (AH and AH.GetBrowseResults and AH.GetItemKeyInfo) then return end
	local results = AH.GetBrowseResults() or {}
	local full = AH.HasFullBrowseResults and AH.HasFullBrowseResults()
	local now, d = U.Now(), ResellPalData
	local byId, byName, ids = {}, {}, {}
	for _, res in ipairs(results) do
		local k, p = res.itemKey, res.minPrice
		if k and k.itemID and p and p > 0 then
			ids[k.itemID] = true
			if not byId[k.itemID] or p < byId[k.itemID] then byId[k.itemID] = p end
		end
	end
	if not next(ids) then return end
	-- names (to tell suffixes apart) only for gear with suffix data, and only if loaded
	if d and d.variants and not baseKeys then
		baseKeys = {}
		for key in pairs(d.variants) do
			local id = tonumber(key:match("^(%d+)"))
			if id then baseKeys[id] = baseKeys[id] or {}; table.insert(baseKeys[id], key) end
		end
	end
	local named = {}
	for _, res in ipairs(results) do
		local k, p = res.itemKey, res.minPrice
		if k and k.itemID and p and p > 0 and baseKeys and baseKeys[k.itemID] and Cached(k.itemID) then
			local info = AH.GetItemKeyInfo(k)
			local n = info and info.itemName
			if n then
				named[k.itemID] = true
				if not byName[n] or p < byName[n] then byName[n] = p end
			end
		end
	end
	local changed = false
	for id, p in pairs(byId) do
		if d and d.items and d.items[id] and not (d.variants and ns.F.VariantBases()[id]) then
			S.checked[id] = { t = now, min = p }; changed = true
		end
	end
	if d and d.variants then
		for id in pairs(named) do -- a suffix not named in the results is gone only if we could read the names
			for _, key in ipairs(baseKeys[id] or {}) do
				local n = VariantName(key)
				if n and (byName[n] or full) then S.checked[key] = { t = now, min = byName[n] }; changed = true end
			end
		end
	end
	if changed and ns.Window then ns.Window.Rebuild() end
end

-- Opening an item at the auction house lists every price with its quantity: the
-- freshest ladder there is for that item, used until a newer scan.
S.fresh = {} -- [id] = { t, ladder, truncated }
function S.OnCommodity(id)
	local AH = C_AuctionHouse
	if not (id and AH and AH.GetNumCommoditySearchResults and AH.GetCommoditySearchResultInfo) then return end
	local d = ResellPalData
	if not (d and d.items and d.items[id]) then return end
	local m = {}
	for i = 1, AH.GetNumCommoditySearchResults(id) or 0 do
		local r = AH.GetCommoditySearchResultInfo(id, i)
		if r and r.unitPrice and r.quantity then
			local q = r.quantity - (r.numOwnerItems or 0)
			if q > 0 then m[r.unitPrice] = (m[r.unitPrice] or 0) + q end
		end
	end
	local l = {}
	for p, q in pairs(m) do l[#l + 1] = { p, q } end
	table.sort(l, function(a, b) return a[1] < b[1] end)
	local full = not AH.HasFullCommoditySearchResults or AH.HasFullCommoditySearchResults(id)
	S.fresh[id] = { t = U.Now(), ladder = l, truncated = not full }
	S.checked[id] = { t = U.Now(), min = l[1] and l[1][1] }
	if ns.Window then ns.Window.Rebuild() end
end

-- Opening a piece of gear at the auction house lists each auction with its link: the
-- freshest ladder for each suffix of that item, used until a newer scan.
S.freshV = {} -- [variant key] = { t, ladder, link }
function S.OnItemSearch(itemKey)
	local AH = C_AuctionHouse
	if not (itemKey and itemKey.itemID and AH and AH.GetNumItemSearchResults and AH.GetItemSearchResultInfo) then return end
	if not ns.F.VariantBases()[itemKey.itemID] then return end
	if AH.HasFullItemSearchResults and not AH.HasFullItemSearchResults(itemKey) then return end
	local levels, links = {}, {}
	for i = 1, AH.GetNumItemSearchResults(itemKey) or 0 do
		local r = AH.GetItemSearchResultInfo(itemKey, i)
		local key = r and ns.F.VariantKey(r.itemLink)
		if key and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem then
			local q = r.quantity or 1
			local p = math.floor(r.buyoutAmount / q)
			levels[key] = levels[key] or {}
			levels[key][p] = (levels[key][p] or 0) + q
			links[key] = links[key] or r.itemLink
		end
	end
	local now = U.Now()
	-- every suffix of this item that is not in the results is not listed any more
	for key in pairs(ResellPalData and ResellPalData.variants or {}) do
		if tonumber(key:match("^(%d+)")) == itemKey.itemID and not levels[key] then S.freshV[key] = { t = now, ladder = {} } end
	end
	for key, m in pairs(levels) do
		local l = {}
		for p, q in pairs(m) do l[#l + 1] = { p, q } end
		table.sort(l, function(a, b) return a[1] < b[1] end)
		S.freshV[key] = { t = now, ladder = l, link = links[key] }
		S.checked[key] = { t = now, min = l[1][1] }
	end
	if ns.Window then ns.Window.Rebuild() end
end

function S.VariantLadder(key, v)
	local f = S.freshV[key]
	if f and f.t >= ((S.live and S.live.t) or 0) and f.t >= (ResellPalData and ResellPalData.t or 0) then
		return f.ladder, f.link
	end
	local live = S.live
	local d = ResellPalData
	if live and live.vlinks and next(live.vlinks) and (not d or live.t >= (d.t or 0)) then
		return Trim(live.variants[key] or {}, key, live.t), live.vlinks[key]
	end
	return Trim(v and v.ladder or {}, key, d and d.t), nil
end

-- The listings to plan with: live when there is a scan newer than the fetch,
-- else the fetch's. Returns ladder, truncated, middle listing price (nil: use the fetch's).
function S.Ladder(id, stats)
	local live = S.live
	local d = ResellPalData
	local f = S.fresh[id]
	if f and f.t >= ((live and live.t) or 0) and f.t >= (d and d.t or 0) then
		return f.ladder, f.truncated, ns.F.Middle(f.ladder)
	end
	if live and (not d or live.t >= (d.t or 0)) then
		local l = live.items[id] or {}
		return Trim(l, id, live.t), false, ns.F.Middle(l)
	end
	return Trim(stats and stats.ladder or {}, id, d and d.t), stats and stats.truncated, nil
end
