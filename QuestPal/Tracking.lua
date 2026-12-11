-- "Don't auto-track quests": the game adds a quest to the objective tracker
-- when you accept it, and classic-style clients also add one whenever you
-- make progress on it. With this setting on, QuestPal takes those automatic
-- additions straight back out. A quest you track yourself (shift-click in the
-- quest log) is left alone, because that never comes from accepting or
-- progress.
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
	C_Timer.After(0.2, function() U.Guard("untracking", T.Unwatch, id) end)
	C_Timer.After(1.5, function() U.Guard("untracking", T.Unwatch, id) end)
end

function T.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_WATCH_UPDATE", "PLAYER_LOGIN" }) do pcall(ev.RegisterEvent, ev, e) end
	local watchedBefore = {}
	ev:SetScript("OnEvent", function(_, e, a, b)
		if e == "PLAYER_LOGIN" then U.Guard("the tracking setting", T.ApplyCVars); return end
		if not S().noAutoTrack then return end
		if e == "QUEST_ACCEPTED" then
			-- classic passes (logIndex, questID), modern passes (questID)
			local id = (b and b > 0) and b or a
			Untrack(id)
		elseif e == "QUEST_WATCH_UPDATE" then
			-- progress on a quest: the game may now auto-track it; undo that
			-- unless you were already tracking it yourself
			local id = QuestAt(a) or a
			if id and not T.IsWatched(id) then Untrack(id) end
		end
	end)
	T.ApplyCVars()
end

function T.Toggle()
	S().noAutoTrack = not S().noAutoTrack
	T.ApplyCVars()
end
