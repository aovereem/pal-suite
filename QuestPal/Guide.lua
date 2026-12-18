-- "What's next": every quest this character can pick up right now, grouped
-- by the zone its quest giver stands in, your current zone first. Plus
-- per-zone progress (done / total) using the server's record of completed
-- quests, so it's right even for quests done before QuestPal was installed.
local _, ns = ...
local U, C = ns.U, ns.Chain
local G = {}
ns.Guide = G

local function S() return ns.db.settings end

-- The zone the player is in, as the name QuestPal's data uses.
function G.CurrentZone()
	if C_Map and C_Map.GetBestMapForUnit then
		local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
		if ok and mapID then
			-- walk up to the zone map (a city district or cave is a child map)
			local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
			local guard = 0
			while info and info.mapType and info.mapType > 3 and info.parentMapID and info.parentMapID > 0 and guard < 5 do
				info = C_Map.GetMapInfo(info.parentMapID); guard = guard + 1
			end
			if info and info.name then return info.name, info.mapID end
		end
	end
	return GetRealZoneText and GetRealZoneText() or (GetZoneText and GetZoneText()) or nil, nil
end

local UNKNOWN = "Somewhere else"

-- Scan everything once: per zone, the quests you can take and your progress.
-- Returns { zones = { [name] = { name, ready = {ids}, soon = {ids}, done, total, all = {ids}, levelSum } }, readyCount }
function G.Scan()
	C.ScanLog()
	local level = C.PlayerLevel()
	local soonRange = S().showSoon and 2 or -1
	local zones, ready = {}, 0
	for id in pairs(ns.data) do
		if C.ForMe(id) then
			local q = C.Get(id)
			local st, detail = C.Status(id, level)
			if st ~= "repeatable" and st ~= "event" and st ~= "order" and st ~= "unknown" and st ~= "notforme" then
				local w = C.Where(id)
				local zname = (w and w.zone) or UNKNOWN
				local z = zones[zname]
				if not z then
					z = { name = zname, ready = {}, soon = {}, all = {}, done = 0, total = 0, levelSum = 0, mapID = w and w.mapID }
					zones[zname] = z
				end
				if st ~= "profession" then
					z.total = z.total + 1
					z.levelSum = z.levelSum + (q.level or q.minLevel or 0)
					if st == "done" then z.done = z.done + 1 end
				end
				z.all[#z.all + 1] = id
				if st == "ready" and (S().showGrey or not C.IsGrey(q, level)) then
					z.ready[#z.ready + 1] = id; ready = ready + 1
				elseif st == "level" and detail <= level + soonRange then
					z.soon[#z.soon + 1] = id
				end
			end
		end
	end
	local function byLevel(a, b)
		local qa, qb = C.Get(a), C.Get(b)
		local la, lb = qa.level or qa.minLevel or 0, qb.level or qb.minLevel or 0
		if la ~= lb then return la < lb end
		return qa.name < qb.name
	end
	for _, z in pairs(zones) do
		table.sort(z.ready, byLevel); table.sort(z.soon, byLevel); table.sort(z.all, byLevel)
	end
	return { zones = zones, readyCount = ready }
end

-- Zones in the order to show them: yours first, then the most to do.
function G.ZoneOrder(scan, wantReady)
	local here = G.CurrentZone()
	local list = {}
	for _, z in pairs(scan.zones) do
		if not wantReady or #z.ready + #z.soon > 0 then list[#list + 1] = z end
	end
	table.sort(list, function(a, b)
		if (a.name == here) ~= (b.name == here) then return a.name == here end
		if (a.name == UNKNOWN) ~= (b.name == UNKNOWN) then return b.name == UNKNOWN end
		if wantReady then
			if #a.ready ~= #b.ready then return #a.ready > #b.ready end
		else
			local la = a.total > 0 and a.levelSum / a.total or 99
			local lb = b.total > 0 and b.levelSum / b.total or 99
			if la ~= lb then return la < lb end
		end
		return a.name < b.name
	end)
	return list, here
end

-- Quests that just opened up after turning one in.
function G.OpenedBy(id)
	local out = {}
	for _, n in ipairs(C.Next(id)) do
		if C.Status(n) == "ready" then out[#out + 1] = n end
	end
	return out
end

-- Chat tip after a turn-in: what to do next.
function G.TurnInTip(id)
	if not S().turnInTip then return end
	C.ScanLog()
	local opened = G.OpenedBy(id)
	if #opened > 0 then
		for _, n in ipairs(opened) do
			U.Print(("Next up: %s. %s."):format(U.QuestLink(n, C.Get(n).name), (C.WhereText(n):gsub("%.$", ""))))
			local pick = ns.Rewards.PickLine(n)
			if pick then U.Print(pick) end
		end
		return
	end
	local scan = G.Scan()
	local here = G.CurrentZone()
	local z = here and scan.zones[here]
	if z and #z.ready > 0 then
		U.Print(("That chain is complete. %d more quest%s available in %s: %s"):format(
			#z.ready, #z.ready == 1 and "" or "s", here, U.TabLink("next", "What's next")))
	elseif scan.readyCount > 0 then
		local order = G.ZoneOrder(scan, true)
		local best = order[1]
		if best and #best.ready > 0 then
			U.Print(("No more quests available here. %s has %d quest%s for you: %s"):format(
				best.name, #best.ready, #best.ready == 1 and "" or "s", U.TabLink("next", "What's next")))
		end
	end
end

-- Put a pin on the world map at any spot (x, y 0-100).
function G.PinAt(mapID, x, y, label)
	local ok = false
	if U.InCombat() then
		U.Print("The map pin goes on when combat ends.")
		return U.AfterCombat("map pin", function() G.PinAt(mapID, x, y, label) end)
	end
	if mapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
		ok = pcall(function()
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
		end)
	end
	U.Print((ok and "Map pin set: " or "Go to ") .. (label or "") .. ".")
end

-- Put a pin on the world map at the quest giver.
function G.ShowOnMap(id)
	if U.InCombat() then
		U.Print("The map pin goes on when combat ends.")
		return U.AfterCombat("map pin", function() G.ShowOnMap(id) end)
	end
	local w = C.Where(id)
	if not w or not w.x then
		U.Print(C.WhereText(id)); return
	end
	local where = ("%s, %s %d, %d"):format(w.name or "?", w.zone or "?", math.floor(w.x + 0.5), math.floor(w.y + 0.5))
	local ok = false
	if w.mapID and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
		ok = pcall(function()
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(w.mapID, w.x / 100, w.y / 100))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
		end)
	end
	if ok then
		U.Print("Map pin set: " .. where .. ".")
	else
		U.Print("Go to " .. where .. " (this client wouldn't take a map pin).")
	end
end
