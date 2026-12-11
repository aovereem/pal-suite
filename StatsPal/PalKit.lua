-- PalKit: the pieces every Pal shares, so they all look and behave the same.
-- This file is copied unchanged into each Pal (BagPal, CashPal, CraftPal...).
--   Kit.Menu(cfg)        the settings menu (rows with section headers)
--   Kit.ButtonTip(...)   the minimap button tooltip, same wording everywhere
--   Kit.OptionsPage(cfg) a page under Esc > Options > AddOns, the way back if the
--                        minimap button is hidden (the addon list under the
--                        minimap can be hidden by other addons)
--   Kit.Coins(copper)    money as numbers with the game's coin pictures
--   Kit.Tex / Kit.ItemText / Kit.TipHead   pictures inside text and tooltips
--   Kit.GuideAdd / Kit.GuideOpen   the Pal guide (first-run list of the Pals)
-- Click rules for every Pal's minimap button: left-click = main window (or the
-- menu when there is no window), right-click = settings, drag = move it.
local addonName, ns = ...
local Kit = {}
ns.Kit = Kit

---------------------------------------------------------------------------
-- Pictures inside text: coins, item icons, the addon's own icon
---------------------------------------------------------------------------
-- The addon's icon from its .toc (IconTexture), shown on menus and tooltips.
do
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	local ok, icon = false, nil
	if type(get) == "function" and addonName then ok, icon = pcall(get, addonName, "IconTexture") end
	Kit.ICON = (ok and type(icon) == "string" and icon ~= "") and icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- "|T...|t" for a texture path or file id. size 0 = the height of the text.
-- Icons (Interface\Icons or a number) get their dark border trimmed.
function Kit.Tex(tex, size, x, y)
	size = size or 0
	local trim = type(tex) == "number" or (type(tex) == "string" and tex:lower():find("^interface\\icons\\"))
	if trim then
		return ("|T%s:%d:%d:%d:%d:64:64:5:59:5:59|t"):format(tex, size, size, x or 0, y or 0)
	end
	return ("|T%s:%d:%d:%d:%d|t"):format(tex, size, size, x or 0, y or 0)
end

local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local GOLD, SILVER, COPPER = COIN:format("Gold"), COIN:format("Silver"), COIN:format("Copper")
local function Thousands(n)
	local s = tostring(n)
	while true do
		local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		s = r
		if k == 0 then return s end
	end
end

-- 21313 -> "2(g) 13(s) 13(c)" with coin pictures, numbers in the line's colour.
-- short: leave out copper once there is gold, and silver from 100 gold up.
function Kit.Coins(copper, short)
	copper = tonumber(copper)
	if not copper then return "-" end
	copper = math.floor(copper + 0.5)
	local neg = copper < 0
	if neg then copper = -copper end
	local g, s, c = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = Thousands(g) .. GOLD end
	if s > 0 and not (short and g >= 100) then out[#out + 1] = s .. SILVER end
	if (c > 0 and not (short and g > 0)) or #out == 0 then out[#out + 1] = c .. COPPER end
	return (neg and "-" or "") .. table.concat(out, " ")
end

local QUALITY_HEX = { [0] = "ff9d9d9d", "ffffffff", "ff1eff00", "ff0070dd", "ffa335ee", "ffff8000", "ffe6cc80", "ffe6cc80" }
function Kit.QualityHex(q)
	q = q or 1
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if type(c) == "table" and type(c.hex) == "string" then return (c.hex:gsub("^|c", "")) end
	return QUALITY_HEX[q] or QUALITY_HEX[1]
end

-- "(icon) Name" with the name in its quality colour. name/quality/icon may be
-- passed in when the caller already knows them (saved names while the game loads).
function Kit.ItemText(id, name, quality, icon)
	local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if (not name or not icon or not quality) and type(getInfo) == "function" and id then
		local n, _, q, _, _, _, _, _, _, ic = getInfo(id)
		name, quality, icon = name or n, quality or q, icon or ic
	end
	if not icon and id then
		local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
		if type(f) == "function" then icon = f(id) end
	end
	local pic = Kit.Tex(icon or 134400, 0)
	return pic .. " |c" .. Kit.QualityHex(quality) .. (name or ("item " .. tostring(id))) .. "|r"
end

-- The first line of a Pal's part of an item tooltip: "(icon) CashPal" in
-- gold on the left and grey text on the right. No blank line before it: the
-- icon already sets it apart, and several Pals on one item stay compact.
function Kit.TipHead(tip, name, right)
	local left = Kit.Tex(Kit.ICON, 0) .. " " .. (name or addonName or "")
	if right and right ~= "" then
		tip:AddDoubleLine(left, right, 1, 0.82, 0, 0.55, 0.55, 0.55)
	else
		tip:AddLine(left, 1, 0.82, 0)
	end
end

local function Guard(what, fn, ...)
	if ns.U and ns.U.Guard then return ns.U.Guard(what, fn, ...) end
	local ok, err = pcall(fn, ...)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end

function Kit.OnOff(v) return v and "|cff55ff55on|r" or "|cffff5555off|r" end

---------------------------------------------------------------------------
-- Settings menu
---------------------------------------------------------------------------
-- cfg.name     global frame name (DockPal and tests look it up)
-- cfg.title    shown at the top
-- cfg.width    default 250
-- cfg.items    rows: { label, stateFn|nil, clickFn, tooltip } or { header = "Text" };
--              { column = true } starts a second column (long menus)
-- cfg.after    called after any row click (e.g. redraw a window)
-- cfg.footer   function returning grey text for the bottom, or a fixed string
-- Returns an object with :Toggle(anchor), :Open(anchor), :Refresh(), .frame
local ROW, HEAD = 18, 20

-- A picture for each menu section, by its title (shared by every Pal so the
-- same section looks the same everywhere). The addon's own name = general settings.
local I = "Interface\\Icons\\"
Kit.HEADER_ICONS = {
	["Open"] = I .. "INV_Misc_Book_09",
	["Auction house"] = I .. "INV_Misc_Coin_04",
	["Tooltips"] = I .. "INV_Scroll_03", ["Item tooltips"] = I .. "INV_Scroll_03",
	["Tooltips and bags"] = I .. "INV_Scroll_03", ["Tooltips and chat"] = I .. "INV_Scroll_03",
	["Tooltip (this character)"] = I .. "INV_Scroll_03",
	["Guild"] = I .. "Ability_Warrior_RallyingCry", ["Guild sharing"] = I .. "Ability_Warrior_RallyingCry",
	["Bags"] = I .. "INV_Misc_Bag_08", ["Show on the bags"] = I .. "INV_Misc_Bag_08",
	["Which flips to show"] = I .. "INV_Misc_Coin_17", ["Gear deals"] = I .. "INV_Chest_Chain",
	["Item kinds"] = I .. "INV_Misc_Bag_10",
	["At quest givers"] = I .. "INV_Misc_Note_01", ["Quest log"] = I .. "INV_Misc_Book_08", ["Lists"] = I .. "INV_Scroll_03",
	["Fishing"] = I .. "Trade_Fishing", ["Bobber beam"] = I .. "Spell_Holy_HolyBolt", ["Sound"] = I .. "INV_Misc_Horn_01",
	["Status panel"] = I .. "INV_Misc_PocketWatch_01", ["Advanced"] = I .. "Trade_Engineering",
	["Window"] = I .. "INV_Misc_Note_01",
}
function Kit.HeaderIcon(text)
	if text == addonName then return I .. "INV_Misc_Gear_01" end
	return Kit.HEADER_ICONS[text]
end

function Kit.Menu(cfg)
	local menu = {}
	local function Refresh()
		local m = menu.frame
		if not m then return end
		for _, row in ipairs(m.rows) do
			local item = row.item
			local v = ""
			if item[2] then
				local ok, r = pcall(item[2])
				v = ok and r or "?"
			end
			row.value:SetText(v or "")
		end
		if menu.footerText then
			local f = cfg.footer
			menu.footerText:SetText(type(f) == "function" and (f() or "") or (f or ""))
		end
	end
	menu.Refresh = Refresh

	local function Build()
		local width = cfg.width or 250
		local m = CreateFrame("Frame", cfg.name, UIParent, "BackdropTemplate")
		m:SetFrameStrata("DIALOG")
		m:SetToplevel(true)
		m:SetClampedToScreen(true)
		m:EnableMouse(true)
		if m.SetBackdrop then
			m:SetBackdrop({
				bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
				edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				tile = true, tileSize = 16, edgeSize = 16,
				insets = { left = 4, right = 4, top = 4, bottom = 4 },
			})
			m:SetBackdropColor(0, 0, 0, 0.9)
			if m.SetBackdropBorderColor then m:SetBackdropBorderColor(0.8, 0.8, 0.8) end
		end
		local icon = m:CreateTexture(nil, "ARTWORK")
		icon:SetSize(16, 16)
		icon:SetPoint("TOPLEFT", 11, -8)
		icon:SetTexture(cfg.icon or Kit.ICON)
		if icon.SetTexCoord then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		local title = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("LEFT", icon, "RIGHT", 5, 0)
		title:SetText(cfg.title or cfg.name)
		local close = CreateFrame("Button", nil, m, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 2, 2)
		-- "?" beside the close button: the Pal guide (what each Pal does)
		local help = CreateFrame("Button", nil, m)
		help:SetSize(18, 18)
		help:SetPoint("RIGHT", close, "LEFT", 0, 0)
		local q = help:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		q:SetPoint("CENTER")
		q:SetText("?")
		help:SetScript("OnEnter", function(self)
			q:SetTextColor(1, 1, 1)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText("Pal guide", 1, 1, 1)
			GameTooltip:AddLine("What each of your Pals does and how to open it.", nil, nil, nil, true)
			GameTooltip:Show()
		end)
		help:SetScript("OnLeave", function() q:SetTextColor(1, 0.82, 0); GameTooltip:Hide() end)
		help:SetScript("OnClick", function() m:Hide(); Kit.GuideOpen() end)
		m.help = help

		m.rows, m.heads = {}, {}
		local y, x, low, cols = -28, 0, -28, 1
		for _, item in ipairs(cfg.items) do
			if item.column then
				low = math.min(low, y)
				y, x, cols = -28, x + width, cols + 1
			elseif item.header then
				local h = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
				h:SetPoint("TOPLEFT", x + 12, y - 8)
				local pic = item.icon or Kit.HeaderIcon(item.header)
				h:SetText(pic and (Kit.Tex(pic, 0) .. " " .. item.header) or item.header)
				local line = m:CreateTexture(nil, "ARTWORK")
				line:SetColorTexture(1, 0.82, 0, 0.25)
				line:SetHeight(1)
				line:SetPoint("LEFT", h, "RIGHT", 6, 0)
				line:SetPoint("RIGHT", m, "TOPLEFT", x + width - 12, y - 14)
				m.heads[#m.heads + 1] = h
				y = y - HEAD
			else
				local b = CreateFrame("Button", nil, m)
				b:SetSize(width - 16, ROW)
				b:SetPoint("TOPLEFT", x + 8, y)
				b:RegisterForClicks("LeftButtonUp")
				local hl = b:CreateTexture(nil, "HIGHLIGHT")
				hl:SetAllPoints()
				hl:SetColorTexture(1, 0.82, 0, 0.15)
				b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				b.label:SetPoint("LEFT", 8, 0)
				b.label:SetText(item.icon and (Kit.Tex(item.icon, 0) .. " " .. item[1]) or item[1])
				b.value = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				b.value:SetPoint("RIGHT", -6, 0)
				b.item = item
				b:SetScript("OnClick", function()
					Guard("the menu", item[3])
					if cfg.after then Guard("the menu", cfg.after) end
					Refresh()
				end)
				b:SetScript("OnEnter", function(self)
					if not item[4] then return end
					GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
					GameTooltip:SetText((item[1]:gsub("^%s+", "")), 1, 1, 1)
					GameTooltip:AddLine(item[4], nil, nil, nil, true)
					GameTooltip:Show()
				end)
				b:SetScript("OnLeave", function() GameTooltip:Hide() end)
				m.rows[#m.rows + 1] = b
				y = y - ROW
			end
		end
		y = math.min(low, y)
		local h = -y + 10
		if cfg.footer then
			local ft = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			ft:SetPoint("TOPLEFT", 12, y - 6)
			ft:SetWidth(width * cols - 24)
			ft:SetJustifyH("LEFT")
			menu.footerText = ft
			h = h + 30
		end
		m:SetSize(width * cols, h)
		m:Hide()
		m:SetScript("OnShow", Refresh)
		if UISpecialFrames then table.insert(UISpecialFrames, cfg.name) end -- Escape closes it
		return m
	end

	function menu:Open(anchor)
		self.frame = self.frame or Build()
		local m = self.frame
		m:ClearAllPoints()
		if anchor and anchor.GetCenter and anchor:GetCenter() then
			-- open toward the middle of the screen from whatever was clicked
			local x, y = anchor:GetCenter()
			local w, h = UIParent:GetWidth(), UIParent:GetHeight()
			local v = (y and h and y > h / 2) and "TOP" or "BOTTOM"
			local hz = (x and w and x > w / 2) and "RIGHT" or "LEFT"
			local av = v == "TOP" and "BOTTOM" or "TOP"
			local ah = hz == "RIGHT" and "LEFT" or "RIGHT"
			m:SetPoint(v .. hz, anchor, av .. ah)
		else
			m:SetPoint("CENTER")
		end
		m:Show()
		Refresh()
	end

	function menu:Toggle(anchor)
		if self.frame and self.frame:IsShown() then self.frame:Hide() else self:Open(anchor) end
	end
	return menu
end

---------------------------------------------------------------------------
-- Minimap button tooltip: title, what each click does, drag hint.
-- lines: optional extra status lines { text, r, g, b } shown under the title.
---------------------------------------------------------------------------
function Kit.ButtonTip(owner, title, left, right, lines)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:SetText(Kit.Tex(Kit.ICON, 0) .. " " .. title, 1, 1, 1)
	for _, l in ipairs(lines or {}) do
		GameTooltip:AddLine(l[1], l[2] or 1, l[3] or 0.82, l[4] or 0, true)
	end
	if left then GameTooltip:AddLine("|cffffffffLeft-click:|r " .. left, 0.8, 0.8, 0.8, true) end
	if right then GameTooltip:AddLine("|cffffffffRight-click:|r " .. right, 0.8, 0.8, 0.8, true) end
	GameTooltip:AddLine("Drag: move around the minimap.", 0.5, 0.5, 0.5, true)
	GameTooltip:Show()
end

-- The tooltip for the "Minimap button" row of a menu.
function Kit.HideTip(name)
	return ("Hide this button. To bring it back: Esc > Options > AddOns > %s."):format(name)
end

---------------------------------------------------------------------------
-- Esc > Options > AddOns page
---------------------------------------------------------------------------
-- cfg.name         addon name (the page's title)
-- cfg.notes        one or two sentences on what it does
-- cfg.isShown      function: is the minimap button shown (leave out: no checkbox)
-- cfg.setShown     function(bool)
-- cfg.main         optional { "Open the flip list", fn }
-- cfg.settings     function opening the settings menu
-- cfg.howTo        optional: how to open it, for the Pal guide (made from
--                  main/settings when left out)
local function CloseOptions()
	if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
end

function Kit.OptionsPage(cfg)
	if Kit.GuideAdd then Guard("the Pal guide", Kit.GuideAdd, cfg) end
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
	local page = CreateFrame("Frame")
	local t = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText(cfg.name)
	local n = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	n:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
	n:SetWidth(560)
	n:SetJustifyH("LEFT")
	n:SetText(cfg.notes or "")

	local cb
	if cfg.isShown then
		cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
		cb:SetPoint("TOPLEFT", n, "BOTTOMLEFT", -4, -14)
		local cl = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		cl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		cl:SetText("Show minimap button")
		cb:SetScript("OnClick", function(self) Guard("the options page", cfg.setShown, self:GetChecked() and true or false) end)
		page:SetScript("OnShow", function() cb:SetChecked(cfg.isShown()) end)
	end

	local last = cb or n
	local function Btn(text, fn)
		local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
		b:SetSize(200, 24)
		b:SetText(text)
		b:SetPoint("TOPLEFT", last, "BOTTOMLEFT", (cb and last == cb) and 4 or 0, -12)
		b:SetScript("OnClick", function() CloseOptions(); Guard("the options page", fn) end)
		last = b
	end
	if cfg.main then Btn(cfg.main[1], cfg.main[2]) end
	if cfg.settings then Btn("Open settings", function() cfg.settings(nil) end) end
	Btn("What each Pal does", function() Kit.GuideOpen() end)

	local category = Settings.RegisterCanvasLayoutCategory(page, cfg.name)
	Settings.RegisterAddOnCategory(category)
	Kit.category = category
	return page
end

---------------------------------------------------------------------------
-- Main window: the game's own window frame (title bar, close button) with
-- tabs along the bottom edge, like the character and auction house windows.
-- cfg.name     global frame name
-- cfg.title    title bar text
-- cfg.width, cfg.height
-- cfg.pos      function returning the table the position is saved in (or nil)
-- cfg.tabs     optional { { key, "Text" }, ... }
-- cfg.onTab    function(key) when a tab is clicked
-- Returns the frame; f:SelectTab(key) marks a tab chosen, f:SetTabText(key, text).
---------------------------------------------------------------------------
local function SetTitleText(f, text)
	local kt = rawget(f, "kitTitle")
	if kt then kt:SetText(text) return end
	local t = (type(f.TitleText) == "table" and f.TitleText)
		or (type(f.TitleContainer) == "table" and f.TitleContainer.TitleText)
	if type(f.SetTitle) == "function" and pcall(f.SetTitle, f, text) then return end
	if not t then
		t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		t:SetPoint("TOP", 0, -6)
	end
	f.kitTitle = t
	t:SetText(text)
end

-- Tabs along the bottom edge of any frame f (the game's PanelTabButtonTemplate).
-- tabs = { { key, "Text" }, ... }; onTab(key) on click. Adds f:SelectTab(key),
-- f:SetTabText(key, text) and f:SetKitTitle(text).
function Kit.AddTabs(f, name, tabs, onTab)
	f.kitTabs = {}
	for i, t in ipairs(tabs or {}) do
		local okT, b = pcall(CreateFrame, "Button", name .. "Tab" .. i, f, "PanelTabButtonTemplate")
		if not okT or not b then
			b = CreateFrame("Button", name .. "Tab" .. i, f, "UIPanelButtonTemplate")
			b:SetSize(96, 22)
			b.fallback = true
		end
		b:SetID(i)
		b:SetText(t[2])
		b.key = t[1]
		if not b.fallback and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0) end
		if i == 1 then b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2)
		else b:SetPoint("TOPLEFT", f.kitTabs[i - 1], "TOPRIGHT", b.fallback and 2 or 3, 0) end
		b:SetScript("OnClick", function() if onTab then Guard("the window", onTab, t[1]) end end)
		f.kitTabs[i] = b
	end
	if #f.kitTabs > 0 then
		f.numTabs = #f.kitTabs
		f.Tabs = f.kitTabs
		f.tabs = f.kitTabs
		if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, f, #f.kitTabs) end
	end

	function f:SetKitTitle(text) SetTitleText(self, text) end
	function f:SelectTab(key)
		for i, b in ipairs(self.kitTabs) do
			if b.key == key then
				if b.fallback then b:LockHighlight() elseif PanelTemplates_SetTab then pcall(PanelTemplates_SetTab, self, i) end
			elseif b.fallback then
				b:UnlockHighlight()
			end
		end
	end
	function f:SetTabText(key, text)
		for _, b in ipairs(self.kitTabs) do
			if b.key == key then
				b:SetText(text)
				if not b.fallback and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0) end
			end
		end
	end
end

function Kit.Window(cfg)
	local ok, f = pcall(CreateFrame, "Frame", cfg.name, UIParent, "ButtonFrameTemplate")
	if ok and f then
		if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
		if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
		if type(f.Inset) == "table" then f.Inset:Hide() end
		SetTitleText(f, cfg.title)
	else
		f = CreateFrame("Frame", cfg.name, UIParent, "BackdropTemplate")
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		end
		f.kitTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.kitTitle:SetPoint("TOP", 0, -8)
		f.kitTitle:SetText(cfg.title)
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -2, -2)
	end
	f:SetSize(cfg.width, cfg.height)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local store = cfg.pos and cfg.pos()
		if store then
			local p, _, rp, x, y = self:GetPoint()
			store.pos = { p, rp, x, y }
		end
	end)
	local store = cfg.pos and cfg.pos()
	local pos = store and store.pos
	f:ClearAllPoints()
	if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER") end

	Kit.AddTabs(f, cfg.name, cfg.tabs, cfg.onTab)
	if UISpecialFrames then table.insert(UISpecialFrames, cfg.name) end
	return f
end

---------------------------------------------------------------------------
-- Pal guide: a window that lists each installed Pal, what it does and how to
-- open it. It shows by itself a few seconds after the first login with the
-- Pals, and again only when a new Pal is added (a box turns that off). The ?
-- on any Pal's settings menu and a button on its Esc > Options > AddOns page
-- open it any time.
-- Every Pal carries this code, so it needs no extra addon. The Pals meet in
-- the global table PalGuide: each one adds itself to the list there, and the
-- newest copy of this code draws the window. Which Pals were seen is saved in
-- every Pal's own saved table (field palGuide), so removing one Pal loses
-- nothing.
--   Kit.GuideAdd(e)   e.name, e.notes, e.howTo (leave out: made from main/
--                     settings), e.main = { "Open X", fn }, e.settings = fn
--   Kit.GuideOpen()   open the guide
---------------------------------------------------------------------------
local GUIDE_V = 1
local G = rawget(_G, "PalGuide")
if type(G) ~= "table" then
	G = { v = 0, list = {} }
	_G.PalGuide = G
end

-- This Pal's saved table, found by the name in its .toc.
local function SavedTable()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if type(get) ~= "function" or not addonName then return end
	for _, key in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
		local ok, v = pcall(get, addonName, key)
		if ok and type(v) == "string" then
			for n in v:gmatch("[%w_]+") do
				local t = rawget(_G, n)
				if type(t) == "table" then return t end
			end
		end
	end
end

local function Lower1(s) return (s:gsub("^%u", string.lower)) end

function Kit.GuideAdd(e)
	if type(e) ~= "table" or type(e.name) ~= "string" then return end
	local main = type(e.main) == "table" and type(e.main[2]) == "function" and e.main or nil
	local settings = type(e.settings) == "function" and e.settings or nil
	local how = e.howTo
	if not how then
		if main and settings then
			how = ("Minimap button: left-click to %s, right-click for settings."):format(Lower1(main[1]))
		elseif main then
			how = ("Minimap button: left-click to %s."):format(Lower1(main[1]))
		elseif settings then
			how = "Minimap button: left-click for settings."
		end
	end
	local entry = {
		name = e.name, notes = e.notes or "", howTo = how, icon = e.icon or Kit.ICON,
		open = main and main[2] or (settings and function() settings(nil) end),
		openTip = main and main[1] or (settings and "Open settings"),
		store = e.store or SavedTable,
	}
	for i, old in ipairs(G.list) do
		if old.name == e.name then G.list[i] = entry return entry end
	end
	G.list[#G.list + 1] = entry
	return entry
end

-- Pals seen before (by name), and whether the box "show when I add a Pal" is off.
local function GuideSeen()
	local seen, quiet = {}, false
	for _, e in ipairs(G.list) do
		local ok, t = pcall(e.store)
		local pg = ok and type(t) == "table" and rawget(t, "palGuide")
		if type(pg) == "table" then
			if type(pg.seen) == "table" then
				for k, v in pairs(pg.seen) do if v then seen[k] = true end end
			end
			if pg.quiet then quiet = true end
		end
	end
	return seen, quiet
end

-- Write the seen list (and the box) into every Pal's saved table.
local function GuideSave(quiet)
	local seen, wasQuiet = GuideSeen()
	if quiet == nil then quiet = wasQuiet end
	for _, e in ipairs(G.list) do seen[e.name] = true end
	for _, e in ipairs(G.list) do
		local ok, t = pcall(e.store)
		if ok and type(t) == "table" then
			local copy = {}
			for k in pairs(seen) do copy[k] = true end
			t.palGuide = { seen = copy, quiet = quiet or nil }
		end
	end
end

local GW, GH = 480, 520

local function GuideRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(32, 32)
	r.icon:SetPoint("TOPLEFT", 4, -8)
	if r.icon.SetTexCoord then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 0)
	r.name:SetJustifyH("LEFT")
	r.notes = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.notes:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
	r.notes:SetJustifyH("LEFT")
	r.how = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.how:SetPoint("TOPLEFT", r.notes, "BOTTOMLEFT", 0, -4)
	r.how:SetJustifyH("LEFT")
	r.how:SetTextColor(0.65, 0.65, 0.65)
	r.open = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	r.open:SetSize(68, 22)
	r.open:SetPoint("TOPRIGHT", -4, -8)
	r.open:SetText("Open")
	r.open:SetScript("OnEnter", function(self)
		if not self.tip then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tip, 1, 1, 1)
		GameTooltip:Show()
	end)
	r.open:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r.line = r:CreateTexture(nil, "ARTWORK")
	r.line:SetColorTexture(1, 0.82, 0, 0.2)
	r.line:SetHeight(1)
	r.line:SetPoint("BOTTOMLEFT", 4, 0)
	r.line:SetPoint("BOTTOMRIGHT", -4, 0)
	return r
end

local function TextHeight(fs, fallback)
	local ok, h = pcall(fs.GetStringHeight, fs)
	h = ok and tonumber(h)
	return (h and h > 0) and h or fallback
end

local guide
local function BuildGuide()
	local f = Kit.Window({ name = "PalGuideFrame", title = "Your Pals", width = GW, height = GH })
	f.intro = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.intro:SetPoint("TOPLEFT", 16, -32)
	f.intro:SetWidth(GW - 32)
	f.intro:SetJustifyH("LEFT")

	local ok, sf = pcall(CreateFrame, "ScrollFrame", "PalGuideFrameScroll", f, "UIPanelScrollFrameTemplate")
	if not ok or not sf then
		sf = CreateFrame("ScrollFrame", "PalGuideFrameScroll", f)
		sf:EnableMouseWheel(true)
		sf:SetScript("OnMouseWheel", function(self, d)
			local max = self:GetVerticalScrollRange() or 0
			self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * 40)))
		end)
	end
	sf:SetPoint("TOPLEFT", 12, -84)
	sf:SetPoint("BOTTOMRIGHT", -32, 74)
	f.child = CreateFrame("Frame", nil, sf)
	f.child:SetSize(GW - 50, 10)
	sf:SetScrollChild(f.child)
	f.scroll = sf
	f.rows = {}

	f.footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.footer:SetPoint("BOTTOMLEFT", 16, 40)
	f.footer:SetWidth(GW - 32)
	f.footer:SetJustifyH("LEFT")
	f.footer:SetText("See this again: click the ? at the top of any Pal's settings menu, or Esc > Options > AddOns and pick a Pal.")

	f.box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.box:SetSize(24, 24)
	f.box:SetPoint("BOTTOMLEFT", 12, 8)
	local bl = f.box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bl:SetPoint("LEFT", f.box, "RIGHT", 2, 0)
	bl:SetText("Show this again when I add a new Pal")
	f.box:SetScript("OnClick", function(self) GuideSave(not self:GetChecked()) end)

	local done = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	done:SetSize(100, 24)
	done:SetPoint("BOTTOMRIGHT", -12, 10)
	done:SetText("Got it")
	done:SetScript("OnClick", function() f:Hide() end)
	f.done = done

	-- however it is closed (Got it, the X, Escape), the Pals listed now count as seen
	f:SetScript("OnHide", function() Guard("the Pal guide", GuideSave) end)
	return f
end

-- new: names to mark "New"; first: nothing was seen before.
local function GuideOpen(new, first)
	guide = guide or BuildGuide()
	local f = guide
	local isNew = {}
	for _, n in ipairs(new or {}) do isNew[n] = true end
	local list = {}
	for _, e in ipairs(G.list) do list[#list + 1] = e end
	table.sort(list, function(a, b) return a.name < b.name end)

	local intro
	if first then
		intro = "Welcome! Here is what each of your Pals does and how to open it. Each Pal has its own button on the edge of the minimap."
	elseif new and #new > 0 then
		table.sort(new)
		intro = ("New since last time: %s. Here is what it does and how to open it."):format(table.concat(new, ", "))
	else
		intro = ("You have %d Pal%s. Here is what each one does and how to open it."):format(#list, #list == 1 and "" or "s")
	end
	for _, e in ipairs(list) do
		if e.name == "DockPal" then
			intro = intro .. " DockPal keeps the other Pal buttons inside its own button: left-click it to see them."
			break
		end
	end
	f.intro:SetText(intro)

	local w = GW - 50
	local y = 0
	for i, e in ipairs(list) do
		local r = f.rows[i] or GuideRow(f.child)
		f.rows[i] = r
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetWidth(w)
		r.icon:SetTexture(e.icon)
		r.name:SetText(isNew[e.name] and (e.name .. "  |cff55ff55New|r") or e.name)
		r.notes:SetWidth(w - 46 - 78)
		r.notes:SetText(e.notes)
		r.how:SetWidth(w - 46 - 78)
		r.how:SetText(e.howTo or "")
		r.open.tip = e.openTip
		r.open:SetShown(e.open and true or false)
		r.open:SetScript("OnClick", function() if e.open then Guard("the Pal guide", e.open) end end)
		local h = 8 + 14 + 4 + TextHeight(r.notes, 24) + 4 + TextHeight(r.how, 12) + 10
		h = math.max(h, 50)
		r:SetHeight(h)
		r:Show()
		y = y + h
	end
	for i = #list + 1, #f.rows do f.rows[i]:Hide() end
	f.child:SetHeight(math.max(y, 10))
	if f.scroll.SetVerticalScroll then f.scroll:SetVerticalScroll(0) end

	local _, quiet = GuideSeen()
	f.box:SetChecked(not quiet)
	f:Show()
	if f.Raise then f:Raise() end
end

-- After login: open the guide if a Pal on the list has not been seen yet.
local function GuideAuto()
	if #G.list == 0 then return end
	local seen, quiet = GuideSeen()
	if quiet then return end
	local new = {}
	for _, e in ipairs(G.list) do if not seen[e.name] then new[#new + 1] = e.name end end
	if #new == 0 then return end
	G.Open(new, next(seen) == nil)
end

-- The newest copy of this code draws the window for every Pal.
if GUIDE_V > (tonumber(G.v) or 0) then
	G.v, G.Open, G.Auto = GUIDE_V, GuideOpen, GuideAuto
end

function Kit.GuideOpen()
	if G.Open then Guard("the Pal guide", G.Open) end
end

-- One login watcher for all the Pals (the first one loaded makes it).
if not G.watch and CreateFrame then
	local ok, ev = pcall(CreateFrame, "Frame")
	if ok and ev then
		G.watch = ev
		ev:RegisterEvent("PLAYER_LOGIN")
		ev:SetScript("OnEvent", function(self, event)
			if event == "PLAYER_REGEN_ENABLED" then self:UnregisterEvent("PLAYER_REGEN_ENABLED") end
			local function Try()
				if InCombatLockdown and InCombatLockdown() then
					self:RegisterEvent("PLAYER_REGEN_ENABLED")
					return
				end
				if G.Auto then
					local okA, err = pcall(G.Auto)
					if not okA and geterrorhandler then geterrorhandler()(err) end
				end
			end
			if event == "PLAYER_LOGIN" and C_Timer and C_Timer.After then C_Timer.After(5, Try) else Try() end
		end)
	end
end
