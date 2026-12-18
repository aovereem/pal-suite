-- The ClassPal window. Gear tab: your best-in-slot list for your class, spec and level
-- (click a row: the next pick; Alt+click: on your NotePal list). Training tab: what to
-- train now and next, spell books and class quests.
local _, ns = ...
local U = ns.U
local Kit = ns.Kit
local W = {}
ns.Window = W

local WIDTH, HEIGHT, ROW_H = 500, 470, 22
local QUALITY_HEX = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000" }

local frame, gear, train, tab, level
W.tab = "gear"

local function Level() return level or U.Level() end

-- the spec setting cycles auto -> each spec -> auto
local function SpecLabel()
	local class = U.Class()
	local Wt = ns.Weights.For(class, ns.Profile())
	if not Wt then return "?" end
	if ns.Profile() == "auto" then return Wt.label .. " |cff9d9d9d(talents)|r" end
	return Wt.label
end
function W.CycleSpec()
	local specs = ns.Weights.Specs(U.Class())
	local cur, nextKey = ns.Profile(), "auto"
	if cur == "auto" then nextKey = specs[1] and specs[1].key or "auto"
	else
		for i, s in ipairs(specs) do if s.key == cur then nextKey = specs[i + 1] and specs[i + 1].key or "auto" end end
	end
	ns.SetProfile(nextKey)
	ns.Changed()
end

---------------------------------------------------------------------------
-- Gear tab
---------------------------------------------------------------------------

-- text for one row: slot, item, gain, source, entry shown
function W.RowText(row, show)
	if row.covered then return row.label, "|cff9d9d9dtwo-hander above|r", "", "", nil end
	local e
	if not show and row.pinned then e = row.pinned
	else
		local p = row.picks[show or 1] or row.picks[1]
		e = p and p.e
	end
	if not e then return row.label, "|cff9d9d9dnothing found yet|r", "", "", nil end
	local name, ready = ns.Plan.Label(e.id)
	local item = "|c" .. (QUALITY_HEX[e.quality or 1] or "ffffffff") .. name .. "|r"
	if not ready then item = "|cff9d9d9d" .. name .. "|r" end
	if e.pinned then item = "|cffffd100Goal|r " .. item
	elseif (show or 1) > 1 then item = ("|cff9d9d9d#%d|r "):format(show) .. item end
	if e.set then item = item .. " |cff33ff99(set)|r" end
	local gain = ""
	if e.worn then gain = Kit.Badge("best", "worn")
	elseif e.gain > 0 then gain = Kit.Color("good", ("+%d%%"):format(math.floor(e.pct + 0.5))) end
	if ns.ToNotePal.Has(e.id) then gain = gain .. " |TInterface\\RaidFrame\\ReadyCheck-Waiting:0|t" end
	return row.label, item, gain, e.source or "", e
end

local function RowTip(self)
	local e = self.entry
	if not e then return end
	-- the item you point at sits just under its name; the game puts its "Equipped" compare to the right
	GameTooltip:SetOwner(self, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("TOPLEFT", self.item or self, "BOTTOMLEFT", 0, -4)
	if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, e.id)
	elseif GameTooltip.SetHyperlink then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. e.id) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(("Best in slot #%d for %s at level %d"):format(e.rank, (ns.Weights.For(U.Class(), ns.Profile()) or {}).label or "you", Level()), 1, 0.82, 0)
	GameTooltip:AddLine("From: " .. (e.source or "?"), 0.8, 0.8, 0.8, true)
	if e.item and ns.Gear.Stage then
		local st = ns.Gear.STAGES[ns.Gear.Stage(e.item)]
		if st and Level() >= 55 then GameTooltip:AddLine("Stage: " .. st, 0.8, 0.8, 0.8) end
	end
	if e.gain > 0 then GameTooltip:AddLine(("+%d%% over what you wear"):format(math.floor(e.pct + 0.5)), 0.12, 1, 0) end
	if e.set then
		GameTooltip:AddLine(("Part of %s: picked with %d pieces for the set bonus"):format(e.set.name or "a set", e.setN or 2), 0.2, 1, 0.6, true)
		for _, b in ipairs(e.set.bonus or {}) do
			local on = b.n <= (e.setN or 0)
			GameTooltip:AddLine(("  (%d) %s%s"):format(b.n, b.text or "", b.est and " (estimate)" or ""), on and 0.2 or 0.5, on and 1 or 0.5, on and 0.6 or 0.5, true)
		end
	end
	local row = self.row
	if row and #row.picks > 1 then GameTooltip:AddLine("Click: next pick. It stays as your goal for this slot and shows on your character sheet.", 0.5, 0.5, 0.5, true) end
	if e.pinned then GameTooltip:AddLine("Right-click: back to the best pick", 0.5, 0.5, 0.5) end
	GameTooltip:AddLine(ns.ToNotePal.HINT, 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function MakeGear(parent)
	local g = CreateFrame("Frame", nil, parent)
	g:SetPoint("TOPLEFT", 12, -60)
	g:SetPoint("BOTTOMRIGHT", -12, 30)
	g.rows = {}
	g.show = {}
	-- spec and level pickers
	local spec = CreateFrame("Button", nil, g, "UIPanelButtonTemplate")
	spec:SetSize(158, 22)
	spec:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 0, 4)
	spec:SetScript("OnClick", function() W.CycleSpec(); W.Refresh() end)
	spec:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Spec the list is for", 1, 1, 1)
		GameTooltip:AddLine("Click to change. \"Your talents\" follows the tree you put the most points in.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	spec:SetScript("OnLeave", function() GameTooltip:Hide() end)
	g.spec = spec
	-- gear stage: next upgrade per slot (the ladder), or one stage's best
	local stage = CreateFrame("Button", nil, g, "UIPanelButtonTemplate")
	stage:SetSize(172, 22)
	stage:SetPoint("LEFT", spec, "RIGHT", 4, 0)
	stage:SetScript("OnClick", function() W.ToggleStageMenu() end)
	stage:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Gear stage", 1, 1, 1)
		GameTooltip:AddLine("Next upgrade: for each slot, the easiest item that beats what you wear. Equip it and the slot moves up a step.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Or pick a stage to see the best you can get there.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	stage:SetScript("OnLeave", function() GameTooltip:Hide() end)
	g.stage = stage
	local menu = CreateFrame("Frame", nil, g, BackdropTemplateMixin and "BackdropTemplate" or nil)
	menu:SetFrameStrata("DIALOG")
	menu:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 0, -2)
	if menu.SetBackdrop then
		menu:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		menu:SetBackdropColor(0, 0, 0, 0.95)
	end
	local choices = { { "next", "Next upgrade" } }
	for i, t in ipairs(ns.Gear.STAGES) do choices[#choices + 1] = { i, t } end
	menu:SetSize(236, #choices * 20 + 12)
	menu.buttons = {}
	for i, c in ipairs(choices) do
		local b = CreateFrame("Button", nil, menu)
		b:SetSize(224, 20)
		b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 20)
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.text:SetPoint("LEFT", 4, 0); b.text:SetJustifyH("LEFT")
		b.value, b.label = c[1], c[2]
		b:SetScript("OnClick", function() W.SetStage(c[1]) end)
		menu.buttons[i] = b
	end
	menu:Hide()
	g:HookScript("OnHide", function() menu:Hide() end)
	g.stageMenu = menu
	-- [<]  Level 56  [>]: the text sits between the arrows
	local lvl = g:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	lvl:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", -28, 9)
	lvl:SetWidth(72); lvl:SetJustifyH("CENTER")
	g.lvl = lvl
	local function Step(d, x, tex)
		local b = CreateFrame("Button", nil, g)
		b:SetSize(24, 24)
		b:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", x, 2)
		b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. tex .. "Page-Up")
		b:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-" .. tex .. "Page-Down")
		b:SetScript("OnClick", function()
			level = math.max(1, math.min(U.MaxLevel(), Level() + d))
			if level == U.Level() then level = nil end
			W.Refresh()
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(d < 0 and "Lower level" or "Higher level", 1, 1, 1)
			GameTooltip:AddLine(("See the best gear for another level. You are level %d."):format(U.Level()), 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return b
	end
	g.prev = Step(-1, -100, "Prev")
	g.next = Step(1, -4, "Next")
	for i, r in ipairs(ns.Gear.ROWS) do
		local b = CreateFrame("Button", nil, g)
		b:SetSize(WIDTH - 24, ROW_H)
		b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		b.slot = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.slot:SetPoint("LEFT", 4, 0); b.slot:SetWidth(66); b.slot:SetJustifyH("LEFT")
		Kit.Paint(b.slot, "label")
		b.item = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.item:SetPoint("LEFT", 72, 0); b.item:SetWidth(200); b.item:SetJustifyH("LEFT")
		b.gain = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.gain:SetPoint("LEFT", 276, 0); b.gain:SetWidth(56); b.gain:SetJustifyH("RIGHT")
		b.src = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.src:SetPoint("LEFT", 340, 0); b.src:SetWidth(WIDTH - 24 - 344); b.src:SetJustifyH("LEFT")
		Kit.Paint(b.src, "grey")
		b:SetScript("OnEnter", RowTip)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self, button) W.ClickRow(i, button) end)
		g.rows[i] = b
	end
	g.empty = Kit.Empty(g, "", "")
	return g
end

function W.StageLabel(v)
	v = v or ns.Stage()
	if v == "next" then return "Next upgrade" end
	return ns.Gear.STAGE_SHORT[v] or ns.Gear.STAGES[v] or "?"
end

function W.ToggleStageMenu()
	if not gear then return end
	local m = gear.stageMenu
	if m:IsShown() then m:Hide(); return end
	local cur = ns.Stage()
	for _, b in ipairs(m.buttons) do
		b.text:SetText((b.value == cur and "|cffffd100" or "|cffffffff") .. b.label .. "|r")
	end
	m:Show()
end

function W.SetStage(v)
	ns.SetStage(v)
	if gear then gear.stageMenu:Hide(); wipe(gear.show) end
	W.Refresh()
end

-- plain click: next pick, kept as your goal for the slot (pick #1 = no goal); right-click: no goal
function W.ClickRow(i, button)
	if not gear then return end
	local b = gear.rows[i]
	local row = b.row
	if IsAltKeyDown and IsAltKeyDown() then
		if b.entry then ns.ToNotePal.Toggle(b.entry) end
	elseif button == "RightButton" then
		if row then ns.SetPin(row.group, nil) end
	elseif row and not row.covered then
		local n = math.min(3, #row.picks)
		local cur = gear.show[i] or (row.pinned and row.pinned.rank) or 1
		if cur > n then cur = 0 end
		local nxt = (cur % n) + 1
		if n > 1 or row.pinned then
			ns.SetPin(row.group, nxt > 1 and row.picks[nxt].item.id or nil)
		end
		gear.show[i] = nil
	end
	W.Refresh()
end

local function FillGear()
	local plan = ns.Plan.Build(Level())
	gear.spec:SetText("Spec: " .. SpecLabel())
	gear.stage:SetText(W.StageLabel() .. " |TInterface\\Buttons\\Arrow-Down-Up:12|t")
	gear.lvl:SetText(Level() == U.Level() and ("Level %d"):format(Level()) or ("|cffffffffLevel %d|r"):format(Level()))
	if not plan.class then
		gear.empty:Set("Your class isn't known yet", "The game hasn't said which class you play. Open this again in a moment.")
		gear.empty:Show()
		for _, b in ipairs(gear.rows) do b:Hide() end
		return plan
	end
	gear.empty:Hide()
	for i, b in ipairs(gear.rows) do
		local row = plan.rows[i]
		local slot, item, gain, src, e = W.RowText(row, gear.show[i])
		b.row, b.entry = row, e
		b.slot:SetText(slot); b.item:SetText(item); b.gain:SetText(gain); b.src:SetText(src)
		b:Show()
	end
	return plan
end

---------------------------------------------------------------------------
-- Training tab: sections, one row per spell (icon, name, rank), mouse wheel scrolls
---------------------------------------------------------------------------

local function SpellIcon(id)
	local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	if type(get) ~= "function" then return nil end
	local ok, tex = pcall(get, id)
	if ok and tex and not U.Secret(tex) then return tex end
end

-- lines: { kind = "head"|"spell"|"note"|"quest", text, right, id, add = NotePal task, key }
function W.TrainLines()
	local L, me = ns.Leveling, U.Level()
	local class = U.Class()
	local out = {}
	local function Head(t) out[#out + 1] = { kind = "head", text = t } end
	local function Note(t) out[#out + 1] = { kind = "note", text = t } end
	local function Spells(rows, add, key, showLevel)
		for _, r in ipairs(rows) do
			local right = r.rank and ("Rank " .. r.rank) or ""
			if showLevel then right = ("level %d"):format(r.level) .. (r.rank and ("  rank " .. r.rank) or "") end
			out[#out + 1] = { kind = "spell", id = r.id, text = r.name, right = right, add = add, key = key }
		end
	end
	-- now: everything up to your level you haven't learned
	local now, nowLabels = {}, {}
	for lv = 1, me do
		local labels, _, _, rows = L.At(lv, class)
		for i, r in ipairs(rows) do if not r.book then now[#now + 1] = r end end
		for _, n in ipairs(labels) do nowLabels[#nowLabels + 1] = n end
	end
	Head("Train now")
	if #now > 0 then Spells(now, L.TrainTask(me, nowLabels), "train:" .. me)
	else Note("You know everything a trainer has for your level.") end
	-- next two levels with new spells
	local shown = 0
	for lv = me + 1, U.MaxLevel() do
		local _, _, _, rows = L.At(lv, class)
		local trainRows = {}
		for _, r in ipairs(rows) do if not r.book then trainRows[#trainRows + 1] = r end end
		if #trainRows > 0 then
			Head(("At level %d"):format(lv))
			Spells(trainRows)
			shown = shown + 1
			if shown >= 2 then break end
		end
	end
	if shown == 0 and me < U.MaxLevel() then Head("Coming up"); Note("No new spells before max level.") end
	-- books (drops or vendors) for ranks you can use now
	local books = {}
	for lv = 1, me do
		local _, _, _, rows = L.At(lv, class)
		for _, r in ipairs(rows) do if r.book then books[#books + 1] = r end end
	end
	if #books > 0 then
		Head("Spell books you can use")
		Spells(books, nil, nil, true)
	end
	local any
	for _, q in ipairs(L.Quests(class)) do
		if q.level >= me - 6 and q.level <= me + 10 then
			if not any then Head("Class quests"); any = true end
			out[#out + 1] = { kind = "quest", text = q.text, right = q.level <= me and Kit.Color("good", "ready") or ("level %d"):format(q.level),
				add = q.text, key = q.key }
		end
	end
	return out
end

local LINE_H, HEAD_H = 18, 24
local function MakeTrain(parent)
	local t = CreateFrame("Frame", nil, parent)
	t:SetPoint("TOPLEFT", 16, -34)
	t:SetPoint("BOTTOMRIGHT", -16, 32)
	t.offset = 0
	t.rows = {}
	t.visible = math.floor((HEIGHT - 34 - 32) / LINE_H)
	for i = 1, t.visible do
		local b = CreateFrame("Button", nil, t)
		b:SetSize(WIDTH - 32, LINE_H)
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 4, 0)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.text:SetPoint("LEFT", 26, 0); b.text:SetWidth(WIDTH - 32 - 26 - 110)
		b.text:SetJustifyH("LEFT")
		if b.text.SetWordWrap then b.text:SetWordWrap(false) end
		b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.right:SetPoint("RIGHT", -4, 0); b.right:SetWidth(104); b.right:SetJustifyH("RIGHT")
		Kit.Paint(b.right, "grey")
		b.head = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.head:SetPoint("BOTTOMLEFT", 2, 4)
		b.line = b:CreateTexture(nil, "ARTWORK")
		b.line:SetColorTexture(1, 0.82, 0, 0.25)
		b.line:SetPoint("BOTTOMLEFT", 0, 1); b.line:SetPoint("BOTTOMRIGHT", 0, 1); b.line:SetHeight(1)
		b:SetScript("OnClick", function(self)
			local l = self.lineData
			if not (l and l.add and IsAltKeyDown and IsAltKeyDown()) then return end
			local np = rawget(_G, "NotePalAPI")
			if type(np) == "table" and type(np.Set) == "function" then
				np.Set("ClassPal", l.key or ("tip:" .. l.add), { text = l.add })
				if UIErrorsFrame then UIErrorsFrame:AddMessage("Added to NotePal.", 1, 0.82, 0) end
			elseif UIErrorsFrame then
				UIErrorsFrame:AddMessage("ClassPal: install NotePal to keep a to-do list.", 1, 0.3, 0.3)
			end
		end)
		b:SetScript("OnEnter", function(self)
			local l = self.lineData
			if not l or l.kind == "head" or l.kind == "note" then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if l.kind == "spell" and GameTooltip.SetSpellByID then
				pcall(GameTooltip.SetSpellByID, GameTooltip, l.id)
			else
				GameTooltip:SetText(l.text, 1, 1, 1, 1, true)
			end
			if l.add then GameTooltip:AddLine("Alt+click: add to your NotePal list", 0.5, 0.5, 0.5) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		t.rows[i] = b
	end
	t:EnableMouseWheel(true)
	t:SetScript("OnMouseWheel", function(self, delta)
		self.offset = math.max(0, math.min((self.total or 0) - 1, self.offset - delta * 3))
		W.Refresh()
	end)
	return t
end

-- lays the lines out from the scroll offset; heads are taller than rows
local function FillTrain()
	local lines = W.TrainLines()
	train.total = #lines
	if train.offset >= #lines then train.offset = 0 end
	local avail = HEIGHT - 34 - 32
	local y, shown = 0, 0
	for i, b in ipairs(train.rows) do
		local l = lines[train.offset + i]
		local h = l and (l.kind == "head" and HEAD_H or LINE_H) or 0
		if l and y + h <= avail then
			b.lineData = l
			b:SetHeight(h)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", 0, -y)
			y = y + h
			shown = shown + 1
			local head = l.kind == "head"
			b.head:SetShown(head); b.line:SetShown(head)
			b.text:SetShown(not head); b.right:SetShown(not head)
			b.icon:SetShown(l.kind == "spell")
			if head then
				b.head:SetText(l.text)
			else
				b.text:SetText(l.kind == "note" and Kit.Color("grey", l.text) or l.text)
				b.right:SetText(l.right or "")
				if l.kind == "spell" then b.icon:SetTexture(SpellIcon(l.id) or "Interface\\Icons\\INV_Misc_QuestionMark") end
			end
			b:Show()
		else
			b.lineData = nil
			b:Hide()
		end
	end
	train.more = #lines - train.offset - shown
	return lines
end

---------------------------------------------------------------------------
-- Tuning tab: your spec's stat weights. Type a number and press Enter; kept per character
-- and per spec. "Used" is what scores items now (after the leveling and hit cap changes).
---------------------------------------------------------------------------

local TUNE_ROWS = 15
local function Num(v)
	if v == 0 then return "0" end
	if v >= 10 then return ("%d"):format(math.floor(v + 0.5)) end
	return (("%.2f"):format(v):gsub("0+$", ""):gsub("%.$", ""))
end
W.Num = Num

local function TuneTip(self)
	local r = self.data
	if not r then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(r.label, 1, 1, 1)
	GameTooltip:AddLine(("Default %s. Yours %s. Used now %s per point."):format(Num(r.base), Num(r.base * r.scale), Num(r.now)), 0.8, 0.8, 0.8, true)
	if r.note then GameTooltip:AddLine(r.note, 0.2, 1, 0.6, true) end
	GameTooltip:AddLine("Type a new weight in the box and press Enter.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

-- a typed weight for row i (tests call this too)
function W.SetTune(i, value)
	local b = W.tune and W.tune.rows[i]
	local r = b and b.data
	local v = tonumber(value)
	if not (r and W.tune.spec and v and v >= 0 and r.base > 0) then return false end
	ns.Tuning.SetScale(W.tune.spec, r.stat, v / r.base)
	W.Refresh()
	return true
end

local function MakeTune(parent)
	local t = CreateFrame("Frame", nil, parent)
	t:SetPoint("TOPLEFT", 12, -60)
	t:SetPoint("BOTTOMRIGHT", -12, 30)
	t.rows = {}
	local head = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	head:SetPoint("BOTTOMLEFT", t, "TOPLEFT", 0, 9)
	t.head = head
	local reset = CreateFrame("Button", nil, t, "UIPanelButtonTemplate")
	reset:SetSize(80, 22)
	reset:SetPoint("BOTTOMRIGHT", t, "TOPRIGHT", 0, 4)
	reset:SetText("Reset")
	reset:SetScript("OnClick", function() if t.spec then ns.Tuning.Reset(t.spec) end; W.Refresh() end)
	reset:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reset", 1, 1, 1)
		GameTooltip:AddLine("Every weight of this spec back to its default, for this character.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
	t.reset = reset
	for _, c in ipairs({ { "Stat", 4, 150, "LEFT" }, { "Default", 156, 44, "RIGHT" }, { "Weight", 210, 50, "CENTER" },
		{ "Used", 266, 40, "RIGHT" } }) do
		local h = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		h:SetPoint("TOPLEFT", c[2], 0); h:SetWidth(c[3]); h:SetJustifyH(c[4])
		Kit.Paint(h, "label")
		h:SetText(c[1])
	end
	for i = 1, TUNE_ROWS do
		local b = CreateFrame("Frame", nil, t)
		b:SetSize(WIDTH - 24, ROW_H)
		b:SetPoint("TOPLEFT", 0, -16 - (i - 1) * ROW_H)
		b:EnableMouse(true)
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.label:SetPoint("LEFT", 4, 0); b.label:SetWidth(150); b.label:SetJustifyH("LEFT")
		b.base = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.base:SetPoint("LEFT", 156, 0); b.base:SetWidth(44); b.base:SetJustifyH("RIGHT")
		Kit.Paint(b.base, "grey")
		local box = CreateFrame("EditBox", nil, b, "InputBoxTemplate")
		box:SetSize(44, 18)
		box:SetPoint("LEFT", 216, 0)
		box:SetAutoFocus(false)
		box:SetMaxLetters(6)
		box:SetJustifyH("CENTER")
		box:SetScript("OnEnterPressed", function(self)
			if not W.SetTune(i, self:GetText()) then W.Refresh() end
			self:ClearFocus()
		end)
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); W.Refresh() end)
		box:SetScript("OnEditFocusLost", function(self) if self.shown then self:SetText(self.shown) end end)
		b.box = box
		b.now = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.now:SetPoint("LEFT", 266, 0); b.now:SetWidth(40); b.now:SetJustifyH("RIGHT")
		b.note = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.note:SetPoint("LEFT", 316, 0); b.note:SetWidth(WIDTH - 24 - 320); b.note:SetJustifyH("LEFT")
		b.note:SetWordWrap(false)
		Kit.Paint(b.note, "grey")
		b:SetScript("OnEnter", TuneTip)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		t.rows[i] = b
	end
	t.empty = Kit.Empty(t, "", "")
	W.tune = t
	return t
end

-- lines of the tuning tab (tests read these)
function W.TuneLines()
	return ns.Tuning.Rows(U.Class(), Level())
end

local function FillTune()
	local t = W.tune
	local rows, Wt = W.TuneLines()
	t.spec = Wt and Wt.key
	if not Wt then
		t.empty:Set("Your class isn't known yet", "The game hasn't said which class you play. Open this again in a moment.")
		t.empty:Show()
		for _, b in ipairs(t.rows) do b:Hide() end
		return
	end
	t.empty:Hide()
	t.head:SetText(("Stat weights: %s"):format(SpecLabel()))
	t.reset:SetEnabled(ns.Tuning.Changed(Wt.key) and true or false)
	for i, b in ipairs(t.rows) do
		local r = rows[i]
		b.data = r
		if r then
			b.label:SetText(r.label)
			b.base:SetText(Num(r.base))
			local mine = Num(r.base * r.scale)
			b.box.shown = mine
			if not (b.box.HasFocus and b.box:HasFocus()) then b.box:SetText(mine) end
			if b.box.SetTextColor then
				if math.abs(r.scale - 1) > 0.001 then b.box:SetTextColor(0.3, 1, 0.3) else b.box:SetTextColor(1, 1, 1) end
			end
			b.now:SetText(Num(r.now))
			b.note:SetText(r.note or "")
			b:Show()
		else b:Hide() end
	end
	t.more = math.max(0, #rows - TUNE_ROWS)
end

local function Footer(plan)
	if not frame.footer then return end
	local parts = {}
	local L = ns.Leveling
	parts[#parts + 1] = Kit.Fact(L.CLASS_NAME[U.Class()] or "Class", ("level %d"):format(U.Level()))
	if W.tab == "train" and train and (train.more or 0) > 0 then
		parts[#parts + 1] = Kit.Color("grey", ("%d more below: scroll"):format(train.more))
	end
	if W.tab == "tune" then
		parts[#parts + 1] = Kit.Color("grey", "Green = your own weight. Used = after leveling and hit cap changes.")
	end
	if W.tab == "gear" and plan then
		parts[#parts + 1] = Kit.Fact("Upgrades", #plan.list)
		local places = ns.API.Places()
		if places[1] then parts[#parts + 1] = Kit.Fact("Most in", places[1].place, "good") end
	end
	frame.footer:SetText(table.concat(parts, "   "))
end

function W.Refresh()
	if not (frame and frame:IsShown()) then return end
	local plan
	gear:SetShown(W.tab == "gear"); train:SetShown(W.tab == "train"); W.tune:SetShown(W.tab == "tune")
	if W.tab == "gear" then plan = FillGear()
	elseif W.tab == "tune" then FillTune()
	else FillTrain() end
	frame:SelectTab(W.tab)
	Footer(plan)
end

local function Make()
	if frame then return end
	frame = Kit.Window({ name = "ClassPalFrame", title = "ClassPal", width = WIDTH, height = HEIGHT,
		pos = function() return ns.db end, tabs = { { "gear", "Gear" }, { "train", "Training" }, { "tune", "Tuning" } },
		onTab = function(key) W.tab = key; W.Refresh() end })
	gear = MakeGear(frame)
	train = MakeTrain(frame)
	MakeTune(frame)
	frame.footer = Kit.Footer(frame)
	frame:SetScript("OnShow", function() W.Refresh() end)
	frame:HookScript("OnDragStop", function() frame.beside = nil end)
	frame:Hide()
end

local function Unanchor()
	if not frame.beside then return end
	frame.beside = nil
	local pos = ns.db and ns.db.pos
	frame:ClearAllPoints()
	if type(pos) == "table" and pos[1] then frame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else frame:SetPoint("CENTER") end
end

function W.Open() Make(); Unanchor(); frame:Show(); W.Refresh() end

-- opened from another window (the character sheet's Best in slot tab): sits against its side
-- (right if there's room, else left) and closes with it
function W.OpenBeside(other)
	Make()
	if not other then return W.Open() end
	frame:ClearAllPoints()
	local right = other.GetRight and other:GetRight()
	local screen = UIParent and UIParent.GetRight and UIParent:GetRight()
	if right and screen and right + WIDTH > screen then
		frame:SetPoint("TOPRIGHT", other, "TOPLEFT", -2, 0)
	else
		frame:SetPoint("TOPLEFT", other, "TOPRIGHT", 2, 0)
	end
	frame.beside = other
	if not other.classPalHooked and other.HookScript then
		other.classPalHooked = true
		other:HookScript("OnHide", function() if frame.beside == other then frame:Hide() end end)
	end
	frame:Show(); W.Refresh()
end
function W.Toggle()
	Make()
	if frame:IsShown() then frame:Hide() else W.Open() end
end
function W.Frame() return frame end

ns.OnChange(function() W.Refresh() end)

-- names arrive from the game a moment after we ask: redraw (at most twice a second)
local waiting
ns.On("GET_ITEM_INFO_RECEIVED", function()
	if waiting or not (frame and frame:IsShown()) then return end
	waiting = true
	local function run() waiting = false; W.Refresh() end
	if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end)
ns.On("SPELLS_CHANGED", function() if W.tab == "train" then W.Refresh() end end)
