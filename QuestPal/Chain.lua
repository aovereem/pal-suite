-- The quest graph: which quests follow which, filtered to what this character
-- can actually get (race and class), plus done / in-log state.
local _, ns = ...
local U = ns.U
local C = {}
ns.Chain = C

local RACE_BIT = { [1] = 1, [2] = 2, [3] = 4, [4] = 8, [5] = 16, [6] = 32, [7] = 64, [8] = 128, [9] = 256,
	[10] = 512, [11] = 1024, [95] = 4294967296, [96] = 8589934592 }

local raceBit, classBit
local prev = {}      -- questID -> { earlier quest IDs }
local inLog = {}     -- questID -> true
local cache = {}     -- questID -> parsed record

-- The record for a quest, or nil when the quest data doesn't know it.
function C.Get(id)
	if not id then return nil end
	local q = cache[id]
	if q then return q end
	local r = ns.data[id]
	if not r then return nil end
	local rep = {}
	for i = 1, #r[9], 2 do rep[#rep + 1] = { faction = r[9][i], value = r[9][i + 1] } end
	local fl = r[10] or 0
	q = { id = id, name = r[1], level = r[2], minLevel = r[3], races = r[4], classes = r[5], next = r[6],
		xp = r[7], items = r[8], rep = rep, repeatable = fl % 2 == 1, breadcrumb = math.floor(fl / 2) % 2 == 1,
		event = math.floor(fl / 4) % 2 == 1, skill = math.floor(fl / 8) % 2 == 1,
		preAll = r[11] or {}, preOne = r[12] or {}, excl = r[13] or {}, nextInChain = r[14] or 0,
		breadcrumbFor = r[15] or 0, parent = r[16] or 0, npc = r[17] or 0, obj = r[18] or 0, item = r[19] or 0,
		zoneSort = r[20] or 0, minRep = r[21] or {}, finNpc = r[22] or 0, finObj = r[23] or 0 }
	cache[id] = q
	return q
end

function C.SetPlayer(raceID, classID)
	raceBit = RACE_BIT[raceID]
	classBit = classID and 2 ^ (classID - 1) or nil
end

-- Can this character ever get the quest? Unknown races/classes count as yes.
function C.ForMe(id)
	local q = C.Get(id)
	if not q then return false end
	if q.races ~= 0 and raceBit and not U.HasBit(q.races, raceBit) then return false end
	if q.classes ~= 0 and classBit and not U.HasBit(q.classes, classBit) then return false end
	return true
end

function C.Init()
	for id, r in pairs(ns.data) do
		for _, n in ipairs(r[6]) do
			local p = prev[n]
			if not p then p = {}; prev[n] = p end
			p[#p + 1] = id
		end
	end
	for _, p in pairs(prev) do table.sort(p) end
end

local function filtered(list)
	local out = {}
	for _, id in ipairs(list or {}) do
		if C.ForMe(id) then out[#out + 1] = id end
	end
	return out
end

function C.Next(id)
	local q = C.Get(id)
	return q and filtered(q.next) or {}
end

function C.Prev(id) return filtered(prev[id]) end

-- "Done" comes from the server's own record of every quest this character
-- has turned in, so it covers quests done long before QuestPal was installed.
-- Quests turned in this session are remembered too, in case the server's
-- flag lags a moment behind the turn-in.
local turnedIn = {}
function C.MarkTurnedIn(id) if id then turnedIn[id] = true end end

function C.IsDone(id)
	if turnedIn[id] then return true end
	local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
	if not f then return false end
	local ok, done = pcall(f, id)
	return ok and done and true or false
end

-- How many quests the server says this character has ever completed (all
-- quests, not just ones in QuestPal's data), or nil if the client won't say.
function C.CompletedCount()
	local list
	if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
		local ok, r = pcall(C_QuestLog.GetAllCompletedQuestIDs); if ok then list = r end
	end
	if type(list) == "table" then return #list end
	if GetQuestsCompleted then
		local ok, r = pcall(GetQuestsCompleted)
		if ok and type(r) == "table" then local n = 0 for _ in pairs(r) do n = n + 1 end return n end
	end
end

---------------------------------------------------------------------------
-- Where a quest is picked up: the NPC or object that offers it.
-- { name, title, zone (name), mapID, x, y, kind = "npc" | "object" | "item" }
---------------------------------------------------------------------------
local function ZoneInfo(areaID)
	if not areaID or areaID <= 0 then return nil, nil end
	local z = ns.zones and ns.zones[areaID]
	if z then return z[2], (z[1] and z[1] > 0) and z[1] or nil end
	if C_Map and C_Map.GetAreaInfo then
		local ok, name = pcall(C_Map.GetAreaInfo, areaID)
		if ok and name and name ~= "" then return name, nil end
	end
	return nil, nil
end
C.ZoneInfo = ZoneInfo

function C.Where(id)
	local q = C.Get(id)
	if not q then return nil end
	local e, kind
	if q.npc > 0 and ns.npcs[q.npc] then e, kind = ns.npcs[q.npc], "npc"
	elseif q.obj > 0 and ns.objects[q.obj] then e, kind = ns.objects[q.obj], "object" end
	if e then
		local zone, mapID = ZoneInfo(e[2])
		return { kind = kind, name = e[1], title = e[5] ~= "" and e[5] or nil, zone = zone, areaID = e[2], mapID = mapID, x = e[3], y = e[4] }
	end
	if q.item > 0 then
		local zone, mapID = ZoneInfo(q.zoneSort)
		return { kind = "item", itemID = q.item, zone = zone, areaID = q.zoneSort > 0 and q.zoneSort or nil, mapID = mapID }
	end
	return nil
end

-- One line saying where to pick a quest up.
function C.WhereText(id)
	local w = C.Where(id)
	if not w then return "Where it starts isn't known." end
	if w.kind == "item" then
		local name = GetItemInfo and GetItemInfo(w.itemID)
		return ("Starts from an item%s%s."):format(name and (" (" .. name .. ")") or "", w.zone and (" found in " .. w.zone) or "")
	end
	local at = w.zone or "unknown zone"
	if w.x then at = ("%s %d, %d"):format(at, math.floor(w.x + 0.5), math.floor(w.y + 0.5)) end
	return ("%s %s, %s"):format(w.kind == "npc" and "From" or "Starts at", w.name, at)
end

---------------------------------------------------------------------------
-- Can this character pick the quest up right now?
-- Returns status, detail:
--   "done", "log", "ready", "level" (detail = level needed), "locked" (detail = {quest IDs still needed}),
--   "skipped" (another quest replaced it), "repeatable", "event", "profession", "unknown" (no known start), "notforme"
---------------------------------------------------------------------------
local function anyDoneOrLog(list)
	for _, x in ipairs(list) do if C.IsDone(x) or inLog[x] then return true end end
	return false
end

function C.PlayerLevel() return (UnitLevel and UnitLevel("player")) or 1 end

function C.Status(id, level)
	local q = C.Get(id)
	if not q or not C.ForMe(id) then return "notforme" end
	if C.IsDone(id) then return "done" end
	if inLog[id] then return "log" end
	if q.repeatable then return "repeatable" end
	if q.nextInChain > 0 and (C.IsDone(q.nextInChain) or inLog[q.nextInChain]) then return "skipped" end
	if q.breadcrumbFor > 0 and (C.IsDone(q.breadcrumbFor) or inLog[q.breadcrumbFor]) then return "skipped" end
	if anyDoneOrLog(q.excl) then return "skipped" end
	if q.event then return "event" end
	if q.skill then return "profession" end
	if q.npc == 0 and q.obj == 0 and q.item == 0 then return "unknown" end
	local missing = {}
	for _, p in ipairs(q.preAll) do if not C.IsDone(p) then missing[#missing + 1] = p end end
	if #q.preOne > 0 then
		local any = false
		for _, p in ipairs(q.preOne) do if C.IsDone(p) then any = true break end end
		if not any then
			-- one of these is enough: show the first one this character can get
			local pick
			for _, p in ipairs(q.preOne) do if C.ForMe(p) then pick = p break end end
			missing[#missing + 1] = pick or q.preOne[1]
		end
	end
	if q.parent > 0 and not inLog[q.parent] then missing[#missing + 1] = q.parent end
	if #missing > 0 then return "locked", missing end
	level = level or C.PlayerLevel()
	if (q.minLevel or 1) > level then return "level", q.minLevel end
	return "ready"
end

-- Grey quests give little or no XP. The client says how far below your level
-- that starts; otherwise use the classic rule.
function C.IsGrey(q, level)
	level = level or C.PlayerLevel()
	local ql = q.level and q.level > 0 and q.level or q.minLevel or level
	local range
	if GetQuestGreenRange then local ok, r = pcall(GetQuestGreenRange, "player"); if ok and type(r) == "number" then range = r end end
	if not range then
		if level <= 5 then return false end
		if level <= 39 then range = 5 + math.floor(level / 10)
		elseif level <= 59 then range = 1 + math.floor(level / 5)
		else range = 9 end
	end
	return level - ql > range
end

function C.InLog(id) return inLog[id] == true end

-- Quest log scan: { {id=, title=, level=} } in log order, headers skipped.
function C.ScanLog()
	wipe(inLog)
	local list = {}
	local n = GetNumQuestLogEntries and GetNumQuestLogEntries()
	if n and GetQuestLogTitle then
		for i = 1, n do
			local title, level, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
			if not isHeader and id and id > 0 then
				inLog[id] = true
				list[#list + 1] = { id = id, title = title, level = level, index = i }
			end
		end
	elseif C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
		for i = 1, C_QuestLog.GetNumQuestLogEntries() do
			local info = C_QuestLog.GetInfo(i)
			if info and not info.isHeader and info.questID and info.questID > 0 then
				inLog[info.questID] = true
				list[#list + 1] = { id = info.questID, title = info.title, level = info.level, index = i }
			end
		end
	end
	return list
end

-- Longest run of quests still to come after this one, and the quest it ends on.
local depthMemo = {}
local function depth(id, seen)
	if depthMemo[id] then return depthMemo[id][1], depthMemo[id][2] end
	seen[id] = true
	local best, last = 0, nil
	for _, n in ipairs(C.Next(id)) do
		if not seen[n] then
			local d, l = depth(n, seen)
			if d + 1 > best then best, last = d + 1, l or n end
		end
	end
	seen[id] = nil
	depthMemo[id] = { best, last }
	return best, last
end

function C.ResetCaches() wipe(depthMemo) end

-- What a quest leads to, for the one-line verdict:
-- { known, more (distinct quests after it), longest, lastID, xp and item count of those }
function C.Summary(id)
	if not C.Get(id) then return { known = false } end
	local more, xp, items, seen, stack = 0, 0, 0, { [id] = true }, { id }
	while #stack > 0 do
		local cur = table.remove(stack)
		for _, n in ipairs(C.Next(cur)) do
			if not seen[n] then
				seen[n] = true
				local q = C.Get(n)
				more = more + 1
				xp = xp + (q.xp or 0)
				items = items + #q.items
				stack[#stack + 1] = n
			end
		end
	end
	local longest, last = depth(id, {})
	return { known = true, more = more, longest = longest, lastID = last, xp = xp, items = items }
end

-- Rows for the chain view, top to bottom:
-- { id, indent, part = "before" | "this" | "after" }
-- Before: every earlier quest (furthest first). After: a tree of what follows.
local MAX_ROWS = 80
function C.Rows(id)
	local rows = {}
	-- earlier quests, breadth-first, then reversed so the start of the chain is on top
	local before, seen, frontier, d = {}, { [id] = true }, { id }, 0
	while #frontier > 0 and #before < 30 do
		d = d + 1
		local nextFrontier = {}
		for _, cur in ipairs(frontier) do
			for _, p in ipairs(C.Prev(cur)) do
				if not seen[p] then
					seen[p] = true
					before[#before + 1] = { id = p, dist = d }
					nextFrontier[#nextFrontier + 1] = p
				end
			end
		end
		frontier = nextFrontier
	end
	for i = #before, 1, -1 do rows[#rows + 1] = { id = before[i].id, indent = 0, part = "before" } end
	rows[#rows + 1] = { id = id, indent = 0, part = "this" }
	local shown = { [id] = true }
	local function walk(cur, indent)
		local kids = C.Next(cur)
		for _, n in ipairs(kids) do
			if #rows >= MAX_ROWS then return end
			if not shown[n] then
				shown[n] = true
				-- a single follow-up continues the same line; branches indent
				local ind = (#kids > 1) and indent + 1 or indent
				rows[#rows + 1] = { id = n, indent = ind, part = "after" }
				walk(n, ind)
			end
		end
	end
	walk(id, 0)
	return rows, #rows >= MAX_ROWS
end

-- Every item reward from this quest and everything after it, nearest first:
-- { {item=, quest=, steps=0 for this quest itself}, ... }. Quests you've
-- already done (or can't get any more) are skipped.
function C.ChainRewards(id)
	local out, seenItem, seen, frontier, steps = {}, {}, { [id] = true }, { id }, 0
	while #frontier > 0 and steps < 30 do
		local nextF = {}
		for _, cur in ipairs(frontier) do
			local st = C.Status(cur)
			if st ~= "done" and st ~= "skipped" and st ~= "notforme" then
				for _, item in ipairs(C.Get(cur).items) do
					if not seenItem[item] then
						seenItem[item] = true
						out[#out + 1] = { item = item, quest = cur, steps = steps }
					end
				end
			end
			for _, n in ipairs(C.Next(cur)) do
				if not seen[n] then seen[n] = true; nextF[#nextF + 1] = n end
			end
		end
		frontier = nextF
		steps = steps + 1
	end
	return out
end
