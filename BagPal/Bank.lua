-- Whole bank view (optional, on by default). The game's bank shows one tab
-- (page) at a time. While you're at the bank, BagPal lays a window over it
-- that shows every bank tab at once, one section per tab, with a search box.
--   * left-click picks an item up / puts it down, drag works, right-click
--     moves it to your bags, Shift/Ctrl-click link and try on as usual
--   * quest marks and padlocks show here too, and lock mode works on bank items
--   * "Paged view" hides it until you next open the bank
-- The bank is never open in combat, so these plain buttons are safe here; the
-- game's own bank stays open underneath (just see-through) and closes as usual.
local _, ns = ...
local U = ns.U
local B = {}
ns.Bank = B

local SIZE, GAP, COLS, PAD = 37, 2, 14, 12
local HEAD = 22

local function S() return ns.db.settings end
local function Pickup(bag, slot)
	local f = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
	if f then f(bag, slot) end
end
local function UseFn() return (C_Container and C_Container.UseContainerItem) or UseContainerItem end

---------------------------------------------------------------------------
-- Which containers make up the bank
---------------------------------------------------------------------------

-- { { bag = id, name = "Tab name", icon = tex }, ... } for one bank type.
local function TabsOf(bankType)
	local out = {}
	local fetch = C_Bank and C_Bank.FetchPurchasedBankTabData
	if type(fetch) == "function" and bankType ~= nil then
		local ok, list = pcall(fetch, bankType)
		if ok and type(list) == "table" then
			for i, t in ipairs(list) do
				if type(t) == "table" and t.ID then
					out[#out + 1] = { bag = t.ID, name = (t.name and t.name ~= "") and t.name or ("Tab " .. i), icon = t.icon }
				end
			end
			if #out > 0 then return out end
		end
	end
	return out
end

function B.Sections(kind)
	local E = Enum or {}
	local BT, BI = E.BankType or {}, E.BagIndex or {}
	if kind == "account" then
		return TabsOf(BT.Account)
	end
	local out = TabsOf(BT.Character)
	if #out > 0 then return out end
	-- tabs without C_Bank: the tab bag ids that have slots
	for i = 1, 6 do
		local id = BI["CharacterBankTab_" .. i]
		if id and U.NumSlots(id) > 0 then out[#out + 1] = { bag = id, name = "Tab " .. i } end
	end
	if #out > 0 then return out end
	-- old-style bank: main bank slots plus bank bags
	local main = BI.Bank or BANK_CONTAINER or -1
	if U.NumSlots(main) > 0 then out[#out + 1] = { bag = main, name = "Bank" } end
	local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
	for i = 0, (NUM_BANKBAGSLOTS or 7) - 1 do
		local id = first + i
		if U.NumSlots(id) > 0 then out[#out + 1] = { bag = id, name = "Bank bag " .. (i + 1) } end
	end
	return out
end

---------------------------------------------------------------------------
-- Item buttons
---------------------------------------------------------------------------

local function Modified(link)
	if not link then return false end
	if IsModifiedClick and HandleModifiedItemClick and (IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP")) then
		return HandleModifiedItemClick(link)
	end
	return false
end

local function NewButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(SIZE, SIZE)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b.slotBg = b:CreateTexture(nil, "BACKGROUND")
	b.slotBg:SetAllPoints()
	b.slotBg:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.edge = b:CreateTexture(nil, "OVERLAY")
	b.edge:SetAllPoints()
	b.edge:SetTexture("Interface\\Common\\WhiteIconFrame")
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -3, 3)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b.bagPalBank = true
	b:SetScript("OnClick", function(self, btn)
		if Modified(self.link) then return end
		if btn == "RightButton" and self.link and UseFn() then
			local ok = pcall(UseFn(), self.bag, self.slot)
			if not ok then U.Print("couldn't move that item; drag it to your bags instead.") end
		else
			Pickup(self.bag, self.slot)
		end
	end)
	b:SetScript("OnDragStart", function(self) Pickup(self.bag, self.slot) end)
	b:SetScript("OnReceiveDrag", function(self) Pickup(self.bag, self.slot) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.link then GameTooltip:SetBagItem(self.bag, self.slot) else GameTooltip:Hide() return end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function QualityColor(q)
	if q and q > 1 then
		local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
		if c then return c.r, c.g, c.b end
		if C_Item and C_Item.GetItemQualityColor then
			local r, g, bl = C_Item.GetItemQualityColor(q)
			if r then return r, g, bl end
		end
	end
end

local function FillButton(b, bag, slot, query)
	b.bag, b.slot = bag, slot
	local it = U.SlotInfo(bag, slot)
	b.link = it and it.link
	if it then
		b.icon:SetTexture(it.icon)
		b.icon:Show()
		b.count:SetText((it.count or 1) > 1 and it.count or "")
		if b.icon.SetDesaturated then b.icon:SetDesaturated(it.locked and true or false) end
		local r, g, bl = QualityColor(it.quality)
		if r then b.edge:SetVertexColor(r, g, bl); b.edge:Show() else b.edge:Hide() end
	else
		b.icon:Hide()
		b.count:SetText("")
		b.edge:Hide()
	end
	local match = true
	if query and query ~= "" then
		local name = it and it.link and it.link:match("%[(.-)%]")
		match = name ~= nil and name:lower():find(query, 1, true) ~= nil
	end
	b:SetAlpha(match and 1 or 0.25)
	if ns.Decor and ns.Decor.PaintButton then U.Guard("marking bank items", ns.Decor.PaintButton, b, bag, slot) end
	return it ~= nil
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local win, scroll, content
local buttons, heads = {}, {}
local paged = false       -- "Paged view" clicked: stay hidden until the bank is opened again
local kind = "character"  -- or "account" (warband bank), when the game has one
local closingOurselves = false

local function BankFrameShown()
	return BankFrame and BankFrame:IsShown()
end

local function SeeThrough(on)
	if BankFrame and BankFrame.SetAlpha then BankFrame:SetAlpha(on and 0 or 1) end
end

local function Head(i)
	local h = heads[i]
	if h then return h end
	h = CreateFrame("Frame", nil, content)
	h:SetSize(COLS * (SIZE + GAP), HEAD)
	h.icon = h:CreateTexture(nil, "ARTWORK")
	h.icon:SetSize(16, 16)
	h.icon:SetPoint("LEFT", 0, 0)
	h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	h.text:SetPoint("LEFT", h.icon, "RIGHT", 4, 0)
	h.free = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	h.free:SetPoint("RIGHT", -2, 0)
	heads[i] = h
	return h
end

function B.Layout()
	if not (win and win:IsShown()) then return end
	local query = win.search and win.search:GetText() or ""
	query = query:lower()
	local secs = B.Sections(kind)
	local y, n = 0, 0
	for i, sec in ipairs(secs) do
		local h = Head(i)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
		h.icon:SetTexture(sec.icon or "Interface\\Icons\\INV_Misc_Bag_08")
		h.text:SetText(sec.name)
		h:Show()
		y = y + HEAD
		local slots = U.NumSlots(sec.bag)
		local used = 0
		for s = 1, slots do
			n = n + 1
			local b = buttons[n] or NewButton(content)
			buttons[n] = b
			local col, row = (s - 1) % COLS, math.floor((s - 1) / COLS)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", content, "TOPLEFT", col * (SIZE + GAP), -(y + row * (SIZE + GAP)))
			b:Show()
			if FillButton(b, sec.bag, s, query) then used = used + 1 end
		end
		h.free:SetText(("%d/%d free"):format(slots - used, slots))
		y = y + math.ceil(slots / COLS) * (SIZE + GAP) + 6
	end
	for i = #secs + 1, #heads do heads[i]:Hide() end
	for i = n + 1, #buttons do buttons[i]:Hide() end
	if #secs == 0 then
		win.empty:Show()
		y = 40
	else
		win.empty:Hide()
	end
	content:SetSize(COLS * (SIZE + GAP), math.max(y, 1))
	-- grow to fit, up to most of the screen; scroll past that
	local maxH = ((UIParent and UIParent.GetHeight and UIParent:GetHeight()) or 768) * 0.8
	local h = math.min(y + 92, maxH)
	if BankFrame and BankFrame.GetHeight then h = math.max(h, BankFrame:GetHeight() or 0) end
	win:SetHeight(h)
end

local function Build()
	if win then return end
	win = ns.Kit.Window({ name = "BagPalBankFrame", title = "Bank: every tab", width = COLS * (SIZE + GAP) + PAD * 2 + 20, height = 400,
		tabs = (#B.Sections("account") > 0) and { { "character", "Bank" }, { "account", "Warband bank" } } or nil,
		onTab = function(k) kind = k; win:SelectTab(k); B.Layout() end })
	-- this window only lives with the bank: Esc closes the bank, which closes us
	if UISpecialFrames then
		for i = #UISpecialFrames, 1, -1 do if UISpecialFrames[i] == "BagPalBankFrame" then table.remove(UISpecialFrames, i) end end
	end
	if win.SelectTab then win:SelectTab(kind) end
	local okS, sb = pcall(CreateFrame, "EditBox", "BagPalBankSearch", win, "SearchBoxTemplate")
	if not okS or not sb then
		sb = CreateFrame("EditBox", "BagPalBankSearch", win, "InputBoxTemplate")
	end
	sb:SetSize(160, 20)
	sb:SetAutoFocus(false)
	sb:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + 8, -30)
	sb:HookScript("OnTextChanged", function() B.Layout() end)
	win.search = sb

	local pagedBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	pagedBtn:SetSize(96, 20)
	pagedBtn:SetText("Paged view")
	pagedBtn:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -30)
	pagedBtn:SetScript("OnClick", function() paged = true; B.Update() end)
	pagedBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Paged view", 1, 1, 1)
		GameTooltip:AddLine("Show the game's own bank (one tab at a time, with its tab settings and buying tabs). The whole-bank view comes back next time you open the bank.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	pagedBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local okF, sf = pcall(CreateFrame, "ScrollFrame", "BagPalBankScroll", win, "UIPanelScrollFrameTemplate")
	if not okF or not sf then sf = CreateFrame("ScrollFrame", "BagPalBankScroll", win) end
	sf:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -58)
	sf:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD - 20, PAD)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, d)
		local max = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
		local v = math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * (SIZE + GAP) * 2))
		self:SetVerticalScroll(v)
	end)
	content = CreateFrame("Frame", nil, sf)
	content:SetSize(COLS * (SIZE + GAP), 1)
	sf:SetScrollChild(content)
	scroll = sf

	win.empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	win.empty:SetPoint("TOP", win, "TOP", 0, -80)
	win.empty:SetText("No bank tabs here yet.")

	win:SetScript("OnHide", function()
		SeeThrough(false)
		-- closed with our X: close the bank too, like the game's X does
		if not closingOurselves and not paged and BankFrameShown() then
			if C_Bank and C_Bank.CloseBankFrame then pcall(C_Bank.CloseBankFrame)
			elseif CloseBankFrame then pcall(CloseBankFrame) end
		end
	end)
	win:Hide()
end

-- Show or hide the window to match the bank and the setting.
function B.Update()
	local want = S().wholeBank and not paged and BankFrameShown()
	if InCombatLockdown and InCombatLockdown() then want = false end
	if want then
		Build()
		win:ClearAllPoints()
		win:SetPoint("TOPLEFT", BankFrame, "TOPLEFT", 0, 0)
		-- cover the whole (see-through) game bank so none of it catches clicks
		local w = COLS * (SIZE + GAP) + PAD * 2 + 20
		if BankFrame.GetWidth then w = math.max(w, BankFrame:GetWidth() or 0) end
		win:SetWidth(w)
		SeeThrough(true)
		win:Show()
		B.Layout()
	else
		if win and win:IsShown() then
			closingOurselves = true
			win:Hide()
			closingOurselves = false
		end
		SeeThrough(false)
	end
end

local pending = false
local function Schedule()
	if pending then return end
	pending = true
	C_Timer.After(0.05, function()
		pending = false
		U.Guard("showing the whole bank", B.Layout)
	end)
end
B.Schedule = Schedule

function B.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED",
		"PLAYERBANKSLOTS_CHANGED", "BANK_TABS_CHANGED", "BANK_TAB_SETTINGS_UPDATED", "PLAYER_REGEN_DISABLED" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, e)
		if e == "BANKFRAME_OPENED" then
			paged = false
			-- the game shows its bank frame right after this event
			C_Timer.After(0, function() U.Guard("showing the whole bank", B.Update) end)
		elseif e == "BANKFRAME_CLOSED" or e == "PLAYER_REGEN_DISABLED" then
			U.Guard("showing the whole bank", B.Update)
		elseif win and win:IsShown() then
			Schedule()
		end
	end)
	if BankFrame and BankFrame.HookScript then
		BankFrame:HookScript("OnShow", function() C_Timer.After(0, function() U.Guard("showing the whole bank", B.Update) end) end)
		BankFrame:HookScript("OnHide", function() U.Guard("showing the whole bank", B.Update) end)
	end
end
