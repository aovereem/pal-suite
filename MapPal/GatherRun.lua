-- Herb and ore loops: a round trip through the spots near you where herbs or
-- veins spawn (Gather.lua), only kinds your skill can gather, preferring the
-- ones that still raise it. Walked like the quest run; starts over at the end.
local _, ns = ...
local U = ns.U
local G = {}
ns.GatherRun = G

local RADIUS = 700      -- yards around you to look
local MAX_STOPS = 30
local ICON = { herb = "Interface\\Icons\\INV_Misc_Flower_02", ore = "Interface\\Icons\\INV_Ore_Copper_01" }
local SKILL = { herb = "Herbalism", ore = "Mining" }
G.ICON = ICON

-- Your skill in Herbalism / Mining, or nil if you don't have it.
function G.Skill(kind)
	local want = SKILL[kind]
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank = GetSkillLineInfo(i)
			if not header and name == want then return rank end
		end
	end
	if GetProfessions and GetProfessionInfo then
		for _, idx in ipairs({ GetProfessions() }) do
			if idx then
				local name, _, rank = GetProfessionInfo(idx)
				if name == want then return rank end
			end
		end
	end
	return nil
end

local decoded = {}
local function Spots(inst, t)
	decoded[inst] = decoded[inst] or {}
	local d = decoded[inst][t]
	if d then return d end
	d = {}
	local s = ns.gather and ns.gather[inst] and ns.gather[inst][t]
	if s then
		local n = {}
		for v in s:gmatch("[^,]+") do n[#n + 1] = tonumber(v) end
		for i = 1, #n - 1, 2 do d[#d + 1] = { n[i], n[i + 1] } end
	end
	decoded[inst][t] = d
	return d
end

-- Which kinds of node to visit: gatherable, and if any nearby still give skill
-- (needs within 100 of yours), only those.
function G.Pick(kind, skill, inst, px, py)
	local all, useful = {}, {}
	for t, info in ipairs(ns.gatherTypes or {}) do
		if info.kind == kind and info.skill <= skill then
			for _, p in ipairs(Spots(inst, t)) do
				local d = U.Dist(px, py, p[1], p[2])
				if d <= RADIUS then
					local danger = ns.Nav and ns.Nav.DangerFactor and ns.Nav.DangerFactor(inst, p[1], p[2]) or 1
					if danger < 3 then
						local e = { x = p[1], y = p[2], d = d, t = t, name = info.name }
						all[#all + 1] = e
						if info.skill > skill - 100 then useful[#useful + 1] = e end
					end
				end
			end
		end
	end
	local list = #useful >= 4 and useful or all
	table.sort(list, function(a, b) return a.d < b.d end)
	for i = #list, MAX_STOPS + 1, -1 do list[i] = nil end
	return list
end

-- A short round trip through the spots: nearest first, then untangled (2-opt).
function G.Order(list, px, py)
	local order, left = {}, {}
	for i = 1, #list do left[i] = true end
	local cx, cy = px, py
	for _ = 1, #list do
		local best, bd
		for i in pairs(left) do
			local d = U.Dist(cx, cy, list[i].x, list[i].y)
			if not bd or d < bd then best, bd = i, d end
		end
		order[#order + 1] = list[best]; left[best] = nil
		cx, cy = list[best].x, list[best].y
	end
	local function D(a, b) return U.Dist(a.x, a.y, b.x, b.y) end
	local n = #order
	local improved, rounds = true, 0
	while improved and rounds < 30 and n > 3 do
		improved, rounds = false, rounds + 1
		for i = 1, n - 2 do
			for j = i + 2, n do
				local a, b, c, e = order[i], order[i + 1], order[j], order[j % n + 1]
				if j % n + 1 ~= i and D(a, c) + D(b, e) < D(a, b) + D(c, e) - 0.5 then
					local lo, hi = i + 1, j
					while lo < hi do order[lo], order[hi] = order[hi], order[lo]; lo, hi = lo + 1, hi - 1 end
					improved = true
				end
			end
		end
	end
	return order
end

function G.Start(kind)
	local name = SKILL[kind]
	local skill = G.Skill(kind)
	if not skill then U.Print(("You don't know %s."):format(name)) return false end
	local inst, px, py = ns.Geo.Player()
	if not inst then U.Print("Can't tell where you are here.") return false end
	local list = G.Pick(kind, skill, inst, px, py)
	if #list == 0 then U.Print(("No %s spots you can gather within %d yards."):format(kind == "herb" and "herb" or "ore", RADIUS)) return false end
	local order = G.Order(list, px, py)
	local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local stops = {}
	for _, e in ipairs(order) do
		local mx, my = ns.Geo.MapPos(inst, e.x, e.y, mapID)
		if not mx then
			mapID = inst == 1 and 1414 or 1415
			mx, my = ns.Geo.MapPos(inst, e.x, e.y, mapID)
		end
		if mx then stops[#stops + 1] = { name = e.name, mapID = mapID, x = mx * 100, y = my * 100, icon = ICON[kind] } end
	end
	return ns.Trip.StartStops(stops, (kind == "herb" and "Herb loop" or "Ore loop") .. (" (skill %d)"):format(skill), true, kind)
end

function G.Toggle(kind)
	if ns.Trip.Kind() == kind then ns.Trip.Stop() else G.Start(kind) end
end
