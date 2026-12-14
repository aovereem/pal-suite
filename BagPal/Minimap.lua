-- A bag on the minimap's edge. Left-click: open or close the bags. Right-click
-- (or the gear on the bag window): BagPal's menu, every setting as a click.
-- Drag it to move it around the minimap. The menu also opens from the addon
-- compartment (the list under the minimap's corner).
local _, ns = ...
local U = ns.U
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff

-- label, what it shows now, what a click does, tooltip
local ITEMS = {
	{ header = "Bags" },
	{ "Open / close bags", nil, function() if ToggleAllBags then ToggleAllBags() end end, "Same as pressing B." },
	{ "Lock mode", function() return OnOff(ns.Decor.lockMode) end, function() ns.Decor.ToggleLockMode() end,
		"Turn on, then click items in your bags to lock or unlock them. Locked items get a padlock and can't be sold to a vendor or disenchanted. The padlock button under your backpack does the same." },
	{ "Unlock all items (Shift-click)", function()
		local n = 0
		for _ in pairs(ns.db.lockedItems) do n = n + 1 end
		return ("|cffffffff%d locked|r"):format(n)
	end, function()
		if IsShiftKeyDown() then
			wipe(ns.db.lockedItems)
			ns.Decor.Schedule()
			if CashPalBags and CashPalBags.Refresh then CashPalBags.Refresh() end
		end
	end, "Hold Shift and click to unlock every locked item at once. The number is how many are locked now." },
	{ header = "Show on the bags" },
	{ "Quest item marks", function() return OnOff(S().questMarks) end,
		function() S().questMarks = not S().questMarks; ns.Decor.Schedule() end,
		"Gold border on quest items and a \"!\" on items that start a quest. Hover any quest item to see which quest it is for." },
	{ "Mark leftover quest items", function() return OnOff(S().orphanMark) end,
		function() S().orphanMark = not S().orphanMark; ns.Decor.Schedule() end,
		"A red \"?\" on quest items that no quest in your log lists as an objective. Some (like notes a quest handed you) still belong to a quest: if deleting warns it abandons a quest, say No." },
	{ "Free-slot count under backpack", function() return OnOff(S().freeCount) end,
		function() S().freeCount = not S().freeCount; ns.Decor.Schedule() end,
		"Shows free slots under your backpack, with soul bags and other special bags counted on their own." },
	{ "Padlock button under backpack", function() return OnOff(S().lockButton) end,
		function() S().lockButton = not S().lockButton; ns.Decor.Schedule() end,
		"A padlock button under your backpack that turns lock mode on and off." },
	{ header = "Bank" },
	{ "Whole bank view", function() return OnOff(S().wholeBank) end,
		function() S().wholeBank = not S().wholeBank; if ns.Bank then ns.Bank.Update() end end,
		"At the bank, show every bank tab at once in one window instead of one page at a time. Its \"Paged view\" button shows the game's own bank (tab settings, buying tabs) until you next open the bank." },
	{ header = "BagPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("BagPal") },
}

local menu = ns.Kit.Menu({ name = "BagPalMenu", title = "BagPal settings", width = 260, items = ITEMS })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh

---------------------------------------------------------------------------
-- The button, on the same ring as the other addons' buttons
---------------------------------------------------------------------------

local button

local function Place()
	local a = math.rad(S().minimapAngle or 105)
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
	local b = CreateFrame("Button", "BagPalMinimapButton", Minimap)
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
	icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, btn)
		if btn == "RightButton" then M.ToggleMenu(self) elseif ToggleAllBags then ToggleAllBags() end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ns.Kit.ButtonTip(self, "BagPal", "open or close your bags.", "settings.")
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function BagPal_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then M.ToggleMenu(nil) elseif ToggleAllBags then ToggleAllBags() end
end

-- Esc > Options > AddOns > BagPal: the way back if the button is hidden.
function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "BagPal",
		notes = "Extras for the game's own bags: quest item marks, item locks against selling and disenchanting, and a free-slot count.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		main = { "Open bags", function() if ToggleAllBags then ToggleAllBags() end end },
		settings = M.ToggleMenu,
	})
end
