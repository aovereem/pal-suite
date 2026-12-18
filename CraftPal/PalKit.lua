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
--   Kit.Window / Kit.AddTabs        the game's window with bottom tabs
--   Kit.Inset, Section, Row, Money, Badge, Trend, Fact, Note, Empty, Footer
--                        what goes inside a window (see "The Pal look" below)
--   Kit.Comm / Kit.GuildShare   sharing with other players' Pals (end of file)
--   Kit.Tip (global PalTip)     shared item-tooltip layout + Shift line (end of file)
-- Click rules for every Pal's minimap button: left-click = main window (or the
-- menu when there is no window), right-click = settings, drag = move it.
local addonName, ns = ...
local Kit = {}
ns.Kit = Kit

-- Close buttons. The game's own X hides its window through HideUIPanel, which
-- in combat goes through a protected frame and is blocked for addon windows
-- (a player couldn't close DropPal mid-fight, 2026-12-12). Hiding our own plain
-- frame directly always works, in or out of combat.
function Kit.CloseButton(btn, frame)
	if type(btn) == "table" and btn.SetScript then
		btn:SetScript("OnClick", function() frame:Hide() end)
	end
end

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
--              { column = true } starts a second column (long menus);
--              { advanced = true }: the rows after it go behind an "Advanced..." row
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
	-- { advanced = true } in cfg.items: every row after it moves to a second,
	-- smaller menu behind one "Advanced..." row (settings most people never change).
	for i, item in ipairs(cfg.items) do
		if item.advanced then
			local main, adv = {}, {}
			for j, it in ipairs(cfg.items) do
				if j < i then main[#main + 1] = it elseif j > i then adv[#adv + 1] = it end
			end
			local sub
			main[#main + 1] = { "Advanced...", function() return "|cffffffff>|r" end,
				function()
					sub:Toggle(menu.frame)
					local m = menu.frame
					if sub.frame and m and m.GetFrameStrata then sub.frame:SetFrameStrata(m:GetFrameStrata()) end
				end,
				"Settings most people never change." }
			local after = cfg.after
			sub = Kit.Menu({ name = (cfg.name or "PalMenu") .. "Advanced",
				title = (cfg.title or cfg.name or "") .. " (advanced)", width = cfg.width, icon = cfg.icon,
				items = adv, after = function()
					if after then after() end
					if menu.Refresh then menu.Refresh() end
				end })
			menu.advanced = sub
			cfg = setmetatable({ items = main }, { __index = cfg })
			break
		end
	end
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
		Kit.CloseButton(close, m)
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
		m:SetScript("OnHide", function()
			local sub = menu.advanced
			if sub and sub.frame then sub.frame:Hide() end
		end)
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
-- cfg.portrait  true keeps the round picture at the top left (Kit.Portrait sets it)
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
		if not cfg.portrait and ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
		if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
		if type(f.Inset) == "table" then f.Inset:Hide() end
		SetTitleText(f, cfg.title)
		local name = cfg.name and (cfg.name .. "CloseButton")
		Kit.CloseButton(rawget(f, "CloseButton") or (name and _G[name]), f)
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
		Kit.CloseButton(close, f)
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
-- The Pal look for what goes inside a window (a player, 2026-12-13): Apple's
-- rules (one point per screen, the deciding number biggest and lined up,
-- details on hover) in the game's own look. Class Pals (WarlockPal...) keep
-- their class flavour and don't have to use these.
--   Kit.C / Kit.Color(kind, text)   the five colours, one meaning each:
--       gold = headings, white = the numbers you read, grey = labels and
--       notes, good = green (upgrade, profit), bad = red (act on it)
--   Kit.Inset(parent)               grey sunken panel that groups things
--   Kit.Section(parent, text, w)    gold heading with a faint line under it
--   Kit.Row(parent, w)              label left (grey), value right (white);
--                                   row:Set(label, value, kind, tip)
--   Kit.Money(parent)               gold / silver / copper in their own
--                                   right-aligned columns so prices line up;
--                                   m:Set(copper, kind). Kit.MONEY_W wide.
--   Kit.Badge(kind, text)           "up" / "down" / "best" / "warn" as text
--   Kit.Trend(now, before)          rising / falling badge (10% or more), "" if steady
--   Kit.Fact(label, value)          "label value" for footers and status lines
--   Kit.Note(parent, text, w)       small grey text, wraps
--   Kit.Empty(parent, title, text)  what an empty list says: why, and what to do
--   Kit.Footer(f)                   the summary line along the bottom of a window
---------------------------------------------------------------------------
Kit.C = {
	gold = { 1, 0.82, 0 }, white = { 1, 1, 1 }, label = { 0.8, 0.8, 0.8 }, grey = { 0.62, 0.62, 0.62 },
	good = { 0.12, 1, 0 }, bad = { 1, 0.35, 0.35 },
}
Kit.HEX = { gold = "ffffd100", white = "ffffffff", label = "ffcccccc", grey = "ff9d9d9d", good = "ff1eff00", bad = "ffff5a5a" }

function Kit.Color(kind, text)
	return "|c" .. (Kit.HEX[kind] or Kit.HEX.white) .. tostring(text) .. "|r"
end

local function Paint(fs, kind)
	local c = Kit.C[kind] or Kit.C.white
	fs:SetTextColor(c[1], c[2], c[3])
end
Kit.Paint = Paint

function Kit.Inset(parent)
	local ok, f = pcall(CreateFrame, "Frame", nil, parent, "InsetFrameTemplate")
	if ok and f then return f end
	f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0, 0, 0, 0.5)
		f:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
	end
	return f
end

-- A gold heading (optionally with an icon) and a faint gold line. 20 px tall.
function Kit.Section(parent, text, width, icon)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width or 200, 20)
	local x = 2
	if icon then
		f.icon = f:CreateTexture(nil, "ARTWORK")
		f.icon:SetSize(16, 16)
		f.icon:SetPoint("LEFT", 2, 1)
		f.icon:SetTexture(icon)
		f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		x = 22
	end
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.text:SetPoint("LEFT", x, 1)
	f.text:SetText(text or "")
	f.line = f:CreateTexture(nil, "ARTWORK")
	f.line:SetColorTexture(1, 0.82, 0, 0.25)
	f.line:SetPoint("BOTTOMLEFT", 0, 0)
	f.line:SetPoint("BOTTOMRIGHT", 0, 0)
	f.line:SetHeight(1)
	function f:SetText(t) self.text:SetText(t) end
	return f
end

local function RowTip(self)
	local tip = rawget(self, "tip")
	if not tip then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if type(tip) == "function" then
		tip(GameTooltip, self)
	else
		GameTooltip:SetText(tip[1] or "", 1, 1, 1)
		for i = 2, #tip do GameTooltip:AddLine(tip[i], 0.8, 0.8, 0.8, true) end
	end
	GameTooltip:Show()
end

-- label left in light grey, value right in white. 16 px tall.
-- row:Set(label, value, kind, tip): kind colours the value (good, bad,
-- grey...); tip = { "Title", "line", ... } or function(tooltip, row).
function Kit.Row(parent, width)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(width or 200, 16)
	r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.label:SetPoint("LEFT", 4, 0)
	r.label:SetJustifyH("LEFT")
	Paint(r.label, "label")
	r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.value:SetPoint("RIGHT", -4, 0)
	r.value:SetJustifyH("RIGHT")
	r:EnableMouse(true)
	r:SetScript("OnEnter", RowTip)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	function r:Set(label, value, kind, tip)
		self.label:SetText(label or "")
		self.value:SetText(value == nil and "-" or tostring(value))
		Paint(self.value, kind or "white")
		self.tip = tip
	end
	return r
end

-- Money in three right-aligned columns: 1,234g | 05s | 07c. Leading zero
-- parts are left blank, so 45s 10c sits under the silver of 12g 05s 00c.
local COIN_TEX = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:1:0|t"
local COL_W = { 48, 30, 30 }
Kit.MONEY_W = COL_W[1] + COL_W[2] + COL_W[3]
function Kit.Money(parent, font)
	local m = CreateFrame("Frame", nil, parent)
	m:SetSize(Kit.MONEY_W, 16)
	m.cols = {}
	local x = 0
	for i = 3, 1, -1 do
		local fs = m:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
		fs:SetJustifyH("RIGHT")
		fs:SetWidth(COL_W[i])
		fs:SetPoint("RIGHT", -x, 0)
		x = x + COL_W[i]
		m.cols[i] = fs
	end
	function m:Set(copper, kind)
		copper = tonumber(copper)
		local c = Kit.C[kind] or Kit.C.white
		for _, fs in ipairs(self.cols) do fs:SetText(""); fs:SetTextColor(c[1], c[2], c[3]) end
		if not copper then self.cols[3]:SetText("-") return end
		copper = math.floor(math.abs(copper) + 0.5) * (copper < 0 and -1 or 1)
		local neg = copper < 0
		if neg then copper = -copper end
		local g, s, cp = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
		local sign = neg and "-" or ""
		if g > 0 then
			self.cols[1]:SetText(sign .. Thousands(g) .. COIN_TEX:format("Gold"))
			self.cols[2]:SetText(("%02d"):format(s) .. COIN_TEX:format("Silver"))
			self.cols[3]:SetText(("%02d"):format(cp) .. COIN_TEX:format("Copper"))
		elseif s > 0 then
			self.cols[2]:SetText(sign .. s .. COIN_TEX:format("Silver"))
			self.cols[3]:SetText(("%02d"):format(cp) .. COIN_TEX:format("Copper"))
		else
			self.cols[3]:SetText(sign .. cp .. COIN_TEX:format("Copper"))
		end
	end
	return m
end

-- Badges are plain text, so they work in rows, tooltips and chat alike.
local ARROW_UP = "|TInterface\\Buttons\\Arrow-Up-Up:0:0:0:-2|t"
local ARROW_DOWN = "|TInterface\\Buttons\\Arrow-Down-Up:0:0:0:2|t"
local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t"
local WARN = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:0|t"
function Kit.Badge(kind, text)
	text = text and tostring(text) or ""
	if kind == "up" then return ARROW_UP .. Kit.Color("good", text)
	elseif kind == "down" then return ARROW_DOWN .. Kit.Color("bad", text)
	elseif kind == "best" then return TICK .. Kit.Color("gold", text ~= "" and text or "BiS")
	elseif kind == "warn" then return WARN .. Kit.Color("bad", text) end
	return Kit.Color("grey", text)
end

-- Rising / falling when the price moved 10% or more; steady says nothing.
function Kit.Trend(now, before, limit)
	now, before = tonumber(now), tonumber(before)
	if not now or not before or before <= 0 then return "" end
	local ch = now / before - 1
	limit = limit or 0.10
	if ch >= limit then return Kit.Badge("up", "rising") end
	if ch <= -limit then return Kit.Badge("down", "falling") end
	return ""
end

function Kit.Fact(label, value, kind)
	return Kit.Color("grey", label) .. " " .. Kit.Color(kind or "white", value)
end

function Kit.Note(parent, text, width)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	Paint(fs, "grey")
	fs:SetJustifyH("LEFT")
	if width then fs:SetWidth(width) end
	fs:SetText(text or "")
	return fs
end

-- An empty list says why it's empty and what to do about it.
function Kit.Empty(parent, title, text)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", 20, -40)
	f:SetPoint("TOPRIGHT", -20, -40)
	f:SetHeight(60)
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOP", 0, 0)
	f.title:SetText(title or "")
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.text:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
	f.text:SetWidth(320)
	Paint(f.text, "grey")
	f.text:SetText(text or "")
	function f:Set(t, s) self.title:SetText(t or ""); self.text:SetText(s or "") end
	f:Hide()
	return f
end

-- The one summary line along the bottom of a Kit.Window (above its tabs).
-- Fill it with Kit.Fact pieces joined by spaces.
function Kit.Footer(f, x)
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	fs:SetPoint("BOTTOMLEFT", x or 16, 12)
	fs:SetJustifyH("LEFT")
	Paint(fs, "label")
	f.kitFooter = fs
	return fs
end

-- The round picture at the top left of a Kit.Window made with portrait = true:
-- a unit ("player", "target") or a texture path.
function Kit.Portrait(f, what)
	local tex = rawget(f, "portrait") or (type(rawget(f, "PortraitContainer")) == "table" and f.PortraitContainer.portrait)
	if type(tex) ~= "table" then return end
	if type(what) == "string" and not what:find("\\") then
		if SetPortraitTexture then pcall(SetPortraitTexture, tex, what) end
	elseif SetPortraitToTexture then
		pcall(SetPortraitToTexture, tex, what)
	elseif tex.SetTexture then
		tex:SetTexture(what)
	end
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

-- This Pal's saved table. Every Pal names it <Pal>DB; the game does not let
-- addons read the SavedVariables line of a .toc, so that is only a fallback.
local function SavedTable()
	if not addonName then return end
	local t = rawget(_G, addonName .. "DB")
	if type(t) == "table" then return t end
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if type(get) ~= "function" then return end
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

---------------------------------------------------------------------------
-- Sharing between players: the one way every Pal talks to other players'
-- Pals (a player, 2026-12-16: "all pals sharing via a consistent method").
--   Kit.Comm.New(cfg)   one hidden addon-message line for a Pal:
--       cfg.prefix      addon message prefix (16 characters at most)
--       cfg.channel     "GUILD" (guild only) or "GROUP" (party, raid or instance group)
--       cfg.canSend     function -> false while the Pal's share switch is off (optional)
--       cfg.onMessage   function(who "Name-Realm", text, channel, short name)
--                       only for this prefix and channel, never your own echo
--       cfg.gap         seconds between messages (default 1); messages wait
--                       in combat and while the game blocks addon messages,
--                       and a throttled one is tried again 3 s later
--       cfg.onIdle      function() when everything queued has gone out (optional)
--     net:Init()  start listening;  net:Send(text) queue one message;  net:Queued() -> n
--     net:Clear() drop the queue;  net:Receive(prefix, text, channel, sender) what the event calls
--   Kit.GuildShare.New(cfg) every guildie's data as one snapshot each, on top
--       of Kit.Comm: see below.
-- Every Pal with sharing has one "Share with my guild" (or "... my group")
-- switch, on by default; only players running the same Pal see the data.
---------------------------------------------------------------------------
do
local CM = {}
Kit.Comm = CM

local function Secret(v) return type(issecretvalue) == "function" and issecretvalue(v) or false end
local function Clean(v) if Secret(v) then return nil end return v end
local function Now() return (GetTime and GetTime()) or 0 end
CM.Clean = Clean

function CM.Realm()
	local r = GetNormalizedRealmName and GetNormalizedRealmName()
	if not r or r == "" then r = (GetRealmName and GetRealmName() or ""):gsub("[%s%-]", "") end
	return r
end
-- everyone is keyed "Name-Realm", the way addon messages name their sender
function CM.Full(name)
	name = Clean(name)
	if type(name) ~= "string" or name == "" then return nil end
	if name:find("-", 1, true) then return name end
	return name .. "-" .. CM.Realm()
end
function CM.NamePart(full) return ((full or ""):match("^([^-]+)") or ""):lower() end
-- your own messages come back with the server's realm spelling: compare names only
function CM.IsMe(who) return who ~= nil and CM.NamePart(who) == (UnitName("player") or ""):lower() end
function CM.Short(full)
	if not full then return "?" end
	local name, realm = full:match("^([^-]+)-(.+)$")
	if name and realm == CM.Realm() then return name end
	return full
end

local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
function CM.Enc(n)
	n = math.floor(tonumber(n) or 0)
	if n <= 0 then return "0" end
	local s = ""
	while n > 0 do
		local r = n % 36
		s = DIGITS:sub(r + 1, r + 1) .. s
		n = (n - r) / 36
	end
	return s
end
function CM.Dec(s) return (s and s ~= "") and tonumber(s, 36) or nil end
function CM.Hash(s)
	local h = #s
	for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483629 end
	return CM.Enc(h)
end

-- where a GROUP message goes right now, or nil when you're not in a group
function CM.GroupChannel()
	local inst = LE_PARTY_CATEGORY_INSTANCE or 2
	if IsInGroup then
		local ok, v = pcall(IsInGroup, inst)
		if ok and Clean(v) then return "INSTANCE_CHAT" end
	end
	if IsInRaid and Clean(IsInRaid()) then return "RAID" end
	if IsInGroup and Clean(IsInGroup()) then return "PARTY" end
end
local GROUP = { PARTY = true, RAID = true, INSTANCE_CHAT = true }

-- the guild roster: who is online, levels, classes
local roster, rosterCount = {}, 0
function CM.UpdateRoster()
	if not (GetNumGuildMembers and GetGuildRosterInfo) then return end
	local n = GetNumGuildMembers() or 0
	local fresh = {}
	for i = 1, n do
		local name, _, _, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
		local full = CM.Full(name)
		if full then fresh[full] = { online = Clean(online) and true or false, class = Clean(class), level = Clean(level) } end
	end
	roster, rosterCount = fresh, n
end
function CM.RosterName(who)
	if not who then return nil end
	if roster[who] then return who end
	local part = CM.NamePart(who)
	for name in pairs(roster) do if CM.NamePart(name) == part then return name end end
end
local function R(who) return roster[who] or roster[CM.RosterName(who) or ""] end
function CM.RosterInfo(who) return R(who) end
function CM.Online(who)
	if CM.IsMe(who) then return true end
	local r = R(who)
	return r and r.online or false
end
function CM.InGuild(who)
	if rosterCount == 0 or CM.IsMe(who) then return true end
	return CM.RosterName(who) ~= nil
end
function CM.GuildKey()
	if not (IsInGuild and IsInGuild()) then return nil end
	local g = Clean(GetGuildInfo("player"))
	if type(g) ~= "string" or g == "" then return nil end
	return g .. "-" .. CM.Realm()
end

local Net = {}
Net.__index = Net

local BURST = 4 -- the game lets a few messages through at once, then about one a second

function CM.New(cfg)
	return setmetatable({ cfg = cfg, queue = {}, head = 1, waitUntil = 0, tokens = BURST, status = { sent = 0, received = 0, heard = 0 } }, Net)
end

function Net:Where()
	if self.cfg.channel == "GROUP" then return CM.GroupChannel() end
	return (IsInGuild and IsInGuild()) and "GUILD" or nil
end

function Net:Queued() return #self.queue - self.head + 1 end

function Net:Clear()
	self.queue, self.head = {}, 1
	if type(self.ticker) == "table" and self.ticker.Cancel then self.ticker:Cancel() end
	self.ticker = nil
end

-- one message out: true = done with it (sent, or broken and dropped), false = try again later
function Net:Raw(text)
	local ch = self:Where()
	if not ch then return true end
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return true end
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, self.cfg.prefix, text, ch)
	if not ok then self.status.lastError = tostring(res); return true end
	res = Clean(res)
	-- older clients answer nothing/true/false, newer ones Enum.SendAddonMessageResult (0 = success)
	if res == nil or res == true or res == 0 then self.status.sent = self.status.sent + 1; return true end
	self.status.lastCode = res
	if res == 3 or res == 8 or res == false then return false end -- throttled
	return true
end

-- send what the tokens allow; false when sending has to stop for now
function Net:Refill()
	local now = Now()
	if self.lastFill and now > self.lastFill then
		self.tokens = math.min(BURST, self.tokens + (now - self.lastFill) / (self.cfg.gap or 1))
	end
	self.lastFill = now
end

function Net:Pump()
	self:Refill()
	if (self.cfg.canSend and not self.cfg.canSend()) or not self:Where() then
		self.queue, self.head = {}, 1
		return false
	end
	if Now() < self.waitUntil or (InCombatLockdown and InCombatLockdown()) then return false end
	if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown() then return false end
	while self.head <= #self.queue and self.tokens >= 1 do
		if self:Raw(self.queue[self.head]) then
			self.head = self.head + 1
			self.tokens = self.tokens - 1
		else
			self.waitUntil = Now() + 3 -- throttled: the same message again shortly
			self.tokens = 0
			return false
		end
	end
	return true
end

-- every `gap` seconds: one more token, send, and say when the queue has emptied
function Net:Tick()
	local before = self.lastFill
	self:Refill()
	if before == self.lastFill then self.tokens = math.min(BURST, self.tokens + 1) end -- the clock didn't move (tests)
	self:Pump()
	if self.head > #self.queue then
		self:Clear()
		if self.cfg.onIdle then pcall(self.cfg.onIdle) end
	end
end

function Net:Send(text)
	if type(text) ~= "string" or text == "" then return false end
	if self.cfg.canSend and not self.cfg.canSend() then return false end
	if not self:Where() then return false end
	self.queue[#self.queue + 1] = text
	self:Pump()
	if not self.ticker and C_Timer and C_Timer.NewTicker then
		self.ticker = C_Timer.NewTicker(self.cfg.gap or 1, function() pcall(self.Tick, self) end) or true
	end
	return true
end

function Net:Receive(prefix, text, channel, sender)
	if Clean(prefix) ~= self.cfg.prefix then return end
	text, channel = Clean(text), Clean(channel)
	if type(text) ~= "string" then return end
	if self.cfg.channel == "GROUP" then
		if not GROUP[channel] then return end
	elseif channel ~= "GUILD" then return end
	local who = CM.Full(sender)
	if not who or CM.IsMe(who) then return end
	self.status.heard = (self.status.heard or 0) + 1
	if self.cfg.onMessage then self.cfg.onMessage(who, text, channel, (who:match("^([^-]+)"))) end
end

function Net:Init()
	if self.frame then return end
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, self.cfg.prefix)
	elseif RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix, self.cfg.prefix) end
	local f = CreateFrame("Frame")
	self.frame = f
	pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
	if self.cfg.channel ~= "GROUP" then pcall(f.RegisterEvent, f, "GUILD_ROSTER_UPDATE") end
	f:SetScript("OnEvent", function(_, event, ...)
		if event == "GUILD_ROSTER_UPDATE" then
			pcall(CM.UpdateRoster)
			if self.cfg.onRoster then pcall(self.cfg.onRoster) end
			return
		end
		local ok, err = pcall(self.Receive, self, ...)
		if not ok then self.status.lastError = tostring(err) end
	end)
	-- no ticker on this client: pump from OnUpdate instead
	if not (C_Timer and C_Timer.NewTicker) then
		local acc = 0
		f:SetScript("OnUpdate", function(_, elapsed)
			acc = acc + (elapsed or 0)
			if acc < (self.cfg.gap or 1) then return end
			acc = 0
			if self.head <= #self.queue or self.ticker then pcall(self.Tick, self) end
		end)
	end
end
end

---------------------------------------------------------------------------
-- Kit.GuildShare: every guildie's data as one snapshot each, kept per guild.
--   local share = ns.Kit.GuildShare.New({
--       prefix  = "GroupPalG", version = "0.7.0",
--       root    = function() return db.guild end,  -- root.guilds[guild-realm].members[who] = { t, hash, ver, p }
--       enabled = function() return db.settings.guildShare end, -- off: you still receive, you don't send
--       build   = function() return payloadString end,
--       parse   = function(payload) return table end,       -- stored as members[who].p
--       changed = function() end,
--   })
--   share:Init(); share:Hello() at login; share:Publish() when your data may have changed;
--   share:Members() -> { { who, p, online, me, level, class } }; share:Mine(); share:Forget()
-- Messages: V:<hash>:<ver> "mine is <hash>"; W "who's there?"; R:<who>:<hash> "<who>, send yours";
-- D:<hash>:<n>:<total>:<200 chars> the data, to the whole guild (same as CraftPal 1.0.3+).
---------------------------------------------------------------------------
do
local CM = Kit.Comm
local GS = setmetatable({}, { __index = CM }) -- GS.Full, GS.Short, GS.Enc... are Kit.Comm's
Kit.GuildShare = GS

local CHUNK, ANNOUNCE_GAP = 200, 120
local function After(s, fn) if C_Timer and C_Timer.After then C_Timer.After(s, fn) end end
local function Now() return (GetTime and GetTime()) or 0 end

local Share = {}
Share.__index = Share

function GS.New(cfg)
	local s = setmetatable({ cfg = cfg, asked = {}, incoming = {}, lastDump = {}, answered = {}, lastAnnounce = 0, versions = {} }, Share)
	s.net = CM.New({ prefix = cfg.prefix, channel = "GUILD", canSend = cfg.enabled,
		onMessage = function(who, text) s:OnMessage(who, text) end,
		onRoster = function() if cfg.changed then pcall(cfg.changed) end end })
	s.status = s.net.status
	return s
end

function Share:Init()
	self.net:Init()
	if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) elseif GuildRoster then pcall(GuildRoster) end
end

function Share:Guild()
	local key = CM.GuildKey()
	local root = key and self.cfg.root()
	if not root then return nil end
	root.guilds = root.guilds or {}
	local g = root.guilds[key]
	if not g then g = { members = {} }; root.guilds[key] = g end
	return g
end

function Share:Store(who, payload, hash, ver)
	local g = self:Guild()
	if not g or not who then return false end
	local ok, p = pcall(self.cfg.parse, payload)
	if not ok then return false end
	g.members[who] = { t = time(), hash = hash, ver = ver, p = p }
	if self.cfg.changed then pcall(self.cfg.changed) end
	return true
end

function Share:Forget()
	local key = CM.GuildKey()
	local root = self.cfg.root()
	if key and root and root.guilds then root.guilds[key] = nil end
	self:Publish(true)
end

function Share:Members()
	local g = self:Guild()
	local out = {}
	if not g then return out end
	for who, m in pairs(g.members) do
		if m.p and CM.InGuild(who) then
			local r = CM.RosterInfo(who)
			out[#out + 1] = { who = who, p = m.p, online = CM.Online(who), me = CM.IsMe(who),
				level = (r and tonumber(r.level)) or (m.p.lvl) or 0, class = m.p.cls or (r and r.class) }
		end
	end
	table.sort(out, function(a, b)
		if a.me ~= b.me then return a.me end
		if a.online ~= b.online then return a.online end
		return a.who < b.who
	end)
	return out
end

function Share:Mine()
	local g = self:Guild()
	local m = g and g.members[CM.Full(UnitName("player"))]
	return m and m.p
end

-- Rebuild your payload; tell the guild (at most every 2 min) when it changed.
function Share:Publish(force)
	local ok, payload = pcall(self.cfg.build)
	if not ok or type(payload) ~= "string" then return end
	local hash = CM.Hash(payload)
	local changed = hash ~= self.myHash
	self.myHash = hash
	local g, me = self:Guild(), CM.Full(UnitName("player"))
	if g then
		for who in pairs(g.members) do if who ~= me and CM.IsMe(who) then g.members[who] = nil end end
		if force or changed or not g.members[me] or g.members[me].hash ~= hash then self:Store(me, payload, hash, self.cfg.version) end
	end
	if changed and self.ready then self:Announce() end
	return payload, hash
end

function Share:SendVersion()
	if not self.myHash then self:Publish() end
	if not self.myHash then return end
	self.lastAnnounce = Now()
	self.net:Send(("V:%s:%s"):format(self.myHash, self.cfg.version or "0"))
end

function Share:Announce()
	if self.announcePending then return end
	self.announcePending = true
	After(math.max(5, ANNOUNCE_GAP - (Now() - self.lastAnnounce)), function()
		self.announcePending = false
		pcall(self.SendVersion, self)
	end)
end

function Share:Hello()
	self.ready = true
	self:Publish()
	self:SendVersion()
	self.net:Send("W")
	self.status.lastHello = time()
end

function Share:SendDump()
	if self.cfg.enabled and not self.cfg.enabled() then return end
	local payload, hash = self:Publish()
	if not payload then return end
	local now = Now()
	if self.lastDump.hash == hash and now - (self.lastDump.t or 0) < 30 then return end
	self.lastDump.hash, self.lastDump.t = hash, now
	local total = math.max(1, math.ceil(#payload / CHUNK))
	for n = 1, total do
		self.net:Send(("D:%s:%d:%d:%s"):format(hash, n, total, payload:sub((n - 1) * CHUNK + 1, n * CHUNK)))
	end
end

function Share:Wanted(who, hash)
	local g = self:Guild()
	local m = g and g.members[who]
	return not (m and m.hash == hash)
end

function Share:OnMessage(who, text)
	local kind = text:sub(1, 1)
	if kind == "V" then
		local hash, ver = text:match("^V:(%w+):?(.*)$")
		if not hash then return end
		self.versions[who] = ver
		if not self:Wanted(who, hash) or self.asked[who] == hash then return end
		self.asked[who] = hash
		After(1 + math.random() * 4, function()
			local inc = self.incoming[who]
			if self:Wanted(who, hash) and not (inc and inc.hash == hash) then self.net:Send(("R:%s:%s"):format(who, hash)) end
		end)
	elseif text == "W" then
		local now = Now()
		if self.answered.t and now - self.answered.t < 20 then return end
		self.answered.t = now
		After(1 + math.random() * 6, function() pcall(self.SendVersion, self) end)
	elseif kind == "R" then
		local target, hash = text:match("^R:([^:]+):(%w+)$")
		if target and CM.IsMe(target) then
			if self.lastDump.hash ~= hash then self.lastDump.t = nil end
			pcall(self.SendDump, self)
		end
	elseif kind == "D" then
		local hash, n, total, chunk = text:match("^D:(%w+):(%d+):(%d+):(.*)$")
		n, total = tonumber(n), tonumber(total)
		if not (hash and n and total and total >= 1 and total <= 200 and n >= 1 and n <= total) then return end
		if not self:Wanted(who, hash) then return end
		local inc = self.incoming[who]
		if not inc or inc.hash ~= hash or inc.total ~= total then
			inc = { hash = hash, total = total, parts = {}, got = 0 }
			self.incoming[who] = inc
		end
		if not inc.parts[n] then inc.parts[n] = chunk; inc.got = inc.got + 1 end
		if inc.got < total then return end
		self.incoming[who] = nil
		local payload = table.concat(inc.parts, "", 1, total)
		if CM.Hash(payload) ~= hash then self.asked[who] = nil return end
		self:Store(who, payload, hash, self.versions[who])
	end
end
end

---------------------------------------------------------------------------
-- Kit.Tip / global PalTip: shared item-tooltip layout (was PalTip.lua).
-- PalTip: the parts of an item tooltip every Pal shares. Part of PalKit, so every
-- Pal has it (WarlockPal's fork loads the same code from its PalTip.lua).
-- Whichever Pal loads first sets it up; a newer version upgrades it. It works the same with one Pal installed or all of them.
--   PalTip.More(tip, what)  this Pal has details behind Shift ("price details").
--                           One line at the very bottom of the tooltip then says
--                           "Hold Shift: price details, more drops", once.
--   PalTip.Shift()          is Shift held (show the details in your own section)
--   PalTip.Money(copper)    coins with silver and copper in fixed-width columns,
--                           so prices on the right line up under each other
--   PalTip.Pad(text, px)    right-align text in a column px wide
--   PalTip.PadRight(text, px)  left-align text in a column px wide
--   PalTip.Num(text)        a plain number on the right, its digits lined up
--                           with the copper digits of the prices above it
--   PalTip.Width(text)      how wide text is in the tooltip font (nil if unknown)
--   PalTip.Ask(id)          ask the game to load an item, at most once a minute per
--                           item (asking again and again for an item that never
--                           loads keeps the game busy and makes tooltips flicker)
--   PalTip.Failed(ok)       true for a GET_ITEM_INFO_RECEIVED that loaded nothing:
--                           don't redraw on those, or the redraw asks again
---------------------------------------------------------------------------
do
local function SetupPalTip(addonName)
local VERSION = 4

local P = rawget(_G, "PalTip")
if type(P) == "table" and (P.version or 0) >= VERSION then return end
P = type(P) == "table" and P or {}
_G.PalTip = P
P.version = VERSION
P.has = P.has or setmetatable({}, { __mode = "k" })    -- tip -> { "price details", ... }
P.hinted = P.hinted or setmetatable({}, { __mode = "k" })
P.keys = P.keys or {}                                    -- each Pal's "filled for this item" field
P.BLANK = "Interface\\AddOns\\" .. tostring(addonName) .. "\\PalTip"

function P.Shift() return IsShiftKeyDown and IsShiftKeyDown() and true or false end

-- A Pal's field that stops it filling the same tooltip twice; cleared before a redraw.
function P.Track(key) P.keys[key] = true end

function P.More(tip, what)
	if not tip then return end
	local list = P.has[tip]
	if not list then list = {}; P.has[tip] = list end
	for _, w in ipairs(list) do if w == what then return end end
	list[#list + 1] = what
end

---------------------------------------------------------------------------
-- Columns: measure text in the tooltip font, pad with an empty picture
---------------------------------------------------------------------------
local measure
function P.Width(text)
	if not measure then
		if type(CreateFrame) ~= "function" or not UIParent then return nil end
		local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
		if not ok or type(f) ~= "table" or type(f.CreateFontString) ~= "function" then return nil end
		if f.Hide then f:Hide() end
		measure = f:CreateFontString(nil, "OVERLAY")
		if type(measure) ~= "table" then measure = nil; return nil end
		local font = rawget(_G, "GameTooltipText")
		if font and measure.SetFontObject then pcall(measure.SetFontObject, measure, font) end
	end
	if type(measure.GetStringWidth) ~= "function" then return nil end
	measure:SetText(text or "")
	local w = measure:GetStringWidth()
	return type(w) == "number" and w > 0 and w or nil
end

local function Space(px)
	px = math.floor((px or 0) + 0.5)
	if px < 1 then return "" end
	return ("|T%s:1:%d|t"):format(P.BLANK, px)
end
P.Space = Space

function P.Pad(text, px)
	local w = px and P.Width(text)
	return w and (Space(px - w) .. text) or text
end

function P.PadRight(text, px)
	local w = px and P.Width(text)
	return w and (text .. Space(px - w)) or text
end

-- The widest of several texts (for a column), or nil.
function P.MaxWidth(list)
	local best
	for _, t in ipairs(list) do
		local w = P.Width(t)
		if w and (not best or w > best) then best = w end
	end
	return best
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

-- 10082 -> "1(g)  0(s) 82(c)": once a bigger coin shows, the smaller ones always
-- show too (0 included), each in a column as wide as "99", so the coin pictures
-- of every price in a tooltip sit under each other.
function P.Money(copper)
	copper = tonumber(copper)
	if not copper then return "-" end
	copper = math.floor(copper + 0.5)
	local neg = copper < 0
	if neg then copper = -copper end
	local g, s, c = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
	local cw, sw = P.Width("99" .. COPPER), P.Width("99" .. SILVER)
	local out
	if g > 0 then
		out = Thousands(g) .. GOLD .. " " .. P.Pad(s .. SILVER, sw) .. " " .. P.Pad(c .. COPPER, cw)
	elseif s > 0 then
		out = P.Pad(s .. SILVER, sw) .. " " .. P.Pad(c .. COPPER, cw)
	else
		out = P.Pad(c .. COPPER, cw)
	end
	return (neg and "-" or "") .. out
end

-- "21" ends where a price's copper number ends: the coin picture's room is left empty.
function P.Num(text)
	text = tostring(text or "")
	local w = P.Width(COPPER)
	return w and (text .. Space(w)) or text
end

---------------------------------------------------------------------------
-- The one Shift line, after every Pal has added its part
---------------------------------------------------------------------------
function P.Finish(tip)
	local list = tip and P.has[tip]
	if not list or #list == 0 or P.hinted[tip] or P.Shift() then return end
	P.hinted[tip] = true
	tip:AddLine("Hold Shift: " .. table.concat(list, ", "), 0.5, 0.5, 0.5)
	tip:Show()
end

---------------------------------------------------------------------------
-- Item loads: ask once a minute at most; failed loads are not news
---------------------------------------------------------------------------
P.asked = P.asked or {}
function P.Ask(id)
	if id == nil then return end
	local now = GetTime and GetTime() or 0
	local last = P.asked[id]
	if last and now - last < 60 then return end
	P.asked[id] = now
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
function P.Failed(ok) return ok == false end

---------------------------------------------------------------------------
-- Flicker watch: an item tooltip that keeps going back to "Retrieving item
-- information" is reported once a session (to the error list), with which items
-- were loading and which addon asked for them, so the cause can be found.
---------------------------------------------------------------------------
local function W() return P.watch end
local function Report(flips, secs)
	local w = W()
	if w.reported then return end
	w.reported = true
	local loads, n = {}, 0
	for id, c in pairs(w.gii) do loads[#loads + 1] = { id = id, c = c }; n = n + c.all end
	table.sort(loads, function(a, b) return a.c.all > b.c.all end)
	local parts = {}
	for i = 1, math.min(6, #loads) do
		local c = loads[i].c
		parts[#parts + 1] = ("%s x%d%s%s"):format(tostring(loads[i].id), c.all, c.fail > 0 and (" (" .. c.fail .. " failed)") or "",
			w.who[loads[i].id] and (" asked by " .. w.who[loads[i].id]) or "")
	end
	local msg = ("PalTip: an item tooltip flickered to \"Retrieving item information\" %d times in %.0fs. Item loads in the last 10s: %d%s. Tooltip data updates: %d."):format(
		flips, secs, n, #parts > 0 and (" (" .. table.concat(parts, "; ") .. ")") or "", w.tdu)
	if geterrorhandler then pcall(geterrorhandler(), msg) end
end
P.Report = Report

function P.Watch(tip, data)
	local w = W()
	if not w or w.reported or not tip then return end
	-- only flips of the SAME item count: sweeping the mouse over items the game
	-- hasn't loaded yet shows "Retrieving..." once per item, which is normal
	local id = type(data) == "table" and data.id or nil
	if id == nil and tip.GetItem then
		local ok, _, link = pcall(tip.GetItem, tip)
		id = ok and type(link) == "string" and link:match("item:(%d+)") or nil
	end
	id = id and tonumber(id) or id
	if id ~= w.id then w.id, w.was, w.flips, w.t0 = id, nil, 0, nil end
	local name = tip.GetName and tip:GetName()
	local line = name and rawget(_G, name .. "TextLeft1")
	local text = line and line.GetText and line:GetText()
	local secret = rawget(_G, "issecretvalue")
	if text == nil or (secret and secret(text)) then return end
	local retrieving = text == (rawget(_G, "RETRIEVING_ITEM_INFO") or "Retrieving item information")
	local now = GetTime and GetTime() or 0
	if w.was ~= nil and w.was ~= retrieving then
		if now - (w.t0 or 0) > 3 then w.t0, w.flips = now, 0 end
		w.flips = w.flips + 1
		if w.flips >= 6 then Report(w.flips, now - w.t0) end
	end
	w.was = retrieving
end

local function Cleared(tip)
	P.has[tip] = nil
	P.hinted[tip] = nil
end

-- Shift pressed or let go over an item that has details: draw it again.
function P.Redraw(tip)
	if not (tip and tip.IsShown and tip:IsShown() and P.has[tip]) then return end
	local owner = tip.GetOwner and tip:GetOwner()
	local protected = owner and owner.IsProtected and owner:IsProtected()
	if protected and InCombatLockdown and InCombatLockdown() then return end
	for key in pairs(P.keys) do tip[key] = nil end
	if tip.RefreshData then
		pcall(tip.RefreshData, tip)
	elseif owner and not protected and owner.GetScript then
		local onEnter = owner:GetScript("OnEnter")
		if onEnter then pcall(onEnter, owner) end
	end
end

if not P.started then
	P.started = true
	local tips = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }
	for _, name in ipairs(tips) do
		local tip = rawget(_G, name)
		if type(tip) == "table" and type(tip.HookScript) == "function" then
			pcall(tip.HookScript, tip, "OnTooltipCleared", function(self) Cleared(self) end)
		end
	end
	-- Added after every Pal's own part: Pals hook in up to PLAYER_LOGIN, this
	-- goes in on the frame after, so the line always comes last.
	local function AddLast()
		if P.added then return end
		P.added = true
		local TDP = rawget(_G, "TooltipDataProcessor")
		if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
			TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) pcall(P.Finish, tip); pcall(P.Watch, tip, data) end)
		else
			for _, name in ipairs(tips) do
				local tip = rawget(_G, name)
				if type(tip) == "table" and type(tip.HookScript) == "function" then
					tip:HookScript("OnTooltipSetItem", function(self) pcall(P.Finish, self); pcall(P.Watch, self) end)
				end
			end
		end
	end
	P.AddLast = AddLast
	if type(CreateFrame) == "function" then
		local f = CreateFrame("Frame")
		if type(f) == "table" and f.RegisterEvent then
			f:RegisterEvent("PLAYER_LOGIN")
			f:RegisterEvent("MODIFIER_STATE_CHANGED")
			f:SetScript("OnEvent", function(_, event, key)
				if event == "PLAYER_LOGIN" then
					if C_Timer and C_Timer.After then C_Timer.After(0, AddLast) else AddLast() end
				elseif key == "LSHIFT" or key == "RSHIFT" then
					P.Redraw(rawget(_G, "GameTooltip"))
					P.Redraw(rawget(_G, "ItemRefTooltip"))
				end
			end)
		end
	end
	if IsLoggedIn and IsLoggedIn() and C_Timer and C_Timer.After then C_Timer.After(0, AddLast) end
end

-- The flicker watch's counts (set up once, also when a newer copy upgrades an older one)
if not P.watch then
	P.watch = { gii = {}, who = {}, tdu = 0, flips = 0 }
	if type(CreateFrame) == "function" then
		local f = CreateFrame("Frame")
		if type(f) == "table" and f.RegisterEvent then
			pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED")
			pcall(f.RegisterEvent, f, "TOOLTIP_DATA_UPDATE")
			f:SetScript("OnEvent", function(_, event, id, ok)
				local w = P.watch
				if w.reported then return end
				local now = GetTime and GetTime() or 0
				if now - (w.since or 0) > 10 then w.since, w.gii, w.tdu = now, {}, 0 end -- counts cover the last 10s or so
				if event == "TOOLTIP_DATA_UPDATE" then w.tdu = w.tdu + 1; return end
				if id == nil then return end
				local c = w.gii[id]
				if not c then c = { all = 0, fail = 0 }; w.gii[id] = c end
				c.all = c.all + 1
				if ok == false then c.fail = c.fail + 1 end
			end)
		end
	end
	-- who asks for item loads: the addon folder of the caller (first few asks per item only)
	if hooksecurefunc and C_Item and C_Item.RequestLoadItemDataByID then
		pcall(hooksecurefunc, C_Item, "RequestLoadItemDataByID", function(id)
			local w = P.watch
			if w.reported or id == nil or w.who[id] or not debugstack then return end
			local ok, st = pcall(debugstack, 2, 4, 0)
			local who = ok and type(st) == "string" and st:match("AddOns[/\\]([^/\\]+)[/\\]")
			if who and who ~= "PalTip" then w.who[id] = who end
		end)
	end
end
end
SetupPalTip(addonName)
Kit.Tip = rawget(_G, "PalTip")
end
