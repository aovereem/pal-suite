-- The sell plan: everything in your bags worth selling, and where each sells
-- best. The auction house when it pays clearly more than a vendor (after the
-- 5% cut), with how many to post so you don't flood a slow market; the
-- vendor otherwise.
-- Never in the plan: BagPal-locked items, soulbound or equipped-type items
-- you didn't loot on a ResellPal run (gear you may want), quest items, keys.
local _, ns = ...
local U = ns.Gold.U
local P = ns.Gold.Prices
local S = {}
ns.Gold.Vendor = S

local SELL_CLASSES = { [0] = true, [5] = true, [7] = true, [9] = true, [15] = true }   -- consumable, reagent, trade goods, recipe, misc
S.LOOTED_DAYS = 7

local function Locked(id)
	local api = rawget(_G, "BagPalAPI")
	if type(api) == "table" and type(api.IsLocked) == "function" then
		local ok, v = pcall(api.IsLocked, id)
		return ok and v
	end
	return false
end

local function Bound(bag, slot)
	if not (C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot) then return false end
	local ok, v = pcall(function() return C_Item.IsBound(ItemLocation:CreateFromBagAndSlot(bag, slot)) end)
	return ok and v
end

-- Should ResellPal touch this item at all?
function S.Allowed(id, quality, bag, slot)
	if Locked(id) then return false end
	if quality == 0 then return true end   -- grey junk always goes
	local looted = ns.gold.looted[id]
	if looted and U.Now() - looted < S.LOOTED_DAYS * 86400 then return true end
	local _, _, _, _, _, _, _, _, equipLoc, _, _, classID = U.GetItemInfo(id)
	if classID == 12 then return false end                    -- quest
	if equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" then return false end
	if classID and not SELL_CLASSES[classID] then return false end
	if bag and Bound(bag, slot) then return false end
	return classID ~= nil
end

-- { items = { {id, count, where, each, total, post, perDay, src, slots} }, ahTotal, vendorTotal }
function S.Plan()
	local byId, items = {}, {}
	if C_Container then
		for bag = 0, 4 do
			for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
				local info = C_Container.GetContainerItemInfo(bag, slot)
				local id = info and U.Clean(info.itemID)
				if id and not info.isLocked then
					local q = U.Clean(info.quality) or P.Quality(id)
					if S.Allowed(id, q, bag, slot) then
						local e = byId[id]
						if not e then
							e = { id = id, count = 0, slots = {}, quality = q }
							byId[id] = e
							items[#items + 1] = e
						end
						e.count = e.count + (U.Clean(info.stackCount) or 1)
						e.slots[#e.slots + 1] = { bag, slot, U.Clean(info.stackCount) or 1, Bound(bag, slot) }
					end
				end
			end
		end
	end
	local plan = { items = {}, ahTotal = 0, vendorTotal = 0, ahCount = 0, vendorCount = 0 }
	for _, e in ipairs(items) do
		local c = P.Get(e.id)
		local where, each = P.Best(e.id)
		if e.quality == 0 then where, each = "vendor", c.vendor end
		local bound = false
		for _, s in ipairs(e.slots) do if s[4] then bound = true end end
		if bound and where == "ah" then where, each = "vendor", c.vendor end
		if where and each and each > 0 then
			e.where, e.each, e.perDay, e.src, e.old, e.vendor = where, each, c.perDay, c.src, c.old, c.vendor
			if where == "ah" then
				-- post no more than about a day's sales at once
				e.post = c.perDay and math.max(1, math.floor(c.perDay + 0.5)) or nil
				local n = e.post and math.min(e.post, e.count) or e.count
				e.total = n * each + (e.count - n) * c.vendor
				e.extra = e.count - n
				plan.ahTotal = plan.ahTotal + n * each
				plan.vendorTotal = plan.vendorTotal + (e.count - n) * c.vendor
				plan.ahCount = plan.ahCount + 1
			else
				e.total = e.count * each
				plan.vendorTotal = plan.vendorTotal + e.total
				plan.vendorCount = plan.vendorCount + 1
			end
			plan.items[#plan.items + 1] = e
		end
	end
	table.sort(plan.items, function(a, b)
		if a.where ~= b.where then return a.where == "ah" end
		return a.total > b.total
	end)
	return plan
end

---------------------------------------------------------------------------
-- Auction houses of your faction (each faction's house shares one market;
-- the goblin towns are a separate neutral market with other prices).
local function Faction()
	local f = UnitFactionGroup and UnitFactionGroup("player")
	return f == "Alliance" and "A" or "H"
end

local function World(mapID, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
	local ok, inst, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x / 100, y / 100))
	if not ok or not pos then return nil end
	local wx, wy = pos.GetXY and pos:GetXY()
	if wx == nil then wx, wy = pos.x, pos.y end
	return inst, wx, wy
end
S.World = World

-- The continent map a zone map sits on (Kalimdor, Eastern Kingdoms), read from the game.
local function Continent(mapID)
	if not (C_Map and C_Map.GetMapInfo) then return nil end
	local seen = 0
	while mapID and seen < 8 do
		local ok, info = pcall(C_Map.GetMapInfo, mapID)
		if not ok or type(info) ~= "table" then return nil end
		if U.Clean(info.mapType) == 2 then return mapID end
		mapID = U.Clean(info.parentMapID)
		seen = seen + 1
	end
	return nil
end
S.Continent = Continent

-- A zone map spot on its continent map (0-1), via the zone's rectangle there.
local function OnContinent(mapID, x, y, cont)
	if not (C_Map and C_Map.GetMapRectOnMap) then return nil end
	local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, mapID, cont)
	l, r, t, b = U.Clean(l), U.Clean(r), U.Clean(t), U.Clean(b)
	if not (ok and l and r and t and b) then return nil end
	return l + (r - l) * x, t + (b - t) * y
end

local function XY(pos)
	if not pos then return nil end
	local x, y
	if pos.GetXY then x, y = pos:GetXY() end
	if x == nil then x, y = pos.x, pos.y end
	x, y = U.Clean(x), U.Clean(y)
	if type(x) == "number" and type(y) == "number" then return x, y end
	return nil
end

-- The nearest auction house of your faction on your continent, or nil when your
-- position can't be read (a cave, an instance): better nothing than a wrong town.
function S.NearestAH()
	local fac = Faction()
	local list = {}
	for _, a in ipairs(ns.GoldData.AH or {}) do if a.fac == fac then list[#list + 1] = a end end
	if #list == 0 then return nil end
	local m = C_Map and C_Map.GetBestMapForUnit and U.Clean(C_Map.GetBestMapForUnit("player"))
	if not m then return nil end
	local best, bd
	-- 1) continent map: works wherever the game shows you on the world map
	local cont = Continent(m)
	if cont and C_Map.GetPlayerMapPosition then
		local px, py = XY(C_Map.GetPlayerMapPosition(cont, "player"))
		if px then
			for _, a in ipairs(list) do
				if Continent(a.mapID) == cont then
					local ax, ay = OnContinent(a.mapID, a.x / 100, a.y / 100, cont)
					if ax then
						local d = math.sqrt((ax - px) ^ 2 + (ay - py) ^ 2)
						if not bd or d < bd then best, bd = a, d end
					end
				end
			end
			if best then return best, bd end
		end
	end
	-- 2) world position
	local px, py = XY(C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(m, "player"))
	if not px then return nil end
	local inst, wx, wy = World(m, px * 100, py * 100)
	if not inst then return nil end
	for _, a in ipairs(list) do
		local ai, ax, ay = World(a.mapID, a.x, a.y)
		if ai == inst and ax then
			local d = math.sqrt((ax - wx) ^ 2 + (ay - wy) ^ 2)
			if not bd or d < bd then best, bd = a, d end
		end
	end
	return best, bd
end

---------------------------------------------------------------------------
-- No button at vendors (a player 2026-12-17: "i dont want this button"). The Run tab
-- still shows what your bags fetch at a vendor; you sell by hand.
function S.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
	ev:SetScript("OnEvent", function()
		if ns.Gold.Page then ns.Gold.Page.RefreshSoon() end
	end)
end
