-- ResellPal at the game's auction house (a player, 2026-12-15: "integrate our content into
-- the existing interfaces where possible, new tabs").
-- One "ResellPal" tab sits after Buy / Sell / Auctions. Clicking it lays the ResellPal
-- window over the auction house, with ResellPal's own tabs (Flips, Gear deals, ... ) in
-- the tab row and an "Auction House" tab that takes you back. A game tab, the X, Esc or
-- closing the auction house puts things back. Away from the auction house ResellPal is
-- its own window as before.
--
-- 0.12.3: hands off the game's auction house completely. 0.11.x made its tabs from the
-- auction house's own tab template, as children of AuctionHouseFrame: that template adds
-- every button to the auction house's own tab list, which tainted it (tabs stopped
-- working, "ResellPal tried UNKNOWN()"). Now every frame here is ours, made from the plain
-- tab template under our own holder frame. Rules: never write to AuctionHouseFrame or its
-- tables, never call its methods or its widgets' methods (SetDisplayMode, SetText,
-- StartSearch, SetAmount, PanelTemplates_*), never use its templates. Only read it,
-- anchor to it and HookScript it (runs after the game's code, can't taint it).
local _, ns = ...
local U, W = ns.U, ns.Window
local A = {}
ns.AHTab = A

local holder, entry, back, copy
local saved, installed = nil, false
A.docked = false
A.tabs = {}

local function AH() return type(AuctionHouseFrame) == "table" and AuctionHouseFrame or nil end

local function Sound()
	if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
end

-- A tab-looking button of our own (never the auction house's template).
local function TabButton(name, parent, text)
	local ok, b = pcall(CreateFrame, "Button", name, parent, "PanelTabButtonTemplate")
	if not ok or not b then
		b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
		b:SetSize(96, 22)
		b.fallback = true
	end
	b:SetText(text)
	if not b.fallback and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0) end
	return b
end

local function Look(b, picked)
	b.picked = picked
	if b.fallback then
		if picked then b:LockHighlight() else b:UnlockHighlight() end
	elseif picked then
		if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, b) end
	elseif PanelTemplates_DeselectTab then
		pcall(PanelTemplates_DeselectTab, b)
	end
end

local function Tip(b, title, text)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title, 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- The last game tab that's showing (read only).
local function LastGameTab(ah)
	local last
	for _, t in ipairs(type(ah.Tabs) == "table" and ah.Tabs or {}) do
		if not t.IsShown or t:IsShown() then last = t end
	end
	return last
end

-- Our entry tab follows the auction house: shown with it, placed after its tabs.
local function PlaceEntry()
	local ah = AH()
	if not (ah and holder) then return end
	holder:SetShown(ah:IsShown() and true or false)
	if not ah:IsShown() then return end
	if holder.SetFrameStrata and ah.GetFrameStrata then pcall(holder.SetFrameStrata, holder, ah:GetFrameStrata() or "MEDIUM") end
	if holder.SetFrameLevel and ah.GetFrameLevel then pcall(holder.SetFrameLevel, holder, (ah:GetFrameLevel() or 1) + 5) end
	entry:ClearAllPoints()
	local last = LastGameTab(ah)
	if last then entry:SetPoint("LEFT", last, "RIGHT", 0, 0)
	else entry:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 280, 2) end
	entry:SetShown(not A.docked)
end

-- Put the window back where it was.
local function Release(f)
	A.docked = false
	f:ClearAllPoints()
	if saved and saved.points[1] then
		for _, p in ipairs(saved.points) do f:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
	else
		f:SetPoint("CENTER")
	end
	if saved then
		f:SetSize(saved.w, saved.h)
		if saved.strata and f.SetFrameStrata then pcall(f.SetFrameStrata, f, saved.strata) end
		if saved.level and f.SetFrameLevel then pcall(f.SetFrameLevel, f, saved.level) end
	end
	if back then back:Hide() end
	f:RegisterForDrag("LeftButton")
	saved = nil
	PlaceEntry()
end

-- Leave ResellPal: the window goes, whatever the auction house shows is underneath.
local function Leave()
	if not A.docked then return end
	local f = W.Frame()
	A.leaving = true
	Release(f)
	f:Hide()
	A.leaving = false
end

local function Dock()
	local ah, f = AH(), W.Frame()
	if not A.docked then
		local pts = {}
		for i = 1, (f:GetNumPoints() or 0) do pts[i] = { f:GetPoint(i) } end
		saved = { points = pts, w = f:GetWidth(), h = f:GetHeight(),
			strata = f.GetFrameStrata and f:GetFrameStrata(), level = f.GetFrameLevel and f:GetFrameLevel() }
		A.docked = true
		f:RegisterForDrag() -- stays put on the auction house
	end
	f:ClearAllPoints()
	-- same top and bottom as the auction house: our tab row lands on (and covers) its tab row
	f:SetPoint("TOPLEFT", ah, "TOPLEFT", 0, 0)
	f:SetPoint("BOTTOMLEFT", ah, "BOTTOMLEFT", 0, 0)
	f:SetWidth(math.max(saved and saved.w or 0, ah:GetWidth() or 0))
	if f.SetFrameStrata and ah.GetFrameStrata then pcall(f.SetFrameStrata, f, ah:GetFrameStrata() or "MEDIUM") end
	if f.SetFrameLevel and ah.GetFrameLevel then pcall(f.SetFrameLevel, f, (ah:GetFrameLevel() or 1) + 20) end
	if not back then
		back = TabButton("ResellPalBackTab", f, "Auction House")
		back:SetScript("OnClick", function() U.Guard("going back to the auction house", function() Leave(); Sound() end) end)
		Tip(back, "Auction House", "Back to the game's Buy, Sell and Auctions.")
	end
	local tabs = f.kitTabs or {}
	back:ClearAllPoints()
	if tabs[#tabs] then back:SetPoint("TOPLEFT", tabs[#tabs], "TOPRIGHT", 3, 0)
	else back:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2) end
	back:Show()
	Look(back, false)
	if entry then entry:Hide() end
	if f:IsShown() then W.Rebuild() else f:Show() end
	if f.Raise then f:Raise() end
	if ns.Chart and ns.Chart.Reanchor then ns.Chart.Reanchor(f) end -- a chart left open on Buy comes back under the window
end

function A.Ready() return installed end

-- Show a ResellPal page over the auction house. false when the auction house isn't open.
function A.Open(key)
	local ah = AH()
	if not (installed and ah and ah:IsShown()) then return false end
	if key then W.SetPage(key) end
	Dock()
	return true
end

-- Back to what the auction house shows underneath (we never change it: Buy, normally).
function A.ToBuy() Leave() end

-- The game's search box isn't ours to fill (that tainted it), so: a box with the
-- item's name picked, ready for Ctrl+C, right under the auction house's search bar.
function A.CopyName(name)
	local ah = AH()
	if not (ah and holder and name) then return false end
	if not copy then
		copy = CreateFrame("Frame", "ResellPalCopyName", holder, "BackdropTemplate")
		copy:SetSize(300, 52)
		if copy.SetBackdrop then
			copy:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16,
				insets = { left = 4, right = 4, top = 4, bottom = 4 } })
			if copy.SetBackdropColor then copy:SetBackdropColor(0, 0, 0, 0.92) end
		end
		copy.label = copy:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		copy.label:SetPoint("TOPLEFT", 10, -8)
		copy.label:SetText("Ctrl+C, click the search box, Ctrl+V")
		copy.box = CreateFrame("EditBox", "ResellPalCopyNameBox", copy, "InputBoxTemplate")
		copy.box:SetSize(270, 20)
		copy.box:SetPoint("TOPLEFT", 14, -24)
		copy.box:SetAutoFocus(false)
		copy.box:SetScript("OnEscapePressed", function() copy:Hide() end)
		copy.box:SetScript("OnEnterPressed", function() copy:Hide() end)
		copy.box:SetScript("OnEditFocusLost", function() copy:Hide() end)
		-- typing can't change it: always the name
		copy.box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(copy.name or ""); self:HighlightText() end end)
		copy:SetScript("OnUpdate", function(self, el)
			self.t = (self.t or 0) + el
			if self.t > 30 then self:Hide() end
		end)
		copy:SetScript("OnHide", function(self) self.t = 0 end)
	end
	copy.name = name
	copy:ClearAllPoints()
	local sb = rawget(ah, "SearchBar")
	if type(sb) == "table" and sb.IsShown and sb:IsShown() then copy:SetPoint("TOPLEFT", sb, "BOTTOMLEFT", 0, -2)
	else copy:SetPoint("TOP", ah, "TOP", 0, -60) end
	copy.t = 0
	copy:Show()
	copy.box:SetText(name)
	copy.box:SetFocus()
	copy.box:HighlightText()
	return true
end
A.Copy = function() return copy end

-- Add the ResellPal tab once the game's auction house exists. Safe to call again.
function A.Install()
	if installed then return true end
	local ah = AH()
	if not (ah and type(ah.Tabs) == "table" and ah.Tabs[1]) then return false end
	holder = CreateFrame("Frame", "ResellPalAHHolder", UIParent)
	holder:SetSize(1, 1)
	holder:SetPoint("TOPLEFT", ah, "TOPLEFT")
	entry = TabButton("ResellPalAHTab", holder, "ResellPal")
	entry:SetScript("OnClick", function() U.Guard("the ResellPal tab", function() A.Open(); Sound() end) end)
	Tip(entry, "ResellPal", "Flips, gear deals, price movers, your bags and farming, over the auction house.")
	Look(entry, false)
	A.tabs[1] = entry
	installed = true
	PlaceEntry()

	-- a game tab clicked, or the auction house shown or closed (hooks run after the game's code)
	for _, t in ipairs(ah.Tabs) do
		if t.HookScript then t:HookScript("OnClick", function() U.Guard("leaving ResellPal", Leave) end) end
	end
	ah:HookScript("OnShow", function() U.Guard("the ResellPal tab", PlaceEntry) end)
	ah:HookScript("OnHide", function()
		U.Guard("leaving ResellPal", function()
			Leave()
			if copy then copy:Hide() end
			PlaceEntry()
		end)
	end)

	-- X or Esc on the docked window: back to the auction house underneath
	local f = W.Frame()
	f:HookScript("OnHide", function()
		if not A.docked or A.leaving then return end
		U.Guard("leaving ResellPal", function() Release(f) end)
	end)
	return true
end
