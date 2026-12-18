-- The minimap button. Left-click: the ClassPal window. Right-click: settings.
-- Drag to move it. The same menu opens from the addon list under the minimap and
-- from Esc > Options > AddOns > ClassPal.
local _, ns = ...
local M = {}
ns.Minimap = M

local Kit = ns.Kit
local OnOff = Kit.OnOff
local function S() return ns.db end

-- off-by-default settings (pvp, raid) count nil as off; the rest count nil as on
local OFF_DEFAULT = { pvp = true, raid = true }
local function IsOn(key)
	local v = S()[key]
	if OFF_DEFAULT[key] then return v == true end
	return v ~= false
end
local function Switch(key, label, tip, after)
	return { label, function() return OnOff(IsOn(key)) end,
		function() S()[key] = not IsOn(key); if after then after() end end, tip }
end
local function HasNotePal() local np = rawget(_G, "NotePalAPI"); return type(np) == "table" and type(np.Set) == "function" end

local ITEMS = {
	{ header = "Gear" },
	{ "Spec", function()
		local W = ns.Weights.For(ns.U.Class(), ns.Profile())
		if not W then return "?" end
		return ns.Profile() == "auto" and (W.label .. " (talents)") or W.label
	end, function() ns.Window.CycleSpec() end,
		"Which spec your gear is scored for. \"Talents\" follows the tree you put the most points in." },
	Switch("tooltip", "Score on item tooltips", "Gear tooltips say how the item compares with what you wear, for your spec."),
	Switch("pvp", "Count PvP rewards", "Best-in-slot list includes PvP rank rewards (they need a PvP rank to buy).", function() ns.Changed() end),
	Switch("raid", "Count raid gear", "Next upgrade includes raid drops and raid-level sets. Picking a raid stage always shows them.", function() ns.Changed() end),
	{ header = "Character sheet" },
	{ "Open character sheet", function() return ns.Sheet.Frame() and "" or "|cff9d9d9doff|r" end,
		function() if ns.Sheet.Frame() then ns.Sheet.Open("char") end end,
		"Your gear beside your model, the best pick beside every slot, stats for your spec, and Reputation, Skills, PvP and Currency tabs." },
	{ "Open it with C", function()
		if not ns.Sheet.Frame() then return "|cff9d9d9doff|r" end
		return OnOff(ns.Sheet.DB().replace)
	end, function()
		if not ns.Sheet.Frame() then return end
		ns.Sheet.DB().replace = not ns.Sheet.DB().replace
		ns.Sheet:ApplyKeys()
	end, "The C key and the character button open this sheet instead of the game's window, in combat too." },
	{ "Best pick beside each slot", function() return OnOff(ns.Sheet.DB().bis) end,
		function() ns.Sheet.DB().bis = not ns.Sheet.DB().bis; ns.Sheet:Soon() end,
		"A small icon of the best item for each slot and how much it beats yours." },
	{ header = "Leveling" },
	{ "New spells on my NotePal list", function()
		if not HasNotePal() then return "|cff9d9d9dneeds NotePal|r" end
		return OnOff(S().trainTasks ~= false)
	end, function()
		if HasNotePal() then S().trainTasks = (S().trainTasks == false) end
	end, "Each level-up puts \"Train level N spells\" (and class quests) on your NotePal list. Ticks itself once you've learned them." },
	{ advanced = true },
	{ header = "Gear" },
	Switch("caps", "Adjust for hit and defense caps", "At max level, once your hit reaches the cap more hit counts almost nothing; once a tank reaches the defense crit cap, more defense counts less. Uses your own numbers from the game.", function() ns.Changed() end),
	Switch("levelingAdjust", "Leveling weights below max level", "While leveling, Stamina and Spirit count for more and hit for less.", function() ns.Changed() end),
	{ header = "ClassPal" },
	Switch("sheetOn", "Character sheet", "ClassPal's character sheet. Off: the game's own window. Takes effect after a reload."),
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, Kit.HideTip("ClassPal") },
}

local menu = Kit.Menu({ name = "ClassPalMenu", title = "ClassPal settings", width = 300, items = ITEMS,
	after = function() if ns.Window and ns.Window.Refresh then ns.Window.Refresh() end end,
	footer = "Item stats come from the game when it has the item; the rest from Wowhead's Forever lists." })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh
M.ITEMS = ITEMS

local button

local function Place()
	local a = math.rad(S().minimapAngle or 300)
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
	local b = CreateFrame("Button", "ClassPalMinimapButton", Minimap)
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
	icon:SetTexture(Kit.ICON)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, which)
		if which == "RightButton" then M.ToggleMenu(self) else ns.U.Guard("the window", ns.Window.Toggle) end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		local extra = {}
		local ok, n = pcall(function() return #ns.API.Upgrades() end)
		if ok and n then
			extra[1] = n == 0 and { "You wear the best you can get right now.", 0.33, 1, 0.33 }
				or { n .. " upgrade" .. (n == 1 and "" or "s") .. " on your list.", 1, 0.82, 0 }
		end
		Kit.ButtonTip(self, "ClassPal", "best-in-slot list and training.", "settings.", extra)
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function ClassPal_OnAddonCompartmentClick(_, which)
	if which == "RightButton" then M.ToggleMenu(nil) else ns.Window.Toggle() end
end

function M.OptionsPage()
	Kit.OptionsPage({
		name = "ClassPal",
		notes = "Gear and leveling help for every class: a best-in-slot list for your spec at your level, item scores on tooltips, what to train next and class quests.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		settings = M.ToggleMenu,
		main = { "Open ClassPal", function() ns.Window.Open() end },
	})
end
