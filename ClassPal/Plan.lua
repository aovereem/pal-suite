-- The plan: best-in-slot picks per row set against what you wear, the upgrades
-- that beat it, and where each comes from. The window, the tooltip line, the
-- NotePal tasks and ClassPalAPI all read this, so they always agree.
-- Item names are never stored: they come from the game when it has the item.
local _, ns = ...
local U, G = ns.U, ns.Gear
local P = {}
ns.Plan = P

local function Z(id) return id and ns.ZONES and ns.ZONES[id] end

-- Item name from the game's cache only (never starts a load by itself here).
function P.Name(id)
	if not id then return nil end
	local cached = C_Item and C_Item.IsItemDataCachedByID
	if type(cached) == "function" then
		local ok, yes = pcall(cached, id)
		if not (ok and yes) then return nil end
	end
	local get = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
	if type(get) ~= "function" then return nil end
	local ok, name = pcall(get, id)
	if ok and type(name) == "string" and name ~= "" and not U.Secret(name) then return name end
	return nil
end

-- Ask the game for an item we want to show (PalTip: once a minute at most per item).
function P.Ask(id)
	local tip = rawget(_G, "PalTip")
	if type(tip) == "table" and type(tip.Ask) == "function" then pcall(tip.Ask, id) end
end

-- Name to show: the game's, or "item 12345" while it loads.
function P.Label(id)
	local n = P.Name(id)
	if n then return n, true end
	P.Ask(id)
	return "item " .. tostring(id), false
end

-- Where an item comes from, in the suite's words:
--   "Boss, Dungeon" (named drop), "Dungeon" (drop in a dungeon), "World drop (Zone)",
--   "Quest (Zone)", "Vendor (Zone)", "Crafted", "PvP", "World drop".
-- Returns text, place (a dungeon/raid name), questID, zone name.
function P.Source(it)
	local s = it and it.src or {}
	local zone = Z(s.zone)
	local inside = s.zone and ns.INSTANCES and ns.INSTANCES[s.zone]
	if s.kind == "drop" then
		if s.npc and zone then return s.npc .. ", " .. zone, inside and zone or nil, nil, zone end
		if s.npc then return s.npc, nil end
		if zone then
			if inside then return zone, zone, nil, zone end
			return "World drop (" .. zone .. ")", nil, nil, zone
		end
		return "World drop"
	elseif s.kind == "quest" then
		return zone and ("Quest (" .. zone .. ")") or "Quest", inside and zone or nil, s.quest, zone
	elseif s.kind == "vendor" then
		if it.tag == "P" then return "PvP vendor (needs rank)", nil, nil, zone end
		return zone and ("Vendor (" .. zone .. ")") or "Vendor", nil, nil, zone
	elseif s.kind == "crafted" then return "Crafted"
	elseif s.kind == "pvp" then return "PvP" end
	return "World drop"
end

-- One row of the list worked out: picks, what you wear there, the gain of the best pick.
local cache
function P.Build(level, profile)
	level = level or U.Level()
	local class = U.Class()
	local db = ns.db or {}
	local stage = ns.Stage()
	local key = table.concat({ ns.stamp, level, tostring(profile), tostring(class), tostring(db.pvp), tostring(db.raid), tostring(stage) }, ":")
	local now = GetTime and GetTime() or 0
	if cache and cache.key == key and now - cache.t < 30 then return cache end
	local out = { key = key, t = now, rows = {}, byItem = {}, list = {}, class = class, level = level }
	cache = out
	if not class then return out end
	local mine = level == U.Level()
	-- the ladder: "next" = for each slot, the easiest stage with something better than what you wear
	local ladder = stage == "next" and mine
	local byStage = {}
	local function At(s)
		byStage[s] = byStage[s] or G.Compute(level, class, profile, { stage = s })
		return byStage[s]
	end
	-- the last stage holds everything, so "next" away from your own level shows the end goal
	local picks
	if type(stage) == "number" then picks = G.Compute(level, class, profile, { stage = stage, raid = stage >= 3 })
	else picks = At(#G.STAGES) end
	out.w, out.twoHand, out.picks, out.stage = picks.w, picks.twoHand, picks, stage
	local function Better(sc, worn) return sc > worn * 1.02 and sc > worn + 0.5 end
	local mhStage
	for _, r in ipairs(G.ROWS) do
		local label, group, slots, n = r[1], r[2], r[3], r[4] or 1
		local row = { label = label, group = group, slots = slots, n = n, picks = picks[group] or {}, worn = 0, wornIds = {} }
		local rowPicks = picks
		if mine then
			local low
			for _, s in ipairs(slots) do
				local sc, id = G.Worn(s, picks.w)
				if id then row.wornIds[id] = true end
				if low == nil or sc < low then low = sc end
			end
			row.worn = low or 0
			if ladder then
				-- off hand follows the main hand's stage (a two-hander there covers it)
				local pick = group == "oh" and mhStage or nil
				if not pick then
					for s = 1, #G.STAGES do
						local ps = At(s)
						local first = ps[group] and ps[group][1]
						local worn = row.worn
						if group == "mh" and ps.twoHand then worn = worn + (G.Worn(17, ps.w) or 0) end
						if first and Better(first.score, worn) then pick = s; break end
					end
				end
				pick = pick or #G.STAGES
				if group == "mh" then mhStage = pick end
				rowPicks = At(pick)
				row.stage = pick
				row.picks = rowPicks[group] or {}
			end
			-- a two-hander replaces main hand + off hand
			if group == "mh" and rowPicks.twoHand then
				local oh = G.Worn(17, picks.w)
				row.worn = row.worn + (oh or 0)
			end
		end
		if group == "oh" and rowPicks.twoHand then row.covered = true end
		local function Entry(p, rank)
			local it = p.item
			local isWorn = row.wornIds[it.id] or false
			local gain = (mine and not isWorn) and math.max(0, p.score - row.worn) or 0
			local src, place, quest, zone = P.Source(it)
			local e = { id = it.id, slot = label, rank = rank, gain = gain, score = p.score,
				pct = row.worn > 0 and gain / row.worn * 100 or (gain > 0 and 100 or 0), worn = isWorn,
				source = src, place = place, quest = quest, zone = zone, quality = it.quality, item = it }
			if p.set then e.set, e.setN, e.setBonus, e.own = p.set, p.setN, p.setBonus, p.own end
			p.e = e
			return e
		end
		-- your pinned goal for this row: shown and used everywhere instead of the top pick
		local pin = ns.Pins()[group]
		if pin and not row.covered then
			local found
			for rank, p in ipairs(row.picks) do if p.item.id == pin then found = rank; row.pinned = Entry(p, rank); break end end
			if not found then
				local it = G.ById(pin)
				if it then
					local p = { item = it, score = G.ItemScore(it, rowPicks.w or picks.w, group == "oh" and it.slot == "1h") }
					row.pinned = Entry(p, 0)
				end
			end
			if row.pinned then row.pinned.pinned = true end
		end
		for rank, p in ipairs(row.picks) do
			if rank > 3 then break end
			local it = p.item
			local e = Entry(p, rank)
			if not out.byItem[it.id] or out.byItem[it.id].rank > rank then out.byItem[it.id] = e end
			-- two rings/trinkets: either of the top two is best in slot
			if e.gain > 0 and rank <= n + 2 then out.list[#out.list + 1] = e end
		end
		out.rows[#out.rows + 1] = row
	end
	table.sort(out.list, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.id < b.id end)
	return out
end
function P.Forget() cache = nil end
ns.OnChange(P.Forget)

-- Score of any item link against what you wear in its slot(s) (the tooltip line).
local LOC = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CLOAK = { 15 },
	INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_WAIST = { 6 },
	INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
	INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
	INVTYPE_HOLDABLE = { 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
	INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 } }
P.LOC = LOC
-- -> { score, worn, gain, pct, slot } or nil (not gear, or the game hides it)
function P.Compare(link)
	if type(link) ~= "string" then return nil end
	local id, _, _, loc, _, classID, sub = U.Instant(link)
	if not id or not LOC[loc] then return nil end
	local class, level = U.Class(), U.Level()
	if not class then return nil end
	if (classID == 2 or classID == 4) and type(sub) == "number"
		and not G.Usable({ type = (classID == 4 and "a" or "w") .. sub }, class, level) then
		return { cannot = true, id = id }
	end
	local known = G.ById(id)
	if known and not G.Usable(known, class, level) then return { cannot = true, id = id } end
	local w = G.Weights(class, nil, level)
	local stats = G.LiveStats(link)
	if not stats then
		local it = G.ById(id)
		stats = it and (G.StatsOf(it)) or nil
	end
	if not stats then return nil end
	local kind = classID == 2 and ("w" .. tostring(sub)) or nil
	local slots = LOC[loc]
	local offhand = loc == "INVTYPE_WEAPONOFFHAND"
	local score = G.Score(stats, w, slots[1] == 18 and "ranged" or "other", kind, offhand)
	-- wearing it already?
	local equipped = false
	if type(GetInventoryItemLink) == "function" then
		for _, s in ipairs(slots) do
			local ok, on = pcall(GetInventoryItemLink, "player", s)
			if ok and type(on) == "string" and not U.Secret(on) and tonumber(on:match("item:(%d+)")) == id then equipped = true end
		end
	end
	local worn, what
	for _, s in ipairs(slots) do
		local sc = G.Worn(s, w)
		if worn == nil or sc < worn then worn = sc end
	end
	what = #slots == 2 and "the weaker one you wear" or "what you wear"
	if loc == "INVTYPE_2HWEAPON" then
		worn = (worn or 0) + (G.Worn(17, w) or 0)
		what = "your main + off hand"
	elseif slots[1] == 16 or slots[1] == 17 then
		-- you wear a two-hander: a one-hander or off hand only replaces it together with
		-- the best other half from your list
		local okW, mhLink = false, nil
		if type(GetInventoryItemLink) == "function" then okW, mhLink = pcall(GetInventoryItemLink, "player", 16) end
		local _, _, _, mhLoc = U.Instant(okW and type(mhLink) == "string" and not U.Secret(mhLink) and mhLink or nil)
		if mhLoc == "INVTYPE_2HWEAPON" and not equipped then
			local twoH = G.Worn(16, w) or 0
			local plan = P.Build()
			local isOff = loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE"
			local other = plan.picks and (isOff and plan.picks.oneMh or plan.picks.oneOh) or {}
			local best
			for _, p in ipairs(other) do if p.item.id ~= id then best = p; break end end
			-- gain = (this + the other half) - the two-hander; the points shown stay this item's own
			local gain = score + (best and best.score or 0) - twoH
			worn = twoH - (best and best.score or 0)
			what = isOff and "your two-hander (with the best main hand)" or "your two-hander (with the best off hand)"
			return { score = score, worn = worn, gain = gain, pct = twoH > 0 and gain / twoH * 100 or nil, id = id,
				equipped = equipped, what = what, pair = best and best.item.id }
		end
	end
	worn = worn or 0
	local gain = score - worn
	return { score = score, worn = worn, gain = gain, pct = worn > 0 and gain / worn * 100 or nil, id = id,
		equipped = equipped, what = what }
end
