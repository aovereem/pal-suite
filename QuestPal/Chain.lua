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
		dungeon = math.floor(fl / 16) % 2 == 1, raid = math.floor(fl / 32) % 2 == 1,
		preAll = r[11] or {}, preOne = r[12] or {}, excl = r[13] or {}, nextInChain = r[14] or 0,
		breadcrumbFor = r[15] or 0, parent = r[16] or 0, npc = r[17] or 0, obj = r[18] or 0, item = r[19] or 0,
		zoneSort = r[20] or 0, minRep = r[21] or {}, finNpc = r[22] or 0, finObj = r[23] or 0 }
	-- crafting orders (Craftsman's Writs from writ items): not quests to plan around
	q.order = q.zoneSort == 16941 or q.name:find("^Craftsman's Writ") ~= nil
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
	if z and z[2] ~= "" then return z[2], (z[1] and z[1] > 0) and z[1] or nil end
	local mapID = z and z[1] and z[1] > 0 and z[1] or nil
	if C_Map and C_Map.GetAreaInfo then
		local ok, name = pcall(C_Map.GetAreaInfo, areaID)
		if ok and name and name ~= "" then return name, mapID end
	end
	return nil, mapID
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
	if not w then return "Quest giver unknown." end
	if w.kind == "item" then
		local name = GetItemInfo and GetItemInfo(w.itemID)
		return ("Starts from an item%s%s."):format(name and (" (" .. name .. ")") or "", w.zone and (" found in " .. w.zone) or "")
	end
	local at = w.zone or "unknown zone"
	if w.x then at = ("%s %d, %d"):format(at, math.floor(w.x + 0.5), math.floor(w.y + 0.5)) end
	return ("%s %s, %s"):format(w.kind == "npc" and "Quest giver:" or "Starts at", w.name, at)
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
	if q.order then return "order" end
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
		local head
		for i = 1, n do
			local title, level, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
			if isHeader then head = title
			elseif id and id > 0 then
				inLog[id] = true
				list[#list + 1] = { id = id, title = title, level = level, index = i, header = head }
			end
		end
	elseif C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
		local head
		for i = 1, C_QuestLog.GetNumQuestLogEntries() do
			local info = C_QuestLog.GetInfo(i)
			if info and info.isHeader then head = info.title
			elseif info and info.questID and info.questID > 0 then
				inLog[info.questID] = true
				list[#list + 1] = { id = info.questID, title = info.title, level = info.level, index = i, header = head }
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

-- Dungeons and raids: a quest is one when its zone is an instance.
-- Returns the instance name and "dungeon" / "raid", or nil.
function C.Instance(id)
	local q = C.Get(id)
	if not q or not (q.dungeon or q.raid) then return nil end
	local name = C.ZoneInfo(q.zoneSort)
	return name or "a dungeon", q.raid and "raid" or "dungeon"
end

-- Every dungeon or raid this quest or the quests after it send you into,
-- nearest first: { {name=, kind=, quest=, steps=} } (one entry per instance).
-- Quests already done are skipped.
function C.InstancesAhead(id)
	local out, seenName, seen, frontier, steps = {}, {}, { [id] = true }, { id }, 0
	while #frontier > 0 and steps < 30 do
		local nextF = {}
		for _, cur in ipairs(frontier) do
			if not C.IsDone(cur) then
				local name, kind = C.Instance(cur)
				if name and not seenName[name] then
					seenName[name] = true
					out[#out + 1] = { name = name, kind = kind, quest = cur, steps = steps }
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

-- The swirl icon the game uses for dungeon quests, as inline text.
local icons = {}
function C.InstanceIcon(kind, size)
	size = size or 14
	local key = (kind or "dungeon") .. size
	if icons[key] then return icons[key] end
	local atlas = kind == "raid" and "questlog-questtypeicon-raid" or "questlog-questtypeicon-dungeon"
	local has = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
	if has then
		icons[key] = ("|A:%s:%d:%d|a"):format(atlas, size, size)
	else
		icons[key] = ("|TInterface\\Icons\\Spell_Arcane_PortalOrgrimmar:%d:%d|t"):format(size, size)
	end
	return icons[key]
end

-- Short text: "<icon> Wailing Caverns" for the nearest instance ahead, or nil.
function C.InstanceTag(id)
	local list = C.InstancesAhead(id)
	local first = list[1]
	if not first then return nil end
	return C.InstanceIcon(first.kind) .. " " .. first.name .. (#list > 1 and (" +" .. (#list - 1)) or "")
end

---------------------------------------------------------------------------
-- What the quest is: for quests in your log, the game's own text and live
-- objective progress; otherwise the objective line from QuestPal's data.
---------------------------------------------------------------------------
local textCache = {}
local function Tokens(s)
	if not s or s == "" then return s end
	local name = UnitName and UnitName("player") or "you"
	local race = UnitRace and UnitRace("player") or ""
	local class = UnitClass and UnitClass("player") or ""
	s = s:gsub("%$[Bb]", "\n"):gsub("%$[Nn]", name):gsub("%$[Rr]", race):gsub("%$[Cc]", class)
	s = s:gsub("%$[Gg]([^:;]*):([^;]*);", "%1")
	return (s:gsub("\n\n\n+", "\n\n"):gsub("^%s+", ""):gsub("%s+$", ""))
end
C.Tokens = Tokens

-- The game's description + objectives text for a quest in your log. The game
-- only gives it for the selected quest, so select it, read, and put the old
-- selection back. Cached: it doesn't change.
local function LogText(id)
	if textCache[id] then return textCache[id] end
	local desc, obj, money
	-- the game can give it by log position without selecting anything
	pcall(function()
		local i = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
		if i and i > 0 and GetQuestLogQuestText then desc, obj = GetQuestLogQuestText(i) end
	end)
	if (type(desc) == "string" and desc ~= "") or (type(obj) == "string" and obj ~= "") then
		local t = { desc = Tokens(desc), obj = Tokens(obj), money = 0 }
		textCache[id] = t
		return t
	end
	-- selecting a quest touches the game's quest log: never in combat
	if U.InCombat() then return nil end
	pcall(function()
		if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.GetSelectedQuest then
			local was = C_QuestLog.GetSelectedQuest()
			C_QuestLog.SetSelectedQuest(id)
			desc, obj = GetQuestLogQuestText()
			money = GetQuestLogRewardMoney and GetQuestLogRewardMoney()
			if was and was ~= id then C_QuestLog.SetSelectedQuest(was) end
		elseif GetQuestLogIndexByID and SelectQuestLogEntry and GetQuestLogSelection then
			local i = GetQuestLogIndexByID(id)
			if not i or i == 0 then return end
			local was = GetQuestLogSelection()
			SelectQuestLogEntry(i)
			desc, obj = GetQuestLogQuestText()
			money = GetQuestLogRewardMoney and GetQuestLogRewardMoney()
			if was and was > 0 and was ~= i then SelectQuestLogEntry(was) end
		end
	end)
	if type(desc) ~= "string" and type(obj) ~= "string" then return nil end
	local t = { desc = Tokens(desc), obj = Tokens(obj), money = type(money) == "number" and money or 0 }
	textCache[id] = t
	return t
end

-- Objectives with progress, for a quest in your log: { {text, done}, ... }
local function Objectives(id)
	local out = {}
	pcall(function()
		if C_QuestLog and C_QuestLog.GetQuestObjectives then
			for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
				if o.text and o.text ~= "" then out[#out + 1] = { text = o.text, done = o.finished and true or false } end
			end
		elseif GetQuestLogIndexByID and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
			local i = GetQuestLogIndexByID(id)
			for k = 1, (i and i > 0) and GetNumQuestLeaderBoards(i) or 0 do
				local text, _, finished = GetQuestLogLeaderBoard(k, i)
				if text and text ~= "" then out[#out + 1] = { text = text, done = finished and true or false } end
			end
		end
	end)
	return out
end

-- { objectives = {...} (log only), obj = objective sentence, desc = story (log only), money, inLog }
function C.QuestText(id)
	local r = ns.data[id]
	local dataObj = r and r[27] ~= "" and Tokens(r[27]) or nil
	if not C.InLog(id) then return { obj = dataObj, objectives = {}, inLog = false } end
	local t = LogText(id) or {}
	return { obj = (t.obj and t.obj ~= "") and t.obj or dataObj, desc = t.desc, money = t.money, objectives = Objectives(id), inLog = true }
end

---------------------------------------------------------------------------
-- Quest log actions (the game does these on the selected quest).
---------------------------------------------------------------------------
local function WithSelected(id, fn)
	return pcall(function()
		if C_QuestLog and C_QuestLog.SetSelectedQuest then
			local was = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
			C_QuestLog.SetSelectedQuest(id)
			fn()
			if was and was ~= id and was ~= 0 and inLog[was] then C_QuestLog.SetSelectedQuest(was) end
		else
			local i = GetQuestLogIndexByID and GetQuestLogIndexByID(id)
			if not i or i == 0 then error("not in log") end
			SelectQuestLogEntry(i)
			fn()
		end
	end)
end

function C.CanShare(id)
	if not C.InLog(id) then return false end
	if C_QuestLog and C_QuestLog.IsPushableQuest then
		local ok, v = pcall(C_QuestLog.IsPushableQuest, id)
		return ok and v and true or false
	end
	local ok = false
	WithSelected(id, function() ok = GetQuestLogPushable and GetQuestLogPushable() and true or false end)
	return ok
end

function C.Share(id)
	if U.InCombat() then return false end
	return WithSelected(id, function() QuestLogPushQuest() end)
end

function C.Abandon(id)
	if U.InCombat() then return false end
	return WithSelected(id, function()
		if C_QuestLog and C_QuestLog.SetAbandonQuest then
			C_QuestLog.SetAbandonQuest(); C_QuestLog.AbandonQuest()
		else
			SetAbandonQuest(); AbandonQuest()
		end
	end)
end

-- A chat link for a quest (Shift+click), like the game's quest log makes.
function C.Link(id)
	local link
	if GetQuestLink then
		local ok, l = pcall(GetQuestLink, id)
		if ok and type(l) == "string" and l ~= "" then link = l end
	end
	if not link then
		local q = C.Get(id)
		if not q then return nil end
		local lvl = q.level and q.level > 0 and q.level or (UnitLevel and UnitLevel("player")) or 1
		link = ("|cffffff00|Hquest:%d:%d|h[%s]|h|r"):format(id, lvl, q.name)
	end
	return link
end

-- Shift+click (the game's chat-link click): put the quest link in chat.
-- True if it did.
function C.LinkToChat(id)
	if not (id and IsModifiedClick and IsModifiedClick("CHATLINK")) then return false end
	local link = C.Link(id)
	if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
	return true
end

-- How full the quest log is: count, the game's limit (Forever: 40).
function C.LogCount()
	local n = #C.ScanLog()
	local max
	if C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept then
		local ok, m = pcall(C_QuestLog.GetMaxNumQuestsCanAccept); if ok and type(m) == "number" and m > 0 then max = m end
	end
	if not max and C_QuestLog and C_QuestLog.GetMaxNumQuests then
		local ok, m = pcall(C_QuestLog.GetMaxNumQuests); if ok and type(m) == "number" and m > 0 then max = m end
	end
	max = max or rawget(_G, "MAX_QUESTS") or 40
	return n, max
end

-- "Your quest log 23/40", orange near full, red when full.
function C.LogCountText()
	local n, max = C.LogCount()
	local col = n >= max and "|cffff5555" or n >= max - 3 and "|cffffaa33" or "|cffcccccc"
	local tail = n >= max and " (full)" or ""
	return ("Your quest log %s%d/%d%s|r"):format(col, n, max, tail)
end

-- What kind of quest: "class" (only for your class), "dungeon", "raid" or "normal".
local CLASS_SORTS = { [-61] = true, [-81] = true, [-82] = true, [-141] = true, [-161] = true, [-162] = true,
	[-261] = true, [-262] = true, [-263] = true, [-372] = true }
function C.Kind(id)
	local q = C.Get(id)
	if not q then return "normal" end
	if q.classes ~= 0 or CLASS_SORTS[q.zoneSort] then return "class" end
	if q.raid then return "raid" end
	if q.dungeon then return "dungeon" end
	return "normal"
end
function C.ClassGroup()
	local class = UnitClass and UnitClass("player")
	return (class and class ~= "") and (class .. " quests") or "Class quests"
end
