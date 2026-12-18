-- Runs: what you really make while farming. Every loot window you empty
-- (a kill, a herb, a vein, a fish) adds its money and items, priced now, to
-- the run at that farm. A run ends after 5 minutes without loot or when you
-- start looting a different farm. Its gold per hour then replaces ResellPal's
-- guess for that farm, and your kill pace corrects every other mob's guess.
local _, ns = ...
local U = ns.Gold.U
local P = ns.Gold.Prices
local S = {}
ns.Gold.Run = S

S.IDLE = 300       -- seconds without loot that end a run
S.GAP_MAX = 120    -- a longer pause between loots counts as 2 minutes
local cur          -- the run going on now
local pending      -- loot window open: { key, slots = { [slot] = { id, qty } }, money }

local function Db() return ns.gold end

local function Free()
	local free = 0
	if not C_Container then return nil end
	for bag = 0, 4 do
		local n, kind = C_Container.GetContainerNumFreeSlots(bag)
		if n and (kind == nil or kind == 0) then free = free + n end
	end
	return free
end
S.Free = Free

local function PlayerSpot()
	local m = C_Map and C_Map.GetBestMapForUnit and U.Clean(C_Map.GetBestMapForUnit("player"))
	if not m then return nil end
	local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(m, "player")
	if not pos then return m end
	local x, y = pos.GetXY and pos:GetXY()
	if x == nil then x, y = pos.x, pos.y end
	x, y = U.Clean(x), U.Clean(y)
	-- in caves the game can give x without y: a spot counts only with both
	if type(x) ~= "number" or type(y) ~= "number" then return m end
	return m, x * 100, y * 100
end

-- Which farm a loot window belongs to.
function S.KeyFor(kind, id)
	local m, x, y = PlayerSpot()
	if kind == "fish" then
		for _, f in ipairs(ns.Gold.Farms.All()) do if f.kind == "fish" and f.mapID == m then return f.key, f end end
		return "f:map" .. tostring(m), nil
	end
	if kind == "herb" or kind == "ore" then
		for _, f in ipairs(ns.Gold.Farms.All()) do if f.kind == kind and f.mapID == m then return f.key, f end end
		return kind:sub(1, 1) .. ":map" .. tostring(m), nil
	end
	-- a creature: its spot nearest to you
	local best, bd
	for _, f in ipairs(ns.Gold.Farms.All()) do
		if f.kind == "mob" and f.id == id then
			local dd = (f.mapID == m and x and y and f.x and f.y) and ((f.x - x) ^ 2 + (f.y - y) ^ 2) or 1e9
			if not bd or dd < bd then best, bd = f, dd end
		end
	end
	if best then return best.key, best end
	return "m:" .. tostring(id), nil
end

local GATHER_KIND = {}
local function GatherKind(name)
	if not next(GATHER_KIND) then
		for _, f in ipairs(ns.Gold.Farms.All()) do
			if f.types then for _, t in ipairs(f.types) do GATHER_KIND[t.name] = f.kind end end
		end
	end
	return GATHER_KIND[name]
end

-- What the open loot window came from: kind, id
local function Source()
	if IsFishingLoot and IsFishingLoot() then return "fish" end
	if not GetLootSourceInfo then return nil end
	local n = GetNumLootItems and GetNumLootItems() or 0
	for slot = 1, n do
		local guid = U.Clean((GetLootSourceInfo(slot)))
		if type(guid) == "string" then
			local typ, rest = guid:match("^(%a+)%-(.*)$")
			if typ == "Creature" then
				local npc = select(5, strsplit("-", rest))
				return "mob", tonumber(npc)
			elseif typ == "GameObject" then
				return "gather", tonumber((select(5, strsplit("-", rest))))
			end
		end
	end
	return nil
end

local function NewRun(key, farm, name)
	return { key = key, farm = farm, name = name or (farm and ns.Gold.Farms.Title(farm)) or "Farming",
		start = U.Now(), last = U.Now(), secs = 0, money = 0, value = 0, loots = 0, items = {}, modelSecs = 0 }
end

function S.Finish()
	local r = cur
	cur = nil
	if not r or r.loots < 2 then return end
	local db = Db()
	if r.farm then
		local L = db.learned[r.key] or { secs = 0, value = 0, n = 0 }
		L.secs, L.value, L.n, L.t = L.secs + r.secs, L.value + r.value, L.n + r.loots, U.Now()
		db.learned[r.key] = L
		if r.farm.kind == "mob" and r.modelSecs > 0 then
			db.pace.model = (db.pace.model or 0) + r.modelSecs
			db.pace.real = (db.pace.real or 0) + r.secs
		end
	end
	table.insert(db.history, 1, { key = r.key, name = r.name, secs = r.secs, value = r.value, t = r.last, loots = r.loots })
	while #db.history > 20 do table.remove(db.history) end
	if ns.Gold.Page then ns.Gold.Page.RefreshSoon() end
end

function S.Current()
	if cur and U.Now() - cur.last > S.IDLE then S.Finish() end
	return cur
end

local function Add(kind, id, gathered)
	local key, farm = S.KeyFor(kind, id)
	local now = U.Now()
	if cur and (cur.key ~= key or now - cur.last > S.IDLE) then S.Finish() end
	if not cur then
		local name
		if not farm then
			name = kind == "mob" and "Other enemies" or kind == "fish" and "Fishing" or kind == "herb" and "Herbs" or kind == "ore" and "Mining" or "Farming"
		end
		cur = NewRun(key, farm, name)
		cur.prompted = false
	else
		cur.secs = cur.secs + math.min(S.GAP_MAX, now - cur.last)
		if farm and farm.kind == "mob" then
			local _, _, d = ns.Gold.Farms.Estimate(farm, ns.Gold.Farms.Context(), true)
			-- the model's time for one kill at pace 1
			if d and d.secs then cur.modelSecs = cur.modelSecs + d.secs / math.max(0.35, ns.Gold.Farms.Pace()) end
		end
	end
	cur.last = now
	cur.loots = cur.loots + 1
	for _, it in ipairs(gathered.items) do
		local worth = P.Worth(it.id, it.qty)
		cur.value = cur.value + worth
		cur.items[it.id] = (cur.items[it.id] or 0) + it.qty
		Db().looted[it.id] = now
	end
	cur.money = cur.money + gathered.money
	cur.value = cur.value + gathered.money
	if ns.Gold.Page then ns.Gold.Page.RefreshSoon() end
end

local function OnLootOpened()
	local kind, id = Source()
	if kind == "gather" then
		-- what the node gives tells herb from ore
		kind = nil
		for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
			local link = GetLootSlotLink and GetLootSlotLink(slot)
			local iid = link and tonumber(link:match("item:(%d+)"))
			if iid then
				for _, f in ipairs(ns.Gold.Farms.All()) do
					if f.types and not kind then
						for _, t in ipairs(f.types) do
							for _, l in ipairs(t.loot) do if l.id == iid then kind = f.kind end end
						end
					end
				end
			end
		end
	end
	if not kind then pending = nil return end
	pending = { kind = kind, id = id, slots = {}, money = GetMoney and GetMoney() or 0, items = {} }
	for slot = 1, (GetNumLootItems and GetNumLootItems() or 0) do
		local link = GetLootSlotLink and GetLootSlotLink(slot)
		local iid = link and tonumber(link:match("item:(%d+)"))
		if iid then
			local _, _, qty = GetLootSlotInfo(slot)
			pending.slots[slot] = { id = iid, qty = tonumber(U.Clean(qty)) or 1 }
		end
	end
end

local function OnSlotCleared(slot)
	local p = pending
	local s = p and p.slots[slot]
	if s then p.items[#p.items + 1] = s; p.slots[slot] = nil end
end

local function OnLootClosed()
	local p = pending
	pending = nil
	if not p then return end
	local money = math.max(0, (GetMoney and GetMoney() or 0) - p.money)
	if #p.items == 0 and money == 0 then return end
	Add(p.kind, p.id, { items = p.items, money = money })
end

---------------------------------------------------------------------------
-- Bags full while farming: one chat line, once a run, about what you looted on
-- ResellPal runs (not your other bag items). No window: a player found a pop-up while
-- farming annoying. The Run tab has the totals and the route button.
local function Prompt()
	local plan = ns.Gold.Vendor.Plan()
	local now, looted = U.Now(), ns.gold.looted or {}
	local ahTotal, vendorTotal = 0, 0
	for _, e in ipairs(plan.items) do
		local t = looted[e.id]
		if e.quality == 0 or (t and now - t < ns.Gold.Vendor.LOOTED_DAYS * 86400) then
			if e.where == "ah" then
				local n = e.count - (e.extra or 0)
				ahTotal = ahTotal + n * e.each
				vendorTotal = vendorTotal + (e.extra or 0) * (e.vendor or 0)
			else
				vendorTotal = vendorTotal + (e.total or 0)
			end
		end
	end
	if ahTotal + vendorTotal == 0 then return end
	local ah = ns.Gold.Vendor.NearestAH()
	local where = ah and (" (nearest: " .. ah.zone .. ")") or ""
	if ahTotal > 0 then
		U.Print(("Bags full. Your farm loot: %s at the auction house%s, %s at a vendor."):format(U.Money(ahTotal), where, U.Money(vendorTotal)))
	else
		U.Print(("Bags full. Your farm loot: %s at a vendor."):format(U.Money(vendorTotal)))
	end
	S.lastPrompt = { ah = ahTotal, vendor = vendorTotal, town = ah and ah.zone }
end

local function OnBags()
	local r = S.Current()
	if not (r and not r.prompted and ns.gold.settings.bagsPrompt ~= false) then return end
	local free = Free()
	if free and free <= (ns.gold.settings.bagsAt or 2) then
		r.prompted = true
		if InCombatLockdown and InCombatLockdown() then
			C_Timer.After(5, function() U.Guard("the bags prompt", Prompt) end)
		else
			U.Guard("the bags prompt", Prompt)
		end
	end
end

function S.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "LOOT_OPENED", "LOOT_READY", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_LOGOUT" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, e, a)
		if e == "LOOT_OPENED" or e == "LOOT_READY" then
			-- LOOT_READY comes first on newer clients; read the window once, before auto loot empties it
			if not pending then U.Guard("reading loot", OnLootOpened) end
		elseif e == "LOOT_SLOT_CLEARED" then OnSlotCleared(a)
		elseif e == "LOOT_CLOSED" then U.Guard("counting loot", OnLootClosed)
		elseif e == "BAG_UPDATE_DELAYED" then U.Guard("checking bag space", OnBags)
		elseif e == "PLAYER_LOGOUT" then S.Finish() end
	end)
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(30, function() S.Current() end) end
end

-- for tests
function S._Add(kind, id, gathered) Add(kind, id, gathered) end
function S._Prompt() Prompt() end
