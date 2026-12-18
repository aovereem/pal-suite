-- For other Pals (NotePal's planner...): the Farm tab's ranking.
--   ResellPalAPI.farmVersion   1
--   ResellPalAPI.Farms(max) -> best first, each:
--       { name (what to do: "Kill Bloodfeather Harpy", "Herbs in Feralas"), kind = "mob"|"herb"|"ore"|"fish",
--         item (itemID that brings most of the money), itemName, where ("Stonetalon Mountains 45, 60"),
--         goldPerHour (copper an hour), mapID, x, y (0-1, nil for fishing without a known spot),
--         guess = true while it's modelled, false once it's your own number from farming there }
--   ResellPalAPI.BestFarm() -> the first of those, or nil
--   ResellPalAPI.GoFarm(entry) -> routes there like a click on the Farm tab (MapPal loop when loaded)
local _, ns = ...
ResellPalAPI = ResellPalAPI or {}
local A = ResellPalAPI
A.farmVersion = 1

local function Entry(e, ctx)
	local G = ns.Gold
	local f = e.farm
	local item = G.Farms.MainItem(f, ctx)
	return { name = G.Farms.Title(f), kind = f.kind, item = item, itemName = item and G.Prices.Name(item) or nil,
		where = G.Farms.Where(f), goldPerHour = math.floor(e.gph + 0.5), mapID = f.mapID,
		x = f.x and f.x / 100 or nil, y = f.y and f.y / 100 or nil, guess = e.guess and true or false, key = f.key }
end

A.Farms = function(max)
	if not (ns.gold and ns.Gold and ns.Gold.Farms) then return {} end
	local ok, list, ctx = pcall(ns.Gold.Farms.Rank, { kinds = ns.gold.settings.kinds })
	if not ok or type(list) ~= "table" then return {} end
	local out = {}
	for i = 1, math.min(#list, tonumber(max) or 5) do
		local ok2, e = pcall(Entry, list[i], ctx)
		if ok2 then out[#out + 1] = e end
	end
	return out
end

A.BestFarm = function() return A.Farms(1)[1] end

A.GoFarm = function(entry)
	if not (ns.gold and type(entry) == "table" and entry.key) then return false end
	local f = ns.Gold.Farms.ByKey(entry.key)
	if not f then return false end
	local ok, r = pcall(ns.Gold.Go.Farm, f)
	return ok and r and true or false
end
