-- The dungeon run coach's link to MapPal (GroupPal builds the run plan; MapPal draws it).
-- Read-only views of the dungeon map's route for other Pals, plus your party's quests on the map:
-- GroupPal hands over which quests party members have (they share them over addon messages), and the
-- map's quest marks and boss tooltips then show those too, with whose they are.
--   MapPalAPI.DungeonRun(instanceID)  -> { id, name, stops = { { name, rare, event, note, quests = { "Loot X (Quest)" } } } } or nil
--                                        (nil id = the dungeon you're in); stops in the route's order
--   MapPalAPI.DungeonQuestIDs(instanceID) -> { questID = true } quests that have something to do in that dungeon
--   MapPalAPI.ShowDungeon(instanceID) -> opens the dungeon map; true if MapPal has a map for it
--   MapPalAPI.SetGroupQuests(instanceID, { [questID] = { who = "Grukk, Zul", complete = bool } } or nil)
-- Nothing here changes the map's own data or saved routes.
local _, ns = ...
local DM = ns.DungeonMap
if not (DM and type(MapPalAPI) == "table") then return end

local group = {} -- instanceID -> { [questID] = { who, complete } }
local active = false -- only while drawing quest marks / boss quest lines, so givers and reminders stay yours only

local ownState, ownLine = DM.QuestState, DM.QuestLine
local function GroupEntry(q)
	if not active then return nil end
	for _, list in pairs(group) do if list[q] then return list[q] end end
end
DM.QuestState = function(q)
	local st = ownState(q)
	if st then return st end
	local g = GroupEntry(q)
	if not g then return nil end
	-- a party member's quest: their objective texts aren't shared, so every part shows until it's handed in
	return { complete = g.complete and true or false, objs = {}, who = g.who }
end
DM.QuestLine = function(e, o, st)
	local line, qn = ownLine(e, o, st)
	local g = GroupEntry(e.q)
	if g and qn then
		if st and st.who then qn = qn .. ", for " .. g.who else qn = qn .. ", also " .. g.who end
	end
	return line, qn
end
local function WithGroup(fn)
	return function(...)
		active = true
		local r = { pcall(fn, ...) }
		active = false
		if not r[1] then error(r[2], 0) end
		return select(2, unpack(r))
	end
end
DM.QuestTargets = WithGroup(DM.QuestTargets)
DM.BossQuests = WithGroup(DM.BossQuests)

MapPalAPI.DungeonRun = function(id)
	id = tonumber(id) or DM.InstanceID()
	local mm = id and DM.MAPS[id]
	if not mm then return nil end
	local sel, all = DM.Route(id)
	local out = { id = id, name = mm.name, stops = {} }
	for _, i in ipairs(sel) do
		local s = all[i] and all[i][1]
		if s then
			out.stops[#out.stops + 1] = { name = s[1], rare = s.rare and true or false, event = s[4] == "event" or (type(s.tip) == "string" and s.tip:find("^Event") ~= nil),
				note = type(s.tip) == "string" and s.tip or nil, quests = DM.BossQuests(id, s[1]) }
		end
	end
	return out
end
MapPalAPI.DungeonQuestIDs = function(id)
	local out = {}
	for _, e in ipairs(DM.QUESTS and DM.QUESTS[tonumber(id) or -1] or {}) do out[e.q] = true end
	return out
end
MapPalAPI.ShowDungeon = function(id)
	id = tonumber(id) or DM.InstanceID()
	if not (id and DM.MAPS[id]) then return false end
	local ok, res = pcall(DM.Show, id)
	return ok and res ~= false
end
MapPalAPI.SetGroupQuests = function(id, list)
	id = tonumber(id)
	if not id then return end
	group[id] = type(list) == "table" and next(list) and list or nil
	if DM.Redraw then pcall(DM.Redraw, id) end
end
MapPalAPI.coach = 1
