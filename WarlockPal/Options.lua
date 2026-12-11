-- WarlockPal's pages in the shared Pal window (Shell.lua): General, then one
-- page per tool. Opens from the minimap button, the gear on the WarlockPal
-- bar, the minimap addon list, Esc > Options > AddOns, or /wlp.
local _, ns = ...
local M = ns:NewModule("Options")
local Shell = ns.Shell
local ui = Shell.ui

local PROFILE_ORDER = { "auto", "affliction", "demonology", "destruction", "leveling", "pvp" }
local PROFILE_TEXT = {
	auto = "Auto (from talents)", affliction = "Affliction", demonology = "Demonology",
	destruction = "Destruction", leveling = "Leveling", pvp = "PvP",
}

local TOP = -60   -- first row under the page title and description

M.Refresh = ui.Refresh

---------------------------------------------------------------------------
-- General
---------------------------------------------------------------------------

Shell:AddPage({
	key = "general", label = "General", order = 0,
	desc = "Settings shared by all WarlockPal tools. Pick a tool on the left to change its own settings.",
	build = function(f)
		local x, y = 8, TOP
		ui.Check(f, "Minimap button", x, y, function() return not ns.db.minimapHide end, function(v)
			ns.db.minimapHide = not v
			Shell:ApplyMinimap()
		end, "The WarlockPal button on the edge of the minimap. Drag it to move it.")
		y = y - 26
		ui.Check(f, "Alert sounds", x, y, function() return ns.db.sound end, function(v)
			ns.db.sound = v
		end, "Play a sound with the big center-screen alerts.")
		y = y - 26
		ui.Check(f, "Lock all WarlockPal frames", x, y, function() return ns.db.locked end, function(v)
			ns.db.locked = v
			if ns.CCT.loaded then ns.CCT:ApplyLock() end
		end, "Unlocked, you can drag the WarlockPal bars and icons around (out of combat). Right-click the minimap button to switch quickly.")
		y = y - 32
		local reload = ui.Button(f, "Reload UI", 110, function() if ReloadUI then ReloadUI() end end)
		reload:SetPoint("TOPLEFT", x + 4, y)
		ui.Note(f, "Loads a newly installed WarlockPal version without logging out.", x + 124, y - 5, 320)
		y = y - 40
		ui.Note(f, "Tools:", x, y)
		y = y - 18
		for _, p in ipairs(Shell.pages) do
			if p.tool then
				local line = ui.Note(f, "", x + 8, y, 440)
				ui.OnRefresh(function()
					local on = Shell:ToolOn(p.key)
					line:SetText(("%s%s|r  %s"):format(on and "|cff33ff33" or "|cff888888",
						on and "on " or "off", p.label .. " - " .. (p.short or "")))
				end)
				y = y - 18
			end
		end
	end,
})

---------------------------------------------------------------------------
-- Crowd control
---------------------------------------------------------------------------

Shell:AddPage({
	key = "cc", label = "Crowd control", tool = true, order = 20,
	short = "Fear / Banish / Seduce timers and focus cast buttons",
	desc = "Timers for your Fear, Banish, Seduction, Enslave, Death Coil and Howl, alerts when they break, and a bar of buttons that cast on your mouseover / focus / target.",
	build = function(f)
		local x, y = 8, TOP
		local function line(text, get, set, tip, noCombat)
			local cb = ui.Check(f, text, x, y, get, set, tip, noCombat)
			y = y - 26
			return cb
		end
		line("Show the focus bar", function() return ns.db.show.focus end, function(v)
			ns.db.show.focus = v
			ns.CCT:ApplyVisibility()
		end, "The bar with your focus's status and the Fear / Banish / Seduction / Death Coil buttons.", true)
		line("Show CC timer bars", function() return ns.db.show.cc end, function(v)
			ns.db.show.cc = v
			ns.CCT:ApplyVisibility()
		end, "A bar for each Fear, Banish, Seduction, Enslave, Death Coil and Howl you have running.", true)
		line("Lock the bar in place", function() return ns.db.locked end, function(v)
			ns.db.locked = v
			ns.CCT:ApplyLock()
		end, "Unlocked, you can drag the bar around.")
		line("Put a raid icon on what I CC", function() return ns.db.mark end, function(v)
			ns.db.mark = v
			ns.CCT:OnSpellsChanged()
		end, "Fear, Banish and Seduction from the WarlockPal buttons or keybinds put this icon on the mob. Pick which icon below.", true)

		local icons = {}
		for i = 1, 8 do
			local b = CreateFrame("Button", nil, f)
			b:SetSize(20, 20)
			b:SetPoint("TOPLEFT", x + 28 + (i - 1) * 24, y - 2)
			b.tex = b:CreateTexture(nil, "ARTWORK")
			b.tex:SetAllPoints()
			b.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i)
			b:SetScript("OnClick", function()
				if InCombatLockdown() then return ns:Print("can't change the icon in combat") end
				ns.db.markIcon = i
				ns.db.mark = true
				ns.CCT:OnSpellsChanged()
				ui.Refresh()
			end)
			icons[i] = b
		end
		ui.OnRefresh(function()
			for i, b in ipairs(icons) do
				local on = ns.db.markIcon == i
				b:SetAlpha(on and 1 or 0.35)
				b.tex:SetDesaturated(not (on and ns.db.mark))
			end
		end)
		y = y - 34

		local sizeLabel = ui.Label(f, "")
		sizeLabel:SetPoint("TOPLEFT", x + 4, y - 4)
		ui.OnRefresh(function()
			sizeLabel:SetText(("Size: %d%%"):format(math.floor(ns.db.scale * 100 + 0.5)))
		end)
		local function resize(d)
			if InCombatLockdown() then return ns:Print("can't resize in combat") end
			ns.db.scale = math.min(2, math.max(0.5, ns.db.scale + d))
			ns.CCT:ApplyScale()
		end
		local minus = ui.Button(f, "-", 26, function() resize(-0.1) end)
		minus:SetPoint("TOPLEFT", x + 100, y)
		local plus = ui.Button(f, "+", 26, function() resize(0.1) end)
		plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
		y = y - 32

		local test = ui.Button(f, "Show sample bars", 130, function() ns.CCT:Test() end)
		test:SetPoint("TOPLEFT", x, y)
		local reset = ui.Button(f, "Reset position", 120, function()
			if InCombatLockdown() then return ns:Print("can't move frames in combat") end
			ns.db.pos.main = nil
			ns.CCT:ResetPosition()
		end)
		reset:SetPoint("LEFT", test, "RIGHT", 6, 0)
		y = y - 36

		ui.Note(f, "The buttons and keybinds cast on the mob under your mouse, else your focus, else your target. Keybinds: "
			.. "Esc > Options > Keybindings > AddOns > WarlockPal.\n\n"
			.. "To set a focus: right-click a mob's portrait and pick Set Focus.", x, y, 440)
	end,
})

---------------------------------------------------------------------------
-- Item scores
---------------------------------------------------------------------------

Shell:AddPage({
	key = "gear", label = "Item scores", tool = true, order = 10,
	short = "gear scores on item tooltips",
	desc = "A score on every item tooltip from warlock stat weights for your spec, and how it compares to what you have on.",
	build = function(f)
		local x, y = 8, TOP
		ui.Check(f, "Show scores on item tooltips", x, y,
			function() return ns.db.tooltip end, function(v) ns.db.tooltip = v end)
		ui.Check(f, "Leveling adjustments", x + 230, y,
			function() return ns.db.levelingAdjust ~= false end,
			function(v) ns.db.levelingAdjust = v; ns.Weights:Changed() end,
			"Below max level: wand DPS, Stamina and Spirit count for more, hit for less.")
		y = y - 32

		ui.Label(f, "Spec", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y)
		y = y - 18
		for i, p in ipairs(PROFILE_ORDER) do
			local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
			ui.Check(f, PROFILE_TEXT[p], x + col * 155, y - row * 24,
				function() return ns.db.profile == p end,
				function() ns.db.profile = p; ns.Weights:Changed() end)
		end
		y = y - 2 * 24 - 10

		local using = ui.Label(f, "", "GameFontNormal")
		using:SetPoint("TOPLEFT", x + 4, y)
		ui.OnRefresh(function() using:SetText("Weights for " .. ns.Weights:ProfileLabel()) end)
		y = y - 16
		ui.Note(f, "Worth of each stat vs 1 spell power. Type a number and press Enter. Green = your own number.", x + 4, y, 440)
		y = y - 22

		local perCol = math.ceil(#ns.STATS / 3)
		for i, s in ipairs(ns.STATS) do
			local col, row = math.floor((i - 1) / perCol), (i - 1) % perCol
			local cx, cy = x + 4 + col * 155, y - row * 24
			local name = ui.Label(f, s.label, "GameFontHighlightSmall")
			name:SetPoint("TOPLEFT", cx, cy - 4)
			local box = ui.NumberBox(f, 38, function() return ns.Weights:Weight(s.key) end, function(v)
				local p = ns.Weights:Profile()
				ns.db.weights[p] = ns.db.weights[p] or {}
				ns.db.weights[p][s.key] = v
				ns.Weights:Changed()
			end)
			box:SetPoint("TOPLEFT", cx + 92, cy)
			ui.OnRefresh(function()
				local over = ns.db.weights[ns.Weights:Profile()]
				local mine = over and over[s.key] ~= nil
				name:SetTextColor(mine and 0.3 or 1, 1, mine and 0.3 or 1)
			end)
		end
		y = y - perCol * 24 - 10

		ui.Label(f, "Hit cap %", "GameFontHighlightSmall"):SetPoint("TOPLEFT", x + 4, y - 4)
		local cap = ui.NumberBox(f, 38, function() return ns.db.hitCap end, function(v)
			ns.db.hitCap = math.max(0, v)
			ns.Weights:Changed()
		end)
		cap:SetPoint("TOPLEFT", x + 70, y)
		ui.Note(f, "hit from gear past this is worth 0", x + 116, y - 4, 200)
		local resetW = ui.Button(f, "Reset weights", 110, function()
			ns.db.weights[ns.Weights:Profile()] = nil
			ns.Weights:Changed()
		end)
		resetW:SetPoint("TOPLEFT", x + 330, y + 2)
	end,
})

---------------------------------------------------------------------------
-- DoT kill bar (Dots.lua builds its own page body)
---------------------------------------------------------------------------

Shell:AddPage({
	key = "dots", label = "DoT kill bar", tool = true, order = 30,
	short = "shows when your DoTs will finish the target",
	desc = "Shades the part of your target's health that your DoTs will still burn off. When the shading covers all of it, a skull shows: the mob dies without another cast.",
	build = function(f) ns.Dots:BuildOptions(f, ui, TOP) end,
})

---------------------------------------------------------------------------

Shell:Configure({
	name = "WarlockPal",
	color = { 0.58, 0.51, 0.79 },
	icon = "Interface\\Icons\\Spell_Shadow_Possession",
	guideNotes = "Warlock tools in one place, each one switchable: DoT and crowd control trackers, Soul Shards, pet bar, summon dial, best-in-slot gear picks and more.",
	guideHowTo = "Minimap button: left-click for your tools and their settings, right-click to lock or unlock its frames.",
	minimapTip = function(tip)
		tip:AddLine(("|cffffffffRight-click:|r %s the WarlockPal frames (now %s)."):format(ns.db.locked and "unlock" or "lock",
			ns.db.locked and "locked" or "unlocked, drag them to move"), 0.8, 0.8, 0.8, true)
	end,
	minimapRight = function()
		ns.db.locked = not ns.db.locked
		if ns.CCT.loaded then ns.CCT:ApplyLock() end
		ns:Print(ns.db.locked and "frames locked" or "frames unlocked - drag them to move them")
	end,
})

function M:Toggle() Shell:Toggle() end
function M:Open(key) Shell:Open(key) end
function M:ApplyMinimap() Shell:ApplyMinimap() end

function M:Init()
	Shell:Init()
end

-- Minimap addon list entry (the toc's AddonCompartmentFunc).
function WarlockPal_OnAddonCompartmentClick()
	Shell:Toggle()
end
