-- The Tonight tab: pick what you want (a mix, gold, XP or gear) and how long you have;
-- it lists what to do in order, with more ideas below. "Add to list" puts the plan on
-- your NotePal list under "Tonight's plan".
-- Click a step: show the way. Alt+click: add just that step to the list.
local _, ns = ...
local T = {}
ns.PlanTab = T
local Kit = ns.Kit
local P, S, U = ns.Plan, ns.PlanSources, ns.PlanU

local ROW_H = 18
local ICONS = {
	cooldown = "Interface\\Icons\\Trade_Alchemy", flips = "Interface\\Icons\\INV_Misc_Coin_17",
	turnins = "Interface\\Icons\\INV_Misc_Note_01", quests = "Interface\\Icons\\INV_Misc_Book_08",
	dungeon = "Interface\\Icons\\INV_Misc_Key_03", raid = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
	gear = "Interface\\Icons\\INV_Chest_Chain_05", farm = "Interface\\Icons\\INV_Misc_Herb_01",
}

local panel, plan
local function Set()
	local db = ns.db
	db.plan = db.plan or {}
	if db.plan.goal == nil then db.plan.goal = "mix" end
	if db.plan.minutes == nil then db.plan.minutes = 60 end
	return db.plan
end

local function GoalText(g)
	for _, e in ipairs(P.GOALS) do if e[1] == g then return e[2] end end
	return P.GOALS[1][2]
end

local function Tip(tt, a)
	tt:SetText(a.title or "", 1, 1, 1)
	tt:AddLine(("About %s%s"):format(P.Duration(a.minutes), a.cut and " (cut to fit your time)" or a.stretched and " (uses the rest of your time)" or ""), 0.8, 0.8, 0.8)
	if (a.xp or 0) > 0 then tt:AddDoubleLine("XP", ("+%s  (%s an hour)"):format(P.Thousands(a.xp), P.Thousands(P.PerHour(a, "xp"))), 0.8, 0.8, 0.8, 1, 1, 1) end
	if (a.gold or 0) > 0 then tt:AddDoubleLine("Gold", U.Money(math.floor(a.gold)) .. "  (" .. U.Money(math.floor(P.PerHour(a, "gold"))) .. " an hour)", 0.8, 0.8, 0.8, 1, 1, 1) end
	if (a.gear or 0) > 0 then tt:AddDoubleLine("Gear", ("+%.1f%% expected  (%d upgrade%s)"):format(a.gear, a.upgrades or 0, (a.upgrades or 0) == 1 and "" or "s"), 0.8, 0.8, 0.8, 0.12, 1, 0) end
	if a.locked then tt:AddLine(a.locked, 1, 0.35, 0.35, true) end
	for _, l in ipairs(a.why or {}) do tt:AddLine(l, 0.62, 0.62, 0.62, true) end
	for _, l in ipairs(a.guess or {}) do tt:AddLine("Guess: " .. l, 0.62, 0.62, 0.62, true) end
	local route = a.map or (a.tasks and a.tasks[1] and (a.tasks[1].map or a.tasks[1].questID))
	tt:AddLine((route and "Click: show the way.  " or "") .. "Alt+click: add just this to your list.", 0, 1, 0, true)
end

local function RowClick(self)
	local a = rawget(self, "act")
	if not a then return end
	if IsAltKeyDown and IsAltKeyDown() then
		self.flash = P.StepToNotePal(a) and "added to your list" or "didn't work"
	else
		self.flash = P.RouteTo(a) and "shown on the map" or "no spot to show"
	end
	T.Refresh(true)
end

local function Row(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel)
	r:SetHeight(ROW_H)
	r:RegisterForClicks("LeftButtonUp")
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 0.82, 0, 0.10)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(16, 16)
	r.icon:SetPoint("LEFT", 2, 0)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.value:SetPoint("RIGHT", -4, 0)
	r.value:SetJustifyH("RIGHT")
	r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.title:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.title:SetPoint("RIGHT", r.value, "LEFT", -8, 0)
	r.title:SetJustifyH("LEFT")
	if r.title.SetWordWrap then r.title:SetWordWrap(false) end
	r:SetScript("OnClick", function(self) U.Guard("the Tonight tab", RowClick, self) end)
	r:SetScript("OnEnter", function(self)
		local a = rawget(self, "act")
		if not a then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		U.Guard("the Tonight tooltip", Tip, GameTooltip, a)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	panel.rows[i] = r
	return r
end

local function Header(text)
	local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetJustifyH("LEFT")
	fs:SetText(text or "")
	return fs
end

local function Cycle(values, cur)
	for i, v in ipairs(values) do if v == cur then return values[i % #values + 1] end end
	return values[1]
end

function T.Build(p)
	panel = p
	p.rows = {}
	local goal = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	goal:SetSize(130, 22)
	goal:SetPoint("TOPLEFT", 0, 0)
	goal:SetScript("OnClick", function()
		local keys = {}
		for _, e in ipairs(P.GOALS) do keys[#keys + 1] = e[1] end
		Set().goal = Cycle(keys, Set().goal)
		T.Refresh()
	end)
	goal:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("What do you want tonight?", 1, 1, 1)
		GameTooltip:AddLine("Click to switch: Best mix, Gold, XP, Gear. Steps are ranked by what they give an hour.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	goal:SetScript("OnLeave", function() GameTooltip:Hide() end)
	p.goal = goal
	local time = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	time:SetSize(80, 22)
	time:SetPoint("LEFT", goal, "RIGHT", 4, 0)
	time:SetScript("OnClick", function() Set().minutes = Cycle(P.TIMES, Set().minutes); T.Refresh() end)
	time:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("How long do you have?", 1, 1, 1)
		GameTooltip:AddLine("Click to switch: 30 minutes, 1, 2 or 3 hours.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	time:SetScript("OnLeave", function() GameTooltip:Hide() end)
	p.time = time
	local add = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	add:SetSize(96, 22)
	add:SetPoint("TOPRIGHT", 0, 0)
	add:SetText("Add to list")
	add:SetScript("OnClick", function(self)
		if not (plan and #plan.steps > 0) then return end
		local n = P.ToNotePal(plan)
		self:SetText(n and n > 0 and ("Added %d"):format(n) or "Didn't work")
		U.After(3, function() self:SetText("Add to list") end)
	end)
	add:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Add the plan to your list", 1, 1, 1)
		GameTooltip:AddLine("Each step goes on your list under \"" .. P.GROUP .. "\", in order, replacing the last plan. Alt+click a task there to show the way.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	add:SetScript("OnLeave", function() GameTooltip:Hide() end)
	p.add = add
	p.head = Header()
	p.alsoHead = Header("Also worth a look")
	p.empty = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.empty:SetJustifyH("LEFT")
	Kit.Paint(p.empty, "grey")
	p.foot = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.foot:SetPoint("BOTTOMLEFT", 2, 0)
	p.foot:SetJustifyH("LEFT")
	Kit.Paint(p.foot, "label")

	local ev = CreateFrame("Frame", nil, p)
	for _, e in ipairs({ "QUEST_LOG_UPDATE", "PLAYER_XP_UPDATE", "UPDATE_INSTANCE_INFO", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do pcall(ev.RegisterEvent, ev, e) end
	local pending = false
	ev:SetScript("OnEvent", function()
		if pending or not p:IsVisible() then return end
		pending = true
		U.After(1, function() pending = false; if p:IsVisible() then T.Refresh() end end)
	end)
	p:SetScript("OnShow", function()
		if RequestRaidInfo then pcall(RequestRaidInfo) end
		T.Refresh()
	end)
	p:SetScript("OnSizeChanged", function() if p:IsVisible() then T.Refresh(true) end end)
end

local function Fill(r, a, goal, y, width)
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", 0, y)
	r:SetWidth(width)
	r.act = a
	r.icon:SetTexture(ICONS[a.kind] or "Interface\\Icons\\INV_Misc_QuestionMark")
	r.icon:SetDesaturated(a.locked and true or false)
	local flash = rawget(r, "flash")
	r.title:SetText((a.title or "") .. (flash and ("  " .. Kit.Color("good", flash)) or ""))
	r.flash = nil
	if a.locked then r.value:SetText(Kit.Color("grey", "locked"))
	else r.value:SetText(P.Value(a, goal) .. Kit.Color("grey", "  " .. P.Duration(a.minutes))) end
	r:Show()
end

function T.Refresh(keepFlash)
	if not (panel and panel:IsVisible()) then return end
	local s = Set()
	panel.goal:SetText("Goal: " .. GoalText(s.goal))
	panel.time:SetText("Time: " .. P.Duration(s.minutes))
	local ok, res = pcall(P.Make, s.goal, s.minutes)
	if not ok then U.Guard("making the plan", error, res) return end
	plan = res
	local width = math.max(200, (panel:GetWidth() or 300))
	local height = math.max(100, (panel:GetHeight() or 260))
	local bottom = -(height - 18) -- room for the footer line
	local y = -30
	panel.head:ClearAllPoints()
	panel.head:SetPoint("TOPLEFT", 2, y)
	panel.head:SetText(#plan.steps > 0 and ("The plan  ·  about %s"):format(P.Duration(plan.minutes)) or "The plan")
	y = y - 18
	local n = 0
	local function Put(a)
		if y - ROW_H < bottom then return false end
		n = n + 1
		if not keepFlash then Row(n).flash = nil end
		Fill(Row(n), a, s.goal, y, width)
		y = y - ROW_H
		return true
	end
	for _, a in ipairs(plan.steps) do if not Put(a) then break end end
	if #plan.steps == 0 then
		panel.empty:ClearAllPoints()
		panel.empty:SetPoint("TOPLEFT", 2, y - 2)
		panel.empty:SetWidth(width - 4)
		panel.empty:SetText(plan.empty or "")
		panel.empty:Show()
		y = y - 36
	else
		panel.empty:Hide()
	end
	local more = {}
	for _, a in ipairs(plan.also) do more[#more + 1] = a end
	for _, a in ipairs(plan.locked) do more[#more + 1] = a end
	panel.alsoHead:Hide()
	if #more > 0 and y - 24 - ROW_H >= bottom then
		y = y - 6
		panel.alsoHead:ClearAllPoints()
		panel.alsoHead:SetPoint("TOPLEFT", 2, y)
		panel.alsoHead:Show()
		y = y - 18
		for _, a in ipairs(more) do if not Put(a) then break end end
	end
	for i = n + 1, #panel.rows do panel.rows[i].act = nil; panel.rows[i]:Hide() end
	local facts = {}
	if #plan.steps > 0 then
		if plan.xp > 0 then facts[#facts + 1] = Kit.Fact("XP", "+" .. P.Thousands(plan.xp)) end
		if plan.gold > 0 then facts[#facts + 1] = Kit.Fact("Gold", U.Money(math.floor(plan.gold))) end
		if plan.gear >= 1 then facts[#facts + 1] = Kit.Fact("Gear", ("+%d%%"):format(math.floor(plan.gear + 0.5)), "good") end
	end
	if plan.ctx and (plan.ctx.rested or 0) > 0 then facts[#facts + 1] = Kit.Fact("Rested", P.Thousands(plan.ctx.rested) .. " XP") end
	panel.foot:SetText(table.concat(facts, "   "))
	if #plan.steps > 0 then panel.add:Enable() else panel.add:Disable() end
end

function T.Plan() return plan end
function T.Panel() return panel end
