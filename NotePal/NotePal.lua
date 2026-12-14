-- NotePal: a small window with three tabs and a quick timer.
--   Notes     - free text for notes to yourself
--   List      - a checklist you tick off, like Reminders
--   Tips      - what to do at your level: training, class quests, dungeons
-- Notes and the list are saved account-wide (NotePalDB), so every character
-- sees them. Open it with the minimap button (right-click: settings) or
-- Esc > Options > AddOns > NotePal. /notes still works too.

local ADDON, ns = ...
local ICON = "Interface\\Icons\\INV_Misc_Note_01"
-- Default spot: next to the DeckForge and FishPal icons on the upper right.
local DEFAULT_ANGLE = 52
local ROW_GAP = 2

local db
local frame, editBox, button, titleText
local panels, tabs = {}, {}
local RefreshList, RefreshTips

local function Print(msg)
	print("|cffffd200NotePal:|r " .. msg)
end

local function Alert(msg)
	Print(msg)
	if RaidNotice_AddMessage and RaidWarningFrame then
		RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.82, b = 0 })
	end
	if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
		PlaySound(SOUNDKIT.RAID_WARNING)
	end
end

local function Button(parent, text, width)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	return b
end

-- A scroll frame whose child grows with its content.
local function ScrollArea(parent, name)
	local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(1, 1)
	scroll:SetScrollChild(child)
	scroll.child = child
	return scroll
end

local function ChildWidth(scroll)
	local w = scroll:GetWidth()
	return (w and w > 10) and w or 280
end

---------------------------------------------------------------------------
-- Checklist
--
-- An entry is { text, done } and may also track something live:
--   kind = "quest", id = questID, owner = character name
--   kind = "item",  id = itemID,  need = how many you want
-- Tracked entries tick themselves when the quest is turned in or you have
-- enough of the item, and show their progress underneath.
---------------------------------------------------------------------------

local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local MAX_LINES_IN_TOOLTIP = 6

local function Me()
	return UnitName("player") or "?"
end

local function FindTracked(kind, id)
	for _, item in ipairs(db.items) do
		if item.kind == kind and item.id == id then return item end
	end
end

local UpdateTracked

local function AddItem(text, quiet)
	text = strtrim(text or "")
	if text == "" then return end
	for _, item in ipairs(db.items) do
		if item.text == text and not item.done then return end -- already there
	end
	local item = { text = text }
	ns.Smart.Apply(item)
	table.insert(db.items, item)
	if not quiet then Print("added to your list: " .. text) end
	UpdateTracked(true)
end

local function TrackQuest(q)
	if FindTracked("quest", q.id) then return end
	table.insert(db.items, { text = q.title or ("Quest " .. q.id), kind = "quest", id = q.id, owner = Me() })
	Print("tracking quest: " .. (q.title or q.id))
	UpdateTracked(true)
end

local function TrackItem(id, need, name)
	local existing = FindTracked("item", id)
	if existing then
		existing.need = need
	else
		name = ns.Track.ItemName(id) or name or ("Item " .. id)
		table.insert(db.items, { text = name, kind = "item", id = id, need = need })
		Print(("tracking %s: %d"):format(name, need))
	end
	UpdateTracked(true)
end

-- Works out each tracked entry's progress (entry.status) and ticks or
-- unticks it. Says so when something gets done. quiet: no "Done!" alerts.
UpdateTracked = function(quiet)
	if not db then return end
	local quests = ns.Track.Quests()
	for _, item in ipairs(db.items) do
		local met, lines
		if item.kind == "quest" then
			if item.owner and item.owner ~= Me() then
				lines = { { text = item.owner .. "'s quest", grey = true } }
			else
				local st = ns.Track.QuestStatus(item.id, quests)
				lines = {}
				if st.state == "turnedin" or item.turnedIn then
					met = true
					lines[1] = { text = "Turned in", good = true }
				elseif st.state == "missing" then
					lines[1] = { text = "Not in your quest log yet", grey = true }
				else
					local ready = st.state == "ready"
					if ready then lines[1] = { text = "Ready to turn in", good = true } end
					if ready and not item.ready and not quiet then Alert("Ready to turn in: " .. item.text) end
					item.ready = ready or nil
					for _, l in ipairs(st.lines) do
						lines[#lines + 1] = { text = l.text, good = l.finished }
					end
				end
			end
		elseif item.kind == "item" then
			if item.text:match("^Item %d+$") then -- name wasn't loaded when it was added
				item.text = ns.Track.ItemName(item.id) or item.text
			end
			local have = ns.Track.ItemCount(item.id)
			local need = item.need or 1
			met = have >= need
			lines = { { text = ("%d / %d in your bags"):format(have, need), good = met } }
			item.prog = { have, need }
		elseif ns.Smart.Handles(item.kind) then
			met, lines = ns.Smart.Status(item)
		end
		item.status = lines
		if item.kind and met ~= nil then
			met = met and true or false
			if met ~= (item.met or false) then
				item.done = met or nil
				if met and not quiet then Alert("Done: " .. item.text) end
			end
			item.met = met
		end
	end
	if RefreshList then RefreshList() end
end

-- A popup next to the window listing your quests or your bag items to track.
local picker
local function BuildPicker()
	local pk = CreateFrame("Frame", "NotePalPicker", frame, "BackdropTemplate")
	pk:SetSize(260, 320)
	pk:SetPoint("TOPLEFT", frame, "TOPRIGHT", 4, 0)
	pk:SetBackdrop(frame:GetBackdrop())
	pk:SetBackdropColor(0, 0, 0, 0.95)
	pk:EnableMouse(true)
	pk:Hide()

	pk.title = pk:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	pk.title:SetPoint("TOPLEFT", 12, -10)
	local close = CreateFrame("Button", nil, pk, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)

	pk.hint = pk:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	pk.hint:SetPoint("TOPLEFT", 12, -28)
	pk.hint:SetPoint("RIGHT", -12, 0)
	pk.hint:SetJustifyH("LEFT")

	-- How many of an item you want: clickable, no typing needed.
	pk.need = 1
	local amount = CreateFrame("Frame", nil, pk)
	amount:SetSize(230, 24)
	amount:SetPoint("BOTTOMLEFT", 10, 10)
	local label = amount:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", 2, 0)
	label:SetText("How many:")
	local num = amount:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	num:SetPoint("LEFT", label, "RIGHT", 8, 0)
	num:SetWidth(36)
	local function SetNeed(n)
		pk.need = math.max(1, math.min(9999, n))
		num:SetText(pk.need)
	end
	local prev = num
	for _, step in ipairs({ -10, -1, 1, 10 }) do
		local b = Button(amount, (step > 0 and "+" or "") .. step, 34)
		b:SetPoint("LEFT", prev, "RIGHT", 2, 0)
		b:SetScript("OnClick", function() SetNeed(pk.need + step) end)
		prev = b
	end
	SetNeed(1)
	pk.amount = amount

	local scroll = ScrollArea(pk, "NotePalPickerScroll")
	pk.scroll = scroll

	local rows = {}
	local function Row(i)
		if rows[i] then return rows[i] end
		local r = CreateFrame("Button", nil, scroll.child)
		r:SetHeight(22)
		r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(18, 18)
		r.icon:SetPoint("LEFT", 2, 0)
		r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.right:SetPoint("RIGHT", -4, 0)
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
		r.text:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
		r.text:SetJustifyH("LEFT")
		r.text:SetWordWrap(false)
		r:SetScript("OnClick", function(self)
			if pk.mode == "quest" then TrackQuest(self.entry) else TrackItem(self.entry.id, pk.need) end
			pk:Fill()
		end)
		rows[i] = r
		return r
	end

	function pk:Fill()
		local list = self.mode == "quest" and ns.Track.Quests() or ns.Track.Bags()
		local width = ChildWidth(scroll)
		scroll.child:SetWidth(width)
		for i, e in ipairs(list) do
			local r = Row(i)
			r.entry = e
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -(i - 1) * 22)
			r:SetWidth(width)
			local tracked = FindTracked(self.mode, e.id)
			if self.mode == "quest" then
				r.icon:SetTexture(QUEST_ICON)
				r.text:SetText(e.title or ("Quest " .. e.id))
				r.right:SetText(tracked and "|cff40ff40tracked|r" or (e.level and ("[" .. e.level .. "]") or ""))
			else
				r.icon:SetTexture(e.icon)
				r.text:SetText(e.name)
				r.right:SetText(tracked and ("|cff40ff40want " .. (tracked.need or 1) .. "|r") or ("x" .. e.count))
			end
			r.text:SetTextColor(tracked and 0.6 or 1, tracked and 0.6 or 1, tracked and 0.6 or 1)
			r:Show()
		end
		for i = #list + 1, #rows do rows[i]:Hide() end
		scroll.child:SetHeight(math.max(#list * 22, 1))
		self.empty:SetShown(#list == 0)
	end

	pk.empty = pk:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	pk.empty:SetPoint("TOP", 0, -90)

	function pk:Open(mode)
		self.mode = mode
		scroll:ClearAllPoints()
		scroll:SetPoint("TOPLEFT", 10, -46)
		if mode == "quest" then
			self.title:SetText("Track a quest")
			self.hint:SetText("Click a quest to add it to your list.")
			self.empty:SetText("Your quest log is empty.")
			self.amount:Hide()
			scroll:SetPoint("BOTTOMRIGHT", -30, 10)
		else
			self.title:SetText("Track an item")
			self.hint:SetText("Set how many below, then click an item.")
			self.empty:SetText("Your bags are empty.")
			self.amount:Show()
			scroll:SetPoint("BOTTOMRIGHT", -30, 40)
		end
		self:Show()
		self:Fill()
	end
	picker = pk
end

local function OpenPicker(mode)
	if not picker then BuildPicker() end
	if picker:IsShown() and picker.mode == mode then picker:Hide() else picker:Open(mode) end
end

-- Dropping an item from your bags onto a button tracks it.
local function DropItem()
	local kind, id = GetCursorInfo()
	if kind == "item" and id then
		ClearCursor()
		local need = math.max(1, ns.Track.ItemCount(id))
		TrackItem(id, need)
		if picker and picker:IsShown() then picker:Fill() end
		return true
	end
end

-- The list's text box doubles as a search. Typing shows matching quests
-- and items underneath; click a quest to track it, or click an item, set
-- how many, and press Add. Enter on its own adds what you typed as a note.
-- Shift-clicking an item in your bags while the box is active picks it too.
local SEARCH_ROW = 20
local QTY_BAR = 52

local function BuildSearch(p, input, addButton)
	local dd = CreateFrame("Frame", "NotePalSearchResults", p, "BackdropTemplate")
	dd:SetPoint("TOPLEFT", input, "BOTTOMLEFT", -6, -2)
	dd:SetPoint("RIGHT", p, "RIGHT", 0, 0)
	dd:SetFrameLevel(p:GetFrameLevel() + 30)
	dd:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	dd:SetBackdropColor(0.05, 0.05, 0.05, 0.97)
	dd:EnableMouse(true)
	dd:Hide()

	local selected -- the item result waiting for a quantity
	local results = {}

	-- Quantity bar for a picked item.
	local qty = CreateFrame("Frame", nil, dd)
	qty:SetPoint("BOTTOMLEFT", 6, 6)
	qty:SetPoint("BOTTOMRIGHT", -6, 6)
	qty:SetHeight(QTY_BAR - 8)
	qty.icon = qty:CreateTexture(nil, "ARTWORK")
	qty.icon:SetSize(16, 16)
	qty.icon:SetPoint("TOPLEFT", 0, 0)
	qty.name = qty:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	qty.name:SetPoint("LEFT", qty.icon, "RIGHT", 4, 0)
	qty.name:SetPoint("RIGHT", 0, 0)
	qty.name:SetJustifyH("LEFT")
	qty.name:SetWordWrap(false)
	local box = CreateFrame("EditBox", "NotePalSearchQty", qty, "InputBoxTemplate")
	box:SetAutoFocus(false)
	box:SetNumeric(true)
	box:SetMaxLetters(4)
	box:SetSize(40, 20)
	box:SetJustifyH("CENTER")
	local function Need() return math.max(1, tonumber(box:GetText()) or 1) end
	local function SetNeed(n) box:SetText(tostring(math.max(1, math.min(9999, n)))) end
	local prev
	for i, step in ipairs({ -10, -1, 1, 10 }) do
		local b = Button(qty, (step > 0 and "+" or "") .. step, 30)
		if i == 1 then
			b:SetPoint("BOTTOMLEFT", 0, 0)
		elseif i == 3 then
			box:SetPoint("LEFT", prev, "RIGHT", 8, 0)
			b:SetPoint("LEFT", box, "RIGHT", 2, 0)
		else
			b:SetPoint("LEFT", prev, "RIGHT", 2, 0)
		end
		b:SetScript("OnClick", function() SetNeed(Need() + step) end)
		prev = b
	end
	local track = Button(qty, "Track", 56)
	track:SetPoint("BOTTOMRIGHT", 0, 0)
	qty:Hide()

	local rows = {}
	local Fill

	local function Close()
		selected = nil
		input:SetText("")
		input:ClearFocus()
		dd:Hide()
	end

	local function Pick(r)
		if r.kind == "note" then
			AddItem(r.name, true)
			Close()
		elseif r.kind == "quest" then
			TrackQuest({ id = r.id, title = r.name })
			Close()
		else
			selected = r
			qty.icon:SetTexture(r.icon)
			qty.name:SetText(r.name .. "  |cffaaaaaa(" .. r.note .. ")|r")
			local have = ns.Track.ItemCount(r.id)
			local tracked = FindTracked("item", r.id)
			SetNeed(tracked and tracked.need or math.max(1, have))
			Fill()
		end
	end

	local function TrackSelected()
		if not selected then return end
		TrackItem(selected.id, Need(), selected.name)
		Close()
	end
	track:SetScript("OnClick", TrackSelected)
	box:SetScript("OnEnterPressed", TrackSelected)
	box:SetScript("OnEscapePressed", Close)

	local function Row(i)
		if rows[i] then return rows[i] end
		local r = CreateFrame("Button", nil, dd)
		r:SetHeight(SEARCH_ROW)
		r:SetPoint("TOPLEFT", 6, -6 - (i - 1) * SEARCH_ROW)
		r:SetPoint("RIGHT", dd, "RIGHT", -6, 0)
		r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(16, 16)
		r.icon:SetPoint("LEFT", 2, 0)
		r.note = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.note:SetPoint("RIGHT", -2, 0)
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
		r.text:SetPoint("RIGHT", r.note, "LEFT", -4, 0)
		r.text:SetJustifyH("LEFT")
		r.text:SetWordWrap(false)
		r:SetScript("OnClick", function(self) Pick(self.result) end)
		rows[i] = r
		return r
	end

	Fill = function()
		local n = #results
		for i, res in ipairs(results) do
			local r = Row(i)
			r.result = res
			if res.kind == "note" then
				r.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
				r.text:SetText("Add as a note: " .. res.name)
				r.note:SetText("")
			else
				r.icon:SetTexture(res.kind == "quest" and QUEST_ICON or res.icon)
				local tracked = FindTracked(res.kind, res.id)
				r.text:SetText(res.name)
				r.note:SetText(tracked and "|cff40ff40on your list|r" or (res.note or ""))
			end
			local isSel = selected and res.kind == "item" and res.id == selected.id
			if isSel then r:LockHighlight() else r:UnlockHighlight() end
			r:Show()
		end
		for i = n + 1, #rows do rows[i]:Hide() end
		qty:SetShown(selected ~= nil)
		dd:SetHeight(12 + n * SEARCH_ROW + (selected and QTY_BAR or 0))
		dd:SetShown(n > 0)
	end

	local function Search(text)
		selected = nil
		results = {}
		text = strtrim(text or "")
		if text == "" then dd:Hide() return end
		results[1] = { kind = "note", name = text }
		for _, r in ipairs(ns.Track.Search(text)) do results[#results + 1] = r end
		Fill()
	end

	input:SetScript("OnTextChanged", function(self, userInput)
		if userInput then Search(self:GetText()) end
	end)
	input:SetScript("OnEnterPressed", function(self)
		if selected then TrackSelected() return end
		local text = strtrim(self:GetText())
		if text ~= "" then AddItem(text, true) end
		Close()
	end)
	input:SetScript("OnEscapePressed", Close)
	addButton:SetScript("OnClick", function()
		if selected then TrackSelected() return end
		local text = strtrim(input:GetText())
		if text ~= "" then AddItem(text, true) end
		Close()
	end)

	-- Shift-click an item (bags, chat, loot) while typing in the box.
	if hooksecurefunc and ChatEdit_InsertLink then
		hooksecurefunc("ChatEdit_InsertLink", function(link)
			if not input:HasFocus() then return end
			local r = ns.Track.FromLink(link)
			if not r then return end
			input:SetText(r.name)
			results = { r }
			Pick(r)
		end)
	end
end

local function BuildListPanel(p)
	local input = CreateFrame("EditBox", "NotePalListInput", p, "InputBoxTemplate")
	input:SetAutoFocus(false)
	input:SetHeight(22)
	input:SetPoint("TOPLEFT", 6, 0)
	input:SetPoint("TOPRIGHT", -54, 0)
	local add = Button(p, "Add", 48)
	add:SetPoint("TOPRIGHT", 0, 0)
	BuildSearch(p, input, add)

	local trackQuest = Button(p, "Track quest", 92)
	trackQuest:SetPoint("TOPLEFT", 0, -26)
	trackQuest:SetScript("OnClick", function() OpenPicker("quest") end)
	local trackItem = Button(p, "Track item", 92)
	trackItem:SetPoint("LEFT", trackQuest, "RIGHT", 4, 0)
	trackItem:SetScript("OnClick", function() if not DropItem() then OpenPicker("item") end end)
	trackItem:SetScript("OnReceiveDrag", DropItem)
	local clear = Button(p, "Clear ticked", 92)
	clear:SetPoint("TOPRIGHT", 0, -26)
	clear:SetScript("OnClick", function()
		for i = #db.items, 1, -1 do
			if db.items[i].done then table.remove(db.items, i) end
		end
		RefreshList()
		if picker and picker:IsShown() then picker:Fill() end
	end)

	local empty = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	empty:SetPoint("TOP", 0, -70)
	empty:SetWidth(260)
	empty:SetText("Nothing here yet. Search above for a quest or an item, or type a note and press Enter.")

	local scroll = ScrollArea(p, "NotePalListScroll")
	scroll:SetPoint("TOPLEFT", 0, -52)
	scroll:SetPoint("BOTTOMRIGHT", -22, 0)

	local rows = {}
	local function Row(i)
		if rows[i] then return rows[i] end
		local r = CreateFrame("Frame", nil, scroll.child)
		r.check = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
		r.check:SetSize(22, 22)
		r.check:SetPoint("TOPLEFT", 0, 0)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(16, 16)
		r.icon:SetPoint("TOPLEFT", 25, -3)
		r.del = CreateFrame("Button", nil, r, "UIPanelCloseButton")
		r.del:SetSize(20, 20)
		r.del:SetPoint("TOPRIGHT", 0, 0)
		r.plus = Button(r, "+", 20)
		r.plus:SetPoint("RIGHT", r.del, "LEFT", 0, 0)
		r.minus = Button(r, "-", 20)
		r.minus:SetPoint("RIGHT", r.plus, "LEFT", 0, 0)
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.text:SetJustifyH("LEFT")
		r.text:SetJustifyV("TOP")
		r.text:SetWordWrap(true)
		r.check:SetScript("OnClick", function(self)
			local item = db.items[r.index]
			if item then item.done = self:GetChecked() and true or nil end
			RefreshList()
		end)
		r.del:SetScript("OnClick", function()
			table.remove(db.items, r.index)
			RefreshList()
			if picker and picker:IsShown() then picker:Fill() end
		end)
		local function Step(d)
			local item = db.items[r.index]
			if item and item.kind == "item" then
				item.need = math.max(1, (item.need or 1) + d)
				UpdateTracked(true)
			end
		end
		r.plus:SetScript("OnClick", function() Step(1) end)
		r.minus:SetScript("OnClick", function() Step(-1) end)
		rows[i] = r
		return r
	end

	RefreshList = function()
		if ns.Board then ns.Board.Refresh() end
		if not p:IsVisible() then return end
		local width = ChildWidth(scroll)
		scroll.child:SetWidth(width)
		local y = 0
		for i, item in ipairs(db.items) do
			local r = Row(i)
			r.index = i
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetWidth(width)

			local hasIcon = item.kind ~= nil
			r.icon:SetShown(hasIcon)
			if item.kind == "quest" then
				r.icon:SetTexture(QUEST_ICON)
			elseif item.kind == "item" then
				r.icon:SetTexture(ns.Track.ItemIcon(item.id))
			end
			local isItem = item.kind == "item"
			r.plus:SetShown(isItem)
			r.minus:SetShown(isItem)

			local text = item.text
			for _, l in ipairs(item.status or {}) do
				local color = l.good and "40ff40" or (l.grey and "888888" or "cccccc")
				text = text .. "\n|cff" .. color .. "  " .. l.text .. "|r"
			end
			r.text:ClearAllPoints()
			r.text:SetPoint("TOPLEFT", hasIcon and 45 or 26, -4)
			r.text:SetWidth(width - (hasIcon and 45 or 26) - (isItem and 64 or 24))
			r.text:SetText(text)
			if item.done then
				r.text:SetTextColor(0.5, 0.5, 0.5)
			else
				r.text:SetTextColor(1, 1, 1)
			end
			r.check:SetChecked(item.done and true or false)
			local h = math.max(22, r.text:GetStringHeight() + 8)
			r:SetHeight(h)
			r:Show()
			y = y + h + ROW_GAP
		end
		for i = #db.items + 1, #rows do rows[i]:Hide() end
		scroll.child:SetHeight(math.max(y, 1))
		empty:SetShown(#db.items == 0)
	end
	scroll:SetScript("OnSizeChanged", function() RefreshList() end)
	p:SetScript("OnShow", function() UpdateTracked(true) end)
	p:SetScript("OnHide", function()
		if picker then picker:Hide() end
		NotePalSearchResults:Hide()
	end)
	p:EnableMouse(true)
	p:SetScript("OnReceiveDrag", DropItem)
end

-- Quest and bag changes come in bursts; refresh once they settle.
local pending = false
local function QueueUpdate()
	if pending or not db then return end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		UpdateTracked(false)
		if picker and picker:IsShown() then picker:Fill() end
	end)
end

local function OnQuestTurnedIn(id)
	for _, item in ipairs(db.items) do
		if item.kind == "quest" and item.id == id and (not item.owner or item.owner == Me()) then
			item.turnedIn = true
		end
	end
	QueueUpdate()
end

-- Open tracked entries for the minimap tooltip.
local function TooltipLines()
	local out = {}
	for _, item in ipairs(db.items) do
		if item.kind and not item.done and #out < MAX_LINES_IN_TOOLTIP then
			local first = item.status and item.status[1]
			out[#out + 1] = item.text .. (first and ("  |cffaaaaaa" .. first.text .. "|r") or "")
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Tips for your level
---------------------------------------------------------------------------

local function Faction()
	return UnitFactionGroup and UnitFactionGroup("player")
end

local function Fits(entry, faction)
	return not entry.faction or entry.faction == faction
end

local function SpellsAt(class, level)
	local t = ns.Data.trainer[class]
	return t and t[level]
end

-- The lines the Tips tab shows. Each is { text, kind } where kind is
-- "head" for a heading, "item" for something you can add to the list.
local function BuildTips(level)
	local _, class = UnitClass("player")
	local className = UnitClass("player") or "?"
	local faction = Faction()
	local out = {}
	local function Head(t) out[#out + 1] = { text = t, kind = "head" } end
	local function Item(t, add) out[#out + 1] = { text = t, kind = "item", add = add } end

	Head(("Level %d %s"):format(level, className))

	-- Another Pal (WarlockPal...) can own a class's tips; then it supplies them.
	local function FromProviders(onlyClass)
		for _, prov in ipairs(ns.TipProviders or {}) do
			if (onlyClass and prov.class == class) or (not onlyClass and not prov.class) then
				local ok, lines = pcall(prov.fn, level)
				if ok and type(lines) == "table" then
					for _, l in ipairs(lines) do
						if l.head then Head(l.text) else Item(l.text, l.add) end
					end
				end
			end
		end
	end
	local owner = ns.ClassProvider and ns.ClassProvider(class)
	if owner then
		FromProviders(true)
	else

	-- Training
	local nextTrain = (level % 2 == 0) and level or level + 1
	if level >= 60 then nextTrain = 60 end
	local now = SpellsAt(class, level)
	if now then
		Item("Train now: " .. table.concat(now, ", "), ("Train level %d spells"):format(level))
	elseif level % 2 == 0 and level > 1 then
		Item("Even level: visit your class trainer for new spells.", ("Train level %d spells"):format(level))
	end
	if nextTrain ~= level then
		local soon = SpellsAt(class, nextTrain)
		if soon then
			Item(("At %d: %s"):format(nextTrain, table.concat(soon, ", ")))
		else
			Item(("Next training at level %d."):format(nextTrain))
		end
	end

	-- Class quests: the ones you're ready for or nearly ready for.
	local cq = ns.Data.classQuests[class]
	if cq then
		local any
		for _, q in ipairs(cq) do
			if Fits(q, faction) and q.level <= level + 4 and q.level >= level - 6 then
				if not any then Head("Class quests"); any = true end
				local tag = q.level <= level and "|cff40ff40Ready|r " or ("|cffaaaaaaAt %d|r "):format(q.level)
				Item(tag .. q.text, q.text)
			end
		end
	end
	end -- not owned by another Pal
	FromProviders(false)

	-- Quests and dungeons around your level.
	local any
	for _, q in ipairs(ns.Data.quests) do
		if Fits(q, faction) and q.level <= level + 3 and q.level >= level - 6 then
			if not any then Head("Quests and dungeons"); any = true end
			Item(q.text, q.text)
		end
	end
	return out
end

local function BuildTipsPanel(p)
	local scroll = ScrollArea(p, "NotePalTipsScroll")
	scroll:SetPoint("TOPLEFT", 0, 0)
	scroll:SetPoint("BOTTOMRIGHT", -22, 0)

	local rows = {}
	local function Row(i)
		if rows[i] then return rows[i] end
		local r = CreateFrame("Frame", nil, scroll.child)
		r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.text:SetJustifyH("LEFT")
		r.text:SetJustifyV("TOP")
		r.text:SetWordWrap(true)
		r.add = Button(r, "+", 24)
		r.add:SetPoint("TOPRIGHT", 0, 0)
		r.add:SetScript("OnClick", function() AddItem(r.addText) end)
		r.add:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine("Add to your list")
			GameTooltip:Show()
		end)
		r.add:SetScript("OnLeave", function() GameTooltip:Hide() end)
		rows[i] = r
		return r
	end

	RefreshTips = function()
		if not p:IsVisible() then return end
		local width = ChildWidth(scroll)
		scroll.child:SetWidth(width)
		local lines = BuildTips(UnitLevel("player") or 1)
		local y = 0
		for i, line in ipairs(lines) do
			local r = Row(i)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetWidth(width)
			r.text:ClearAllPoints()
			if line.kind == "head" then
				r.text:SetFontObject(GameFontNormal)
				r.text:SetPoint("TOPLEFT", 0, -6)
				r.text:SetWidth(width)
				r.add:Hide()
			else
				r.text:SetFontObject(GameFontHighlight)
				r.text:SetPoint("TOPLEFT", 8, -4)
				r.text:SetWidth(width - 40)
				r.addText = line.add
				r.add:SetShown(line.add ~= nil)
			end
			r.text:SetText(line.text)
			local h = math.max(line.kind == "head" and 24 or 22, r.text:GetStringHeight() + 8)
			r:SetHeight(h)
			r:Show()
			y = y + h + ROW_GAP
		end
		for i = #lines + 1, #rows do rows[i]:Hide() end
		scroll.child:SetHeight(math.max(y, 1))
	end
	scroll:SetScript("OnSizeChanged", function() RefreshTips() end)
	p:SetScript("OnShow", function() RefreshTips() end)
end

-- On level-up: a heads-up, and the training goes on your list.
local function OnLevelUp(level)
	local _, class = UnitClass("player")
	if ns.ClassProvider and ns.ClassProvider(class) then -- e.g. WarlockPal adds its own
		if RefreshTips then RefreshTips() end
		return
	end
	local spells = SpellsAt(class, level)
	if spells or level % 2 == 0 then
		local msg = ("Level %d! Time to visit your class trainer."):format(level)
		Alert(msg)
		if spells then Print("New: " .. table.concat(spells, ", ")) end
		AddItem(("Train level %d spells (%s)"):format(level, UnitName("player") or "?"), true)
	end
	local cq = ns.Data.classQuests[class]
	if cq then
		for _, q in ipairs(cq) do
			if q.level == level and Fits(q, Faction()) then
				Print("Class quest: " .. q.text)
				AddItem(q.text, true)
			end
		end
	end
	if RefreshTips then RefreshTips() end
end

---------------------------------------------------------------------------
-- Quick timer
---------------------------------------------------------------------------

local timerEnd, timerLabel, timerStop
local ticker = CreateFrame("Frame")
ticker:Hide()

local function Remaining()
	return timerEnd and math.max(0, timerEnd - GetTime()) or nil
end

local function FormatTime(s)
	s = math.ceil(s)
	return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local function UpdateTimerText()
	local left = Remaining()
	if timerLabel then
		timerLabel:SetText(left and ("|cffffd200" .. FormatTime(left) .. "|r") or "Timer")
		timerStop:SetShown(left ~= nil)
	end
	if frame and frame.SetKitTitle then
		frame:SetKitTitle(left and ("NotePal  |cffffffff" .. FormatTime(left) .. "|r") or "NotePal")
	end
end

local function StopTimer()
	timerEnd = nil
	ticker:Hide()
	UpdateTimerText()
end

local function StartTimer(minutes)
	timerEnd = GetTime() + minutes * 60
	ticker:Show()
	UpdateTimerText()
	Print(("timer set for %d min"):format(minutes))
end

local elapsedSince = 0
ticker:SetScript("OnUpdate", function(_, elapsed)
	elapsedSince = elapsedSince + elapsed
	if elapsedSince < 0.25 then return end
	elapsedSince = 0
	if Remaining() == 0 then
		StopTimer()
		Alert("Timer's up!")
	else
		UpdateTimerText()
	end
end)

local function BuildTimerBar(f)
	timerLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	timerLabel:SetPoint("BOTTOMLEFT", 14, 16)
	timerLabel:SetWidth(48)
	timerLabel:SetJustifyH("LEFT")
	local prev
	for _, m in ipairs({ 1, 5, 10, 15, 30 }) do
		local b = Button(f, m .. "m", 36)
		if prev then
			b:SetPoint("LEFT", prev, "RIGHT", 2, 0)
		else
			b:SetPoint("LEFT", timerLabel, "RIGHT", 2, 0)
		end
		b:SetScript("OnClick", function() StartTimer(m) end)
		prev = b
	end
	timerStop = Button(f, "Stop", 46)
	timerStop:SetPoint("LEFT", prev, "RIGHT", 6, 0)
	timerStop:SetScript("OnClick", StopTimer)
	UpdateTimerText()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function SavePosition()
	local point, _, relPoint, x, y = frame:GetPoint(1)
	db.pos = { point, relPoint, x, y }
end

local function SelectTab(name)
	db.tab = name
	for key, p in pairs(panels) do p:SetShown(key == name) end
	if frame and frame.SelectTab then frame:SelectTab(name) end
end

local function BuildNotesPanel(p)
	local scroll = CreateFrame("ScrollFrame", "NotePalScrollFrame", p, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, 0)
	scroll:SetPoint("BOTTOMRIGHT", -22, 0)

	local eb = CreateFrame("EditBox", "NotePalEditBox", scroll)
	eb:SetMultiLine(true)
	eb:SetAutoFocus(false)
	eb:SetMaxLetters(0)
	eb:SetFontObject(ChatFontNormal)
	eb:SetWidth(280)
	eb:SetText(db.text or "")
	eb:SetCursorPosition(0)
	eb:SetScript("OnEscapePressed", eb.ClearFocus)
	eb:SetScript("OnTextChanged", function(self, userInput)
		if userInput then db.text = self:GetText() end
	end)
	-- Keep the cursor in view while typing.
	eb:SetScript("OnCursorChanged", function(_, _, y, _, h)
		local top = -y
		local s = scroll:GetVerticalScroll()
		local viewH = scroll:GetHeight()
		if top < s then
			scroll:SetVerticalScroll(top)
		elseif top + h > s + viewH then
			scroll:SetVerticalScroll(top + h - viewH)
		end
	end)
	scroll:SetScrollChild(eb)
	scroll:SetScript("OnSizeChanged", function(_, w) eb:SetWidth(w) end)
	-- Clicking the empty part of the box starts typing.
	scroll:EnableMouse(true)
	scroll:SetScript("OnMouseDown", function() eb:SetFocus() end)
	editBox = eb
end

local function CreateWindow()
	local f = ns.Kit.Window({
		name = "NotePalFrame", title = "NotePal",
		width = db.width or 380, height = db.height or 340,
		pos = function() return db end,
		tabs = { { "notes", "Notes" }, { "list", "List" }, { "tips", "Tips" } },
		onTab = function(key) SelectTab(key) end,
	})
	f:SetFrameStrata("DIALOG")
	f:SetResizable(true)
	if f.SetResizeBounds then
		f:SetResizeBounds(330, 220, 900, 900)
	elseif f.SetMinResize then
		f:SetMinResize(330, 220)
	end
	f:Hide()
	frame = f

	for _, key in ipairs({ "notes", "list", "tips" }) do
		local p = CreateFrame("Frame", nil, f)
		p:SetPoint("TOPLEFT", 12, -32)
		p:SetPoint("BOTTOMRIGHT", -12, 40)
		p:Hide()
		panels[key] = p
	end
	BuildNotesPanel(panels.notes)
	BuildListPanel(panels.list)
	BuildTipsPanel(panels.tips)
	BuildTimerBar(f)

	-- Resize grip, bottom right.
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -4, 4)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function()
		f:StopMovingOrSizing()
		db.width, db.height = f:GetWidth(), f:GetHeight()
		SavePosition()
	end)

	f:SetScript("OnHide", function()
		editBox:ClearFocus()
		db.text = editBox:GetText()
	end)
	SelectTab(db.tab or "notes")
end

local function Toggle(tab)
	if not frame then return end
	if tab then
		SelectTab(tab)
		frame:Show()
	elseif frame:IsShown() then
		frame:Hide()
	else
		frame:Show()
	end
end

---------------------------------------------------------------------------
-- Minimap button: click to toggle, drag to move around the edge.
---------------------------------------------------------------------------

local function PlaceButton()
	local a = math.rad(db.minimapAngle or DEFAULT_ANGLE)
	local r = (Minimap:GetWidth() / 2) + 10 -- same ring as the DeckForge icons
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	if not (mx and x and scale) then return end
	db.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	PlaceButton()
end

local function ApplyButtonShown()
	if not button then return end
	button:SetShown(not db.minimapHide)
end

local function CreateMinimapButton()
	if not Minimap then return end
	local b = CreateFrame("Button", "NotePalMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetTexture(ICON)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetPoint("TOPLEFT", 7, -6)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then ns.ToggleMenu(self) else Toggle() end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		local lines = {}
		local left = Remaining()
		if left then lines[#lines + 1] = { "Timer: " .. FormatTime(left), 1, 0.82, 0 } end
		local open = 0
		for _, item in ipairs(db.items) do if not item.done then open = open + 1 end end
		if open > 0 then lines[#lines + 1] = { open .. " on your list", 1, 1, 1 } end
		for _, line in ipairs(TooltipLines()) do lines[#lines + 1] = { "  " .. line, 0.9, 0.9, 0.9 } end
		ns.Kit.ButtonTip(self, "NotePal", "open or close NotePal.", "settings.", lines)
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)

	button = b
	PlaceButton()
	ApplyButtonShown()
end

-- The addon compartment (named in NotePal.toc), if the client has one.
function NotePal_OnAddonCompartmentClick(_, mouse)
	if mouse == "RightButton" then ns.ToggleMenu(nil) else Toggle() end
end

---------------------------------------------------------------------------
-- Settings menu (right-click the minimap button) and Esc > Options page
---------------------------------------------------------------------------

local function ResetWindow()
	db.pos, db.width, db.height = nil, nil, nil
	if frame then
		frame:ClearAllPoints()
		frame:SetPoint("CENTER")
		frame:SetSize(380, 340)
	end
end

local function ToggleButton()
	db.minimapHide = not db.minimapHide
	ApplyButtonShown()
end

local menu = ns.Kit.Menu({ name = "NotePalMenu", title = "NotePal settings", width = 240, items = {
	{ header = "Open" },
	{ "Notes", nil, function() Toggle("notes") end, "Free text for notes to yourself." },
	{ "List", nil, function() Toggle("list") end, "A checklist you tick off. Items can track quests and bag items." },
	{ "Tips for your level", nil, function() Toggle("tips") end, "Training, class quests and dungeons for your level." },
	{ header = "Window" },
	{ "Move window to the middle", nil, ResetWindow, "Puts the NotePal window back in the middle of the screen at its normal size." },
	{ header = "On-screen list" },
	{ "Show list on screen", function() return ns.Kit.OnOff(not db.board.hidden) end, function() db.board.hidden = not db.board.hidden or nil; ns.Board.Refresh() end, "Your list floats on the screen with no window around it. Click a task to change it, type on the bottom line to add one." },
	{ "Lock its position", function() return ns.Kit.OnOff(db.board.locked) end, function() db.board.locked = not db.board.locked or nil end, "Stops the list moving when you drag its title." },
	{ "Hide finished tasks", function() return ns.Kit.OnOff(db.board.hideDone) end, function() db.board.hideDone = not db.board.hideDone or nil; ns.Board.Refresh() end, "Ticked-off tasks disappear from the on-screen list instead of being crossed out." },
	{ "Hide in combat", function() return ns.Kit.OnOff(db.board.hideInCombat) end, function() db.board.hideInCombat = not db.board.hideInCombat or nil; ns.Board.Refresh() end, "Hides the on-screen list while you fight." },
	{ "Game's quest tracker", function()
		local m = ns.Board.TrackerMode()
		return m == "auto" and "hide under list" or (m == "hide" and "|cffff5555hidden|r" or "|cff55ff55shown|r")
	end, function()
		local order = { auto = "hide", hide = "show", show = "auto" }
		db.board.tracker = order[ns.Board.TrackerMode()]
		ns.Board.ApplyTracker()
	end, "The game's own quest tracker. \"hide under list\" hides it only while your NotePal list sits on top of it (NotePal shows your quests too). Click to switch: hide under list, hidden, shown." },
	{ "Vendor has what I need", function() return ns.Kit.OnOff(db.board.merchantAlert ~= false) end, function() db.board.merchantAlert = db.board.merchantAlert == false end, "When you talk to a vendor who sells an item on your list that you still need, NotePal says so, with how many more." },
	{ "Move list back to its spot", nil, function() ns.Board.ResetPosition() end, "Puts the on-screen list back on the left side of the screen and shows it." },
	{ header = "NotePal" },
	{ "Minimap button", function() return ns.Kit.OnOff(not db.minimapHide) end, ToggleButton, ns.Kit.HideTip("NotePal") },
} })
function ns.ToggleMenu(anchor) menu:Toggle(anchor) end

---------------------------------------------------------------------------
-- Slash commands and startup
---------------------------------------------------------------------------

SLASH_NOTEPAL1 = "/notes"
SLASH_NOTEPAL2 = "/notepad"
SLASH_NOTEPAL3 = "/notepal"
SlashCmdList.NOTEPAL = function(msg)
	msg = strtrim(msg or "")
	local cmd, rest = msg:match("^(%S*)%s*(.-)$")
	cmd = strlower(cmd or "")
	if cmd == "minimap" then
		db.minimapHide = not db.minimapHide
		ApplyButtonShown()
		Print("minimap button " .. (db.minimapHide and "hidden" or "shown"))
	elseif cmd == "reset" then
		ResetWindow()
		Print("window moved back to the middle")
	elseif cmd == "timer" then
		local m = tonumber(rest)
		if m and m > 0 then StartTimer(m) else StopTimer() end
	elseif cmd == "add" then
		AddItem(rest)
	elseif cmd == "list" or cmd == "tips" then
		Toggle(cmd)
	elseif cmd == "help" then
		Print("/notes - open or close; /notes list | tips - open a tab; /notes add <text> - add to your list")
		Print("/notes timer <minutes> - start a timer (no number stops it); /notes minimap; /notes reset")
	else
		Toggle()
	end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LEVEL_UP")
loader:RegisterEvent("PLAYER_LOGOUT")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
-- Not every build has every event; registering a missing one is an error.
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_ACCEPTED",
	"UNIT_QUEST_LOG_CHANGED", "BAG_UPDATE_DELAYED", "BAG_UPDATE" }) do
	pcall(loader.RegisterEvent, loader, ev)
end
loader:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		NotePalDB = NotePalDB or {}
		db = NotePalDB
		db.text = db.text or ""
		db.items = db.items or {}
		db.board = db.board or {}
		ns.db = db
		ns.AddItem, ns.UpdateTracked, ns.TrackQuest, ns.Print = AddItem, UpdateTracked, TrackQuest, Print
		CreateWindow()
		ns.Board.Create()
		ns.FlushAPI()
		CreateMinimapButton()
		ns.Kit.OptionsPage({
			name = "NotePal",
			notes = "Notes, a tick-off list that can track quests and items, a quick timer, and tips for your level.",
			isShown = function() return not db.minimapHide end,
			setShown = function(v) db.minimapHide = not v; ApplyButtonShown() end,
			main = { "Open NotePal", function() Toggle() end },
			settings = ns.ToggleMenu,
		})
	elseif event == "PLAYER_LEVEL_UP" and db then
		OnLevelUp(tonumber(arg1) or UnitLevel("player"))
	elseif event == "PLAYER_LOGOUT" and editBox then
		db.text = editBox:GetText()
		for _, item in ipairs(db.items) do item.status, item.prog, item.parts, item.inside = nil, nil, nil, nil end
	elseif not db then
		return
	elseif event == "PLAYER_ENTERING_WORLD" then
		UpdateTracked(true)
		ns.Board.CheckPlaces()
	elseif event == "QUEST_TURNED_IN" then
		OnQuestTurnedIn(tonumber(arg1))
	elseif event == "UNIT_QUEST_LOG_CHANGED" and arg1 ~= "player" then
		return
	else
		QueueUpdate()
	end
end)
