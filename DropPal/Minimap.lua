-- A loot box on the minimap's edge. Left-click: the enemy window (your target creature's abilities and drops).
-- Right-click: DropPal's settings (every one is a click). Drag it to move it around the minimap. The same menu opens from
-- the addon list under the minimap and from Esc > Options > AddOns > DropPal.
local _, ns = ...
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff

-- a switch that is on unless set to false
local function Switch(key, label, tip, default)
	return { label, function()
		local v = S()[key]
		if v == nil then v = default ~= false end
		if key ~= "tip" and S().tip == false then return "|cff808080" .. (v and "on" or "off") .. "|r" end
		return OnOff(v)
	end, function()
		local v = S()[key]
		if v == nil then v = default ~= false end
		S()[key] = not v
	end, tip }
end

local ITEMS = {
	{ header = "Item tooltips" },
	Switch("tip", "Drop info on tooltips", "Show who drops the item and the chance per kill. Off hides every line below."),
	Switch("many", "   Always show top 4", "Show the 4 best sources every time. Off: show only the best one, and hold Shift while you point at an item to see the rest.", false),
	Switch("shiftHint", "   \"Shift: more\" hint", "The grey hint on the right when more sources are hidden behind Shift."),
	Switch("world", "   World drops", "Items any creature in a level range can drop (most green and blue gear): show the level range and the chance per kill."),
	Switch("quest", "   Quest-only drops", "Sources that only drop the item while you are on its quest, marked \"quest\"."),
	{ header = "DropPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("DropPal") },
}

local function Footer()
	return "Chances are per kill (or per chest opened). They come from the classic loot tables; drops only seen on Forever show how many kills players logged. Data from " .. (ns.BUILT or "?") .. "."
end

local menu = ns.Kit.Menu({ name = "DropPalMenu", title = "DropPal settings", width = 270, items = ITEMS, footer = Footer })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh

local button

local function Place()
	local a = math.rad(S().minimapAngle or 95)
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
	local b = CreateFrame("Button", "DropPalMinimapButton", Minimap)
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
	icon:SetTexture("Interface\\Icons\\INV_Box_01")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, button)
		if button == "RightButton" then M.ToggleMenu(self) else ns.U.Guard("the enemy window", ns.Window.Toggle) end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ns.Kit.ButtonTip(self, "DropPal", "your target creature's abilities and drops.", "settings.",
			{ { "Hover any item to see who drops it best.", 0.8, 0.8, 0.8 } })
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function DropPal_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then M.ToggleMenu(nil) else ns.Window.Toggle() end
end

function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "DropPal",
		notes = "On every item tooltip: which creature or chest drops it best. Target a creature and click the minimap button for its abilities and drops.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		settings = M.ToggleMenu,
		main = { "Open enemy window", function() ns.Window.Toggle() end },
	})
end
