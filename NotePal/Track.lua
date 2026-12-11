-- Reads the quest log and your bags for tracked list entries.
-- Forever has both the classic quest-log functions and the modern
-- C_QuestLog ones depending on build, so each read tries both.
local _, ns = ...
local T = {}
ns.Track = T

local function IsFlaggedDone(id)
	local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
	if not f then return false end
	local ok, done = pcall(f, id)
	return ok and done and true or false
end

-- Quests in your log: { {id=, title=, level=, index=, complete=} }, headers skipped.
function T.Quests()
	local list = {}
	local n = GetNumQuestLogEntries and GetNumQuestLogEntries()
	if n and GetQuestLogTitle then
		for i = 1, n do
			local title, level, _, isHeader, _, isComplete, _, id = GetQuestLogTitle(i)
			if not isHeader and id and id > 0 then
				list[#list + 1] = { id = id, title = title, level = level, index = i,
					complete = isComplete == 1 or isComplete == true }
			end
		end
	elseif C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
		for i = 1, C_QuestLog.GetNumQuestLogEntries() do
			local info = C_QuestLog.GetInfo(i)
			if info and not info.isHeader and info.questID and info.questID > 0 then
				local complete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID)
				list[#list + 1] = { id = info.questID, title = info.title, level = info.level,
					index = i, complete = complete and true or false }
			end
		end
	end
	return list
end

local function Objectives(q)
	local lines = {}
	if C_QuestLog and C_QuestLog.GetQuestObjectives then
		local objs = C_QuestLog.GetQuestObjectives(q.id)
		if objs and #objs > 0 then
			for _, o in ipairs(objs) do
				if o.text and o.text ~= "" then
					lines[#lines + 1] = { text = o.text, finished = o.finished and true or false }
				end
			end
			return lines
		end
	end
	if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
		for j = 1, GetNumQuestLeaderBoards(q.index) or 0 do
			local text, _, finished = GetQuestLogLeaderBoard(j, q.index)
			if text and text ~= "" then
				lines[#lines + 1] = { text = text, finished = finished and true or false }
			end
		end
	end
	return lines
end

-- state: "turnedin", "ready", "active" or "missing" (not in this character's log).
-- quests: the result of T.Quests(), so one refresh scans the log once.
function T.QuestStatus(id, quests)
	for _, q in ipairs(quests) do
		if q.id == id then
			local lines = Objectives(q)
			local ready = q.complete
			if not ready and #lines > 0 then
				ready = true
				for _, l in ipairs(lines) do if not l.finished then ready = false end end
			end
			return { state = ready and "ready" or "active", lines = lines }
		end
	end
	if IsFlaggedDone(id) then return { state = "turnedin", lines = {} } end
	return { state = "missing", lines = {} }
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

function T.ItemCount(id)
	local f = (C_Item and C_Item.GetItemCount) or GetItemCount
	return f and f(id) or 0
end

function T.ItemIcon(id)
	if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
	if GetItemIcon then return GetItemIcon(id) end
end

function T.ItemName(id)
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	return f and f(id)
end

local function SlotInfo(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local info = C_Container.GetContainerItemInfo(bag, slot)
		return info and info.itemID, info and info.iconFileID
	elseif GetContainerItemInfo then
		local icon, _, _, _, _, _, _, _, _, id = GetContainerItemInfo(bag, slot)
		return id, icon
	end
end

-- Everything in your bags, one entry per item: { {id=, name=, icon=, count=} } by name.
function T.Bags()
	local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	local seen, list = {}, {}
	if not numSlots then return list end
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		for slot = 1, numSlots(bag) or 0 do
			local id, icon = SlotInfo(bag, slot)
			if id and not seen[id] then
				seen[id] = true
				list[#list + 1] = { id = id, icon = icon or T.ItemIcon(id),
					name = T.ItemName(id) or ("Item " .. id), count = T.ItemCount(id) }
			end
		end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

---------------------------------------------------------------------------
-- Search: one box finds quests (your log first, then every quest your
-- character can do) and items (your bags, or any item the game already
-- knows by its exact name).
---------------------------------------------------------------------------

local MAX_RESULTS = 12
local lowerNames -- quest id -> lowercased name, built on first search

local function HasBit(mask, bit)
	return mask == 0 or math.floor(mask / bit) % 2 == 1
end

local function CanDo(row)
	local _, _, raceID = UnitRace("player")
	local _, _, classID = UnitClass("player")
	if raceID and not HasBit(row[4], 2 ^ (raceID - 1)) then return false end
	if classID and not HasBit(row[5], 2 ^ (classID - 1)) then return false end
	return true
end

-- Results: { kind = "quest"|"item", id=, name=, icon=, note= } best first.
function T.Search(text)
	local q = strlower(strtrim(text or ""))
	local out, seen = {}, {}
	if #q < 2 then return out end
	local function Add(r)
		local key = r.kind .. r.id
		if seen[key] or #out >= MAX_RESULTS then return end
		seen[key] = true
		out[#out + 1] = r
	end
	local function Match(name) return name and strlower(name):find(q, 1, true) end

	for _, e in ipairs(T.Quests()) do
		if Match(e.title) then
			Add({ kind = "quest", id = e.id, name = e.title, note = "in your log" })
		end
	end
	for _, e in ipairs(T.Bags()) do
		if Match(e.name) then
			Add({ kind = "item", id = e.id, name = e.name, icon = e.icon, note = e.count .. " in bags" })
		end
	end
	-- Any item the game has seen, if you type its full name.
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if f then
		local name, link = f(strtrim(text))
		local id = link and tonumber(link:match("item:(%d+)"))
		if id then Add({ kind = "item", id = id, name = name, icon = T.ItemIcon(id), note = T.ItemCount(id) .. " in bags" }) end
	end

	-- Every quest your character can do, nearest your level first.
	local names = ns.QuestNames
	if names and #out < MAX_RESULTS then
		if not lowerNames then
			lowerNames = {}
			for id, row in pairs(names) do lowerNames[id] = strlower(row[1]) end
		end
		local level = UnitLevel("player") or 1
		local hits = {}
		for id, lname in pairs(lowerNames) do
			if lname:find(q, 1, true) and CanDo(names[id]) then hits[#hits + 1] = id end
		end
		local function Dist(id) return math.abs((names[id][2] or level) - level) end
		table.sort(hits, function(a, b)
			local da, db = Dist(a), Dist(b)
			if da ~= db then return da < db end
			return a < b
		end)
		for _, id in ipairs(hits) do
			local row = names[id]
			Add({ kind = "quest", id = id, name = row[1], note = row[2] and ("level " .. row[2]) or "" })
		end
	end
	return out
end

-- An item link (shift-click from bags or chat) as a search result.
function T.FromLink(link)
	local id = link and tonumber(link:match("item:(%d+)"))
	if not id then return end
	return { kind = "item", id = id, name = link:match("%[(.-)%]") or T.ItemName(id) or ("Item " .. id),
		icon = T.ItemIcon(id), note = T.ItemCount(id) .. " in bags" }
end
