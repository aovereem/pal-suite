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
	if st == "done" then return "|cff808080Completed.|r" end
	if st == "log" then return "|cffffd200In your quest log.|r" end
	local where = C.WhereText(id)
	if st == "ready" then return "|cff55ff55Available now.|r " .. where end
	if st == "level" then return ("|cffffaa33Requires level %d.|r %s"):format(d, where) end
	if st == "locked" then return "|cffffaa33Requires:|r " .. Names(d) .. ". |cffccccccThen: " .. where .. "|r" end
	if st == "skipped" then return "|cff808080No longer available: you did a different quest instead.|r" end
	if st == "repeatable" then return "|cff99ccffRepeatable.|r " .. where end
	if st == "order" then return "|cff99ccffCrafting order: starts from a Craftsman's Writ.|r" end
	if st == "event" then return "|cff99ccffOnly during a world event.|r " .. where end
	if st == "profession" then return "|cff99ccffRequires a profession.|r " .. where end
	if st == "notforme" then return "|cff808080Not available to your race or class.|r" end
	return "|cff999999" .. where .. "|r"
end

-- The quest's own text for the window: objectives with progress for quests
-- in your log, the objective sentence, the story, and the money reward.
function V.QuestTextBlock(id)
	local t = C.QuestText(id)
	local out = {}
	if #t.objectives > 0 then
		local done = 0
		for _, o in ipairs(t.objectives) do if o.done then done = done + 1 end end
		out[#out + 1] = done == #t.objectives and "|cffffd200Objectives|r  |cff55ff55complete: turn it in|r" or "|cffffd200Objectives|r"
		for _, o in ipairs(t.objectives) do
			out[#out + 1] = o.done and ("  |cff55ff55- " .. o.text .. "|r") or ("  |cffffffff- " .. o.text .. "|r")
		end
	end
	if t.obj and t.obj ~= "" then
		if #out == 0 then out[#out + 1] = "|cffffd200The quest|r" end
		out[#out + 1] = "|cffffffff" .. t.obj .. "|r"
	end
	if t.desc and t.desc ~= "" then
		out[#out + 1] = " "
		out[#out + 1] = "|cffd8c8a8" .. t.desc .. "|r"
	end
	if t.money and t.money > 0 and ns.Route and ns.Route.Money then
		out[#out + 1] = "|cffccccccYou will receive:|r " .. ns.Route.Money(t.money)
	end
	if not t.inLog and #out > 0 then
		out[#out + 1] = "|cff999999The full quest text shows once you accept it.|r"
	end
	if #out > 0 then out[#out + 1] = " "; out[#out + 1] = "|cffffd200Quest chain|r" end
	return table.concat(out, "\n")
end

-- One-line verdict for a quest, colored: red dead end, green leads on.
function V.Verdict(id)
	local s = C.Summary(id)
	if not s.known then
		return "|cff999999QuestPal doesn't know this quest, so it can't show its chain.|r", s
	end
	-- which dungeons or raids this quest, or its chain, takes you into
	local inst = ""
	for _, d in ipairs(C.InstancesAhead(id)) do
		local where
		if d.steps == 0 then where = ("this quest is in %s (%s)"):format(d.name, d.kind == "raid" and "raid" or "dungeon")
		else where = ("%s, %d quest%s later (%s)"):format(d.name, d.steps, d.steps == 1 and "" or "s", C.Get(d.quest).name) end
		inst = inst .. "\n" .. C.InstanceIcon(d.kind) .. " |cff66bbff" .. (d.steps == 0 and where:gsub("^t", "T") or ((d.kind == "raid" and "Chain leads to a raid: " or "Chain leads to a dungeon: ") .. where)) .. "|r"
	end
	if s.more == 0 then
		return "|cffff5555No follow-up quest: the chain ends here.|r" .. inst, s
	end
	local last = C.Get(s.lastID)
	local txt = ("|cff55ff55%d more quest%s after this one|r"):format(s.more, s.more == 1 and "" or "s")
	if s.longest > 1 and last then
		txt = txt .. (" |cffcccccc(the longest path is %d quests, ending with %s)|r"):format(s.longest, QuestLabel(last))
	end
	if s.xp > 0 then txt = txt .. ("\n|cffccccccThe rest of the chain gives %s XP%s.|r"):format(U.CommaNumber(s.xp),
		s.items > 0 and (" and %d item reward%s"):format(s.items, s.items == 1 and "" or "s") or "") end
	return txt .. inst, s
end

local function ItemButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(ICON, ICON)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetAllPoints()
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:AddLine("Quest reward. Some quests let you choose one reward.", 0.6, 0.6, 0.6, true)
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

local function Row(content, view)
	local r = CreateFrame("Frame", nil, content)
	r.view = view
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
	r:SetScript("OnMouseUp", function(self)
		if not self.questID then return end
		if ns.Cards.SaveKeys() then U.Guard("NotePal", ns.Cards.ToNotePal, self.questID) return end
		if C.LinkToChat(self.questID) then return end
		-- plain click: show this quest of the chain (its objective, places, text)
		local v = self.view
		if type(v) == "table" and v.questID ~= self.questID then
			local id = self.questID
			U.Guard("the quest", v.SetQuest, v, id)
			if type(v.onSelect) == "function" then U.Guard("the quest list", v.onSelect, id) end
		end
	end)
	r:SetScript("OnEnter", function(self)
		local q = C.Get(self.questID)
		if not q then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(q.name, 1, 0.82, 0)
		GameTooltip:AddLine(("Level %s quest, requires level %s"):format(q.level or "?", q.minLevel or "?"), 1, 1, 1)
		GameTooltip:AddLine(V.StatusText(q.id), 1, 1, 1, true)
		if self.view and self.view.questID ~= q.id then GameTooltip:AddLine("Click: show this quest", 0.6, 0.8, 1) end
		if q.breadcrumb then GameTooltip:AddLine("Optional: this quest only sends you to the next one.", 0.6, 0.8, 1, true) end
		if q.repeatable then GameTooltip:AddLine("Repeatable.", 0.6, 0.8, 1) end
		local s = C.Summary(q.id)
		GameTooltip:AddLine(s.more == 0 and "No follow-up quest." or ("%d more quest%s after it."):format(s.more, s.more == 1 and "" or "s"), 0.8, 0.8, 0.8)
		GameTooltip:Show()
		U.Guard("the picture", ns.Cards.Tip, q.id)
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
	local iname, ikind = C.Instance(q.id)
	if iname then tag = " " .. C.InstanceIcon(ikind, 12) .. " |cff66bbff" .. iname .. "|r" .. tag end
	if q.repeatable then tag = tag .. " |cff99ccff(repeatable)|r" end
	if row.part == "this" then tag = tag .. " |cffffd200< selected|r" end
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
	if text == "" and #q.items == 0 then r.reward:SetText("|cff808080no rewards|r") end
end

-- A chain view inside `parent`, filling it.
local CARD_W, CARD_MAP = 250, 112

-- The picture strip: a map card on the left, the list of places on its right.
local function SpotButton(v, i)
	local b = CreateFrame("Button", nil, v)
	b:SetHeight(16)
	b.hl = b:CreateTexture(nil, "HIGHLIGHT")
	b.hl:SetAllPoints()
	b.hl:SetColorTexture(1, 0.82, 0, 0.2)
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetAllPoints()
	b.sel:SetColorTexture(1, 0.82, 0, 0.12)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(12, 12)
	b.icon:SetPoint("LEFT", 2, 0)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", 17, 0)
	b.text:SetPoint("RIGHT", -2, 0)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(false)
	b:SetScript("OnClick", function(self)
		local sp = self.spot
		if not sp then return end
		if ns.Cards.SaveKeys() then
			if v.questID then U.Guard("NotePal", ns.Cards.ToNotePal, v.questID, sp) end
			return
		end
		if IsAltKeyDown and IsAltKeyDown() then
			local api = rawget(_G, "MapPalAPI")
			if api and api.RouteTo and sp.mapID and sp.x then
				U.Guard("routing", api.RouteTo, sp.mapID, sp.x, sp.y, sp.name)
			elseif sp.mapID and sp.x then
				U.Guard("the map pin", ns.Guide.PinAt, sp.mapID, sp.x, sp.y, sp.name)
			end
			return
		end
		v.spotIndex = self.index
		U.Guard("the picture", v.DrawCard, v)
	end)
	b:SetScript("OnEnter", function(self)
		if not self.spot then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.spot.name, 1, 0.82, 0)
		GameTooltip:AddLine(ns.Cards.SpotText(self.spot), 1, 1, 1, true)
		GameTooltip:AddLine("Click: show it on the map picture. Alt+click: go there" .. (rawget(_G, "MapPalAPI") and " (MapPal route)" or " (map pin)") .. (rawget(_G, "NotePalAPI") and ". Ctrl+Alt+click: add to NotePal" or ""), 0.6, 0.8, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

function V.Create(parent, opts)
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
	v.pin:SetSize(92, 18); v.pin.w = 92
	v.pin:SetText("Show on map")
	v.pin:SetScript("OnClick", function(self)
		local sp = C.InLog(v.questID) and ns.Cards and ns.Cards.Spots(v.questID)[1]
		if sp and sp.mapID and sp.x then U.Guard("the map pin", ns.Guide.PinAt, sp.mapID, sp.x, sp.y, sp.name)
		else U.Guard("the map pin", ns.Guide.ShowOnMap, v.questID) end
	end)
	-- quest log actions, for quests in your log
	local function ActButton(text, tip, onClick, w)
		local b = CreateFrame("Button", nil, v, "UIPanelButtonTemplate")
		b:SetSize(w, 18); b.w = w
		b:SetText(text)
		b:SetScript("OnClick", onClick)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self:GetText(), 1, 1, 1)
			GameTooltip:AddLine(tip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:Hide()
		return b
	end
	v.share = ActButton("Share", "Offer this quest to your party. Not in combat.", function()
		if U.InCombat() then UIErrorsFrame:AddMessage("QuestPal: you can share quests after combat.", 1, 0.3, 0.3) return end
		U.Guard("sharing the quest", C.Share, v.questID)
	end, 60)
	v.abandonArmed = false
	v.abandon = ActButton("Abandon", "Abandon this quest. Click twice to confirm. Not in combat.", function(self)
		if not v.abandonArmed then
			v.abandonArmed = v.questID
			self:SetText("|cffff5555Click again|r")
			C_Timer.After(3, function() if v.abandonArmed then v.abandonArmed = false; self:SetText("Abandon") end end)
			return
		end
		if v.abandonArmed == v.questID then
			if U.InCombat() then UIErrorsFrame:AddMessage("QuestPal: you can abandon quests after combat.", 1, 0.3, 0.3)
			else U.Guard("abandoning the quest", C.Abandon, v.questID) end
		end
		v.abandonArmed = false
		self:SetText("Abandon")
	end, 92)

	v.pin:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Show on map", 1, 1, 1)
		GameTooltip:AddLine("Puts a pin on your map at the quest giver, or, for a quest in your log, at where you need to go next.", nil, nil, nil, true)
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
	v.qtext = v.content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	v.qtext:SetPoint("TOPLEFT", 4, -2)
	v.qtext:SetJustifyH("LEFT")
	v.qtext:SetJustifyV("TOP")
	v.qtext:SetSpacing(2)
	v.spotButtons = {}
	v.card, v.spots, v.spotIndex, v.cardsFor = false, {}, 1, false
	if opts and opts.cards and ns.Cards then
		v.card = ns.Cards.Create(v, CARD_W, CARD_MAP)
		v.card:Hide()
	end

	function v:DrawCard()
		local spots = self.spots or {}
		local i = self.spotIndex or 1
		ns.Cards.Draw(self.card, spots[i])
		for k, b in ipairs(self.spotButtons) do b.sel:SetShown(k == i) end
	end

	-- lays out the picture strip at y; returns its height
	function v:LayoutCards(id, y)
		for _, b in ipairs(self.spotButtons) do b:Hide() end
		if not self.card then return 0 end
		local spots = (id and ns.db.settings.cardsWindow ~= false) and ns.Cards.Spots(id) or {}
		if self.cardsFor ~= (id or false) then self.spotIndex = 1; self.cardsFor = id or false end
		self.spots = spots
		if #spots == 0 then self.card:Hide() return 0 end
		if (self.spotIndex or 1) > #spots then self.spotIndex = 1 end
		self.card:ClearAllPoints()
		self.card:SetPoint("TOPLEFT", 6, y)
		for i, sp in ipairs(spots) do
			if i > 9 then break end
			local b = self.spotButtons[i] or SpotButton(self, i)
			self.spotButtons[i] = b
			b.index, b.spot = i, sp
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", self.card, "TOPRIGHT", 6, -(i - 1) * 16)
			b:SetPoint("RIGHT", self, "RIGHT", -8, 0)
			b.icon:SetTexture(sp.role == "mob" and "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
				or sp.role == "turnin" and "Interface\\GossipFrame\\ActiveQuestIcon"
				or sp.role == "giver" and "Interface\\GossipFrame\\AvailableQuestIcon"
				or "Interface\\Icons\\INV_Misc_Spyglass_02")
			b.text:SetText(ns.Cards.SpotText(sp, true))
			b:Show()
		end
		self:DrawCard()
		return CARD_MAP + 46 + 6
	end

	function v:SetQuest(id)
		self.questID = id
		self:Refresh()
	end

	function v:Refresh()
		local id = self.questID
		local width = math.max(100, (self:GetWidth() or 300) - 34)
		if not id then
			self.verdict:SetText("|cff999999Select a quest.|r")
			self.where:SetText(""); self.pin:Hide(); self.share:Hide(); self.abandon:Hide()
			for _, r in ipairs(self.rows) do r:Hide() end
			self.qtext:SetText("")
			self:LayoutCards(nil, 0)
			return
		end
		local txt = V.Verdict(id)
		self.verdict:SetText(txt)
		local vh = self.verdict:GetStringHeight() or 14
		self.where:ClearAllPoints()
		self.where:SetPoint("TOPLEFT", 8, -10 - vh)
		self.where:SetPoint("TOPRIGHT", -8, -10 - vh)
		local known = C.Get(id) ~= nil
		local pick = known and ns.Rewards.PickLine(id)
		self.where:SetText(known and (V.StatusText(id) .. (pick and ("\n" .. pick) or "")) or "")
		local w = known and C.Where(id)
		self.pin:SetShown(w and w.x and not C.IsDone(id) and true or false)
		local logged = C.InLog(id)
		self.share:SetShown(logged); self.abandon:SetShown(logged)
		if logged then self.share:SetEnabled(C.CanShare(id)); self.pin:Show() end
		-- the buttons sit in one row under the status line
		local bx, any = 8, false
		local by = -12 - vh - math.max(14, self.where:GetStringHeight() or 14)
		for _, b in ipairs({ self.pin, self.share, self.abandon }) do
			b:ClearAllPoints()
			if b:IsShown() then
				b:SetPoint("TOPLEFT", bx, by)
				bx = bx + (b.w or 80) + 4
				any = true
			end
		end
		if self.abandonArmed and self.abandonArmed ~= id then self.abandonArmed = false; self.abandon:SetText("Abandon") end
		local wh = known and (math.max(14, self.where:GetStringHeight() or 14) + (any and 22 or 0)) or 0
		wh = wh + self:LayoutCards(known and id or nil, -16 - vh - wh)
		self.scroll:ClearAllPoints()
		self.scroll:SetPoint("TOPLEFT", 4, -16 - vh - wh)
		self.scroll:SetPoint("BOTTOMRIGHT", -26, 6)
		-- what the quest is: objectives (with progress), the quest text, money
		local top = 0
		if known and ns.db.settings.questText ~= false then
			local t = V.QuestTextBlock(id)
			self.qtext:SetWidth(width - 8)
			self.qtext:SetText(t)
			top = t ~= "" and ((self.qtext:GetStringHeight() or 14) + 10) or 0
		else
			self.qtext:SetText("")
		end
		local list = C.Get(id) and C.Rows(id) or {}
		local shown = 0
		for _, row in ipairs(list) do
			if not (ns.db.settings.hideDone and row.part ~= "this" and C.IsDone(row.id)) then
				shown = shown + 1
				local r = self.rows[shown] or Row(self.content, self)
				self.rows[shown] = r
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, -top - (shown - 1) * ROW_H)
				r:SetWidth(width)
				FillRow(r, row, width)
				r:Show()
			end
		end
		for i = shown + 1, #self.rows do self.rows[i]:Hide() end
		self.content:SetSize(width, math.max(10, top + shown * ROW_H))
		self.scroll:SetVerticalScroll(0)
	end

	v:SetScript("OnSizeChanged", function(self) if self:IsVisible() then U.Guard("drawing the chain", self.Refresh, self) end end)
	return v
end
