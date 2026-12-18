-- The game's other character tabs, drawn inside the character sheet so they
-- don't jump to the game's window (from WarlockPal, a player 2026-12-13): Reputation, Skills,
-- PvP and Currency. Read-only lists in the Pal kit look; clicking a
-- reputation shows it on your experience bar, clicking a heading folds it.
-- Every game call is guarded: anything missing or hidden on Forever just
-- leaves that part out.
local _, ns = ...
local U = ns.U
local Kit = ns.Kit
local Sheet = ns.Sheet
if not Sheet then return end

local ROW, ROWS = 18, 25

local function Pass(ok, ...)
	if not ok then return end
	for i = 1, select("#", ...) do
		if U.Secret((select(i, ...))) then return end
	end
	return ...
end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return end
	return Pass(pcall(fn, ...))
end
local function Num(n)
	n = tonumber(n)
	if not n then return "0" end
	local s = tostring(math.floor(n + 0.5))
	while true do
		local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		s = r
		if k == 0 then return s end
	end
end

---------------------------------------------------------------------------
-- A scrolling list: headings (gold, fold with a click), bars, plain rows
---------------------------------------------------------------------------

-- item = { head = "Text", collapsed = bool, click = fn }
--      | { name, bar = { min, max, value, r, g, b }, text, right, tip, click }
--      | { name, value, kind, tip }
local function BuildList(pf)
	local l = { offset = 0, items = {}, rows = {} }
	pf.list = l
	local w = 820
	for i = 1, ROWS do
		local r = CreateFrame("Button", nil, pf)
		r:SetSize(w, ROW)
		r:SetPoint("TOPLEFT", 8, -8 - (i - 1) * ROW)
		r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		r.head = Kit.Section(r, "", w)
		r.head:SetAllPoints()
		r.fold = r:CreateTexture(nil, "ARTWORK")
		r.fold:SetSize(14, 14)
		r.fold:SetPoint("RIGHT", -4, 1)
		r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.name:SetPoint("LEFT", 14, 0)
		r.name:SetWidth(260)
		r.name:SetJustifyH("LEFT")
		r.name:SetWordWrap(false)
		Kit.Paint(r.name, "label")
		r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.value:SetPoint("RIGHT", -8, 0)
		r.value:SetJustifyH("RIGHT")
		local bar = CreateFrame("StatusBar", nil, r)
		bar:SetPoint("LEFT", 290, 0)
		bar:SetSize(380, 13)
		bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
		bar.bg = bar:CreateTexture(nil, "BACKGROUND")
		bar.bg:SetAllPoints()
		bar.bg:SetColorTexture(0, 0, 0, 0.5)
		bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		bar.text:SetPoint("CENTER", 0, 0)
		r.bar = bar
		r:SetScript("OnClick", function(self) if self.item and self.item.click then self.item.click(self.item) end end)
		r:SetScript("OnEnter", function(self)
			local tip = self.item and self.item.tip
			if not tip then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tip[1] or "", 1, 1, 1)
			for k = 2, #tip do GameTooltip:AddLine(tip[k], 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		l.rows[i] = r
	end
	l.empty = Kit.Empty(pf, "", "")
	l.pos = Kit.Note(pf, "")
	l.pos:SetPoint("BOTTOMRIGHT", -10, 6)
	l.pos:SetJustifyH("RIGHT")
	pf:EnableMouseWheel(true)
	pf:SetScript("OnMouseWheel", function(_, delta)
		l.offset = l.offset - delta * 3
		if pf.repaint then pf.repaint() end
	end)
	return l
end

local function PaintList(pf, items, emptyTitle, emptyText)
	local l = pf.list
	l.items = items
	l.offset = math.max(0, math.min(l.offset, #items - ROWS))
	for i = 1, ROWS do
		local r, it = l.rows[i], items[l.offset + i]
		r.item = it
		if not it then
			r:Hide()
		else
			r:Show()
			local head = it.head ~= nil
			r.head:SetShown(head)
			r.fold:SetShown(head and it.click ~= nil)
			r.name:SetShown(not head)
			r.value:SetShown(not head)
			r.bar:SetShown(not head and it.bar ~= nil)
			if head then
				r.head:SetText(it.head)
				r.fold:SetTexture(it.collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
			else
				r.name:SetText(it.name or "")
				r.value:SetText(it.right or it.value or "")
				Kit.Paint(r.value, it.kind or "white")
				if it.bar then
					local b = it.bar
					local lo, hi, v = b[1] or 0, b[2] or 1, b[3] or 0
					if hi <= lo then hi = lo + 1 end
					r.bar:SetMinMaxValues(lo, hi)
					r.bar:SetValue(math.max(lo, math.min(hi, v)))
					r.bar:SetStatusBarColor(b[4] or 0.2, b[5] or 0.6, b[6] or 1)
					r.bar.text:SetText(it.text or "")
				end
			end
		end
	end
	local none = #items == 0
	l.empty:SetShown(none)
	if none then l.empty:Set(emptyTitle, emptyText) end
	l.pos:SetText(#items > ROWS and ("%d-%d of %d. Scroll with the mouse wheel."):format(l.offset + 1,
		math.min(l.offset + ROWS, #items), #items) or "")
end

local function Panel(def)
	Sheet:AddPanel({
		key = def.key, label = def.label, game = def.game, items = def.items,
		build = function(pf)
			BuildList(pf)
			pf.repaint = function()
				local ok, items = pcall(def.items)
				if not ok then Sheet.Report("Character sheet " .. def.label, items); items = {} end
				PaintList(pf, items or {}, def.emptyTitle, def.emptyText)
			end
		end,
		paint = function(pf) pf.repaint() end,
	})
	for _, e in ipairs(def.events or {}) do
		ns.On(e, function() Sheet:Soon() end)
	end
end
Sheet.TabsPanel = Panel

---------------------------------------------------------------------------
-- Reputation
---------------------------------------------------------------------------

local STANDING = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local STANDING_COLOR = {
	{ 0.8, 0.13, 0.13 }, { 0.8, 0.13, 0.13 }, { 0.75, 0.27, 0 }, { 0.9, 0.7, 0 },
	{ 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 }, { 0, 0.6, 0.1 },
}

-- one faction, from whichever call this game version has
local function Faction(i)
	if C_Reputation and type(C_Reputation.GetFactionDataByIndex) == "function" then
		local d = Safe(C_Reputation.GetFactionDataByIndex, i)
		if type(d) == "table" then
			return { name = d.name, desc = d.description, standing = d.reaction, lo = d.currentReactionThreshold,
				hi = d.nextReactionThreshold, value = d.currentStanding, atWar = d.atWarWith, isHeader = d.isHeader,
				collapsed = d.isCollapsed, hasRep = d.isHeaderWithRep, watched = d.isWatched, child = d.isChild }
		end
	end
	local name, desc, standing, lo, hi, value, atWar, _, isHeader, collapsed, hasRep, watched, child = Safe(GetFactionInfo, i)
	if not name then return end
	return { name = name, desc = desc, standing = standing, lo = lo, hi = hi, value = value, atWar = atWar,
		isHeader = isHeader, collapsed = collapsed, hasRep = hasRep, watched = watched, child = child }
end

local function NumFactions()
	if C_Reputation and type(C_Reputation.GetNumFactions) == "function" then return Safe(C_Reputation.GetNumFactions) or 0 end
	return Safe(GetNumFactions) or 0
end

local function Fold(i, collapsed)
	local CR = C_Reputation or {}
	if collapsed then Safe(CR.ExpandFactionHeader or ExpandFactionHeader, i)
	else Safe(CR.CollapseFactionHeader or CollapseFactionHeader, i) end
	Sheet:Soon()
end

local function Watch(i, watched)
	local CR = C_Reputation or {}
	Safe(CR.SetWatchedFactionByIndex or SetWatchedFactionIndex, watched and 0 or i)
	Sheet:Soon()
end

Panel({
	key = "rep", label = "Reputation", game = "ReputationFrame",
	events = { "UPDATE_FACTION" },
	emptyTitle = "No reputations yet",
	emptyText = "Factions show up here once you meet them.",
	items = function()
		local items = {}
		for i = 1, NumFactions() do
			local f = Faction(i)
			if f then
				local idx = i
				local hasBar = not f.isHeader or f.hasRep
				if f.isHeader and not f.child then
					items[#items + 1] = { head = f.name, collapsed = f.collapsed, click = function() Fold(idx, f.collapsed) end }
				end
				if hasBar and f.standing then
					local col = STANDING_COLOR[f.standing] or STANDING_COLOR[4]
					local lo, hi, v = f.lo or 0, f.hi or 1, f.value or 0
					local word = STANDING[f.standing] or ""
					local tip = { f.name }
					if f.desc and f.desc ~= "" then tip[#tip + 1] = f.desc end
					if f.atWar then tip[#tip + 1] = "|cffff5a5aAt war|r" end
					tip[#tip + 1] = f.watched and "Shown on your experience bar. Click to stop."
						or "Click to show it on your experience bar."
					items[#items + 1] = {
						name = (f.isHeader and f.child) and Kit.Color("gold", f.name) or f.name,
						bar = { 0, hi - lo, v - lo, col[1], col[2], col[3] },
						text = ("%s  %s / %s"):format(word, Num(v - lo), Num(hi - lo)),
						right = f.watched and Kit.Badge("best", "on your bar") or (f.atWar and Kit.Color("bad", "at war")) or "",
						tip = tip, click = function() Watch(idx, f.watched) end,
					}
				end
			end
		end
		return items
	end,
})

---------------------------------------------------------------------------
-- Skills
---------------------------------------------------------------------------

Panel({
	key = "skills", label = "Skills", game = "SkillsFrame",
	events = { "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL" },
	emptyTitle = "No skills to show",
	emptyText = "You haven't learned any professions yet.",
	items = function()
		local items = {}
		local function Bar(name, rank, max, mod)
			local bonus = (mod and mod ~= 0) and (" (%+d)"):format(mod) or ""
			local maxed = rank and rank >= max
			items[#items + 1] = {
				name = name, bar = { 0, max, rank or 0, 0.25, 0.4, 0.85 },
				text = ("%s / %s%s"):format(Num(rank), Num(max), bonus),
				right = maxed and Kit.Color("grey", "maxed") or "",
			}
		end
		-- Forever's client: professions only (GetProfessions), no skill line list
		if type(GetNumSkillLines) ~= "function" and type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
			local ok, a, b, c, d, e, f = pcall(GetProfessions)
			if not ok then return items end
			local main, other = {}, {}
			local list = { a, b, c, d, e, f }
			for i = 1, 6 do
				local idx = list[i]
				if type(idx) == "number" and not U.Secret(idx) then
					local okI, name, _, rank, max, _, _, _, mod = pcall(GetProfessionInfo, idx)
					if okI and type(name) == "string" and not U.Secret(name, rank, max) and type(max) == "number" and max > 0 then
						table.insert(i <= 2 and main or other, { name, rank, max, mod })
					end
				end
			end
			if #main > 0 then items[#items + 1] = { head = "Professions" } end
			for _, p in ipairs(main) do Bar(p[1], p[2], p[3], p[4]) end
			if #other > 0 then items[#items + 1] = { head = "Secondary skills" } end
			for _, p in ipairs(other) do Bar(p[1], p[2], p[3], p[4]) end
			return items
		end
		for i = 1, Safe(GetNumSkillLines) or 0 do
			local name, isHeader, expanded, rank, temp, mod, max = Safe(GetSkillLineInfo, i)
			if name then
				local idx = i
				if isHeader then
					items[#items + 1] = { head = name, collapsed = not expanded, click = function()
						if expanded then Safe(CollapseSkillHeader, idx) else Safe(ExpandSkillHeader, idx) end
						Sheet:Soon()
					end }
				elseif max and max > 1 then
					local bonus = (mod and mod ~= 0) and (" (%+d)"):format(mod) or ""
					local maxed = rank and rank >= max
					items[#items + 1] = {
						name = name, bar = { 0, max, rank or 0, 0.25, 0.4, 0.85 },
						text = ("%s / %s%s"):format(Num(rank), Num(max), bonus),
						right = maxed and Kit.Color("grey", "maxed") or "",
					}
				else
					items[#items + 1] = { name = name, value = "" }
				end
			end
		end
		return items
	end,
})

---------------------------------------------------------------------------
-- PvP (the old honor system: rank, kills, contribution)
---------------------------------------------------------------------------

Panel({
	key = "pvp", label = "PvP", game = "PVPRankFrame",
	events = { "PLAYER_PVP_KILLS_CHANGED", "PLAYER_PVP_RANK_CHANGED", "HONOR_CURRENCY_UPDATE" },
	emptyTitle = "No PvP record yet",
	emptyText = "Your honorable kills and rank show up here once you have some.",
	items = function()
		local items = {}
		local rank = Safe(UnitPVPRank, "player")
		local rankName = rank and rank > 0 and Safe(GetPVPRankInfo, rank)
		local progress = Safe(GetPVPRankProgress)
		items[#items + 1] = { head = "Rank" }
		items[#items + 1] = { name = "Current rank", value = rankName or "None" }
		if progress then
			items[#items + 1] = { name = "Toward the next rank", bar = { 0, 1, progress, 0.9, 0.7, 0 },
				text = ("%d%%"):format(math.floor(progress * 100 + 0.5)) }
		end
		local function Block(title, hk, dk, honor)
			if not (hk or dk or honor) then return end
			items[#items + 1] = { head = title }
			if hk then items[#items + 1] = { name = "Honorable kills", value = Num(hk) } end
			if dk and dk > 0 then items[#items + 1] = { name = "Dishonorable kills", value = Num(dk), kind = "bad" } end
			if honor then items[#items + 1] = { name = "Honor", value = Num(honor) } end
		end
		local hk, honor = Safe(GetPVPSessionStats)
		Block("Today", hk, nil, honor)
		local yk, ydk, ycontrib = Safe(GetPVPYesterdayStats)
		Block("Yesterday", yk, ydk, ycontrib)
		local wk, wcontrib = Safe(GetPVPThisWeekStats)
		Block("This week", wk, nil, wcontrib)
		local lk, ldk, high = Safe(GetPVPLifetimeStats)
		Block("Lifetime", lk, ldk, nil)
		if high and high > 0 then
			items[#items + 1] = { name = "Highest rank", value = Safe(GetPVPRankInfo, high) or tostring(high) }
		end
		if #items <= 2 and not rankName then return {} end
		return items
	end,
})

---------------------------------------------------------------------------
-- Currency
---------------------------------------------------------------------------

local function CurrencyInfo(i)
	local CI = C_CurrencyInfo
	if CI and type(CI.GetCurrencyListInfo) == "function" then
		local d = Safe(CI.GetCurrencyListInfo, i)
		if type(d) == "table" then return d end
	end
	local name, isHeader, expanded, _, _, count, icon, max = Safe(GetCurrencyListInfo, i)
	if name then return { name = name, isHeader = isHeader, isHeaderExpanded = expanded, quantity = count, iconFileID = icon, maxQuantity = max } end
end

Panel({
	key = "currency", label = "Currency", game = "TokenFrame",
	events = { "CURRENCY_DISPLAY_UPDATE" },
	emptyTitle = "No currencies yet",
	emptyText = "Badges, tokens and marks you collect show up here.",
	items = function()
		local items = {}
		local CI = C_CurrencyInfo or {}
		local n = Safe(CI.GetCurrencyListSize or GetCurrencyListSize) or 0
		for i = 1, n do
			local d = CurrencyInfo(i)
			if d and d.name then
				local idx = i
				if d.isHeader then
					items[#items + 1] = { head = d.name, collapsed = not d.isHeaderExpanded, click = function()
						Safe(CI.ExpandCurrencyList or ExpandCurrencyList, idx, not d.isHeaderExpanded)
						Sheet:Soon()
					end }
				else
					local pic = d.iconFileID and (Kit.Tex(d.iconFileID, 0) .. " ") or ""
					local q = Num(d.quantity)
					if d.maxQuantity and d.maxQuantity > 0 then q = q .. Kit.Color("grey", " / " .. Num(d.maxQuantity)) end
					items[#items + 1] = { name = pic .. d.name, value = q }
				end
			end
		end
		return items
	end,
})
