-- A coin on the minimap's edge. Left-click: the flip list. Right-click: settings,
-- every one a click. Drag it around the minimap. The flip list also opens from the
-- addon compartment (the list under the minimap's corner).
local _, ns = ...
local U, F, S = ns.U, ns.F, ns.Scan
local M = {}
ns.Menu = M

local function Set() return ns.db.settings end
local OnOff = ns.Kit.OnOff
local function Cycle(key, choices)
	local cur, nxt = Set()[key], choices[1]
	for i, v in ipairs(choices) do if v == cur then nxt = choices[i % #choices + 1] end end
	Set()[key] = nxt
end
local function Changed() if ns.Window then ns.Window.Rebuild() end end

local GOLD = 10000

-- Risk presets: one click sets the five "which flips" numbers. normal = the tested defaults.
local RISK = {
	careful = { minSold = 10, margin = 0.15, days = 0.25, minConf = 0.6, skipFalling = true },
	normal = { minSold = 5, margin = 0.10, days = 0.25, minConf = 0.5, skipFalling = true },
	bold = { minSold = 3, margin = 0.05, days = 0.5, minConf = 0.4, skipFalling = false },
}
local RISK_ORDER = { "careful", "normal", "bold" }
function M.RiskName()
	for _, k in ipairs(RISK_ORDER) do
		local same = true
		for key, v in pairs(RISK[k]) do
			local cur = Set()[key]
			if type(v) == "number" then same = same and type(cur) == "number" and math.abs(cur - v) < 0.001
			else same = same and cur == v end
		end
		if same then return k end
	end
end
local ITEMS = {
	{ header = "Open" },
	{ "Open the flip list", nil, function() ns.Window.Show("flips") end, "The list of items to buy cheap and relist." },
	{ "Open Movers", nil, function() ns.Window.Show("movers") end,
		"How prices moved over a day, a week and about 3 weeks: what already went up, and what has not moved yet." },
	{ "Open Gear deals", nil, function() ns.Window.Show("gear") end,
		"Weapons and armor listed far under what their exact suffix sells for." },
	{ "Open Farm (gold per hour)", nil, function() ns.Window.Show("farm") end,
		"What to farm right now for the most gold an hour: enemies, herbs, ore and fishing for your level and skills, and what you really make on each run." },
	{ header = "Auction house" },
	{ "Scan the auction house", function()
		if (S.busy and not S.quiet) or S.requested then return "scanning" end
		local left = S.CooldownLeft()
		if left > 0 then return ("in %dm"):format(math.ceil(left / 60)) end
		return ns.atAH and "ready" or "open the AH"
	end, function() S.Request() end,
		"Reads every auction in one go for live prices (allowed once every 15 minutes, shared with CashPal). Needs the auction house open." },
	{ "Scan when the AH opens", function() return OnOff(Set().autoScan) end,
		function()
			Set().autoScan = not Set().autoScan
			-- one switch for both: CashPal shares the same scan
			local c = rawget(_G, "CashPalDB")
			if type(c) == "table" and type(c.settings) == "table" then c.settings.autoScan = Set().autoScan end
		end,
		"Ask for a full scan when you open the auction house, if one is allowed (CashPal follows this too). Off by default: the scan makes the auction house sluggish for a few seconds." },
	{ "Start on the Flips tab", function() return OnOff(Set().openAtAH) end,
		function() Set().openAtAH = not Set().openAtAH end, "Open the auction house on its Flips tab. Off: it opens on Buy, and Flips, Gear deals, Movers and Your bags wait along the bottom." },
	{ "Reload to load new data", nil, function()
		if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
	end, "Reloads the interface (a short loading screen) so sales the updater on your PC saved while you played show up." },
	{ header = "Guild" },
	{ "Share with my guild", function()
		if not Set().share then return OnOff(false) end
		return ns.Share.Status()
	end, function()
		Set().share = not Set().share
		if Set().share then ns.Share.Hello(true) end
	end, "Swap the sales numbers the flip list needs (how many of each item sell a day, and at what price) with guildies who run ResellPal. Whoever has the newest sends them, about one message a second in the background, so a full set takes around half an hour. Your own auction house scan still supplies the live listings." },
	{ header = "Farming" },
	{ "Bags full: tell me in chat", function() return OnOff(ns.gold and ns.gold.settings.bagsPrompt ~= false) end,
		function() if ns.gold then ns.gold.settings.bagsPrompt = ns.gold.settings.bagsPrompt == false end end,
		"While you farm, when your bags are nearly full: one chat line with what your farm loot is worth at the auction house and at a vendor. The Run tab has the route to the auction house." },
	{ header = "Tooltips" },
	{ "ResellPal on tooltips", function() return OnOff(Set().tooltip) end,
		function() Set().tooltip = not Set().tooltip end,
		"On item tooltips: how many sell a day, the usual price, and what to list one at now." },
	{ header = "Which flips to show" },
	{ "Budget", function()
		local b = Set().budget
		return b == 0 and "all my gold" or U.Money(b)
	end, function() Cycle("budget", { 0, 50 * GOLD, 100 * GOLD, 250 * GOLD, 500 * GOLD, 1000 * GOLD, 5000 * GOLD }) end,
		"The most one flip may cost." },
	{ "Profit at least", function() return U.Money(Set().minProfit) end,
		function() Cycle("minProfit", { 1 * GOLD, 2 * GOLD, 5 * GOLD, 10 * GOLD, 25 * GOLD, 50 * GOLD, 100 * GOLD }) end,
		"Only flips that make at least this much in total, after the cut." },
	{ "Risk", function()
		local r = M.RiskName()
		return r and ("|cffffffff%s|r"):format(r) or "|cff808080custom|r"
	end, function()
		local cur, nxt = M.RiskName(), RISK_ORDER[1]
		for i, k in ipairs(RISK_ORDER) do if k == cur then nxt = RISK_ORDER[i % #RISK_ORDER + 1] end end
		for k, v in pairs(RISK[nxt]) do Set()[k] = v end
	end, "Careful: only fast sellers with room to spare. Normal: the tested default. Bold: more flips that sell slower and can lose a little. Sets the five numbers under Advanced." },
	{ advanced = true },
	{ header = "Which flips to show" },
	{ "Sells at least (per day)", function() return tostring(Set().minSold) end,
		function() Cycle("minSold", { 1, 3, 5, 10, 25, 50, 100 }) end,
		"Only items that sell at least this many a day. More means you sell out faster." },
	{ "Margin at least", function() return ("%d%%"):format(math.floor(Set().margin * 100 + 0.5)) end,
		function() Cycle("margin", { 0.05, 0.10, 0.15, 0.20, 0.30 }) end,
		"Every unit you buy must leave at least this share of its sale price as profit, after the 5% cut. Room for being undercut." },
	{ "Buy at most", function()
		local d = Set().days
		return d == 0.25 and "a quarter day's sales" or d == 0.5 and "half a day's sales" or (d == 1 and "1 day's sales" or (d .. " days' sales"))
	end, function() Cycle("days", { 0.25, 0.5, 1, 2 }) end,
		"Never buy more than the market sells in this long. In tests on past data, buying a quarter of a day's sales or less sold through about 8 times in 10; buying most of a day's, under 4 in 10." },
	{ "Chance to sell, at least", function()
		local c = Set().minConf or 0
		return c > 0 and ("%d%%"):format(math.floor(c * 100 + 0.5)) or "any"
	end, function() Cycle("minConf", { 0, 0.4, 0.5, 0.6, 0.7 }) end,
		"Hide deals less likely than this to sell at break-even or better within about 2 days." },
	{ "Skip falling prices", function() return OnOff(Set().skipFalling) end,
		function() Set().skipFalling = not Set().skipFalling end,
		"Hide items whose last day sold well under the 7-day price, or where most listings now sit well under it: cheap listings there are usually the new price, not a bargain." },
	{ header = "Gear deals" },
	{ "Suffix sold at least", function() return ("%d a week"):format(Set().gearMinSold) end,
		function() Cycle("gearMinSold", { 2, 3, 5, 10 }) end,
		"Gear deals only count a suffix that sold at least this many times this week, so its price is real." },
	{ header = "ResellPal" },
	{ "Minimap button", function() return OnOff(not Set().minimapHide) end,
		function() Set().minimapHide = not Set().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("ResellPal") },
}

local menu = ns.Kit.Menu({ name = "ResellPalMenu", title = "ResellPal settings", width = 300, items = ITEMS, after = Changed })
function M.Toggle(anchor) menu:Toggle(anchor) end
M.ToggleMenu = M.Toggle
M.Refresh = menu.Refresh

---------------------------------------------------------------------------
-- The button, on the same ring as the other addons' buttons
---------------------------------------------------------------------------

local button

local function Place()
	local a = math.rad(Set().minimapAngle or 180)
	local r = Minimap:GetWidth() / 2 + 10
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	Set().minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	Place()
end

function M.ApplyShown()
	if button then button:SetShown(not Set().minimapHide) end
end

function M.Init()
	if not Minimap or button then return end
	local b = CreateFrame("Button", "ResellPalMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForDrag("LeftButton")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_17")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then M.Toggle(self) else ns.Window.Toggle() end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		local d = ResellPalData
		ns.Kit.ButtonTip(self, "ResellPal", "flips, selling and farming.", "settings.",
			{ { d and ("Sales data from " .. U.Ago(U.Now() - d.t)) or "No sales data yet", 0.8, 0.8, 0.8 } })
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function ResellPal_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then M.Toggle(nil) else ns.Window.Toggle() end
end

-- Esc > Options > AddOns > ResellPal: the way back if the button is hidden.
function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "ResellPal",
		notes = "Finds auction house items that sell every day and are listed below their usual price right now: buy the cheap ones, relist for a profit after the 5% cut.",
		isShown = function() return not Set().minimapHide end,
		setShown = function(v) Set().minimapHide = not v; M.ApplyShown() end,
		main = { "Open the flip list", function() ns.Window.Show("flips") end },
		settings = M.Toggle,
	})
end
