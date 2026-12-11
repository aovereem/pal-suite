-- The chain view: a verdict line, then every quest in the chain with its
-- XP, item rewards (hover for the item) and reputation. Used by the panels
-- beside the quest giver / quest log and by the main window.
local _, ns = ...
local U, C = ns.U, ns.Chain
local V = {}
ns.View = V

local ROW_H, ICON = 34, 16
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

local function FactionName(id)
	if GetFactionInfoByID then
		local name = GetFactionInfoByID(id)
		if name then return name end
	end
	if C_Reputation and C_Reputation.GetFactionDataByID then
		local d = C_Reputation.GetFactionDataByID(id)
		if d and d.name then return d.name end
	end
	return "faction " .. id
end

local function QuestLabel(q)
	return ("[%s] %s"):format(q.level and q.level > 0 and q.level or "?", q.name)
end

-- Can you take it, and where from.
local function Names(ids)
	local t = {}
	for i, x in ipairs(ids) do
		if i > 3 then t[#t + 1] = ("and %d more"):format(#ids - 3) break end
		local q = C.Get(x); t[#t + 1] = q and q.name or ("quest " .. x)
	end
	return table.concat(t, ", ")
end

function V.StatusText(id)
	local st, d = C.Status(id)
	if st == "done" then return "|cff808080You've already done this one.|r" end
	if st == "log" then return "|cffffd200In your quest log.|r" end
	local where = C.WhereText(id)
	if st == "ready" then return "|cff55ff55You can pick this up now.|r " .. where end
	if st == "level" then return ("|cffffaa33Opens at level %d.|r %s"):format(d, where) end
	if st == "locked" then return "|cffffaa33Do first:|r " .. Names(d) .. ". |cffccccccThen: " .. where .. "|r" end
	if st == "skipped" then return "|cff808080Not available to you any more: you took another quest in its place.|r" end
	if st == "repeatable" then return "|cff99ccffRepeatable.|r " .. where end
	if st == "event" then return "|cff99ccffOnly during a world event.|r " .. where end
	if st == "profession" then return "|cff99ccffNeeds a profession skill.|r " .. where end
	if st == "notforme" then return "|cff808080Not for your race or class.|r" end
	return "|cff999999" .. where .. "|r"
end

-- One-line verdict for a quest, colored: red dead end, green leads on.
function V.Verdict(id)
	local s = C.Summary(id)
	if not s.known then
		return "|cff999999Not in QuestPal's data, so it can't tell where this leads.|r", s
	end
	if s.more == 0 then
		return "|cffff5555Dead end: no follow-up quest known.|r", s
	end
	local last = C.Get(s.lastID)
	local txt = ("|cff55ff55Leads to %d more quest%s|r"):format(s.more, s.more == 1 and "" or "s")
	if s.longest > 1 and last then
		txt = txt .. (" |cffcccccc(longest run %d, ends with %s)|r"):format(s.longest, QuestLabel(last))
	end
	if s.xp > 0 then txt = txt .. ("\n|cffccccccWorth %s xp%s after this one.|r"):format(U.CommaNumber(s.xp),
		s.items > 0 and (" and %d item reward%s"):format(s.items, s.items == 1 and "" or "s") or "") end
	return txt, s
end

local function ItemButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(ICON, ICON)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:AddLine("Quest reward. Some quests let you pick one of their rewards.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", function(self)
		if IsModifiedClick and IsModifiedClick("CHATLINK") then
			local link = select(2, (C_Item and C_Item.GetItemInfo or GetItemInfo)(self.itemID))
			if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
		end
	end)
	return b
end

local function Row(content)
	local r = CreateFrame("Frame", nil, content)
	r:SetHeight(ROW_H)
	r.bg = r:CreateTexture(nil, "BACKGROUND")
	r.bg:SetAllPoints()
	r.bg:SetColorTexture(1, 0.82, 0, 0.15)
	r.mark = r:CreateTexture(nil, "ARTWORK")
	r.mark:SetSize(14, 14)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.reward = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.reward:SetJustifyH("LEFT")
	r.reward:SetWordWrap(false)
	r.items = {}
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		local q = C.Get(self.questID)
		if not q then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(q.name, 1, 0.82, 0)
		GameTooltip:AddLine(("Quest level %s, can take it from level %s"):format(q.level or "?", q.minLevel or "?"), 1, 1, 1)
		GameTooltip:AddLine(V.StatusText(q.id), 1, 1, 1, true)
		if q.breadcrumb then GameTooltip:AddLine("Optional lead-in: it only sends you to the next quest.", 0.6, 0.8, 1, true) end
		if q.repeatable then GameTooltip:AddLine("Repeatable.", 0.6, 0.8, 1) end
		local s = C.Summary(q.id)
		GameTooltip:AddLine(s.more == 0 and "Nothing known follows it." or ("%d more quest%s after it."):format(s.more, s.more == 1 and "" or "s"), 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return r
end

local MARK = {
	done = "Interface\\RaidFrame\\ReadyCheck-Ready",
	log = "Interface\\GossipFrame\\ActiveQuestIcon",
	todo = "Interface\\GossipFrame\\AvailableQuestIcon",
}

local function FillRow(r, row, width)
	local q = C.Get(row.id)
	r.questID = row.id
	local x = 4 + row.indent * 12
	r.mark:ClearAllPoints()
	r.mark:SetPoint("TOPLEFT", x, -2)
	r.name:ClearAllPoints()
	r.name:SetPoint("TOPLEFT", x + 17, -3)
	r.name:SetWidth(width - x - 22)
	r.reward:ClearAllPoints()
	r.reward:SetPoint("TOPLEFT", x + 17, -18)
	local done, log = C.IsDone(row.id), C.InLog(row.id)
	r.mark:SetTexture(done and MARK.done or log and MARK.log or MARK.todo)
	local color = done and "|cff808080" or (row.part == "this" and "|cffffd200") or "|cffffffff"
	local tag = ""
	if q.breadcrumb then tag = tag .. " |cff99ccff(lead-in)|r" end
	if q.repeatable then tag = tag .. " |cff99ccff(repeatable)|r" end
	if row.part == "this" then tag = tag .. " |cffffd200< this one|r" end
	r.name:SetText(color .. QuestLabel(q) .. "|r" .. tag)
	r.bg:SetShown(row.part == "this")

	local parts = {}
	if q.xp and q.xp > 0 then parts[#parts + 1] = "|cffb48cff" .. U.CommaNumber(q.xp) .. " xp|r" end
	for _, rp in ipairs(q.rep) do
		parts[#parts + 1] = ("|cff7fd4ff%+d %s|r"):format(rp.value, FactionName(rp.faction))
	end
	local text = table.concat(parts, "  ")
	r.reward:SetText(text)
	r.reward:SetWidth(0)
	-- item icons after the text
	local ix = x + 17 + math.min(r.reward:GetStringWidth(), width - x - 40) + (text ~= "" and 6 or 0)
	for i, itemID in ipairs(q.items) do
		local b = r.items[i] or ItemButton(r)
		r.items[i] = b
		b.itemID = itemID
		b.tex:SetTexture(GetItemIcon and GetItemIcon(itemID) or "Interface\\Icons\\INV_Misc_QuestionMark")
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", ix + (i - 1) * (ICON + 2), -16)
		b:Show()
	end
	for i = #q.items + 1, #r.items do r.items[i]:Hide() end
	r.reward:SetWidth(math.max(1, width - x - 22 - #q.items * (ICON + 2)))
	if text == "" and #q.items == 0 then r.reward:SetText("|cff808080no rewards known|r") end
end

-- A chain view inside `parent`, filling it.
function V.Create(parent)
	local v = CreateFrame("Frame", nil, parent)
	v:SetAllPoints()
	v.verdict = v:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	v.verdict:SetPoint("TOPLEFT", 8, -6)
	v.verdict:SetPoint("TOPRIGHT", -8, -6)
	v.verdict:SetJustifyH("LEFT")
	v.verdict:SetJustifyV("TOP")
	v.where = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	v.where:SetJustifyH("LEFT")
	v.where:SetJustifyV("TOP")
	v.pin = CreateFrame("Button", nil, v, "UIPanelButtonTemplate")
	v.pin:SetSize(92, 18)
	v.pin:SetText("Show on map")
	v.pin:SetScript("OnClick", function(self) U.Guard("the map pin", ns.Guide.ShowOnMap, v.questID) end)
	v.pin:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Show on map", 1, 1, 1)
		GameTooltip:AddLine("Puts a pin on your map at whoever gives this quest.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	v.pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
	v.scroll = CreateFrame("ScrollFrame", nil, v, "UIPanelScrollFrameTemplate")
	v.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
	v.content = CreateFrame("Frame", nil, v.scroll)
	v.content:SetSize(10, 10)
	v.scroll:SetScrollChild(v.content)
	v.foot = v:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	v.rows = {}

	function v:SetQuest(id)
		self.questID = id
		self:Refresh()
	end

	function v:Refresh()
		local id = self.questID
		local width = math.max(100, (self:GetWidth() or 300) - 34)
		if not id then
			self.verdict:SetText("|cff999999Pick a quest.|r")
			self.where:SetText(""); self.pin:Hide()
			for _, r in ipairs(self.rows) do r:Hide() end
			return
		end
		local txt = V.Verdict(id)
		self.verdict:SetText(txt)
		local vh = self.verdict:GetStringHeight() or 14
		self.where:ClearAllPoints()
		self.where:SetPoint("TOPLEFT", 8, -10 - vh)
		self.where:SetPoint("TOPRIGHT", -104, -10 - vh)
		local known = C.Get(id) ~= nil
		local pick = known and ns.Rewards.PickLine(id)
		self.where:SetText(known and (V.StatusText(id) .. (pick and ("\n" .. pick) or "")) or "")
		local w = known and C.Where(id)
		self.pin:ClearAllPoints()
		self.pin:SetPoint("TOPRIGHT", -8, -8 - vh)
		self.pin:SetShown(w and w.x and not C.IsDone(id) and true or false)
		local wh = known and math.max(18, self.where:GetStringHeight() or 14) or 0
		self.scroll:ClearAllPoints()
		self.scroll:SetPoint("TOPLEFT", 4, -16 - vh - wh)
		self.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
		local list = C.Get(id) and C.Rows(id) or {}
		local shown = 0
		for _, row in ipairs(list) do
			if not (ns.db.settings.hideDone and row.part ~= "this" and C.IsDone(row.id)) then
				shown = shown + 1
				local r = self.rows[shown] or Row(self.content)
				self.rows[shown] = r
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, -(shown - 1) * ROW_H)
				r:SetWidth(width)
				FillRow(r, row, width)
				r:Show()
			end
		end
		for i = shown + 1, #self.rows do self.rows[i]:Hide() end
		self.content:SetSize(width, math.max(10, shown * ROW_H))
		self.scroll:SetVerticalScroll(0)
	end

	v:SetScript("OnSizeChanged", function(self) if self:IsVisible() then U.Guard("drawing the chain", self.Refresh, self) end end)
	return v
end
