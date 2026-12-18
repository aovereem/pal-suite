-- Which dungeon is worth running for you right now: the best-in-slot upgrades
-- each one drops (WarlockPal's sheet list, your weights, your level), the quests
-- you still have for it (QuestPal) and whether you're ready (the Prep checks).
-- Every link is optional: without WarlockPal it ranks by quests alone.
local _, ns = ...
local DG = {}
ns.Dungeons = DG

local function Global(name) local t = rawget(_G, name); return type(t) == "table" and t or nil end

-- dungeon names GroupPal knows (entrances)
local function Known()
	local k = {}
	for _, e in ipairs(ns.Places and ns.Places.entrances or {}) do k[e[1]] = k[e[1]] or e end
	return k
end

-- { { name, gain, items = { {name, slot, rank, pct, source} }, quests = {inLog, ready}, entrance = {map, x, y} } }
-- asks WarlockPal and QuestPal about every dungeon: kept until quests or gear change (or 30 s)
local ranked, rankedAt = nil, -100
function DG.Dirty() ranked = nil end
function DG.Ranked()
	local now = (GetTime and GetTime()) or 0
	if ranked and now - rankedAt < 30 then return ranked[1], ranked[2], ranked[3] end
	local a, b, c = DG.RankedNow()
	ranked, rankedAt = { a, b, c }, now
	return a, b, c
end

function DG.RankedNow()
	local known, by, out = Known(), {}, {}
	local function get(name)
		local d = by[name]
		if not d then
			d = { name = name, gain = 0, items = {}, entrance = known[name] }
			by[name] = d; out[#out + 1] = d
		end
		return d
	end
	local wl = Global("WarlockPalAPI")
	if wl and type(wl.Places) == "function" then
		local ok, places = pcall(wl.Places)
		for _, p in ipairs(ok and places or {}) do
			if known[p.place] then
				local d = get(p.place)
				d.gain = d.gain + (p.gain or 0)
				for _, it in ipairs(p.items) do d.items[#d.items + 1] = it end
			end
		end
	end
	local qp = Global("QuestPalAPI")
	if qp and type(qp.DungeonQuests) == "function" then
		for name in pairs(known) do
			local ok, q = pcall(qp.DungeonQuests, name)
			if ok and q and (#(q.inLog or {}) + #(q.ready or {})) > 0 then get(name).quests = q end
		end
	end
	table.sort(out, function(a, b)
		if a.gain ~= b.gain then return a.gain > b.gain end
		local qa = a.quests and (#a.quests.inLog + #a.quests.ready) or 0
		local qb = b.quests and (#b.quests.inLog + #b.quests.ready) or 0
		if qa ~= qb then return qa > qb end
		return a.name < b.name
	end)
	return out, wl ~= nil, qp ~= nil
end

-- the NotePal task for a dungeon run: what to get, from whom, where the door is
function DG.TaskText(d)
	local parts = {}
	for i, it in ipairs(d.items) do
		if i > 3 then parts[#parts + 1] = ("%d more"):format(#d.items - 3) break end
		local boss = it.source and it.source:match("^(.-), ") or nil
		parts[#parts + 1] = it.name .. (boss and (" (" .. boss .. ")") or "")
	end
	local q = d.quests and #d.quests.inLog or 0
	local text = "Run " .. d.name
	if #parts > 0 then text = text .. ": " .. table.concat(parts, ", ") end
	if q > 0 then text = text .. ("; %d quest%s"):format(q, q == 1 and "" or "s") end
	return text
end

function DG.ToNotePal(d)
	local np = Global("NotePalAPI")
	if not (np and type(np.Set) == "function") then return false end
	local e = d.entrance
	local fields = { text = DG.TaskText(d), group = "Dungeons" }
	if e then fields.map = { mapID = e[2], x = e[3] / 100, y = e[4] / 100, name = d.name .. " entrance" } end
	np.Set("GroupPal", "dungeon:" .. d.name, fields)
	return true
end

function DG.RouteTo(d)
	local mp, e = Global("MapPalAPI"), d.entrance
	if mp and e and type(mp.RouteTo) == "function" then return mp.RouteTo(e[2], e[3], e[4], d.name .. " entrance") end
	if e and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
		pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(e[2], e[3] / 100, e[4] / 100))
		return true
	end
	return false
end
