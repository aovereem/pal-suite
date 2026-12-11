-- A button on the minimap's edge: left-click opens a menu of FishPal's
-- settings and tools (the actions in Core.lua, also behind /fish), right-click
-- turns the key takeover on or off. Drag it to move it around the minimap.
-- It's also in the addon compartment (the menu under the minimap's corner).
local _, ns = ...
local U = ns.U
local MM = {}
ns.MM = MM

local ICON = "Interface\\Icons\\Trade_Fishing"
local A = function() return ns.Act end -- the actions, from Core.lua

local OnOff = ns.Kit.OnOff

-- label, what it shows now, what a click does
local ITEMS = {
	{ header = "Fishing" },
	{ "Fish with Interact key", function(db) return db.mode end, function(db)
		local nextMode = { auto = "on", on = "off", off = "auto" }
		A().mode(nextMode[db.mode] or "auto")
	end, "Cast and reel in with your Interact key. auto: while a fishing pole is equipped. on: always. off: sound help only." },
	{ "Clear target when casting", function(db) return OnOff(db.clearTarget) end, function() A().target() end,
		"Clear your target when casting, so Interact reaches the bobber." },
	{ "Recast if out of reach", function(db) return OnOff(db.rangeCheck) end, function() A().range() end,
		"Recast when the bobber lands out of Interact range." },
	{ header = "Bobber beam" },
	{ "Bobber beam", function(db) return OnOff(db.beam) end, function() A().beam() end,
		"A column of light on your bobber while the line is out." },
	{ "Beam colour", function(db) return db.beamColor end, function() A().beam("color") end,
		"Click to try the next colour." },
	{ "Move beam down", function(db) return tostring(db.beamHeight or -55) end, function() A().beam("lower") end,
		"Move the beam down if it floats above your bobber." },
	{ "Move beam up", nil, function() A().beam("higher") end,
		"Move the beam up if it sits below your bobber." },
	{ header = "Sound" },
	{ "Fish sounds only", function(db) return OnOff(db.quiet) end, function() A().quiet() end,
		"While fishing, mutes music, ambience, voices and other players' noise, and plays sound effects only while your bobber is in the water, so the splash stands out. Your sound settings come back when you put the pole away." },
	{ "Louder splash", function(db) return OnOff(db.boostSound) end, function() A().sound() end,
		"Louder splash, no music or ambience while fishing." },
	{ "Bite alerts (experimental)", function(db) return OnOff(db.biteAlerts) end, function() A().bitealerts() end,
		"Experimental. Shows FISH ON and flashes the screen when FishPal thinks a fish bit. The game doesn't tell addons about bites, so FishPal guesses and can miss bites or alert falsely." },
	{ "Alert sounds", function(db) return OnOff(db.alerts) end, function() A().alerts() end,
		"Play a sound with the on-screen alerts." },
	{ header = "Status panel" },
	{ "Lock status panel", function(db) return OnOff(db.locked) end, function(db) if db.locked then A().unlock() else A().lock() end end,
		"Unlock to drag the status panel." },
	{ "Reset fish counter", nil, function() A().stats() end, "Start the fish counter on the status panel from zero." },
	{ header = "FishPal" },
	{ "Minimap button", function(db) return OnOff(not db.minimapHide) end, function() A().minimap() end, ns.Kit.HideTip("FishPal") },
	{ header = "Advanced" },
	{ "Ears mode", function(db) return OnOff(db.ears) end, function() A().ears() end,
		"Keeps the game quiet except while the bobber is in the water. Only useful with the FishPal Ears program running on your computer." },
	{ "Test Ears", nil, function() A().tone() end,
		"Sends the FishPal Ears program its signal: its box should turn green. Needs that program running on your computer." },
	{ "Print fishing info", nil, function() A().probe() end,
		 "Print to chat what the game reports right now (fishing skill, pole, keys). For tracking down problems." },
}

---------------------------------------------------------------------------
-- The menu (PalKit). Item state/click functions here take the saved settings.
---------------------------------------------------------------------------

local KIT_ITEMS = {}
for i, item in ipairs(ITEMS) do
	if item.header then
		KIT_ITEMS[i] = item
	else
		local state, click = item[2], item[3]
		KIT_ITEMS[i] = { item[1], state and function() return ns.db and state(ns.db) or "" end,
			function() click(ns.db) end, item[4] }
	end
end
local menu = ns.Kit.Menu({ name = "FishPalMenu", title = "FishPal settings", width = 260, items = KIT_ITEMS })
local Refresh = menu.Refresh

function MM:ToggleMenu(anchor) menu:Toggle(anchor) end

---------------------------------------------------------------------------
-- The minimap button
---------------------------------------------------------------------------

local button

local function Place()
	local angle = math.rad(ns.db.minimapAngle or 250)
	local r = Minimap:GetWidth() / 2 + 10 -- the same ring as our other addons' buttons
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	if not (mx and x and scale) then return end
	ns.db.minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	Place()
end

local function Tooltip(self)
	if not GameTooltip then return end
	ns.Kit.ButtonTip(self, "FishPal", "settings and tools.",
		("turn Interact-key fishing %s (now %s)."):format(ns.db.mode == "off" and "on" or "off", ns.db.mode))
end

function MM:ApplyShown()
	if not button then return end
	if ns.db.minimapHide then button:Hide() else button:Show() end
end

function MM:Init()
	if not Minimap or button then return end
	local b = CreateFrame("Button", "FishPalMinimapButton", Minimap)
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
	icon:SetTexture(ICON)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then
			A().mode(ns.db.mode == "off" and "auto" or "off")
			Refresh()
			Tooltip(self)
		else
			MM:ToggleMenu(self)
		end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", Tooltip)
	b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

	button = b
	Place()
	self:ApplyShown()
end

-- Settings changed by a slash command show in the open menu.
MM.Refresh = Refresh

-- Esc > Options > AddOns > FishPal: the way back if the button is hidden.
function MM:OptionsPage()
	ns.Kit.OptionsPage({
		name = "FishPal",
		notes = "One-key fishing on your Interact key: cast, reel in, and recast when the bobber lands out of reach.",
		isShown = function() return not ns.db.minimapHide end,
		setShown = function(v) ns.db.minimapHide = not v; MM:ApplyShown() end,
		settings = function() MM:ToggleMenu(nil) end,
		howTo = "Minimap button: left-click for settings, right-click to turn Interact-key fishing on or off.",
	})
end

-- The addon compartment (named in FishPal.toc).
function FishPal_OnAddonCompartmentClick(_, mouse)
	if mouse == "RightButton" then
		A().mode(ns.db.mode == "off" and "auto" or "off")
	else
		MM:ToggleMenu(nil)
	end
end
