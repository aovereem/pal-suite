-- DockPal: one minimap button that gathers the other addons' minimap buttons into a flyout.
-- Left-click the dock: open or close the flyout. Right-click: choose which buttons are docked.
-- Docked buttons are reparented into the flyout (so their own clicks, menus and tooltips keep working)
-- and go back to their old spot on the ring when undocked.
--
-- Combat: StatsPal's button is a secure button, so the flyout is a protected frame that the dock button
-- shows and hides from a secure snippet (works in combat). Moving buttons in or out of the dock, and laying
-- the flyout out, only happens out of combat; anything asked for in combat runs when combat ends.

local ADDON, ns = ...
DockPal = DockPal or {}
local D = DockPal

-- Our own addons' buttons, docked by default.
local OURS = {
	{ name = "BagPalMinimapButton", label = "BagPal" },
	{ name = "CashPalMinimapButton", label = "CashPal" },
	{ name = "CraftPalMinimapButton", label = "CraftPal" },
	{ name = "DeckForgeMinimap_editor", label = "DeckForge editor" },
	{ name = "DropPalMinimapButton", label = "DropPal" },
	{ name = "DeckForgeMinimap_builder", label = "DeckForge builder" },
	{ name = "FishPalMinimapButton", label = "FishPal" },
	{ name = "GroupPalMinimapButton", label = "GroupPal" },
	{ name = "MapPalMinimapButton", label = "MapPal" },
	{ name = "NotePalMinimapButton", label = "NotePal" },
	{ name = "QuestPalMinimapButton", label = "QuestPal" },
	{ name = "ResellPalMinimapButton", label = "ResellPal" },
	{ name = "StatsPalMinimapButton", label = "StatsPal" },
	{ name = "WarlockPalMinimapButton", label = "WarlockPal" },
	{ name = "PallyPalMinimapButton", label = "PallyPal" },
	{ name = "ErrorPalMinimapButton", label = "ErrorPal" },
}
local OURS_BY_NAME = {}
for i, o in ipairs(OURS) do o.order = i; OURS_BY_NAME[o.name] = o end

-- Blizzard's own minimap buttons are never offered.
local BLIZZARD_PREFIXES = { "Minimap", "MiniMap", "GameTime", "TimeManager", "Queue", "Expansion",
	"AddonCompartment", "GarrisonLandingPage", "LFG", "Battlefield", "DockPal" }

local COLS, CELL, PAD = 5, 32, 5

local db
local dockButton, flyout, settings
local known = {}      -- name -> entry { name, label, frame, ours, docked, saved }
local pending = false -- work waiting for combat to end

local function InCombat() return InCombatLockdown and InCombatLockdown() end
local function Say(msg) print("|cff66ccffDockPal|r: " .. msg) end

local function WantDocked(entry)
	local v = db.docked[entry.name]
	if v == nil then return entry.ours end
	return v
end

---------------------------------------------------------------------------
-- Finding buttons
---------------------------------------------------------------------------

local function StartsWithAny(s, list)
	for _, p in ipairs(list) do if s:sub(1, #p) == p then return true end end
	return false
end

-- Another addon's minimap button: a named Button on the minimap that isn't Blizzard's or ours.
local function IsOtherAddonButton(f)
	if not f or not f.GetObjectType or f:GetObjectType() ~= "Button" then return false end
	local name = f:GetName()
	if not name or OURS_BY_NAME[name] or name == "DockPalButton" then return false end
	if name:sub(1, 12) == "LibDBIcon10_" then return true end
	if StartsWithAny(name, BLIZZARD_PREFIXES) then return false end
	if not name:lower():find("minimap", 1, true) then return false end
	local w, h = f:GetSize()
	return w and h and w <= 40 and h <= 40
end

local function LabelFor(name)
	local o = OURS_BY_NAME[name]
	if o then return o.label end
	local s = name:gsub("^LibDBIcon10_", ""):gsub("_?[Mm]ini[Mm]ap_?[Bb]utton$", ""):gsub("_?[Mm]ini[Mm]ap$", "")
	if s == "" then s = name end
	return s
end

local function Track(frame, ours)
	local name = frame:GetName()
	if known[name] then return known[name] end
	local e = { name = name, frame = frame, ours = ours, label = LabelFor(name),
		order = ours and OURS_BY_NAME[name].order or 100 }
	known[name] = e
	-- if the button's own addon moves it while docked (its Place on drag or resize), put it back
	hooksecurefunc(frame, "SetPoint", function(self)
		if e.docked and not e.placing then D.RequestLayout() end
	end)
	frame:HookScript("OnShow", function() if e.docked then D.RequestLayout() end end)
	frame:HookScript("OnHide", function() if e.docked then D.RequestLayout() end end)
	return e
end

function D.Scan()
	for _, o in ipairs(OURS) do
		local f = _G[o.name]
		if f then Track(f, true) end
	end
	for _, parent in ipairs({ Minimap, MinimapBackdrop }) do
		if parent and parent.GetChildren then
			for _, f in ipairs({ parent:GetChildren() }) do
				if IsOtherAddonButton(f) then Track(f, false) end
			end
		end
	end
	D.Apply()
end

---------------------------------------------------------------------------
-- Docking and undocking
---------------------------------------------------------------------------

local function Dock(e)
	local f = e.frame
	if e.docked then return end
	local points = {}
	for i = 1, (f:GetNumPoints() or 0) do points[i] = { f:GetPoint(i) } end
	e.saved = { parent = f:GetParent(), strata = f:GetFrameStrata(), level = f:GetFrameLevel(), points = points }
	e.docked = true
	f:SetParent(flyout)
	f:SetFrameStrata(flyout:GetFrameStrata())
	f:SetFrameLevel(flyout:GetFrameLevel() + 5)
	f:RegisterForDrag() -- no dragging it round the ring while it lives in the dock
end

local function Undock(e)
	local f, s = e.frame, e.saved
	if not e.docked then return end
	e.docked = false
	e.placing = true
	f:SetParent(s and s.parent or Minimap)
	if s then
		f:SetFrameStrata(s.strata)
		f:SetFrameLevel(s.level)
	end
	f:ClearAllPoints()
	if s and #s.points > 0 then
		for _, p in ipairs(s.points) do f:SetPoint(unpack(p)) end
	else
		f:SetPoint("CENTER", Minimap, "CENTER", 0, -(Minimap:GetHeight() / 2 + 10))
	end
	e.placing = false
	f:RegisterForDrag("LeftButton")
end

local function Sorted()
	local list = {}
	for _, e in pairs(known) do list[#list + 1] = e end
	table.sort(list, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.label < b.label
	end)
	return list
end

-- Grow the flyout toward the middle of the screen.
local function AnchorFlyout()
	local x, y = dockButton:GetCenter()
	local cx, cy = UIParent:GetCenter()
	local s = dockButton:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local right = x and (x * s > cx)
	local top = y and (y * s > cy)
	local v = top and "TOP" or "BOTTOM"
	flyout:ClearAllPoints()
	if right then
		flyout:SetPoint(v .. "RIGHT", dockButton, v .. "LEFT", 2, 0)
	else
		flyout:SetPoint(v .. "LEFT", dockButton, v .. "RIGHT", -2, 0)
	end
end

function D.Layout()
	if InCombat() then pending = true; return end
	local n = 0
	for _, e in ipairs(Sorted()) do
		if e.docked then
			local f = e.frame
			e.placing = true
			f:ClearAllPoints()
			if f:IsShown() then
				local col, row = n % COLS, math.floor(n / COLS)
				f:SetPoint("TOPLEFT", flyout, "TOPLEFT", PAD + col * CELL, -PAD - row * CELL)
				n = n + 1
			else
				f:SetPoint("CENTER", flyout, "CENTER")
			end
			e.placing = false
		end
	end
	local cols = math.max(1, math.min(n, COLS))
	local rows = math.max(1, math.ceil(n / COLS))
	flyout:SetSize(PAD * 2 + cols * CELL - 1, PAD * 2 + rows * CELL - 1)
	flyout.empty:SetShown(n == 0)
	if n == 0 then flyout:SetSize(170, 40) end
	AnchorFlyout()
	if dockButton.count then dockButton.count:SetText(n > 0 and n or "") end
end

local layoutQueued = false
function D.RequestLayout()
	if layoutQueued then return end
	layoutQueued = true
	C_Timer.After(0, function() layoutQueued = false; D.Layout() end)
end

-- Make every tracked button match its saved docked/undocked choice.
function D.Apply()
	if not flyout then return end
	if InCombat() then pending = true; return end
	for _, e in pairs(known) do
		if WantDocked(e) then Dock(e) else Undock(e) end
	end
	D.Layout()
	if settings and settings:IsShown() then D.RefreshSettings() end
end

function D.SetDocked(name, on)
	db.docked[name] = on and true or false
	if InCombat() then
		Say("will move that button when combat ends.")
		pending = true
		return
	end
	D.Apply()
end

---------------------------------------------------------------------------
-- The dock button, on the same ring as the other buttons
---------------------------------------------------------------------------

local function PlaceDock()
	if InCombat() then pending = true; return end
	local a = math.rad(db.angle or 200)
	local r = Minimap:GetWidth() / 2 + 10
	dockButton:ClearAllPoints()
	dockButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
	AnchorFlyout()
end

local function DragUpdate()
	if InCombat() then return end
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	if not (mx and x and scale) then return end
	db.angle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	PlaceDock()
end

local function CreateDock()
	-- protected flyout so StatsPal's secure button can sit in it and it can still open in combat
	flyout = CreateFrame("Frame", "DockPalFlyout", Minimap, "SecureHandlerStateTemplate,BackdropTemplate")
	flyout:SetFrameStrata("HIGH")
	flyout:SetFrameLevel(20)
	flyout:SetClampedToScreen(true)
	if flyout.SetBackdrop then
		flyout:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		flyout:SetBackdropColor(0.05, 0.05, 0.08, 0.92)
		flyout:SetBackdropBorderColor(0.4, 0.6, 0.8, 1)
	end
	local empty = flyout:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	empty:SetPoint("CENTER")
	empty:SetText("Nothing docked.\nRight-click the dock to add buttons.")
	flyout.empty = empty
	flyout:SetSize(170, 40)
	flyout:Hide()

	local b = CreateFrame("Button", "DockPalButton", Minimap, "SecureHandlerClickTemplate")
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17); icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture("Interface\\Icons\\INV_Box_01")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53); border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	count:SetPoint("BOTTOMRIGHT", -5, 5)
	b.count = count

	b:SetFrameRef("flyout", flyout)
	b:SetAttribute("_onclick", [=[
		if button == "LeftButton" then
			local f = self:GetFrameRef("flyout")
			if f:IsShown() then f:Hide() else f:Show() end
		end
	]=])
	b:HookScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then D.ToggleSettings() end
	end)
	b:SetScript("OnDragStart", function(self)
		if InCombat() then return end -- a protected button can't move in combat
		self:SetScript("OnUpdate", DragUpdate)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("DockPal", 1, 1, 1)
		GameTooltip:AddLine("Left-click: show or hide your addon buttons.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Right-click: choose which buttons are on the dock.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("Drag: move around the minimap.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	dockButton = b
	PlaceDock()
end

---------------------------------------------------------------------------
-- Settings window: one checkbox per button
---------------------------------------------------------------------------

local rows = {}

local function Row(i)
	if rows[i] then return rows[i] end
	local r = CreateFrame("CheckButton", nil, settings.list, "UICheckButtonTemplate")
	r:SetSize(24, 24)
	local icon = r:CreateTexture(nil, "ARTWORK")
	icon:SetSize(18, 18)
	icon:SetPoint("LEFT", r, "RIGHT", 2, 0)
	r.icon = icon
	local label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	label:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	r.label = label
	r:SetScript("OnClick", function(self) D.SetDocked(self.entry.name, self:GetChecked()) end)
	rows[i] = r
	return r
end

-- best guess at a button's icon: its ARTWORK texture, or the icon field LibDBIcon sets
local function IconOf(f)
	if f.icon and f.icon.GetTexture then return f.icon:GetTexture() end
	for _, region in ipairs({ f:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "Texture" and region:GetDrawLayer() == "ARTWORK" then
			return region:GetTexture()
		end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function D.RefreshSettings()
	local list = Sorted()
	local y, i, header = -4, 0, false
	settings.otherHeader:Hide()
	for _, e in ipairs(list) do
		if not e.ours and not header then
			header = true
			y = y - 6
			settings.otherHeader:ClearAllPoints()
			settings.otherHeader:SetPoint("TOPLEFT", settings.list, "TOPLEFT", 4, y)
			settings.otherHeader:Show()
			y = y - 18
		end
		i = i + 1
		local r = Row(i)
		r.entry = e
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", settings.list, "TOPLEFT", 0, y)
		r:SetChecked(WantDocked(e))
		r.icon:SetTexture(IconOf(e.frame))
		r.label:SetText(e.label)
		r:Show()
		y = y - 24
	end
	for j = i + 1, #rows do rows[j]:Hide() end
	settings.none:SetShown(i == 0)
	settings:SetHeight(math.max(140, -y + 88))
end

local function CreateSettings()
	local f = CreateFrame("Frame", "DockPalSettings", UIParent, "BackdropTemplate")
	f:SetSize(260, 200)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
			insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	tinsert(UISpecialFrames, "DockPalSettings") -- Esc closes it

	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -14)
	title:SetText("DockPal")
	local sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	sub:SetPoint("TOP", title, "BOTTOM", 0, -2)
	sub:SetText("Ticked buttons live on the dock. Untick to put one back on the minimap.")
	sub:SetWidth(230)

	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	local list = CreateFrame("Frame", nil, f)
	list:SetPoint("TOPLEFT", 16, -56)
	list:SetPoint("BOTTOMRIGHT", -16, 40)
	f.list = list

	local other = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	other:SetText("Other addons")
	f.otherHeader = other
	local none = list:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	none:SetPoint("TOPLEFT", 4, -4)
	none:SetText("No addon buttons found yet.")
	f.none = none

	local all = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	all:SetSize(100, 22)
	all:SetPoint("BOTTOMLEFT", 16, 14)
	all:SetText("Dock all")
	all:SetScript("OnClick", function()
		for name in pairs(known) do db.docked[name] = true end
		if InCombat() then pending = true; Say("will dock them when combat ends.") else D.Apply() end
		D.RefreshSettings()
	end)
	local undockAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	undockAll:SetSize(100, 22)
	undockAll:SetPoint("BOTTOMRIGHT", -16, 14)
	undockAll:SetText("Undock all")
	undockAll:SetScript("OnClick", function()
		for name in pairs(known) do db.docked[name] = false end
		if InCombat() then pending = true; Say("will undock them when combat ends.") else D.Apply() end
		D.RefreshSettings()
	end)

	f:SetScript("OnShow", function() D.Scan(); D.RefreshSettings() end)
	f:Hide()
	settings = f
end

function D.ToggleSettings()
	if not settings then CreateSettings() end
	if settings:IsShown() then settings:Hide() else settings:Show() end
end

function DockPal_OnAddonCompartmentClick()
	D.ToggleSettings()
end

-- Esc > Options > AddOns > DockPal
local function OptionsPage()
	if not (ns and ns.Kit) then return end
	ns.Kit.OptionsPage({
		name = "DockPal",
		notes = "One minimap button that holds all the other addon buttons. Left-click it to show them, right-click it to choose which buttons live on the dock.",
		main = { "Choose docked buttons", D.ToggleSettings },
		howTo = "Its minimap button: left-click to show the buttons it holds, right-click to choose which ones.",
	})
end

---------------------------------------------------------------------------
-- Start up: other addons make their buttons at load or login, some a little later
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" then
		if arg == ADDON then
			DockPalDB = DockPalDB or {}
			db = DockPalDB
			pcall(OptionsPage)
			db.docked = db.docked or {}
		elseif db and dockButton then
			C_Timer.After(1, D.Scan)
		end
	elseif event == "PLAYER_LOGIN" then
		CreateDock()
		D.Scan()
		for _, t in ipairs({ 1, 3, 8, 20 }) do C_Timer.After(t, D.Scan) end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pending then
			pending = false
			PlaceDock()
			D.Apply()
		end
	end
end)
