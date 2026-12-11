-- Main window (minimap button left-click). Left: one of three lists --
-- "What's next" (quests you can pick up now, by zone, yours first),
-- "My quest log" (each tagged dead end / +N) and "Done by zone" (progress
-- from the server's record of completed quests). Right: the picked quest's
-- status, where to get it, and its whole chain. The search box looks up any
-- quest by name.
local _, ns = ...
local U, C, V = ns.U, ns.Chain, ns.View
local W = {}
ns.Window = W

local win
local state = {}  -- Rewards tab: which zone is showing
local LIST_W, ROW = 330, 18

-- a star in front when the quest leads to one of your picked rewards
local function Star(id) return ns.Rewards.LeadsToPick(id) and "|cffffd200*|r " or "" end

local function Tag(id)
	if not C.Get(id) then return "|cff999999?|r" end
	local s = C.Summary(id)
	if s.more == 0 then return Star(id) .. "|cffff5555dead end|r" end
	return Star(id) .. ("|cff55ff55+%d|r"):format(s.more)
end

local MARK = { done = "|cff808080done|r", log = "|cffffd200in log|r", ready = "|cff55ff55take it|r",
	level = "|cffffaa33lvl %d|r", locked = "|cff999999locked|r", skipped = "|cff808080skipped|r", profession = "|cff99ccffprofession|r" }

local function StatusTag(id)
	local st, d = C.Status(id)
	if st == "level" then return Star(id) .. MARK.level:format(d) end
	return Star(id) .. (MARK[st] or "")
end

local function Label(id, fallback)
	local q = C.Get(id)
	local lvl = q and (q.level and q.level > 0 and q.level or q.minLevel) or "?"
	return ("[%s] %s"):format(lvl, q and q.name or fallback or ("quest " .. id))
end

local TABS = { { key = "next", text = "What's next" }, { key = "log", text = "Quest log" }, { key = "rewards", text = "Rewards" }, { key = "zones", text = "Progress" }, { key = "route", text = "Turn-ins" } }

local QCOLOR = { [0] = "|cff9d9d9d", [1] = "|cffffffff", [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000" }
local function ItemRow(r, prefix)
	local name, _, quality = ns.Rewards.Info(r.item)
	local label = (QCOLOR[quality or 1] or "|cffffffff") .. (name or ("item " .. r.item)) .. "|r"
	local tag
	if not r.quest then tag = "|cff808080no quest known|r"
	elseif C.IsDone(r.quest) then tag = "|cff808080done|r"
	elseif r.steps == nil then tag = Label(r.quest):gsub("^%[%d+%] ", "")
	elseif r.steps == 0 then tag = "|cff55ff55this quest|r"
	else tag = ("|cffccccccafter %d more|r"):format(r.steps) end
	return { item = r.item, id = r.from or r.quest, rewardQuest = r.quest, steps = r.steps, label = label, tag = tag }
end

-- Zones for the Rewards tab, yours first, and which one is showing.
local function RewardZones(scan)
	local list = {}
	for _, z in ipairs(ns.Guide.ZoneOrder(scan, false)) do
		if z.total > z.done then list[#list + 1] = z end
	end
	if not state.rewardZone then
		local here = ns.Guide.CurrentZone()
		state.rewardZone = 1
		for i, z in ipairs(list) do if z.name == here then state.rewardZone = i end end
	end
	if state.rewardZone > #list then state.rewardZone = 1 end
	if state.rewardZone < 1 then state.rewardZone = #list end
	return list
end

-- Rows for the list: { id=, label=, tag=, color= } or { header=true, label=, tag=, zone= }
local function Entries()
	local text = win.search:GetText() or ""
	text = text:lower():gsub("^%s+", ""):gsub("%s+$", "")
	local out = {}
	if text ~= "" then
		C.ScanLog()
		for id in pairs(ns.data) do
			local q = C.Get(id)
			if q.name:lower():find(text, 1, true) and C.ForMe(id) then
				out[#out + 1] = { id = id, label = Label(id), tag = Tag(id), level = q.level or 0, name = q.name }
			end
		end
		table.sort(out, function(a, b) return a.level < b.level or (a.level == b.level and a.name < b.name) end)
		while #out > 80 do table.remove(out) end
		win.listTitle:SetText(("Quests matching \"%s\""):format(text))
		return out
	end
	local tab = win.tab
	if tab == "log" then
		for _, e in ipairs(C.ScanLog()) do out[#out + 1] = { id = e.id, label = Label(e.id, e.title), tag = Tag(e.id) } end
		win.listTitle:SetText("Your quest log: where each one leads")
		return out
	end
	local scan = ns.Guide.Scan()
	if tab == "route" then
		local plan = ns.Route.Plan()
		local R = ns.Route
		if #plan.stops == 0 then
			win.listTitle:SetText("Nothing to hand in yet")
			out[#out + 1] = { label = "|cff999999Finish a quest and it shows up here with the best way to hand it in.|r" }
		else
			win.listTitle:SetText(plan.seconds and ("%d stop%s, about %s%s"):format(#plan.stops, #plan.stops == 1 and "" or "s", R.Time(plan.seconds),
				(plan.copper or 0) > 0 and (", " .. R.Money(plan.copper) .. " in fares") or "") or ("%d stops"):format(#plan.stops))
			out[#out + 1] = { action = "pin", label = "|cff55ff55> Pin the first stop on my map|r" }
			if R.NotePalReady() then out[#out + 1] = { action = "notepal", label = "|cff55ff55> Copy this route to NotePal|r" } end
			if plan.noPosition then out[#out + 1] = { label = "|cffffaa33Can't see where you are here, so this isn't in order.|r" } end
			for i, s in ipairs(plan.stops) do
				local leg = plan.legs[i]
				if leg then out[#out + 1] = { label = "|cff99ccff" .. R.LegText(leg, s) .. "|r" } end
				out[#out + 1] = { header = true, label = ("%d. %s"):format(i, s.name), tag = ("|cffcccccc%s %d, %d|r"):format(s.zone or "?", math.floor(s.mx + 0.5), math.floor(s.my + 0.5)), stop = s }
				for _, id in ipairs(s.turnIn) do out[#out + 1] = { id = id, label = "   Turn in " .. C.Get(id).name, tag = "|cff55ff55done|r" } end
				for _, id in ipairs(s.pickUp) do out[#out + 1] = { id = id, label = "   |cffccccccPick up " .. C.Get(id).name .. "|r", tag = Tag(id) } end
			end
		end
		for _, id in ipairs(plan.unknown or {}) do
			local q = C.Get(id)
			out[#out + 1] = { id = id, label = "|cff999999" .. (q and q.name or ("quest " .. id)) .. "|r", tag = "|cff999999where?|r" }
		end
		state.plan = plan
		return out
	end
	if tab == "rewards" then
		local picks = ns.Rewards.Picks()
		if #picks > 0 then
			out[#out + 1] = { header = true, label = "Your picks", tag = "|cffccccccclick the star to drop|r" }
			for _, p in ipairs(picks) do out[#out + 1] = ItemRow(p) end
		end
		local zones = RewardZones(scan)
		local z = zones[state.rewardZone]
		if z then
			local items = ns.Rewards.ForZone(z)
			out[#out + 1] = { header = true, label = "Rewards from quests in " .. z.name, tag = ("|cffcccccc%d item%s|r"):format(#items, #items == 1 and "" or "s") }
			for _, r in ipairs(items) do out[#out + 1] = ItemRow(r) end
			win.listTitle:SetText(("%s |cff999999(%d of %d zones, use < >)|r"):format(z.name, state.rewardZone, #zones))
		else
			win.listTitle:SetText("No quests left anywhere. Nice.")
		end
		return out
	end
	if tab == "next" then
		local order, here = ns.Guide.ZoneOrder(scan, true)
		for _, z in ipairs(order) do
			out[#out + 1] = { header = true, zone = z.name, label = z.name .. (z.name == here and " |cff99ccff(you are here)|r" or ""),
				tag = ("|cffccccccdone %d/%d|r"):format(z.done, z.total) }
			for _, id in ipairs(z.ready) do out[#out + 1] = { id = id, label = Label(id), tag = Tag(id) } end
			for _, id in ipairs(z.soon) do out[#out + 1] = { id = id, label = "|cff999999" .. Label(id) .. "|r", tag = StatusTag(id) } end
		end
		local done = C.CompletedCount()
		win.listTitle:SetText(("%d quest%s you can pick up now%s"):format(scan.readyCount, scan.readyCount == 1 and "" or "s",
			done and (" |cff999999(%d done in total)|r"):format(done) or ""))
		return out
	end
	-- zones: progress per zone; click a zone to list its quests
	local order = ns.Guide.ZoneOrder(scan, false)
	local done, total = 0, 0
	for _, z in ipairs(order) do
		if z.total > 0 then
			done, total = done + z.done, total + z.total
			local open = win.expanded[z.name]
			local pct = math.floor(z.done / z.total * 100 + 0.5)
			out[#out + 1] = { header = true, zone = z.name, toggle = true,
				label = (open and "- " or "+ ") .. z.name, tag = ("%s%d/%d|r"):format(pct >= 100 and "|cff55ff55" or "|cffcccccc", z.done, z.total) }
			if open then
				for _, id in ipairs(z.all) do
					local st = C.Status(id)
					local lbl = Label(id)
					if st == "done" or st == "skipped" then lbl = "|cff808080" .. lbl .. "|r" end
					out[#out + 1] = { id = id, label = lbl, tag = StatusTag(id) }
				end
			end
		end
	end
	win.listTitle:SetText(("Quests you've done: %d of %d you can get |cff999999(click a zone)|r"):format(done, total))
	return out
end

local function Pick(id)
	win.picked = id
	win.view:SetQuest(id)
	for _, o in ipairs(win.buttons) do o.sel:SetShown(o.id ~= nil and o.id == win.picked) end
end

local function RefreshList()
	local list = Entries()
	for i, e in ipairs(list) do
		local b = win.buttons[i]
		if not b then
			b = CreateFrame("Button", nil, win.listContent)
			b:SetSize(LIST_W - 30, ROW)
			b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
			local hl = b:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(1, 0.82, 0, 0.2)
			b.sel = b:CreateTexture(nil, "BACKGROUND")
			b.sel:SetAllPoints()
			b.sel:SetColorTexture(1, 0.82, 0, 0.12)
			b.head = b:CreateTexture(nil, "BACKGROUND")
			b.head:SetAllPoints()
			b.head:SetColorTexture(1, 1, 1, 0.07)
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetSize(14, 14)
			b.icon:SetPoint("LEFT", 20, 0)
			b.star = CreateFrame("Button", nil, b)
			b.star:SetSize(14, 14)
			b.star:SetPoint("LEFT", 3, 0)
			b.star.row = b
			b.star.tex = b.star:CreateTexture(nil, "ARTWORK")
			b.star.tex:SetAllPoints()
			b.star.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
			b.star:SetScript("OnClick", function(self)
				local e = self.row.entry
				if e and e.item then ns.Rewards.Toggle(e.item); U.Guard("the QuestPal list", RefreshList) end
			end)
			b.star:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText("Pick this reward", 1, 1, 1)
				GameTooltip:AddLine("Starred items go in Your picks. Quests that lead to them get a * in every list, and QuestPal tells you when a quest giver offers one.", nil, nil, nil, true)
				GameTooltip:Show()
			end)
			b.star:SetScript("OnLeave", function() GameTooltip:Hide() end)
			b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			b.label:SetPoint("LEFT", 4, 0)
			b.label:SetPoint("RIGHT", -70, 0)
			b.label:SetJustifyH("LEFT")
			b.label:SetWordWrap(false)
			b.tag = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			b.tag:SetPoint("RIGHT", -2, 0)
			b:SetScript("OnClick", function(self)
				if self.entry and self.entry.action then
					local plan = state.plan
					if self.entry.action == "pin" and plan and plan.stops[1] then
						local s = plan.stops[1]
						U.Guard("the map pin", ns.Guide.PinAt, s.mapID, s.mx, s.my, ns.Route.StopText(s))
					elseif self.entry.action == "notepal" then
						U.Guard("NotePal", ns.Route.SendToNotePal, plan)
					end
				elseif self.entry and self.entry.stop then
					local s = self.entry.stop
					U.Guard("the map pin", ns.Guide.PinAt, s.mapID, s.mx, s.my, ns.Route.StopText(s))
				elseif self.entry and self.entry.toggle then
					win.expanded[self.entry.zone] = not win.expanded[self.entry.zone] or nil
					U.Guard("the QuestPal list", RefreshList)
				elseif self.id then
					Pick(self.id)
				end
			end)
			b:SetScript("OnEnter", function(self)
				local e = self.entry
				if e and e.item then
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetItemByID(e.item)
					if e.rewardQuest and C.Get(e.rewardQuest) then
						GameTooltip:AddLine(" ")
						GameTooltip:AddLine(("Reward from: %s"):format(C.Get(e.rewardQuest).name), 1, 0.82, 0)
						if e.steps and e.steps > 0 and self.id and C.Get(self.id) then
							GameTooltip:AddLine(("Start with %s, then %d more quest%s."):format(C.Get(self.id).name, e.steps, e.steps == 1 and "" or "s"), 0.8, 0.8, 0.8, true)
						end
						GameTooltip:AddLine("Some quests let you pick one of their rewards.", 0.6, 0.6, 0.6, true)
					end
					GameTooltip:Show()
					return
				end
				if not self.id then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(C.Get(self.id) and C.Get(self.id).name or "?", 1, 0.82, 0)
				GameTooltip:AddLine(ns.View.StatusText(self.id), 1, 1, 1, true)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
			win.buttons[i] = b
		end
		b.entry = e
		b.id = e.id
		b.label:SetFontObject(e.header and "GameFontNormalSmall" or "GameFontHighlightSmall")
		b.label:SetText(e.label)
		b.label:ClearAllPoints()
		b.label:SetPoint("LEFT", e.item and 38 or 4, 0)
		b.label:SetPoint("RIGHT", -70, 0)
		b.icon:SetShown(e.item and true or false)
		b.star:SetShown(e.item and true or false)
		if e.item then
			local GetIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
			b.icon:SetTexture(GetIcon and GetIcon(e.item) or "Interface\\Icons\\INV_Misc_QuestionMark")
			b.star.tex:SetAlpha(ns.Rewards.IsWanted(e.item) and 1 or 0.25)
			b.star.tex:SetDesaturated(not ns.Rewards.IsWanted(e.item))
		end
		b.tag:SetText(e.tag or "")
		b.head:SetShown(e.header and true or false)
		b.sel:SetShown(e.id ~= nil and e.id == win.picked)
		b:Show()
	end
	for i = #list + 1, #win.buttons do win.buttons[i]:Hide(); win.buttons[i].id = nil; win.buttons[i].entry = nil end
	win.listContent:SetSize(LIST_W - 30, math.max(10, #list * ROW))
	if #list == 0 then win.empty:Show() else win.empty:Hide() end
	win:SelectTab(win.tab)
	local zs = win.tab == "rewards" and (win.search:GetText() or "") == ""
	win.prevZone:SetShown(zs); win.nextZone:SetShown(zs)
	return list
end

local function SetTab(key)
	win.tab = key
	ns.db.settings.windowTab = key
	win.search:SetText("")
	local list = RefreshList()
	-- pick the first quest of the new list
	for _, e in ipairs(list) do if e.id then Pick(e.id) return end end
	Pick(nil)
end

local function Build()
	local tabs = {}
	for i, t in ipairs(TABS) do tabs[i] = { t.key, t.text } end
	local f = ns.Kit.Window({
		name = "QuestPalWindow", title = "QuestPal: keep your quests moving",
		width = 860, height = 500,
		pos = function() return ns.db and ns.db.settings end,
		tabs = tabs,
		onTab = function(key) SetTab(key) end,
	})
	local gear = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	gear:SetSize(76, 22)
	gear:SetPoint("TOPLEFT", LIST_W - 82, -29)
	gear:SetText("Settings")
	gear:SetScript("OnClick", function(self) ns.Minimap.ToggleMenu(self) end)

	f.expanded = {}
	for i, dir in ipairs({ -1, 1 }) do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(22, 18)
		b:SetPoint("TOPLEFT", LIST_W - 52 + (i - 1) * 24, -53)
		b:SetText(dir < 0 and "<" or ">")
		b:SetScript("OnClick", function()
			state.rewardZone = (state.rewardZone or 1) + dir
			U.Guard("the QuestPal list", RefreshList)
		end)
		if dir < 0 then f.prevZone = b else f.nextZone = b end
		b:Hide()
	end
	f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.search:SetSize(LIST_W - 110, 20)
	f.search:SetPoint("TOPLEFT", 18, -30)
	f.search:SetAutoFocus(false)
	f.search:SetScript("OnTextChanged", function() U.Guard("searching", RefreshList) end)
	f.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
	f.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	local hint = f.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 4, 0)
	hint:SetText("Search any quest by name")
	f.search:HookScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
	f.search:HookScript("OnEditFocusGained", function() hint:Hide() end)
	f.search:HookScript("OnEditFocusLost", function(self) hint:SetShown(self:GetText() == "") end)

	f.listTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.listTitle:SetPoint("TOPLEFT", 12, -56)
	f.listTitle:SetPoint("RIGHT", f, "LEFT", LIST_W - 56, 0)
	f.listTitle:SetJustifyH("LEFT")
	local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -72)
	scroll:SetPoint("BOTTOMLEFT", 8, 10)
	scroll:SetWidth(LIST_W - 30)
	f.listContent = CreateFrame("Frame", nil, scroll)
	f.listContent:SetSize(LIST_W - 30, 10)
	scroll:SetScrollChild(f.listContent)
	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.empty:SetPoint("TOPLEFT", 14, -76)
	f.empty:SetText("Nothing here.")
	f.buttons = {}

	local div = f:CreateTexture(nil, "ARTWORK")
	div:SetColorTexture(1, 1, 1, 0.15)
	div:SetPoint("TOPLEFT", LIST_W + 2, -30)
	div:SetPoint("BOTTOMLEFT", LIST_W + 2, 8)
	div:SetWidth(1)
	local right = CreateFrame("Frame", nil, f)
	right:SetPoint("TOPLEFT", LIST_W + 6, -28)
	right:SetPoint("BOTTOMRIGHT", -6, 6)
	f.view = V.Create(right)

	f:Hide()
	return f
end

function W.Toggle()
	win = win or Build()
	if win:IsShown() then win:Hide(); return end
	win:Show()
	if not win.tab then
		SetTab(ns.db.settings.windowTab or "next")
	else
		RefreshList()
		win.view:Refresh()
	end
end

-- The quest log fires updates in bursts; redraw at most twice a second.
local pending = false
function W.RefreshIfShown()
	if not (win and win:IsShown()) or pending then return end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		if win:IsShown() then U.Guard("the QuestPal window", function() RefreshList(); win.view:Refresh() end) end
	end)
end
