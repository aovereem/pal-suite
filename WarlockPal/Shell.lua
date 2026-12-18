-- The Pal shell: the part every class Pal shares, so they all look and work
-- the same. One settings window with a list of tools down the left (each with
-- an on/off box) and the chosen tool's settings on the right, a draggable
-- minimap button, the minimap addon-compartment entry and an Esc > Options >
-- AddOns page. A class Pal only adds its colour, icon and tool pages.
--
-- Copy this file unchanged into a new class Pal. It needs, on ns:
--   ns.db  with tables tools = {} (key -> false when off) and the fields
--          minimapAngle, minimapHide, page (the shell fills these in)
--   ns:Print(msg), ns:Report(where, err)
local _, ns = ...
local Shell = { pages = {}, widgets = {}, loaded = {} }
ns.Shell = Shell

local cfg = {}
local frame, mmButton

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------

-- name, color {r,g,b}, icon, minimapAngle (default spot on the ring, degrees),
-- compartment (global function name), guideNotes and guideHowTo (the Pal guide),
-- minimapTip(tooltip) and minimapRight(self) for the minimap right-click.
function Shell:Configure(c)
	cfg = c
end

-- A page in the window. key, label, desc; tool = true makes it a tool that
-- can be switched off. build(pane, ui) fills the page; it runs once, the
-- first time the page is opened.
-- order: where it sits in the list (lower first; General is 0).
function Shell:AddPage(page)
	page.order = page.order or 100
	page.seq = #self.pages + 1
	self.pages[#self.pages + 1] = page
	table.sort(self.pages, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.seq < b.seq
	end)
	return page
end

-- True when a tool is switched on (tools are on until switched off).
function Shell:ToolOn(key)
	local tools = ns.db and ns.db.tools
	return not (tools and tools[key] == false)
end

-- Call at login: remembers which tools were on, so the window can tell when
-- a reload is needed.
function Shell:SnapshotTools()
	for _, p in ipairs(self.pages) do
		if p.tool then self.loaded[p.key] = self:ToolOn(p.key) end
	end
end

function Shell:NeedsReload()
	for _, p in ipairs(self.pages) do
		if p.tool and self.loaded[p.key] ~= nil and self.loaded[p.key] ~= self:ToolOn(p.key) then
			return true
		end
	end
	return false
end

local function Color()
	local c = cfg.color or { 1, 0.82, 0 }
	return c[1], c[2], c[3]
end

local function Hex()
	local r, g, b = Color()
	return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
end

---------------------------------------------------------------------------
-- Widgets, for the pages to use. Positions are x, y from the page's top left.
---------------------------------------------------------------------------

local ui = {}
Shell.ui = ui

function ui.Refresh()
	for _, w in ipairs(Shell.widgets) do
		local ok, err = pcall(w)
		if not ok then ns:Report("options", err) end
	end
end

function ui.OnRefresh(fn)
	Shell.widgets[#Shell.widgets + 1] = fn
end

function ui.Label(parent, text, template)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	fs:SetText(text)
	fs:SetJustifyH("LEFT")
	return fs
end

-- Gold like every Pal's headings (the Pal kit); the class colour stays on
-- the class's own on-screen pieces.
function ui.Header(parent, text, x, y)
	local fs = ui.Label(parent, text, "GameFontNormalLarge")
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetTextColor(1, 0.82, 0)
	return fs
end

-- Small grey text, wrapped to width.
function ui.Note(parent, text, x, y, width)
	local fs = ui.Label(parent, text, "GameFontHighlightSmall")
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetWidth(width or 400)
	fs:SetTextColor(0.62, 0.62, 0.62)
	return fs
end

local function Tip(region, title, text)
	if not text then return end
	region:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(title)
		GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	region:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
ui.Tip = Tip

-- A checkbox. get() -> bool, set(bool). noCombat: refuse in combat.
function ui.Check(parent, text, x, y, get, set, tip, noCombat)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb:SetPoint("TOPLEFT", x, y)
	cb.label = ui.Label(parent, text)
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
	cb.noCombat = noCombat
	cb:SetScript("OnClick", function(self)
		if InCombatLockdown() and self.noCombat then
			ns:Print("can't change that in combat")
		else
			set(self:GetChecked() and true or false)
		end
		ui.Refresh()
	end)
	Tip(cb, text, tip)
	ui.OnRefresh(function() cb:SetChecked(get() and true or false) end)
	return cb
end

-- An "Advanced settings" fold: a clickable line at (x, y) and a hidden frame over
-- the whole page. Build the rarely-changed settings on the returned frame, with the
-- page's own coordinates; they show only after a click. Returns frame, next y.
function ui.Advanced(parent, x, y)
	local adv = CreateFrame("Frame", nil, parent)
	adv:SetAllPoints(parent)
	adv:Hide()
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(220, 20)
	b:SetPoint("TOPLEFT", x + 4, y)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("LEFT", 0, 0)
	local function Paint() fs:SetText((adv:IsShown() and "- " or "+ ") .. "Advanced settings") end
	b:SetScript("OnClick", function() adv:SetShown(not adv:IsShown()); Paint() end)
	Tip(b, "Advanced settings", "Settings most people never change.")
	Paint()
	adv.button = b
	return adv, y - 28
end

function ui.Button(parent, text, width, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	b:SetScript("OnClick", function()
		onClick()
		ui.Refresh()
	end)
	return b
end

-- A number box. get() -> number, set(number).
-- The number typed in a box ("0,5" works too). gsub returns two values, so
-- only its first may reach tonumber (the second would be read as a base).
local function ReadNumber(box)
	local text = (box:GetText() or ""):gsub(",", ".")
	return tonumber(text)
end

function ui.NumberBox(parent, width, get, set)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(width, 20)
	e:SetAutoFocus(false)
	e:SetJustifyH("CENTER")
	local function commit(self)
		local v = ReadNumber(self)
		if v then set(v) end
		self:ClearFocus()
		ui.Refresh()
	end
	e:SetScript("OnEnterPressed", commit)
	e:SetScript("OnEditFocusLost", function(self)
		local v = ReadNumber(self)
		if v and v ~= get() then commit(self) else self:SetText(("%g"):format(get())) end
	end)
	e:SetScript("OnEscapePressed", function(self)
		self:SetText(("%g"):format(get()))
		self:ClearFocus()
	end)
	ui.OnRefresh(function()
		if not e:HasFocus() then e:SetText(("%g"):format(get())) end
	end)
	return e
end

-- Opens the game's colour picker on r, g, b; onChange(r, g, b) as it moves,
-- and with the old colour again on Cancel. Handles the old and new picker.
function ui.PickColor(r, g, b, onChange)
	local picker = ColorPickerFrame
	if not picker then return end
	local function now()
		local nr, ng, nb = picker:GetColorRGB()
		onChange(nr, ng, nb)
	end
	local function cancel() onChange(r, g, b) end
	if picker.SetupColorPickerAndShow then
		picker:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false,
			swatchFunc = now, cancelFunc = cancel })
	else
		picker.hasOpacity = false
		picker.previousValues = { r, g, b }
		picker.func, picker.swatchFunc, picker.cancelFunc = now, now, cancel
		picker:SetColorRGB(r, g, b)
		picker:Hide()
		picker:Show()
	end
end

-- A colour square that opens the picker. get() -> r, g, b; set(r, g, b).
function ui.Swatch(parent, get, set, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	local border = b:CreateTexture(nil, "BACKGROUND")
	border:SetAllPoints()
	border:SetColorTexture(1, 1, 1, 0.8)
	b.fill = b:CreateTexture(nil, "ARTWORK")
	b.fill:SetPoint("TOPLEFT", 2, -2)
	b.fill:SetPoint("BOTTOMRIGHT", -2, 2)
	b.fill:SetColorTexture(1, 1, 1, 1)
	b:SetScript("OnClick", function()
		local r, g, bl = get()
		ui.PickColor(r, g, bl, function(nr, ng, nb)
			set(nr, ng, nb)
			ui.Refresh()
		end)
	end)
	Tip(b, "Colour", tip or "Click to pick a colour.")
	ui.OnRefresh(function() b.fill:SetVertexColor(get()) end)
	return b
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local W, H, SIDE = 680, 690, 170
local rows = {}

local function ShowPage(key)
	local page
	for _, p in ipairs(Shell.pages) do
		if p.key == key then page = p end
	end
	page = page or Shell.pages[1]
	if not page then return end
	ns.db.page = page.key
	for _, p in ipairs(Shell.pages) do
		if p.pane then p.pane:Hide() end
	end
	if not page.pane then
		local pane = CreateFrame("Frame", nil, frame)
		pane:SetPoint("TOPLEFT", SIDE + 18, -30)
		pane:SetPoint("BOTTOMRIGHT", -14, 44)
		page.pane = pane
		page.body = CreateFrame("Frame", nil, pane)
		page.body:SetAllPoints()
		page.off = ui.Label(pane, "", "GameFontNormal")
		page.off:SetPoint("TOPLEFT", 8, -60)
		page.off:SetWidth(W - SIDE - 60)
		ui.Header(pane, page.label, 8, -4)
		if page.desc then ui.Note(pane, page.desc, 8, -28, W - SIDE - 60) end
		local ok, err = pcall(page.build, page.body, ui)
		if not ok then ns:Report(page.label .. " page", err) end
		ui.OnRefresh(function()
			local on = not page.tool or (Shell:ToolOn(page.key) and Shell.loaded[page.key] ~= false)
			page.body:SetShown(on)
			if on then
				page.off:SetText("")
			elseif Shell:ToolOn(page.key) then
				page.off:SetText("Turned on. Click Reload at the bottom to start it.")
			else
				page.off:SetText("This tool is off. Tick its box in the list on the left to turn it on.")
			end
		end)
	end
	page.pane:Show()
	ui.Refresh()
end
Shell.ShowPage = ShowPage

local function BuildRow(parent, page, i)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(SIDE - 8, 26)
	row:SetPoint("TOPLEFT", 4, -6 - (i - 1) * 28)
	row.sel = row:CreateTexture(nil, "BACKGROUND")
	row.sel:SetAllPoints()
	row.sel:SetColorTexture(1, 0.82, 0, 0.15)
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.text = ui.Label(row, page.label, "GameFontNormal")
	row.text:SetPoint("LEFT", 30, 0)
	row.text:SetPoint("RIGHT", -4, 0)
	row:SetScript("OnClick", function() ShowPage(page.key) end)
	if page.tool then
		local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
		cb:SetSize(22, 22)
		cb:SetPoint("LEFT", 4, 0)
		cb:SetScript("OnClick", function(self)
			ns.db.tools[page.key] = self:GetChecked() and true or false
			ShowPage(page.key)
		end)
		Tip(cb, page.label, "Tick to use this tool, untick to switch it off completely.")
		ui.OnRefresh(function()
			local on = Shell:ToolOn(page.key)
			cb:SetChecked(on)
			row.text:SetTextColor(on and 1 or 0.5, on and 0.82 or 0.5, on and 0 or 0.5)
		end)
	end
	ui.OnRefresh(function() row.sel:SetShown(ns.db.page == page.key) end)
	rows[i] = row
end

local function Build()
	-- the game's framed window with the class icon as its round portrait
	-- (the Pal kit); a dialog box if this game version lacks the template
	local name = cfg.name .. "Options"
	local ok, f = pcall(CreateFrame, "Frame", name, UIParent, "ButtonFrameTemplate")
	local framed = ok and f
	if not framed then
		f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
		if f.SetBackdrop then
			f:SetBackdrop({
				bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 },
			})
		end
	else
		if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
		if type(rawget(f, "Inset")) == "table" then f.Inset:Hide() end
	end
	f:SetSize(W, H)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	-- PalKit's safe move when present (it skips frames the game locks in combat)
	f:SetScript("OnDragStart", function(self)
		if ns.Kit and ns.Kit.BeginMove then ns.Kit.BeginMove(self) else self:StartMoving() end
	end)
	f:SetScript("OnDragStop", function(self)
		if ns.Kit and ns.Kit.EndMove then ns.Kit.EndMove(self) else self:StopMovingOrSizing() end
	end)
	frame = f

	local title = ui.Label(f, cfg.name, "GameFontNormal")
	title:SetTextColor(1, 0.82, 0)
	if framed then
		title:SetPoint("TOP", 0, -5)
		if ns.Kit and ns.Kit.Portrait then ns.Kit.Portrait(f, cfg.icon) end
	else
		local icon = f:CreateTexture(nil, "ARTWORK")
		icon:SetSize(22, 22)
		icon:SetPoint("TOPLEFT", 18, -14)
		icon:SetTexture(cfg.icon)
		title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	end
	-- closes in combat too (the game's own X goes through HideUIPanel)
	local close = rawget(f, "CloseButton") or _G[name .. "CloseButton"]
	if type(close) ~= "table" then
		close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -6, -6)
	end
	if ns.Kit and ns.Kit.CloseButton then ns.Kit.CloseButton(close, f)
	else close:SetScript("OnClick", function() f:Hide() end) end

	-- tool list in a grey sunken panel, under the portrait
	local side
	if ns.Kit and ns.Kit.Inset then
		side = ns.Kit.Inset(f)
	else
		side = CreateFrame("Frame", nil, f)
	end
	side:SetPoint("TOPLEFT", 12, -66)
	side:SetPoint("BOTTOMLEFT", 12, 44)
	side:SetWidth(SIDE)
	for i, page in ipairs(Shell.pages) do BuildRow(side, page, i) end

	-- reload bar
	local reloadText = ui.Label(f, "Tools switched on or off start working after a reload.", "GameFontNormal")
	reloadText:SetPoint("BOTTOMLEFT", 20, 20)
	local reload = ui.Button(f, "Reload now", 110, function()
		if ReloadUI then ReloadUI() end
	end)
	reload:SetPoint("BOTTOMRIGHT", -20, 16)
	ui.OnRefresh(function()
		local need = Shell:NeedsReload()
		reloadText:SetShown(need)
		reload:SetShown(need)
	end)

	f:SetScript("OnShow", function() ShowPage(ns.db.page) end)
	f:Hide()
	if UISpecialFrames then table.insert(UISpecialFrames, f:GetName()) end
end

function Shell:Toggle()
	if not frame then return end
	if frame:IsShown() then frame:Hide() else frame:Show() end
end

function Shell:Open(key)
	if not frame then return end
	if key then ns.db.page = key end
	if frame:IsShown() then ShowPage(ns.db.page) else frame:Show() end
end

---------------------------------------------------------------------------
-- Esc > Options > AddOns page: a button that opens the window.
---------------------------------------------------------------------------

local function RegisterSettingsPage()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local page = CreateFrame("Frame")
	local t = ui.Label(page, cfg.name, "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
	b:SetSize(200, 26)
	b:SetText("Open " .. cfg.name)
	b:SetPoint("TOPLEFT", 16, -50)
	b:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
		Shell:Open()
	end)
	if ns.Kit and ns.Kit.GuideOpen then
		local g = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
		g:SetSize(200, 26)
		g:SetText("What each Pal does")
		g:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -12)
		g:SetScript("OnClick", function()
			if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
			ns.Kit.GuideOpen()
		end)
	end
	local category = Settings.RegisterCanvasLayoutCategory(page, cfg.name)
	Settings.RegisterAddOnCategory(category)
end

---------------------------------------------------------------------------
-- Minimap button: left-click opens the window, drag moves it round the edge.
---------------------------------------------------------------------------


local function PlaceMinimap()
	-- the shared ring our addons all use: just outside the minimap's edge
	local radius = (Minimap:GetWidth() or 140) / 2 + 10
	local angle = math.rad((ns.db.minimapAngle or cfg.minimapAngle or 285) % 360)
	mmButton:ClearAllPoints()
	mmButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function DragMinimap()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	if not (mx and x and scale) then return end
	ns.db.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	PlaceMinimap()
end

local function MinimapTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText(cfg.name, Color())
	GameTooltip:AddLine("|cffffffffLeft-click:|r your tools and their settings.", 0.8, 0.8, 0.8, true)
	if cfg.minimapTip then pcall(cfg.minimapTip, GameTooltip) end
	GameTooltip:AddLine("Drag: move around the minimap.", 0.5, 0.5, 0.5, true)
	GameTooltip:Show()
end

function Shell:ApplyMinimap()
	if mmButton then mmButton:SetShown(not ns.db.minimapHide) end
end

local function BuildMinimap()
	if not Minimap then return end
	local b = CreateFrame("Button", cfg.name .. "MinimapButton", Minimap)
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
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture(cfg.icon)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" and cfg.minimapRight then
			pcall(cfg.minimapRight, self)
			ui.Refresh()
			MinimapTooltip(self)
		else
			Shell:Toggle()
		end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragMinimap) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", MinimapTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	mmButton = b
	PlaceMinimap()
	Shell:ApplyMinimap()
end

function Shell:Init()
	ns.db.tools = ns.db.tools or {}
	-- 225 was the old default and is now DeckForge's spot on the shared ring
	if ns.db.minimapAngle == 225 and not ns.db.ringMoved then
		ns.db.minimapAngle = cfg.minimapAngle or 285
	end
	ns.db.ringMoved = true
	Build()
	BuildMinimap()
	pcall(RegisterSettingsPage)
	-- the Pal guide (PalKit.lua): what this Pal does and how to open it
	if ns.Kit and ns.Kit.GuideAdd then
		pcall(ns.Kit.GuideAdd, {
			name = cfg.name, icon = cfg.icon, notes = cfg.guideNotes,
			howTo = cfg.guideHowTo or "Minimap button: left-click for your tools and their settings.",
			main = { "Open " .. cfg.name, function() Shell:Open() end },
		})
	end
	if cfg.compartment then
		_G[cfg.compartment] = function() Shell:Toggle() end
	end
end

-- Colour code for chat text in the class colour.
function Shell:Hex() return Hex() end
