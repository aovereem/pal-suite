-- Dungeon quest pickup: for each dungeon (and raid), every quest you could
-- still do there: ones in your log, ones you can pick up now (with who gives
-- them), ones locked behind an earlier quest (and which one to do first), and
-- ones that open at a higher level. Alt+click routes you to the giver with
-- MapPal when it's installed, or puts a pin on the map otherwise.
local _, ns = ...
local U, C = ns.U, ns.Chain
local D = {}
ns.Dungeons = D

-- The first quest you can actually go and pick up that leads to `id`
-- (walking back through what it still needs), or nil.
function D.FirstStep(id)
	local seen, queue = { [id] = true }, { id }
	local i = 1
	while queue[i] and i < 60 do
		local cur = queue[i]; i = i + 1
		local st, missing = C.Status(cur)
		if cur ~= id and (st == "ready" or st == "log") then return cur, st end
		if st == "locked" then
			for _, p in ipairs(missing) do
				if not seen[p] then seen[p] = true; queue[#queue + 1] = p end
			end
		end
	end
	return nil
end

-- Have you started the chain that leads to this quest? True when any quest
-- before it in the chain is done or in your log.
function D.Started(id)
	local seen, queue, i = { [id] = true }, { id }, 1
	while queue[i] and i < 80 do
		local cur = queue[i]; i = i + 1
		for _, p in ipairs(C.Prev(cur)) do
			if not seen[p] then
				seen[p] = true
				if C.IsDone(p) or C.InLog(p) then return true end
				queue[#queue + 1] = p
			end
		end
	end
	return false
end

-- All instances with quests left for you:
-- { { name, kind, minLevel, maxLevel, avg, log = {}, ready = {}, locked = { {id, first} }, level = {}, done, total } }
function D.List()
	C.ScanLog()
	local level = C.PlayerLevel()
	local by = {}
	for id in pairs(ns.data) do
		local name, kind = C.Instance(id)
		if name and C.ForMe(id) then
			local q = C.Get(id)
			local st, detail = C.Status(id, level)
			if st ~= "repeatable" and st ~= "event" and st ~= "order" and st ~= "notforme" and st ~= "unknown" and st ~= "skipped" then
				local d = by[name]
				if not d then
					d = { name = name, kind = kind, log = {}, ready = {}, locked = {}, level = {}, done = 0, total = 0, sum = 0 }
					by[name] = d
				end
				local ql = q.level or q.minLevel or 0
				d.total = d.total + 1
				d.sum = d.sum + ql
				d.minLevel = math.min(d.minLevel or 999, q.minLevel or ql)
				d.maxLevel = math.max(d.maxLevel or 0, ql)
				if st == "done" then d.done = d.done + 1
				elseif st == "log" then d.log[#d.log + 1] = id
				elseif st == "ready" then d.ready[#d.ready + 1] = id; if D.Started(id) then d.onChain = d.onChain or {}; d.onChain[id] = true end
				elseif st == "level" then d.level[#d.level + 1] = id
				elseif st == "locked" then
					local first, firstSt = D.FirstStep(id)
					d.locked[#d.locked + 1] = { id = id, first = first, firstInLog = firstSt == "log", started = D.Started(id) }
				end
			end
		end
	end
	local out = {}
	for _, d in pairs(by) do
		d.avg = d.total > 0 and d.sum / d.total or 0
		d.left = #d.log + #d.ready + #d.locked + #d.level
		local grey = d.maxLevel and level - d.maxLevel > 8
		if d.left > 0 and (not grey or ns.db.settings.showGrey) then out[#out + 1] = d end
		local function byLevel(a, b)
			a = type(a) == "table" and a.id or a; b = type(b) == "table" and b.id or b
			local la, lb = C.Get(a).level or 0, C.Get(b).level or 0
			if la ~= lb then return la < lb end
			return C.Get(a).name < C.Get(b).name
		end
		table.sort(d.log, byLevel); table.sort(d.ready, byLevel); table.sort(d.level, byLevel)
		-- chains you've started come first
		table.sort(d.locked, function(a, b)
			if a.started ~= b.started then return a.started end
			return byLevel(a, b)
		end)
	end
	-- closest to your level first
	table.sort(out, function(a, b)
		local da, db = math.abs(a.avg - level), math.abs(b.avg - level)
		if a.kind ~= b.kind then return a.kind == "dungeon" end
		if math.floor(da) ~= math.floor(db) then return da < db end
		return a.name < b.name
	end)
	return out
end

-- Route to whoever gives this quest.
function D.RouteTo(id)
	local w = C.Where(id)
	if not w or not w.mapID or not w.x then U.Print(C.WhereText(id)); return false end
	local label = ("%s (%s)"):format(w.name or "?", C.Get(id).name)
	local api = rawget(_G, "MapPalAPI")
	if type(api) == "table" and type(api.RouteTo) == "function" then
		local ok, res = pcall(api.RouteTo, w.mapID, w.x, w.y, label)
		if ok and res then
			U.Print(("MapPal is routing you to %s, %s %d, %d."):format(w.name, w.zone or "?", math.floor(w.x + 0.5), math.floor(w.y + 0.5)))
			return true
		end
	end
	ns.Guide.PinAt(w.mapID, w.x, w.y, ("%s, %s %d, %d"):format(w.name, w.zone or "?", math.floor(w.x + 0.5), math.floor(w.y + 0.5)))
	return true
end
