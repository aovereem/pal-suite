-- Panels beside the quest giver's window (when a quest is offered or turned
-- in) and beside the quest log (the selected quest), plus the chat / screen
-- notices. Our frames are parented to UIParent and only anchored to Blizzard's,
-- so nothing of theirs gets touched.
local _, ns = ...
local U, C, V = ns.U, ns.Chain, ns.View
local P = {}
ns.Panels = P

local function S() return ns.db.settings end

local function MakePanel(name, title)
	local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
	f:SetSize(340, 420)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		f:SetBackdropColor(0, 0, 0, 0.92)
	end
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 10, -9)
	f.title:SetText(title)
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	f.body = CreateFrame("Frame", nil, f)
	f.body:SetPoint("TOPLEFT", 4, -26)
	f.body:SetPoint("BOTTOMRIGHT", -4, 4)
	f.view = V.Create(f.body)
	f:Hide()
	return f
end

local function ShowBeside(panel, host, id)
	if not host or not host:IsShown() then panel:Hide(); return end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", host, "TOPRIGHT", -2, -12)
	panel:SetHeight(math.max(300, math.min(520, (host:GetHeight() or 420) - 40)))
	panel:Show()
	panel.view:SetQuest(id)
end

---------------------------------------------------------------------------
-- Quest giver
---------------------------------------------------------------------------
local giver

local function OnOffer(event)
	local id = GetQuestID and GetQuestID()
	if not id or id == 0 then return end
	C.ScanLog()
	if S().giverPanel then
		giver = giver or MakePanel("QuestPalGiverPanel", "QuestPal: quest chain")
		ShowBeside(giver, QuestFrame, id)
	end
	if event == "QUEST_DETAIL" then U.Guard("the picks alert", ns.Rewards.OnOffer, id) end
	if event == "QUEST_DETAIL" and S().screenWarn and C.Get(id) and C.Summary(id).more == 0 and not ns.Rewards.LeadsToPick(id) then
		UIErrorsFrame:AddMessage("QuestPal: " .. (C.Get(id).name) .. " has no follow-up quest.", 1, 0.35, 0.35)
	end
end

---------------------------------------------------------------------------
-- Quest log
---------------------------------------------------------------------------
local logPanel

local function SelectedLogQuest()
	if GetQuestLogSelection and GetQuestLogTitle then
		local i = GetQuestLogSelection()
		if i and i > 0 then
			local _, _, _, isHeader, _, _, _, id = GetQuestLogTitle(i)
			if not isHeader and id and id > 0 then return id end
		end
	end
	if C_QuestLog and C_QuestLog.GetSelectedQuest then
		local id = C_QuestLog.GetSelectedQuest()
		if id and id > 0 then return id end
	end
end

-- Forever draws the modern quest log inside the world map (QuestMapFrame);
-- the old QuestLogFrame is kept as a fallback for classic-style clients.
local mapQuest -- quest shown in the map's quest details, if any

local function LogHost()
	if QuestLogFrame and QuestLogFrame:IsShown() then return QuestLogFrame end
	if QuestLogDetailFrame and QuestLogDetailFrame:IsShown() then return QuestLogDetailFrame end
	if mapQuest and WorldMapFrame and WorldMapFrame:IsShown() then return WorldMapFrame end
end

function P.UpdateLog()
	local host = LogHost()
	if not host or not S().logPanel then
		if logPanel then logPanel:Hide() end
		return
	end
	local id = (host == WorldMapFrame) and mapQuest or SelectedLogQuest()
	if not id then if logPanel then logPanel:Hide() end return end
	C.ScanLog()
	logPanel = logPanel or MakePanel("QuestPalLogPanel", "QuestPal: quest chain")
	ShowBeside(logPanel, host, id)
end

---------------------------------------------------------------------------
-- Tags on quest names in the quest log: "(+3)" or "(dead end)". Added inside
-- the row's own SetText, so the game sizes the row with the tag included.
---------------------------------------------------------------------------
local hookedText = setmetatable({}, { __mode = "k" })  -- FontString -> its row
local lastSet = setmetatable({}, { __mode = "k" })     -- FontString -> text we wrote

function P.TagFor(id)
	if not C.Get(id) then return nil end
	local s = C.Summary(id)
	local inst = C.InstancesAhead(id)[1]
	local icon = inst and (" " .. C.InstanceIcon(inst.kind, 12)) or ""
	if s.more == 0 then return " |cffff5555(no follow-up)|r" .. icon end
	return (" |cff55ff55(+%d more)|r"):format(s.more) .. icon
end

local busy = false
local TagVisibleRows
local function TagRow(text)
	if busy or not S().logTags then return end
	if U.InCombat() then return U.AfterCombat("log tags", function() TagVisibleRows() end) end
	local row = hookedText[text]
	local id = row and row.questID
	if not id then return end
	local cur = text:GetText()
	if not cur or cur == lastSet[text] then return end
	local tag = P.TagFor(id)
	if not tag then return end
	busy = true
	local new = cur .. tag
	text:SetText(new)
	lastSet[text] = new
	busy = false
end

function TagVisibleRows()
	local pool = QuestScrollFrame and QuestScrollFrame.titleFramePool
	if not (pool and pool.EnumerateActive) then return end
	for row in pool:EnumerateActive() do
		local text = row.Text
		if text and not hookedText[text] then
			hookedText[text] = row
			hooksecurefunc(text, "SetText", function(self) U.Guard("quest log tags", TagRow, self) end)
			TagRow(text) -- this first time the row is already drawn; later draws size it right
		end
	end
end

local function HookLog()
	local function later() C_Timer.After(0, function() U.Guard("the quest log panel", P.UpdateLog) end) end
	for _, fn in ipairs({ "SelectQuestLogEntry", "QuestLog_SetSelection", "QuestLog_Update" }) do
		if type(_G[fn]) == "function" then hooksecurefunc(fn, later) end
	end
	for _, f in ipairs({ QuestLogFrame, QuestLogDetailFrame }) do
		if f then
			f:HookScript("OnShow", later)
			f:HookScript("OnHide", function() if logPanel then logPanel:Hide() end end)
		end
	end
	-- modern map quest log
	if type(QuestLogQuests_Update) == "function" then
		hooksecurefunc("QuestLogQuests_Update", function()
			if U.InCombat() then return U.AfterCombat("log tags", function() TagVisibleRows() end) end
			U.Guard("quest log tags", TagVisibleRows)
		end)
	end
	if type(QuestMapFrame_ShowQuestDetails) == "function" then
		hooksecurefunc("QuestMapFrame_ShowQuestDetails", function(questID) mapQuest = questID; later() end)
	end
	if type(QuestMapFrame_CloseQuestDetails) == "function" then
		hooksecurefunc("QuestMapFrame_CloseQuestDetails", function() mapQuest = nil; later() end)
	end
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnHide", function() mapQuest = nil; if logPanel then logPanel:Hide() end end)
	end
end

---------------------------------------------------------------------------
-- Chat notice when a quest is accepted
---------------------------------------------------------------------------
local function OnAccepted(a, b)
	if not S().chatNotice then return end
	local id = (b and b > 0) and b or a
	local q = C.Get(id)
	if not q then return end
	local s = C.Summary(id)
	if s.more == 0 then
		U.Print(("%s: |cffff5555no follow-up quest|r."):format(U.QuestLink(id, q.name)))
	else
		local nxt = {}
		for _, n in ipairs(C.Next(id)) do nxt[#nxt + 1] = U.QuestLink(n, C.Get(n).name) end
		U.Print(("%s: |cff55ff55%d more quest%s in this chain|r (next: %s)."):format(U.QuestLink(id, q.name), s.more, s.more == 1 and "" or "s", table.concat(nxt, ", ")))
	end
	local pick = ns.Rewards.PickLine(id)
	if pick then U.Print(pick) end
	for _, d in ipairs(C.InstancesAhead(id)) do
		if d.steps == 0 then
			U.Print(("%s |cff66bbffThis is a %s quest: %s.|r"):format(C.InstanceIcon(d.kind), d.kind, d.name))
		else
			U.Print(("%s |cff66bbffLeads to a %s: %s, %d quest%s later|r %s"):format(C.InstanceIcon(d.kind), d.kind, d.name, d.steps, d.steps == 1 and "" or "s", U.TabLink("dungeons", "Dungeons")))
		end
	end
end

function P.HideAll()
	if giver then giver:Hide() end
	if logPanel then logPanel:Hide() end
end

local syncPending = false
function P.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "QUEST_DETAIL", "QUEST_COMPLETE", "QUEST_PROGRESS", "QUEST_FINISHED", "QUEST_ACCEPTED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, e, a, b)
		if e == "QUEST_DETAIL" or e == "QUEST_COMPLETE" or e == "QUEST_PROGRESS" then
			U.Guard("the quest giver panel", OnOffer, e)
		elseif e == "QUEST_FINISHED" then
			if giver then giver:Hide() end
		elseif e == "QUEST_ACCEPTED" then
			U.Guard("the accept notice", OnAccepted, a, b)
		elseif e == "QUEST_LOG_UPDATE" or e == "QUEST_TURNED_IN" then
			if e == "QUEST_TURNED_IN" and a then
				C.MarkTurnedIn(a)
				C_Timer.After(1, function() U.Guard("the turn-in tip", ns.Guide.TurnInTip, a) end)
			end
			C.ResetCaches()
			if logPanel and logPanel:IsShown() then U.Guard("the quest log panel", P.UpdateLog) end
			if ns.Window then ns.Window.RefreshIfShown() end
			if not syncPending then
				syncPending = true
				C_Timer.After(2, function() syncPending = false; U.Guard("the NotePal route", ns.Route.SyncIfChanged) end)
			end
		end
	end)
	if QuestFrame then QuestFrame:HookScript("OnHide", function() if giver then giver:Hide() end end) end
	HookLog()
end
