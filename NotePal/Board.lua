-- The on-screen list: your NotePal list floating on the screen, no window
-- around it. Click a task to change it, type on the bottom line to add one,
-- tick the circles. Crafts show their reagents underneath, counts fill in
-- from your bags, and place reminders pop up when you get there.
--   Title: drag to move, click to fold away, right-click for settings.
local _, ns = ...
local B = {}
ns.Board = B

local WIDTH = 300
local ROW_H = 18
local INDENT = 18
local TITLE_H = 22
local HOLD = 2 -- seconds to hold the x before a task is removed
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local PIN_ICON = "Interface\\Icons\\INV_Misc_Map_01"
local REP_ICON = "Interface\\Icons\\INV_Misc_Note_02"

local board, title, titleText, input, placeholder, editor, sugg
local rows = {}
B.rows = rows -- for the tests
local inCombat = false
local font

local function Cfg()
	local db = ns.db
	db.board = db.board or {}
	return db.board
end

local function Font()
	if font ~= nil then return font or GameFontHighlight end
	font = false
	if type(CreateFont) == "function" and GameFontHighlight and GameFontHighlight.GetFont then
		local path, size = GameFontHighlight:GetFont()
		if type(path) == "string" then
			font = CreateFont("NotePalBoardFont")
			font:SetFont(path, math.max(12, (size or 12) + 1), "OUTLINE")
		end
	end
	return font or GameFontHighlight
end

local function Plain(s) return ((s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")) end

---------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------

local function TaskTooltip(row)
	local item = row.item
	if not item then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local k = item.kind
	local id = row.part and row.part.id or ((k == "item" or k == "craft" or k == "sell" or k == "price") and item.id)
	if id then
		if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:SetHyperlink("item:" .. id) end
	else
		GameTooltip:SetText(Plain(item.text), 1, 1, 1, 1, true)
	end
	if not row.part then
		for _, l in ipairs(item.status or {}) do
			if l.good then GameTooltip:AddLine(l.text, 0.25, 1, 0.25, true)
			else GameTooltip:AddLine(l.text, 0.8, 0.8, 0.8, true) end
		end
		if item.note then GameTooltip:AddLine(item.note, 1, 0.82, 0, true) end
		if item.source then GameTooltip:AddLine("Added by " .. item.source, 0.6, 0.6, 0.6) end
		if item.where then
			GameTooltip:AddLine("Reminds you when you're at " .. ns.Smart.PlaceLabel(item.where) .. ".", 0.6, 0.75, 0.85, true)
		end
		GameTooltip:AddLine("Click to change it. Hold the x on the right for 2 seconds to remove it.", 0.5, 0.5, 0.5, true)
		if item.kind == "count" then GameTooltip:AddLine("Mouse wheel: count up or down.", 0.5, 0.5, 0.5, true) end
	else
		GameTooltip:AddLine("Click the circle to tick it off yourself.", 0.5, 0.5, 0.5, true)
	end
	GameTooltip:Show()
end

local function RemoveItem(item)
	for i, it in ipairs(ns.db.items) do
		if it == item then table.remove(ns.db.items, i) break end
	end
	ns.UpdateTracked(true)
end

local function Row(i)
	if rows[i] then return rows[i] end
	local r = CreateFrame("Button", nil, board)
	r:SetHeight(ROW_H)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.07)

	r.check = CreateFrame("Button", nil, r)
	r.check:SetSize(14, 14)
	r.check.ring = r.check:CreateTexture(nil, "BACKGROUND")
	r.check.ring:SetTexture(ROUND)
	r.check.ring:SetSize(12, 12)
	r.check.ring:SetPoint("CENTER")
	r.check.ring:SetVertexColor(0.85, 0.85, 0.85, 0.9)
	r.check.hole = r.check:CreateTexture(nil, "BORDER")
	r.check.hole:SetTexture(ROUND)
	r.check.hole:SetSize(9, 9)
	r.check.hole:SetPoint("CENTER")
	r.check.hole:SetVertexColor(0.05, 0.05, 0.05, 0.85)
	r.check.tex = r.check:CreateTexture(nil, "ARTWORK")
	r.check.tex:SetAllPoints()
	r.check.tex:SetTexture(TICK)
	r.fold = CreateFrame("Button", nil, r)
	r.fold:SetSize(12, 14)
	r.fold.text = r.fold:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.fold.text:SetPoint("CENTER")
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(15, 15)
	r.text = r:CreateFontString(nil, "OVERLAY")
	r.text:SetFontObject(Font())
	r.text:SetJustifyH("LEFT")
	r.text:SetJustifyV("TOP")
	r.text:SetWordWrap(true)
	r.strike = r:CreateTexture(nil, "OVERLAY")
	r.strike:SetColorTexture(0.85, 0.85, 0.85, 0.9)
	r.strike:SetHeight(1)
	r.del = CreateFrame("Button", nil, r)
	r.del:SetSize(14, 14)
	r.del:SetPoint("RIGHT", -2, 0)
	r.del:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
	r.del:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
	r.del:Hide()

	r.check:SetScript("OnClick", function()
		local item = r.item
		if not item then return end
		if r.part then
			item.ticks = item.ticks or {}
			item.ticks[r.part.id] = not r.part.done or nil
		elseif not r.info then
			item.done = not item.done or nil
		end
		ns.UpdateTracked(true)
	end)
	r.fold:SetScript("OnClick", function()
		if r.item then r.item.fold = not r.item.fold or nil end
		B.Refresh()
	end)
	r:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then ns.ToggleMenu(self) return end
		if IsModifiedClick and IsModifiedClick("CHATLINK") then
			local id = r.part and r.part.id or (r.item and r.item.id and r.item.kind ~= "quest" and r.item.kind ~= "rep" and r.item.id)
			local _, link = id and ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id)
			if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) return end
		end
		if not r.part and not r.info and not r.head then B.Edit(r) end
	end)
	r:SetScript("OnMouseWheel", function(_, delta)
		local item = r.item
		if item and item.kind == "count" then
			item.have = math.max(0, math.min(item.need or 1, (item.have or 0) + (delta > 0 and 1 or -1)))
			ns.UpdateTracked(false)
		end
	end)
	r:SetScript("OnEnter", function(self)
		if self.head then return end
		if not self.part and not self.info then self.del:Show() end
		TaskTooltip(self)
	end)
	r:SetScript("OnLeave", function(self)
		if not (self.del.IsMouseOver and self.del:IsMouseOver()) then self.del:Hide() end
		GameTooltip:Hide()
	end)
	-- Hold the x for HOLD seconds to remove; a red bar fills the row meanwhile.
	r.fill = r:CreateTexture(nil, "BACKGROUND")
	r.fill:SetColorTexture(0.8, 0.1, 0.1, 0.45)
	r.fill:SetPoint("TOPLEFT")
	r.fill:SetPoint("BOTTOMLEFT")
	r.fill:Hide()
	local function StopHold()
		r.del:SetScript("OnUpdate", nil)
		r.fill:Hide()
	end
	r.del:SetScript("OnMouseDown", function(self)
		local t = 0
		r.fill:SetWidth(1)
		r.fill:Show()
		self:SetScript("OnUpdate", function(_, elapsed)
			t = t + elapsed
			r.fill:SetWidth(math.max(1, (r:GetWidth() or WIDTH) * math.min(1, t / HOLD)))
			if t >= HOLD then
				StopHold()
				if r.item then RemoveItem(r.item) end
			end
		end)
	end)
	r.del:SetScript("OnMouseUp", StopHold)
	r.del:SetScript("OnLeave", function(self)
		StopHold()
		if not (r.IsMouseOver and r:IsMouseOver()) then self:Hide() end
		GameTooltip:Hide()
	end)
	r.del:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Hold to remove")
		GameTooltip:AddLine("Keep the mouse button down for 2 seconds.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	rows[i] = r
	return r
end

local function Progress(prog)
	if not prog then return "" end
	return (" |cffffffff(%d/%d)|r"):format(math.min(prog[1], prog[2]), prog[2])
end

local function IconFor(item)
	local k = item.kind
	if (k == "item" or k == "craft" or k == "sell" or k == "price") and item.id then return ns.Track.ItemIcon(item.id) end
	if k == "quest" then return QUEST_ICON end
	if k == "rep" then return REP_ICON end
	if item.where then return PIN_ICON end
end

-- What the list shows: tasks, then crafts' reagents and quests' objectives.
-- Items in list order, except that a group's tasks are gathered where its
-- first task is, sorted by their order, under a heading.
local function Ordered()
	local out, groups, placed = {}, {}, {}
	for _, item in ipairs(ns.db.items) do
		if item.group then
			local g = groups[item.group]
			if not g then g = {}; groups[item.group] = g end
			g[#g + 1] = item
		end
	end
	for _, item in ipairs(ns.db.items) do
		local gname = item.group
		if not gname then
			out[#out + 1] = item
		elseif not placed[gname] then
			placed[gname] = true
			local g = groups[gname]
			table.sort(g, function(a, b) return (a.order or 0) < (b.order or 0) end)
			out[#out + 1] = { header = gname, source = item.source }
			for _, it in ipairs(g) do out[#out + 1] = it end
		end
	end
	return out
end

local function Lines()
	local cfg = Cfg()
	local out = {}
	for _, item in ipairs(Ordered()) do
		if item.header then
			out[#out + 1] = { item = item, head = true }
		elseif not (cfg.hideDone and item.done) then
			out[#out + 1] = { item = item }
			if item.kind == "craft" and item.parts and not item.fold and not item.done then
				for _, p in ipairs(item.parts) do out[#out + 1] = { item = item, part = p } end
			elseif item.kind == "quest" and not item.done and item.status and not item.fold then
				for _, l in ipairs(item.status) do
					if not l.grey then out[#out + 1] = { item = item, info = l } end
				end
			end
		end
	end
	return out
end

local function FillRow(r, line, y)
	local item, part, info = line.item, line.part, line.info
	r:ClearAllPoints()
	r:SetPoint("TOPLEFT", board, "TOPLEFT", 0, -y)
	r:SetPoint("RIGHT", board, "RIGHT", 0, 0)
	if line.head then
		-- a group heading: gold text, nothing to click
		r.item, r.part, r.info, r.head = nil, nil, true, true
		r.check:Hide(); r.fold:Hide(); r.icon:Hide(); r.strike:Hide()
		r.text:ClearAllPoints()
		r.text:SetPoint("TOPLEFT", 4, -4)
		r.text:SetWidth(WIDTH - 22)
		r.text:SetText(item.header .. (item.source and ("  |cff888888" .. item.source .. "|r") or ""))
		r.text:SetTextColor(1, 0.82, 0)
		r.text:Show()
		if r.EnableMouseWheel then r:EnableMouseWheel(false) end
		r:SetHeight(ROW_H + 2)
		r:Show()
		return ROW_H + 2
	end
	r.head = nil
	r.check:Show()
	r.item, r.part, r.info = item, part, info
	local x = (part or info) and INDENT or 2

	r.check:ClearAllPoints()
	r.check:SetPoint("TOPLEFT", x, -2)
	local done
	if part then done = part.done elseif info then done = info.good else done = item.done end
	r.check.tex:SetShown(done and true or false)
	r.check.ring:SetShown(not done)
	r.check.hole:SetShown(not done)
	r.check:SetAlpha(info and 0.6 or 1)
	x = x + 16

	local foldable = not part and not info and not item.done and
		((item.kind == "craft" and item.parts and #item.parts > 0) or (item.kind == "quest" and item.status and #item.status > 0))
	r.fold:SetShown(foldable and true or false)
	if foldable then
		r.fold:ClearAllPoints()
		r.fold:SetPoint("TOPLEFT", x - 1, -2)
		r.fold.text:SetText(item.fold and "+" or "-")
		x = x + 11
	end

	local icon
	if part then icon = ns.Track.ItemIcon(part.id) elseif not info then icon = IconFor(item) end
	r.icon:SetShown(icon ~= nil)
	if icon then
		r.icon:SetTexture(icon)
		if r.icon.SetTexCoord then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		r.icon:ClearAllPoints()
		r.icon:SetPoint("TOPLEFT", x, -1)
		x = x + 19
	end

	local text
	if part then
		text = (ns.Smart.ItemName(part.id) or ("Item " .. part.id)) .. Progress({ part.have, part.need })
	elseif info then
		text = "|cffcccccc" .. info.text .. "|r"
	elseif done then
		text = Plain(item.text) .. (item.prog and (" (%d/%d)"):format(math.min(item.prog[1], item.prog[2]), item.prog[2]) or "")
	else
		text = ns.Smart.Display(item) .. Progress(item.prog)
		if item.kind == "price" then
			local pt = ns.Smart.PriceText(item)
			text = text .. (pt and (" |cffffffff(" .. pt .. ")|r") or " |cff888888(no price yet)|r")
		end
		if item.kind == "quest" and item.ready then text = text .. " |cff40ff40(ready)|r" end
	end
	r.text:ClearAllPoints()
	r.text:SetPoint("TOPLEFT", x, -2)
	r.text:SetWidth(WIDTH - x - 18)
	r.text:SetText(text)
	if done and not info then r.text:SetTextColor(0.55, 0.55, 0.55) else r.text:SetTextColor(1, 1, 1) end
	r.text:SetShown(not (editor and editor:IsShown() and editor.item == item and not part and not info))

	r.strike:SetShown(done and not info and true or false)
	if done then
		r.strike:ClearAllPoints()
		r.strike:SetPoint("LEFT", r.text, "TOPLEFT", -1, -7)
		r.strike:SetWidth(math.min(r.text:GetStringWidth() or 0, WIDTH - x - 18) + 2)
	end
	if r.EnableMouseWheel then r:EnableMouseWheel(item.kind == "count" and not part and not info) end

	local h = math.max(ROW_H, (r.text:GetStringHeight() or 12) + 5)
	r:SetHeight(h)
	r:Show()
	return h
end

function B.Refresh()
	if not board then return end
	local cfg = Cfg()
	local show = not cfg.hidden and not (cfg.hideInCombat and inCombat)
	board:SetShown(show)
	if not show then return end
	local open = 0
	for _, item in ipairs(ns.db.items) do if not item.done then open = open + 1 end end
	titleText:SetText(cfg.collapsed and ("NotePal |cffaaaaaa(" .. open .. ")|r") or "NotePal")

	local y = TITLE_H
	local n = 0
	if not cfg.collapsed then
		for i, line in ipairs(Lines()) do
			y = y + FillRow(Row(i), line, y)
			n = i
		end
	end
	for i = n + 1, #rows do rows[i]:Hide() end
	input:SetShown(not cfg.collapsed)
	if not cfg.collapsed then
		input:ClearAllPoints()
		input:SetPoint("TOPLEFT", board, "TOPLEFT", 4, -y - 1)
		input:SetPoint("RIGHT", board, "RIGHT", -4, 0)
		y = y + 22
	elseif sugg then
		sugg:Hide()
	end
	board:SetHeight(y + 2)
	if editor and editor:IsShown() then B.PlaceEditor() end
end

---------------------------------------------------------------------------
-- Changing a task in place
---------------------------------------------------------------------------

local function RowFor(item)
	for _, r in ipairs(rows) do
		if r:IsShown() and r.item == item and not r.part and not r.info then return r end
	end
end

function B.PlaceEditor()
	local r = RowFor(editor.item)
	if not r then editor:Hide() return end
	editor:ClearAllPoints()
	editor:SetPoint("LEFT", r.text, "LEFT", 0, 0)
	editor:SetPoint("TOP", r, "TOP", 0, 0)
	editor:SetPoint("RIGHT", board, "RIGHT", -4, 0)
	r.text:Hide()
end

function B.Edit(r)
	if not r.item then return end
	editor.item = r.item
	editor.cancel = false
	editor:SetText(r.item.text or "")
	editor:Show()
	B.PlaceEditor()
	editor:SetFocus()
	editor:HighlightText()
end

local function Commit()
	if not editor:IsShown() then return end
	local item = editor.item
	editor:Hide()
	editor.item = nil
	if not item or editor.cancel then B.Refresh() return end
	local text = strtrim(editor:GetText() or "")
	if text == "" then
		B.Refresh() -- an empty line keeps the task; removing is the held x
	elseif text ~= item.text then
		item.text = text
		ns.Smart.Apply(item)
		item.done = nil
		ns.UpdateTracked(true)
	else
		B.Refresh()
	end
end

---------------------------------------------------------------------------
-- Suggestions under the add line
---------------------------------------------------------------------------

local suggestions, selected = {}, 0
local suggRows = {}
local SUGG_ROW = 18

local function SuggRow(i)
	if suggRows[i] then return suggRows[i] end
	local b = CreateFrame("Button", nil, sugg)
	b:SetHeight(SUGG_ROW)
	b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * SUGG_ROW)
	b:SetPoint("RIGHT", sugg, "RIGHT", -6, 0)
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(14, 14)
	b.icon:SetPoint("LEFT", 2, 0)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", b.icon, "RIGHT", 4, 0)
	b.text:SetPoint("RIGHT", -2, 0)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(false)
	b:SetScript("OnClick", function(self) B.Accept(self.s) end)
	suggRows[i] = b
	return b
end

-- Grey text after what you typed, finishing it the way the first
-- suggestion would. Tab takes it.
local measure
local box -- the line being typed in: the add line or a task being changed
local function Ghost(e)
	if not e.ghost then
		e.ghost = e:CreateFontString(nil, "OVERLAY")
		e.ghost:SetFontObject(Font())
		e.ghost:SetTextColor(0.55, 0.55, 0.55)
	end
	return e.ghost
end
local function UpdateGhost()
	if not measure then return end
	for _, e in ipairs({ input, editor }) do if e ~= box and e.ghost then e.ghost:Hide() end end
	box = box or input
	local ghost = Ghost(box)
	local typed = box:GetText() or ""
	local s = suggestions[selected > 0 and selected or 1]
	local rest = ""
	if s and typed ~= "" and #s.text > #typed and s.text:sub(1, #typed):lower() == typed:lower() then
		rest = s.text:sub(#typed + 1)
	end
	measure:SetText(typed)
	ghost:ClearAllPoints()
	ghost:SetPoint("LEFT", box, "LEFT", 2 + (measure:GetStringWidth() or 0), 0)
	ghost:SetText(rest)
	ghost:SetShown(rest ~= "" and box:HasFocus() and true or false)
end

local function ShowSuggestions()
	UpdateGhost()
	local n = #suggestions
	if n == 0 or not box:HasFocus() then sugg:Hide() return end
	for i, s in ipairs(suggestions) do
		local b = SuggRow(i)
		b.s = s
		b.icon:SetTexture(s.icon or PIN_ICON)
		b.text:SetText(s.label)
		if i == selected then b:LockHighlight() else b:UnlockHighlight() end
		b:Show()
	end
	for i = n + 1, #suggRows do suggRows[i]:Hide() end
	sugg:ClearAllPoints()
	local _, top = board:GetCenter()
	local below = not top or not UIParent:GetHeight() or top > UIParent:GetHeight() / 3
	if below then
		sugg:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -4, -2)
	else
		sugg:SetPoint("BOTTOMLEFT", box, "TOPLEFT", -4, 2)
	end
	sugg:SetWidth(WIDTH)
	sugg:SetHeight(12 + n * SUGG_ROW)
	sugg:Show()
end

function B.UpdateSuggest(text, from)
	box = from or box or input
	selected = 0
	suggestions = ns.Smart.Suggest(text or "")
	ShowSuggestions()
end

function B.Accept(s)
	if not s then return end
	sugg:Hide()
	suggestions, selected = {}, 0
	local e = box or input
	local text = s.text
	if s.quest then
		if e == input then
			ns.TrackQuest(s.quest)
			input:SetText("")
			UpdateGhost()
			return
		end
		text = "Quest " .. s.quest.title -- changing a task: it becomes this quest
	end
	e:SetText(text)
	e:SetFocus()
	if s.select then
		e:HighlightText(s.select[1], s.select[2])
		if e.SetCursorPosition then e:SetCursorPosition(s.select[2]) end
		e:HighlightText(s.select[1], s.select[2])
	elseif e.SetCursorPosition then
		e:SetCursorPosition(#text)
	end
	-- an action ("Get friendly with ") leads straight to its choices
	if text:sub(-1) == " " then B.UpdateSuggest(text, e) end
	UpdateGhost()
end

---------------------------------------------------------------------------
-- Place reminders
---------------------------------------------------------------------------

local alert
local function ShowAlert(text)
	if not alert then
		alert = CreateFrame("Frame", "NotePalAlert", UIParent)
		alert:SetSize(700, 40)
		alert:SetFrameStrata("HIGH")
		alert.text = alert:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		alert.text:SetPoint("CENTER")
		alert.text:SetWidth(680)
		alert:SetScript("OnUpdate", function(self, elapsed)
			self.t = (self.t or 0) + elapsed
			if self.t > 6.5 then self:Hide()
			elseif self.t > 5 then self:SetAlpha(1 - (self.t - 5) / 1.5) end
		end)
	end
	alert:ClearAllPoints()
	local anchor = rawget(_G, "SubZoneTextFrame")
	if anchor and anchor.IsShown and anchor:IsShown() then
		alert:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
	else
		alert:SetPoint("TOP", UIParent, "TOP", 0, -250)
	end
	alert.text:SetText(text)
	alert.t = 0
	alert:SetAlpha(1)
	alert:Show()
	if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.MAP_PING or SOUNDKIT.RAID_WARNING or 8959) end
	ns.Print(Plain(text))
end
B.ShowAlert = ShowAlert

-- Says so once each time you arrive somewhere a task is waiting for.
function B.CheckPlaces()
	if not ns.db then return end
	for _, item in ipairs(ns.db.items) do
		if item.where then
			local inside = ns.Smart.InPlace(item.where)
			if inside and not item.inside and not item.done then ShowAlert(Plain(item.text)) end
			item.inside = inside
		end
	end
end

---------------------------------------------------------------------------
-- Building it
---------------------------------------------------------------------------

local function SavePos()
	local point, _, rel, x, y = board:GetPoint(1)
	Cfg().pos = { point, rel, x, y }
end

function B.ResetPosition()
	Cfg().pos = nil
	board:ClearAllPoints()
	board:SetPoint("LEFT", UIParent, "LEFT", 40, 120)
	Cfg().hidden = nil
	B.Refresh()
end

local function MakeEditBox(name)
	local e = CreateFrame("EditBox", name, board)
	e:SetAutoFocus(false)
	e:SetHeight(18)
	e:SetFontObject(Font())
	e:SetMaxLetters(255)
	if e.SetTextInsets then e:SetTextInsets(2, 2, 0, 0) end
	local line = e:CreateTexture(nil, "BACKGROUND")
	line:SetColorTexture(0, 0, 0, 0.45)
	line:SetAllPoints()
	e.bg = line
	return e
end

-- Shift-clicking an item while typing puts its link in the line.
local function HookLinks()
	if not (hooksecurefunc and ChatEdit_InsertLink) then return end
	hooksecurefunc("ChatEdit_InsertLink", function(link)
		if type(link) ~= "string" or not link:find("|Hitem:") then return end
		for _, e in ipairs({ input, editor }) do
			if e and e:HasFocus() then e:Insert(link) return end
		end
	end)
end

function B.Create()
	if board then return end
	local cfg = Cfg()
	board = CreateFrame("Frame", "NotePalBoard", UIParent)
	board:SetSize(WIDTH, 60)
	board:SetFrameStrata("LOW")
	board:SetClampedToScreen(true)
	board:SetMovable(true)
	board:ClearAllPoints()
	local p = cfg.pos
	if p and p[1] then
		board:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
	else
		board:SetPoint("LEFT", UIParent, "LEFT", 40, 120)
	end

	title = CreateFrame("Button", nil, board)
	title:SetHeight(TITLE_H)
	title:SetPoint("TOPLEFT")
	title:SetPoint("TOPRIGHT")
	title:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	title:RegisterForDrag("LeftButton")
	titleText = title:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	titleText:SetPoint("TOP", 0, -3)
	local line = title:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.3)
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT", 30, 2)
	line:SetPoint("BOTTOMRIGHT", -30, 2)
	title:SetScript("OnDragStart", function()
		if not Cfg().locked then board.dragged = true; board:StartMoving() end
	end)
	title:SetScript("OnDragStop", function()
		board:StopMovingOrSizing()
		SavePos()
	end)
	title:SetScript("OnClick", function(self, mouse)
		if board.dragged then board.dragged = nil return end
		if mouse == "RightButton" then ns.ToggleMenu(self) return end
		Cfg().collapsed = not Cfg().collapsed or nil
		B.Refresh()
	end)
	title:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("NotePal list", 1, 1, 1)
		GameTooltip:AddLine("|cffffffffClick:|r " .. (Cfg().collapsed and "show the list." or "fold the list away."), 0.8, 0.8, 0.8)
		GameTooltip:AddLine("|cffffffffRight-click:|r settings.", 0.8, 0.8, 0.8)
		if not Cfg().locked then GameTooltip:AddLine("Drag: move the list.", 0.5, 0.5, 0.5) end
		GameTooltip:Show()
	end)
	title:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- The add line
	input = MakeEditBox("NotePalBoardInput")
	input.bg:SetColorTexture(0, 0, 0, 0)
	placeholder = input:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	placeholder:SetPoint("LEFT", 3, 0)
	placeholder:SetText("+ Add a task")
	measure = board:CreateFontString(nil, "BACKGROUND")
	measure:SetFontObject(Font())
	measure:SetAlpha(0)
	input:SetScript("OnEditFocusGained", function(self)
		placeholder:Hide()
		self.bg:SetColorTexture(0, 0, 0, 0.45)
		if (self:GetText() or "") == "" then B.UpdateSuggest("", self) end
	end)
	input:SetScript("OnEditFocusLost", function(self)
		placeholder:SetShown((self:GetText() or "") == "")
		self.bg:SetColorTexture(0, 0, 0, 0)
		C_Timer.After(0.5, function() if not self:HasFocus() then sugg:Hide() end end)
	end)
	input:SetScript("OnTextChanged", function(self, userInput)
		placeholder:SetShown((self:GetText() or "") == "" and not self:HasFocus())
		if userInput then B.UpdateSuggest(self:GetText(), self) end
	end)
	input:SetScript("OnEnterPressed", function(self)
		if selected > 0 and suggestions[selected] then B.Accept(suggestions[selected]) return end
		local text = strtrim(self:GetText() or "")
		if text == "" then self:ClearFocus() return end
		ns.AddItem(text, true)
		self:SetText("")
		B.UpdateSuggest("", self) -- ready for the next one
	end)
	local function Tab(self)
		box = self
		B.Accept(suggestions[math.max(1, selected)])
	end
	local function Arrow(self, key)
		box = self
		if #suggestions == 0 then return end
		if key == "DOWN" then selected = selected % #suggestions + 1
		elseif key == "UP" then selected = (selected - 2) % #suggestions + 1 end
		ShowSuggestions()
	end
	input:SetScript("OnTabPressed", Tab)
	input:SetScript("OnArrowPressed", Arrow)
	input:SetScript("OnEscapePressed", function(self)
		suggestions = {}
		UpdateGhost()
		self:SetText("")
		self:ClearFocus()
		sugg:Hide()
	end)

	-- Changing a task
	editor = MakeEditBox("NotePalBoardEditor")
	editor:Hide()
	local function Done()
		suggestions, selected = {}, 0
		if sugg then sugg:Hide() end
		if editor.ghost then editor.ghost:Hide() end
		box = input
	end
	editor:SetScript("OnEnterPressed", function(self)
		if selected > 0 and suggestions[selected] then box = self; B.Accept(suggestions[selected]) return end
		Done()
		Commit()
	end)
	editor:SetScript("OnEditFocusLost", function()
		Done()
		Commit()
	end)
	editor:SetScript("OnEscapePressed", function(self)
		self.cancel = true
		Done()
		Commit()
	end)
	editor:SetScript("OnTextChanged", function(self, userInput)
		if userInput then B.UpdateSuggest(self:GetText(), self) end
	end)
	editor:SetScript("OnTabPressed", Tab)
	editor:SetScript("OnArrowPressed", Arrow)

	sugg = CreateFrame("Frame", "NotePalBoardSuggest", board, "BackdropTemplate")
	sugg:SetFrameStrata("DIALOG")
	if sugg.SetBackdrop then
		sugg:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		sugg:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
	end
	sugg:Hide()

	HookLinks()
	B.Refresh()
end

---------------------------------------------------------------------------
-- Events: places, recipes, reputation, combat
---------------------------------------------------------------------------

-- Price watches read CashPal's latest price once a minute.
local tick = CreateFrame("Frame")
local since = 0
tick:SetScript("OnUpdate", function(_, elapsed)
	since = since + elapsed
	if since < 60 then return end
	since = 0
	if not (ns.db and board) then return end
	for _, item in ipairs(ns.db.items) do
		if item.kind == "price" and not item.done then ns.UpdateTracked(false) return end
	end
end)

local ev = CreateFrame("Frame")
local spotByEvent = {}
for key, spot in pairs(ns.Smart and ns.Smart.SPOTS or {}) do
	spotByEvent[spot.open] = { key, true }
	spotByEvent[spot.close] = { key, false }
end
local ZONE_EVENTS = { ZONE_CHANGED = true, ZONE_CHANGED_INDOORS = true, ZONE_CHANGED_NEW_AREA = true,
	PLAYER_ENTERING_WORLD = true, PLAYER_UPDATE_RESTING = true }
local SKILL_EVENTS = { TRADE_SKILL_SHOW = true, TRADE_SKILL_LIST_UPDATE = true, TRADE_SKILL_UPDATE = true,
	TRADE_SKILL_DATA_SOURCE_CHANGED = true }
local all = { "UPDATE_FACTION", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
for e in pairs(spotByEvent) do all[#all + 1] = e end
for e in pairs(ZONE_EVENTS) do all[#all + 1] = e end
for e in pairs(SKILL_EVENTS) do all[#all + 1] = e end
for _, e in ipairs(all) do pcall(ev.RegisterEvent, ev, e) end

local waiting = {}
local function Soon(key, delay, fn)
	if waiting[key] then return end
	waiting[key] = true
	C_Timer.After(delay, function()
		waiting[key] = nil
		fn()
	end)
end

ev:SetScript("OnEvent", function(_, event)
	if not (ns.db and board) then return end
	local spot = spotByEvent[event]
	if spot then
		ns.Smart.open[spot[1]] = spot[2]
		B.CheckPlaces()
	elseif ZONE_EVENTS[event] then
		Soon("zone", 1.5, function()
			ns.Smart.NotePlaces()
			B.CheckPlaces()
		end)
	elseif SKILL_EVENTS[event] then
		Soon("skill", 1, function()
			if ns.Smart.LearnTradeSkill() > 0 then ns.UpdateTracked(true) end
		end)
	elseif event == "UPDATE_FACTION" or event == "GET_ITEM_INFO_RECEIVED" then
		Soon("update", 1, function() ns.UpdateTracked(true) end)
	elseif event == "PLAYER_REGEN_DISABLED" then
		inCombat = true
		if Cfg().hideInCombat then B.Refresh() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		inCombat = false
		if Cfg().hideInCombat then B.Refresh() end
	end
end)
