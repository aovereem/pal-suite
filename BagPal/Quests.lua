-- Which quest each bag item is for, read from your quest log's objectives
-- ("Bloodscalp Tusk: 3/10") and quest-use items. Quest items no quest in your
-- log asks for get their own section, so leftovers are easy to spot and destroy.
-- The item's tooltip says which quest it is for, or that none is.
local _, ns = ...
local U = ns.U
local Q = {}
ns.Quests = Q

local titles = {} -- quests now in your log, by title
Q.map = {} -- [item name, lower case] = { { title, have, need }, ... }

local function Add(name, title, have, need)
	if not name or name == "" then return end
	local key = name:lower()
	Q.map[key] = Q.map[key] or {}
	table.insert(Q.map[key], { title = title, have = tonumber(have), need = tonumber(need) })
end

local function Objective(text, title)
	if type(text) ~= "string" then return end
	local name, have, need = text:match("^(.-):%s*(%d+)%s*/%s*(%d+)")
	if not name then have, need, name = text:match("^(%d+)%s*/%s*(%d+)%s+(.+)$") end
	Add(name or text:match("^(.-):") or text, title, have, need)
end

function Q.Rebuild()
	Q.map = {}
	titles = {}
	local CQ = C_QuestLog or {}
	local n = (GetNumQuestLogEntries and GetNumQuestLogEntries())
		or (CQ.GetNumQuestLogEntries and CQ.GetNumQuestLogEntries()) or 0
	for i = 1, n do
		local title, isHeader, questID
		if GetQuestLogTitle then
			local t, _, _, h, _, _, _, id = GetQuestLogTitle(i)
			title, isHeader, questID = t, h, id
		elseif CQ.GetInfo then
			local info = CQ.GetInfo(i)
			if info then title, isHeader, questID = info.title, info.isHeader, info.questID end
		end
		if title and not isHeader then
			titles[title] = true
			if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
				for j = 1, GetNumQuestLeaderBoards(i) or 0 do
					local text, kind = GetQuestLogLeaderBoard(j, i)
					if kind == "item" then Objective(text, title) end
				end
			elseif CQ.GetQuestObjectives and questID then
				for _, o in ipairs(CQ.GetQuestObjectives(questID) or {}) do
					if o.type == "item" then Objective(o.text, title) end
				end
			end
			if GetQuestLogSpecialItemInfo then
				local link = GetQuestLogSpecialItemInfo(i)
				if type(link) == "string" then Add(link:match("%[(.-)%]"), title) end
			end
		end
	end
end

-- Items a quest hands you when you take it (notes, letters, packages) are not
-- objectives, and the game gives addons no list of them. So BagPal watches:
-- quest items that land in your bags within a few seconds of accepting a quest
-- are remembered as that quest's items. Items you got before BagPal 1.4.1 can't
-- be known this way.
local function Sources() ns.db.questSources = ns.db.questSources or {}; return ns.db.questSources end

function Q.For(name, id)
	local hit = name and Q.map[name:lower()]
	if hit then return hit end
	local src = id and ns.db and Sources()[id]
	if src and titles[src] then return { { title = src, given = true } } end
end

local counts, recent, accepted = nil, {}, {}
local function Count()
	local c = {}
	for bag = 0, U.LastBag() do
		for slot = 1, U.NumSlots(bag) do
			local it = U.SlotInfo(bag, slot)
			if it then c[it.id] = (c[it.id] or 0) + it.count end
		end
	end
	return c
end

local function Remember(id, title)
	local class = select(6, U.GetItemInfoInstant(id))
	if class == 12 or class == 15 then Sources()[id] = title end
end

local function OnBags()
	local now, before = GetTime(), counts
	counts = Count()
	if not before then return end
	for id, n in pairs(counts) do
		if n > (before[id] or 0) then
			recent[id] = now
			for _, a in ipairs(accepted) do
				if now - a.t < 5 then Remember(id, a.title) end
			end
		end
	end
end

local function OnAccepted(a, b)
	local title
	local CQ = C_QuestLog or {}
	for _, v in ipairs({ b, a }) do
		if not title and type(v) == "number" and CQ.GetTitleForQuestID then title = CQ.GetTitleForQuestID(v) end
	end
	if not title and type(a) == "number" and GetQuestLogTitle then title = GetQuestLogTitle(a) end
	if not title then return end
	local now = GetTime()
	table.insert(accepted, { t = now, title = title })
	while #accepted > 5 do table.remove(accepted, 1) end
	for id, t in pairs(recent) do
		if now - t < 3 then Remember(id, title) end
	end
end

-- With QuestPal on: every quest that asks for this item and where you stand
-- with it, then whether to keep it. Returns false when QuestPal is off or
-- doesn't know the item.
local MAX_QUESTS = 3
local function QuestLines(tt, id)
	local api = rawget(_G, "QuestPalAPI")
	if not id or type(api) ~= "table" or type(api.ItemQuests) ~= "function" then return false end
	local ok, list = pcall(api.ItemQuests, id)
	if not ok or type(list) ~= "table" or #list == 0 then return false end
	for i = 1, math.min(#list, MAX_QUESTS) do
		local q = list[i]
		tt:AddDoubleLine("For quest: " .. q.name, q.text, 1, 0.82, 0, 0.8, 0.8, 0.8)
	end
	if #list > MAX_QUESTS then tt:AddLine(("+%d more quests"):format(#list - MAX_QUESTS), 0.8, 0.8, 0.8) end
	if list.keep then
		tt:AddLine("Keep it: a quest you can still do needs it.", 0.55, 0.85, 0.45, true)
	else
		tt:AddLine("Safe to destroy: no quest you can still do needs it.", 1, 0.35, 0.35, true)
		tt:AddLine("If deleting warns that it abandons a quest, say No.", 0.8, 0.8, 0.8, true)
	end
	return true
end

-- Tooltip lines for a bag item.
local function Tip(tt, bag, slot)
	local f = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
	local link = f and f(bag, slot)
	local name = link and link:match("%[(.-)%]")
	if not name then return end
	local id = tonumber(link:match("item:(%d+)"))
	local quests = Q.For(name, id)
	local isQuest, starter = U.IsQuestItem(bag, slot)
	if not isQuest and not quests then
		local classID
		if id then classID = select(6, U.GetItemInfoInstant(id)) end
		isQuest = classID == 12
	end
	if quests then
		for _, q in ipairs(quests) do
			local count = q.need and (" (%d/%d)"):format(q.have or 0, q.need) or (q.given and " (given by the quest)" or "")
			tt:AddLine("Quest: " .. q.title .. count, 1, 0.82, 0)
		end
	elseif starter then
		tt:AddLine("Starts a quest you don't have yet", 1, 0.82, 0)
	elseif isQuest and QuestLines(tt, id) then
		-- QuestPal knows which quests use it
	elseif isQuest then
		tt:AddLine("Not an objective of any quest in your log.", 1, 0.35, 0.35, true)
		tt:AddLine("It may still belong to a quest that handed it to you. If deleting warns that it abandons a quest, say No.", 0.8, 0.8, 0.8, true)
	else
		return
	end
	tt:Show()
end

function Q.Init()
	Q.Rebuild()
	if hooksecurefunc and GameTooltip and GameTooltip.SetBagItem then
		hooksecurefunc(GameTooltip, "SetBagItem", function(tt, bag, slot) U.Guard("quest tooltip", Tip, tt, bag, slot) end)
	end
	local watch = CreateFrame("Frame")
	pcall(watch.RegisterEvent, watch, "BAG_UPDATE_DELAYED")
	pcall(watch.RegisterEvent, watch, "QUEST_ACCEPTED")
	watch:SetScript("OnEvent", function(_, e, a, b)
		if e == "QUEST_ACCEPTED" then U.Guard("noting quest items", OnAccepted, a, b)
		else U.Guard("noting quest items", OnBags) end
	end)
	local ev = CreateFrame("Frame")
	pcall(ev.RegisterEvent, ev, "QUEST_LOG_UPDATE")
	pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
	local pending = false
	ev:SetScript("OnEvent", function()
		if pending then return end
		pending = true
		C_Timer.After(0.5, function()
			pending = false
			U.Guard("reading the quest log", Q.Rebuild)
			if ns.Decor then ns.Decor.Schedule() end
		end)
	end)
end
