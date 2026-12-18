-- "Don't auto-track quests": the game adds a quest to the objective tracker
-- when you accept it, and classic-style clients also add one whenever you
-- make progress on it. With this setting on, QuestPal takes those automatic
-- additions straight back out. A quest you track yourself (shift-click in the
-- quest log) is left alone until your next login, when every quest is
-- untracked again.
local _, ns = ...
local U = ns.U
local T = {}
ns.Tracking = T

local function S() return ns.db.settings end

local function LogIndex(id)
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id); if ok and i then return i end
	end
	if GetQuestLogIndexByID then
		local ok, i = pcall(GetQuestLogIndexByID, id); if ok and i and i > 0 then return i end
	end
end

-- questID of a log index (classic events pass the index)
local function QuestAt(index)
	if C_QuestLog and C_QuestLog.GetQuestIDForLogIndex then
		local ok, id = pcall(C_QuestLog.GetQuestIDForLogIndex, index); if ok and id and id > 0 then return id end
	end
	if GetQuestLogTitle then
		local ok, _, _, _, _, _, _, _, id = pcall(GetQuestLogTitle, index); if ok and id and id > 0 then return id end
	end
end

function T.IsWatched(id)
	if C_QuestLog and C_QuestLog.GetQuestWatchType then
		local ok, w = pcall(C_QuestLog.GetQuestWatchType, id); if ok then return w ~= nil end
	end
	if C_QuestLog and C_QuestLog.IsQuestWatched then
		local ok, w = pcall(C_QuestLog.IsQuestWatched, id); if ok then return w and true or false end
	end
	local i = LogIndex(id)
	if i and IsQuestWatched then return IsQuestWatched(i) and true or false end
	return false
end

function T.Unwatch(id)
	if not T.IsWatched(id) then return false end
	local done = false
	if C_QuestLog and C_QuestLog.RemoveQuestWatch then done = pcall(C_QuestLog.RemoveQuestWatch, id) end
	if (not done or T.IsWatched(id)) and RemoveQuestWatch then
		local i = LogIndex(id)
		if i then done = pcall(RemoveQuestWatch, i) end
	end
	if QuestWatch_Update then pcall(QuestWatch_Update) end
	return done
end

-- The game turns its auto-tracking options off too, where it has them.
function T.ApplyCVars()
	if not SetCVar then return end
	local v = S().noAutoTrack and "0" or "1"
	pcall(SetCVar, "autoQuestWatch", v)
	pcall(SetCVar, "autoQuestProgress", v)
end

-- Untrack shortly after the game tracked it, and once more a moment later in
-- case the tracker added it after us.
local function Untrack(id)
	if not (S().noAutoTrack and id) then return end
	if U.InCombat() then return U.AfterCombat("untrack all", T.UntrackAll) end
	C_Timer.After(0.2, function() U.Guard("untracking", T.Unwatch, id) end)
	C_Timer.After(1.5, function() U.Guard("untracking", T.Unwatch, id) end)
end

-- Every quest in the log, untracked. Done at login (quests tracked before
-- this setting existed, or re-tracked by the game while QuestPal wasn't looking).
function T.UntrackAll()
	local n = 0
	for _, e in ipairs(ns.Chain.ScanLog()) do
		if T.IsWatched(e.id) and T.Unwatch(e.id) then n = n + 1 end
	end
	return n
end

-- quests the game touched just now (accepted, progress, completed): any watch
-- added to them in the next few seconds is the game's, not yours
local recent = {}
local function Touched(id) if id then recent[id] = GetTime and GetTime() or 0 end end
local function RecentlyTouched(id)
	local t = id and recent[id]
	return t and ((GetTime and GetTime() or 0) - t) < 4
end

function T.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_WATCH_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_LOG_CRITERIA_UPDATE", "PLAYER_LOGIN" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, e, a, b)
		if e == "PLAYER_LOGIN" then
			U.Guard("the tracking setting", T.ApplyCVars)
			if S().noAutoTrack then
				-- the log isn't always filled at login; do it once it is
				C_Timer.After(3, function() U.Guard("untracking", T.UntrackAll) end)
			end
			return
		end
		if not S().noAutoTrack then return end
		if e == "QUEST_ACCEPTED" then
			-- classic passes (logIndex, questID), modern passes (questID)
			local id = (b and b > 0) and b or a
			Touched(id); Untrack(id)
		elseif e == "QUEST_WATCH_UPDATE" or e == "QUEST_LOG_CRITERIA_UPDATE" then
			-- progress: the game may track it now (before or after this event)
			local id = (e == "QUEST_WATCH_UPDATE" and QuestAt(a)) or a
			Touched(id); Untrack(id)
		elseif e == "QUEST_WATCH_LIST_CHANGED" then
			-- anything added to the tracker comes straight back off, including
			-- clicks on a quest in the log or on the map
			if a and b then Untrack(a)
			elseif not a then C_Timer.After(0.2, function() U.AfterCombat("untrack all", T.UntrackAll) end) end
		end
	end)
	T.ApplyCVars()
	-- catch every add, whoever makes it
	local function after(id) if S().noAutoTrack and type(id) == "number" then Untrack(id) end end
	if C_QuestLog and type(C_QuestLog.AddQuestWatch) == "function" then hooksecurefunc(C_QuestLog, "AddQuestWatch", after) end
	if type(AddQuestWatch) == "function" then
		hooksecurefunc("AddQuestWatch", function(index) if S().noAutoTrack then Untrack(QuestAt(index)) end end)
	end
end

function T.Toggle()
	S().noAutoTrack = not S().noAutoTrack
	T.ApplyCVars()
	if S().noAutoTrack then
		local n = T.UntrackAll()
		if n > 0 then U.Print(("Untracked %d quest%s."):format(n, n == 1 and "" or "s")) end
	end
end
