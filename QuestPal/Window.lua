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
	local inst = C.InstancesAhead(id)[1]
	local icon = inst and (C.InstanceIcon(inst.kind, 12) .. " ") or ""
	if s.more == 0 then return Star(id) .. icon .. "|cffff5555no follow-up|r" end
	return Star(id) .. icon .. ("|cff55ff55+%d more|r"):format(s.more)
end

local MARK = { done = "|cff808080done|r", log = "|cffffd200in log|r", ready = "|cff55ff55available|r",
	level = "|cffffaa33level %d|r", locked = "|cff999999needs quest|r", skipped = "|cff808080unavailable|r", profession = "|cff99ccffprofession|r" }

local function StatusTag(id)
	local st, d = C.Status(id)
	if st == "level" then return Star(id) .. MARK.level:format(d) end
	return Star(id) .. (MARK[st] or "")
end

-- a small book before quests that are in your quest log (not on the Quest log tab, where all are)
local IN_LOG = "|TInterface\\QuestFrame\\UI-QuestLog-BookIcon:12:12|t "
local function Label(id, fallback)
	local q = C.Get(id)
	local lvl = q and (q.level and q.level > 0 and q.level or q.minLevel) or "?"
	local searching = win and win.search and (win.search:GetText() or "") ~= ""
	local mark = (win and (win.tab ~= "log" or searching) and C.InLog(id)) and IN_LOG or ""
	return ("%s[%s] %s"):format(mark, lvl, q and q.name or fallback or ("quest " .. id))
end

local TABS = { { key = "log", text = "Quest log" }, { key = "next", text = "What's next" }, { key = "rewards", text = "Rewards" }, { key = "zones", text = "Progress" }, { key = "route", text = "Turn-ins" }, { key = "dungeons", text = "Dungeons" } }

local QCOLOR = { [0] = "|cff9d9d9d", [1] = "|cffffffff", [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000" }
local function ItemRow(r, prefix)
	local name, _, quality = ns.Rewards.Info(r.item)
	local label = (QCOLOR[quality or 1] or "|cffffffff") .. (name or ("item " .. r.item)) .. "|r"
	local tag
	if not r.quest then tag = "|cff808080no quest found|r"
	elseif C.IsDone(r.quest) then tag = "|cff808080done|r"
	elseif r.steps == nil then tag = Label(r.quest):gsub("^%[%d+%] ", "")
	elseif r.steps == 0 then
		local st = C.Status(r.quest)
		tag = st == "log" and "|cffffd200in log|r" or st == "ready" and "|cff55ff55available|r" or "|cffccccccneeds quest|r"
	else tag = ("|cffccccccafter %d quest%s|r"):format(r.steps, r.steps == 1 and "" or "s") end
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
		local sort = ns.db.settings.logSort or "area"
		local SORTS = { area = "zone", type = "type", level = "level", leads = "longest chain" }
		win.listTitle:SetText(ns.Chain.LogCountText())
		win.sortBtn:SetText("Sort: " .. (SORTS[sort] or sort):gsub("^%l", string.upper))
		local rows = {}
		for _, e in ipairs(C.ScanLog()) do
			local q = C.Get(e.id)
			local complete = C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(e.id) or false
			-- where it takes place; once it's done, where you hand it in
			local area
			if complete then local w = q and ns.Cards.Spots(e.id)[1]; area = w and w.role == "turnin" and w.zone end
			area = area or (q and ns.Cards.QuestZone(e.id)) or e.header or "Somewhere else"
			local kind = C.Kind(e.id)
			if kind == "class" then area = C.ClassGroup() end
			local more = q and C.Summary(e.id).more or 0
			rows[#rows + 1] = { id = e.id, label = Label(e.id, e.title), tag = complete and "|cff55ff55turn in|r" or Tag(e.id),
				area = area, kind = kind, level = (q and q.level) or e.level or 0, complete = complete, more = more, name = (q and q.name) or e.title or "" }
		end
		local function byLevel(a, b)
			if a.complete ~= b.complete then return a.complete end
			if a.level ~= b.level then return a.level < b.level end
			return a.name < b.name
		end
		if sort == "level" then
			table.sort(rows, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.name < b.name end)
			for _, r in ipairs(rows) do out[#out + 1] = r end
			return out
		elseif sort == "leads" then
			table.sort(rows, function(a, b) if a.more ~= b.more then return a.more > b.more end return byLevel(a, b) end)
			for _, r in ipairs(rows) do out[#out + 1] = r end
			return out
		end
		if sort == "type" then
			local TYPES = { { "class", C.ClassGroup() }, { "dungeon", "Dungeon quests" }, { "raid", "Raid quests" }, { "normal", "Other quests" } }
			for _, r in ipairs(rows) do r.area = nil; for _, t in ipairs(TYPES) do if r.kind == t[1] then r.area = t[2] end end; r.area = r.area or "Other quests" end
			for i, t in ipairs(TYPES) do t.rank = i end
			local rank = {} for _, t in ipairs(TYPES) do rank[t[2]] = t.rank end
			win.groupRank = rank
		else
			win.groupRank = { [C.ClassGroup()] = 0 }
		end
		-- by area: where you go next for each quest (its mobs, or the turn-in
		-- once it's done); your zone first, then the busiest areas
		local here = ns.Guide.CurrentZone()
		local groups, order = {}, {}
		for _, r in ipairs(rows) do
			local g = groups[r.area]
			if not g then g = { name = r.area, list = {}, ready = 0 }; groups[r.area] = g; order[#order + 1] = g end
			g.list[#g.list + 1] = r
			if r.complete then g.ready = g.ready + 1 end
		end
		local rank = win.groupRank or {}
		table.sort(order, function(a, b)
			local ra, rb = rank[a.name] or 99, rank[b.name] or 99
			if ra ~= rb then return ra < rb end
			if (a.name == here) ~= (b.name == here) then return a.name == here end
			if #a.list ~= #b.list then return #a.list > #b.list end
			return a.name < b.name
		end)
		for _, g in ipairs(order) do
			table.sort(g.list, byLevel)
			local key = "log:" .. g.name
			local open = not win.collapsed[key]
			out[#out + 1] = { header = true, zone = key, toggle = "collapse",
				label = (open and "- " or "+ ") .. g.name .. (g.name == here and " |cff55ff55(you're here)|r" or ""),
				tag = g.ready > 0 and ("|cff55ff55%d to turn in|r"):format(g.ready) or ("|cffcccccc%d|r"):format(#g.list) }
			if open then
				for _, r in ipairs(g.list) do r.label = "   " .. r.label; out[#out + 1] = r end
			end
		end
		return out
	end
	local scan = ns.Guide.Scan()
	if tab == "route" then
		local plan = ns.Route.Plan()
		local R = ns.Route
		if #plan.stops == 0 then
			win.listTitle:SetText("Nothing to turn in yet")
			out[#out + 1] = { label = "|cff999999Complete a quest and it shows up here with the quickest way to turn it in.|r" }
		else
			win.listTitle:SetText(plan.seconds and ("%d stop%s, about %s%s"):format(#plan.stops, #plan.stops == 1 and "" or "s", R.Time(plan.seconds),
				(plan.copper or 0) > 0 and (", " .. R.Money(plan.copper) .. " in fares") or "") or ("%d stops"):format(#plan.stops))
			out[#out + 1] = { action = "pin", label = "|cff55ff55> Pin the first stop on my map|r" }
			if R.NotePalReady() then out[#out + 1] = { action = "notepal", label = "|cff55ff55> Copy this route to NotePal|r" } end
			if plan.noPosition then out[#out + 1] = { label = "|cffffaa33Your position is hidden here, so stops aren't in order.|r" } end
			for i, s in ipairs(plan.stops) do
				local leg = plan.legs[i]
				if leg then out[#out + 1] = { label = "|cff99ccff" .. R.LegText(leg, s) .. "|r" } end
				out[#out + 1] = { header = true, label = ("%d. %s"):format(i, s.name), tag = ("|cffcccccc%s %d, %d|r"):format(s.zone or "?", math.floor(s.mx + 0.5), math.floor(s.my + 0.5)), stop = s }
				for _, id in ipairs(s.turnIn) do out[#out + 1] = { id = id, label = "   Turn in " .. C.Get(id).name, tag = "|cff55ff55complete|r" } end
				for _, id in ipairs(s.pickUp) do
					local from = s.pickFrom and s.pickFrom[id]
					out[#out + 1] = { id = id, label = "   |cffccccccAccept " .. C.Get(id).name .. (from and (" (" .. from .. ")") or "") .. "|r", tag = Tag(id) }
				end
			end
		end
		for _, id in ipairs(plan.unknown or {}) do
			local q = C.Get(id)
			out[#out + 1] = { id = id, label = "|cff999999" .. (q and q.name or ("quest " .. id)) .. "|r", tag = "|cff999999giver unknown|r" }
		end
		state.plan = plan
		return out
	end
	if tab == "rewards" then
		local picks = ns.Rewards.Picks()
		if #picks > 0 then
			out[#out + 1] = { header = true, label = "Starred rewards", tag = "|cffccccccclick a star to unstar|r" }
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
		-- class quests first, in a group of their own (also still listed in their zone)
		local cls = {}
		for _, z in ipairs(order) do for _, id in ipairs(z.ready) do if C.Kind(id) == "class" then cls[#cls + 1] = id end end end
		if #cls > 0 then
			out[#out + 1] = { header = true, zone = "cls", label = C.ClassGroup(), tag = ("|cff55ff55%d available|r"):format(#cls) }
			for _, id in ipairs(cls) do out[#out + 1] = { id = id, label = Label(id), tag = Tag(id) } end
		end
		for _, z in ipairs(order) do
			out[#out + 1] = { header = true, zone = z.name, label = z.name .. (z.name == here and " |cff55ff55(you're here)|r" or ""),
				tag = ("|cffccccccdone %d/%d|r"):format(z.done, z.total) }
			for _, id in ipairs(z.ready) do out[#out + 1] = { id = id, label = Label(id), tag = Tag(id) } end
			for _, id in ipairs(z.soon) do out[#out + 1] = { id = id, label = "|cff999999" .. Label(id) .. "|r", tag = StatusTag(id) } end
		end
		local done = C.CompletedCount()
		win.listTitle:SetText(("%d quest%s available now%s"):format(scan.readyCount, scan.readyCount == 1 and "" or "s",
			done and (" |cff999999(%d completed)|r"):format(done) or ""))
		return out
	end
	if tab == "dungeons" then
		local list = ns.Dungeons.List()
		for i, d in ipairs(list) do
			local key = "dg:" .. d.name
			if win.expanded[key] == nil and i == 1 then win.expanded[key] = true end
			local open = win.expanded[key]
			local range = d.minLevel and d.maxLevel and (d.minLevel == d.maxLevel and (" " .. d.maxLevel) or (" %d-%d"):format(d.minLevel, d.maxLevel)) or ""
			local can = #d.log + #d.ready
			out[#out + 1] = { header = true, zone = key, toggle = true,
				label = (open and "- " or "+ ") .. C.InstanceIcon(d.kind, 12) .. " " .. d.name .. " |cff999999" .. range .. "|r",
				tag = can > 0 and ("|cff55ff55%d available|r"):format(can) or ("|cff999999%d later|r"):format(#d.locked + #d.level) }
			if open then
				-- each quest you can do now, with the locked quests it opens
				-- listed under it ("then: ..."), so you can see what leads where
				local under, rest = {}, {}
				for _, l in ipairs(d.locked) do
					if l.first then under[l.first] = under[l.first] or {}; table.insert(under[l.first], l.id)
					else rest[#rest + 1] = l.id end
				end
				local listed = {}
				local function Children(id)
					for _, c in ipairs(under[id] or {}) do
						out[#out + 1] = { id = c, label = "        |cff999999then|r |cffcccccc" .. Label(c) .. "|r", tag = "|cff999999later|r",
							tip = ("Available after %s and the quests after it."):format(C.Get(id).name) }
					end
				end
				for _, id in ipairs(d.log) do
					listed[id] = true
					out[#out + 1] = { id = id, route = id, label = "   " .. Label(id), tag = "|cffffd200in log|r" }
					Children(id)
				end
				for _, id in ipairs(d.ready) do
					listed[id] = true
					out[#out + 1] = { id = id, route = id, label = "   " .. Label(id), tag = "|cff55ff55available|r",
						tip = "Quest giver: " .. C.WhereText(id):gsub("^From ", "") }
					Children(id)
				end
				-- chains that start with a quest outside this dungeon
				local starts = {}
				for first in pairs(under) do if not listed[first] then starts[#starts + 1] = first end end
				table.sort(starts, function(x, y) return (C.Get(x).level or 0) < (C.Get(y).level or 0) end)
				for _, first in ipairs(starts) do
					local inLog = C.InLog(first)
					out[#out + 1] = { id = first, route = (not inLog) and first or nil, label = "   |cff66ccffStart with|r " .. Label(first),
						tag = inLog and "|cffffd200in log|r" or "|cff55ff55available|r",
						tip = inLog and "This quest in your log leads to the dungeon quests listed under it." or ("Accept this quest to unlock the dungeon quests listed under it. " .. C.WhereText(first)) }
					Children(first)
				end
				for _, id in ipairs(rest) do
					out[#out + 1] = { id = id, label = "   |cff999999" .. Label(id) .. "|r", tag = "|cff999999needs quest|r", tip = "Requires earlier quests that aren't available to you yet." }
				end
				for _, id in ipairs(d.level) do
					out[#out + 1] = { id = id, label = "   |cff999999" .. Label(id) .. "|r", tag = StatusTag(id) }
				end
			end
		end
		if #list == 0 then out[#out + 1] = { label = "|cff999999No dungeon quests left near your level.|r" } end
		win.listTitle:SetText("Dungeon quests |cff999999(Alt+click: go to the quest giver)|r")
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
	win.listTitle:SetText(("Quests completed: %d of %d |cff999999(click a zone)|r"):format(done, total))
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
				GameTooltip:SetText("Star this reward", 1, 1, 1)
				GameTooltip:AddLine("Starred rewards are listed at the top. Quests that lead to them get a * in every list, and QuestPal tells you when a quest giver offers one.", nil, nil, nil, true)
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
				if self.id and not (type(self.entry) == "table" and self.entry.item) and ns.Cards.SaveKeys() then
					U.Guard("NotePal", ns.Cards.ToNotePal, self.id)
					return
				end
				if self.id and not (type(self.entry) == "table" and self.entry.item) and C.LinkToChat(self.id) then return end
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
				elseif self.entry and self.entry.route and IsAltKeyDown and IsAltKeyDown() then
					U.Guard("routing", ns.Dungeons.RouteTo, self.entry.route)
					if self.id then Pick(self.id) end
				elseif self.entry and self.entry.toggle == "collapse" then
					win.collapsed[self.entry.zone] = not win.collapsed[self.entry.zone] or nil
					U.Guard("the QuestPal list", RefreshList)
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
						GameTooltip:AddLine("Some quests let you choose one reward.", 0.6, 0.6, 0.6, true)
					end
					GameTooltip:Show()
					return
				end
				if not self.id then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(C.Get(self.id) and C.Get(self.id).name or "?", 1, 0.82, 0)
				GameTooltip:AddLine(ns.View.StatusText(self.id), 1, 1, 1, true)
				if self.entry and self.entry.tip then GameTooltip:AddLine(self.entry.tip, 1, 0.82, 0, true) end
				if rawget(_G, "NotePalAPI") then GameTooltip:AddLine("Ctrl+Alt+click: add to NotePal", 0.6, 0.8, 1) end
				if self.entry and self.entry.route then GameTooltip:AddLine("Alt+click: go to the quest giver" .. (rawget(_G, "MapPalAPI") and " (MapPal route)" or " (map pin)"), 0.6, 0.8, 1) end
				GameTooltip:Show()
				U.Guard("the picture", ns.Cards.Tip, self.id)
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
	win.sortBtn:SetShown(win.tab == "log" and (win.search:GetText() or "") == "")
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
	-- list filters live with the list (2026-12-14 settings trim)
	local show = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	show:SetSize(60, 22)
	show:SetPoint("RIGHT", gear, "LEFT", -4, 0)
	show:SetText("Show")
	show:SetScript("OnClick", function(self) ns.Minimap.ToggleFilters(self) end)
	show:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Show", 1, 1, 1)
		GameTooltip:AddLine("What the lists include: grey quests, quests opening soon, quests you've done, rewards you can't wear.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	show:SetScript("OnLeave", function() GameTooltip:Hide() end)

	f.expanded = {}
	f.collapsed = {}
	-- sort button for the Quest log tab: area / level / where it leads
	f.sortBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.sortBtn:SetSize(130, 18)
	f.sortBtn:SetPoint("TOPLEFT", LIST_W - 136, -53)
	f.sortBtn:SetText("Sort")
	f.sortBtn:SetScript("OnClick", function()
		local nxt = { area = "type", type = "level", level = "leads", leads = "area" }
		ns.db.settings.logSort = nxt[ns.db.settings.logSort or "area"] or "area"
		U.Guard("the QuestPal list", RefreshList)
	end)
	f.sortBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Sort your quest log", 1, 1, 1)
		GameTooltip:AddLine("Click to switch between:", nil, nil, nil, true)
		GameTooltip:AddLine("Zone: grouped by where you go next for each quest, your zone first. Class quests have their own group at the top.", 1, 1, 1, true)
		GameTooltip:AddLine("Type: class quests, dungeon quests, raid quests, then the rest.", 1, 1, 1, true)
		GameTooltip:AddLine("Level: lowest first.", 1, 1, 1, true)
		GameTooltip:AddLine("Longest chain: quests with the most follow-ups first.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	f.sortBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.sortBtn:Hide()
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
	hint:SetText("Search quests by name")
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
	f.view = V.Create(right, { cards = true })
	-- clicking a quest in the chain shows it; keep the list's highlight in step
	f.view.onSelect = function(id)
		win.picked = id
		for _, o in ipairs(win.buttons) do o.sel:SetShown(o.id ~= nil and o.id == id) end
	end

	f:Hide()
	return f
end

-- Open the window on a tab (from a chat link). Stays open if it already is.
function W.ShowTab(tab)
	win = win or Build()
	if not win:IsShown() then win:Show() end
	SetTab(tab)
end

-- Open the window on a quest: the Quest log tab if it's in your log, else
-- What's next; the quest is selected even if that list doesn't show it.
function W.ShowQuest(id)
	if not (id and C.Get(id)) then return end
	W.ShowTab(C.InLog(id) and "log" or "next")
	Pick(id)
end

-- tab: open on this tab (the quest log key always opens the Quest log)
function W.Toggle(tab)
	win = win or Build()
	if win:IsShown() then win:Hide(); return end
	win:Show()
	if tab and win.tab ~= tab then
		SetTab(tab)
	elseif not win.tab then
		SetTab(ns.db.settings.windowTab or "log")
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
