-- An anvil on the minimap's edge. Left-click: the CraftPal window. Right-click
-- (or Settings in the window): every setting as a click. Drag to move it
-- around the minimap. Also in the addon compartment under the minimap.
local _, ns = ...
local U = ns.U
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff
local function Changed() ns.Data.MarkDirty() end

local function Status()
	local st = ns.Comm.status
	if not IsInGuild() then return "|cff999999no guild|r" end
	if st.lastSendCode then return ("|cffff5555blocked (%s)|r"):format(tostring(st.lastSendCode)) end
	return ("|cff55ff55%d guildies|r"):format(ns.Data.MemberCount())
end

-- label, what it shows now, what a click does, tooltip
local ITEMS = {
	{ header = "Open" },
	{ "Open CraftPal window", nil, function() ns.Window.Toggle() end,
		"Search who in the guild can craft an item, or list everyone's professions. Click a name to whisper them." },
	{ "Open the request board", nil, function() ns.Window.Toggle("board") end,
		"Craft requests from the guild. Post your own from a recipe on the Recipes tab." },
	{ header = "Guild sharing" },
	{ "Share my recipes with the guild", function() return OnOff(S().share) end,
		function() S().share = not S().share; if S().share then ns.Comm.Hello() end end,
		"Share your professions and recipes with guildies who run CraftPal. Open each profession window once so it learns them." },
	{ "Ask the guild for updates now", Status,
		function() ns.Comm.Hello(); U.Print("asked the guild; answers arrive over the next few seconds.") end,
		"Happens by itself at login. The number is how many guildies' recipes you have. \"blocked\": the game refused to send; try again in a minute." },
	{ "Forget this guild's recipes", nil,
		function() ns.Data.Forget(); ns.Comm.Hello() end,
		"Clear everything CraftPal stored about your guild and ask everyone again." },
	{ header = "Crafting" },
	{ "Open crafting", nil, function() ns.Window.Toggle("leveling") end,
		"Craft from CraftPal's window: your recipes with their colours, the cheapest skill points first, materials and AH cost." },
	{ "Hide the game's profession window", function() return OnOff(S().quietWindow ~= false) end,
		function() S().quietWindow = S().quietWindow == false; if S().quietWindow == false then ns.Craft.Restore() end end,
		"Open in CraftPal keeps the game's profession window out of sight. Off: it shows as usual." },
	{ "Count selling what I make", function()
		if not ns.Mats.HavePrices() then return "|cff808080needs CashPal|r" end
		return OnOff(S().levelResale)
	end,
		function() S().levelResale = not S().levelResale; Changed() end,
		"Count what the crafted items sell for on the AH (after its cut) when sorting by cost per point. Off: materials only." },
	{ header = "Tooltips and chat" },
	{ "Guild crafters in item tooltips", function() return OnOff(S().tooltip) end,
		function() S().tooltip = not S().tooltip end,
		"Add a line to item tooltips naming the guildies who can craft that item (online ones in green)." },
	{ "Materials cost in tooltips", function()
		if not ns.Mats.HavePrices() then return "|cff808080needs CashPal|r" end
		return OnOff(S().tooltipCost)
	end,
		function() S().tooltipCost = not S().tooltipCost end,
		"Material cost at AH prices, and whether crafting or buying is cheaper. Needs CashPal." },
	{ "Chat alert for requests I can craft", function() return OnOff(S().boardNotice) end,
		function() S().boardNotice = not S().boardNotice end,
		"A chat line when a guildie posts a craft request for something you can make." },
	{ "Show offline guildies", function() return OnOff(S().showOffline) end,
		function() S().showOffline = not S().showOffline; Changed() end,
		"List crafters who are offline too (in grey), so you can mail them." },
	{ header = "CraftPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("CraftPal") },
}

local menu = ns.Kit.Menu({ name = "CraftPalMenu", title = "CraftPal settings", width = 300, items = ITEMS,
	footer = "Only guildies running CraftPal show up." })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh

local button

local function Place()
	local a = math.rad(S().minimapAngle or 100)
	local r = Minimap:GetWidth() / 2 + 10
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	S().minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	Place()
end

function M.ApplyShown()
	if button then button:SetShown(not S().minimapHide) end
end

function M.Init()
	if not Minimap or button then return end
	local b = CreateFrame("Button", "CraftPalMinimapButton", Minimap)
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
	icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b:SetScript("OnClick", function(self, btn)
		if btn == "RightButton" then M.ToggleMenu(self) else U.Guard("the CraftPal window", ns.Window.Toggle) end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ns.Kit.ButtonTip(self, "CraftPal", "who in the guild can craft what.", "settings.")
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function CraftPal_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then M.ToggleMenu(nil) else ns.Window.Toggle() end
end

-- Esc > Options > AddOns > CraftPal: the way back if the button is hidden.
function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "CraftPal",
		notes = "Guild crafting directory: who can craft an item, what it costs to make, a craft request board and crafting cooldowns.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		main = { "Open CraftPal", function() ns.Window.Toggle() end },
		settings = M.ToggleMenu,
	})
end
