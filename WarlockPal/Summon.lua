-- Summon dial: one button that opens a ring (or a row) of every summon you
-- have learned: your demons, Inferno, Ritual of Doom, Ritual of Summoning,
-- Eye of Kilrogg, your mounts, plus Fel Domination and Demonic Sacrifice. All the buttons are
-- secure, so the dial opens and casts in combat too.
--
-- Left-click the dial button: open / close the dial (secure snippet, so it
--   works in combat). Pick a summon and the dial closes again.
-- Right-click the dial button: summon your last demon again.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Summon", "summon")

local PAD = 6

-- family = what UnitCreatureFamily("pet") says for that demon.
local SUMMONS = {
	{ key = "feldom", id = 18708, name = "Fel Domination" },
	-- talent: sacrifice the demon you have out for a 2-hour buff
	{ key = "sacrifice", id = 18788, name = "Demonic Sacrifice" },
	{ key = "imp", id = 688, name = "Summon Imp", family = "Imp", demon = true },
	{ key = "voidwalker", id = 697, name = "Summon Voidwalker", family = "Voidwalker", demon = true },
	{ key = "incubus", id = 365349, name = "Summon Incubus", family = "Incubus", demon = true },
	-- only when Summon Incubus isn't in your spellbook
	{ key = "succubus", id = 712, name = "Summon Succubus", family = "Succubus", demon = true, unless = "incubus" },
	{ key = "felhunter", id = 691, name = "Summon Felhunter", family = "Felhunter", demon = true },
	{ key = "felguard", id = 30146, name = "Summon Felguard", family = "Felguard", demon = true },
	{ key = "infernal", id = 1122, name = "Inferno", family = "Infernal" },
	{ key = "doomguard", id = 18540, name = "Ritual of Doom", family = "Doomguard" },
	{ key = "ritual", id = 698, name = "Ritual of Summoning" },
	{ key = "eye", id = 126, name = "Eye of Kilrogg" },
	{ key = "felsteed", id = 5784, name = "Summon Felsteed" },
	{ key = "dreadsteed", id = 23161, name = "Summon Dreadsteed" },
}
M.SUMMONS = SUMMONS

local LAYOUTS = {
	{ key = "ring", label = "Ring" },
	{ key = "up", label = "Up" },
	{ key = "down", label = "Down" },
	{ key = "left", label = "Left" },
	{ key = "right", label = "Right" },
}
local DIRS = { up = { 0, 1 }, down = { 0, -1 }, left = { -1, 0 }, right = { 1, 0 } }

local function db() return ns.db.summon end

local main, ring
local buttons = {}
M.list = {}

local function SpellName(s) return C.SpellName(s.id) or s.name end

local ByKey

function M:Known(s)
	if s.unless then
		local other = ByKey(s.unless)
		if other and self:Known(other) then return false end
	end
	return C.KnownByName(SpellName(s)) or C.KnownByID(s.id)
end

function M:Wanted(s)
	return db().hide[s.key] ~= true
end

-- The learned summons the dial shows, in order.
function M:Visible()
	local list = {}
	for _, s in ipairs(SUMMONS) do
		if self:Known(s) and self:Wanted(s) then list[#list + 1] = s end
	end
	return list
end

function ByKey(key)
	for _, s in ipairs(SUMMONS) do if s.key == key then return s end end
end

-- The demon right-click brings back: the last one you summoned, else your
-- first learned demon.
function M:LastDemon()
	local s = ByKey(db().last)
	if s and s.demon and self:Known(s) then return s end
	for _, d in ipairs(SUMMONS) do
		if d.demon and self:Known(d) then return d end
	end
end

local function PetFamily()
	if not C.Test(UnitExists, "pet") then return nil end
	local ok, fam = pcall(UnitCreatureFamily, "pet")
	if not ok or C.IsSecret(fam) or type(fam) ~= "string" then return nil end
	return fam
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------

local function ShowTip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.entry and GameTooltip.SetSpellByID then
		pcall(GameTooltip.SetSpellByID, GameTooltip, self.entry.id)
	end
	if GameTooltip:NumLines() == 0 then GameTooltip:AddLine(self.spell or "") end
	GameTooltip:Show()
end

local function SizeButton(b, size)
	b:SetSize(size, size)
	if b.round then return end -- round buttons: the glow is the thin rim (Core)
	b.glow:ClearAllPoints()
	b.glow:SetPoint("TOPLEFT", -size * 0.35, size * 0.35)
	b.glow:SetPoint("BOTTOMRIGHT", size * 0.35, -size * 0.35)
end

local function Button(i)
	local b = buttons[i]
	if b then return b end
	b = ns:SpellButton("WarlockPalSummon" .. i, ring, db().size)
	b:SetFrameLevel(main:GetFrameLevel() + 2)
	b:SetScript("OnEnter", ShowTip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- Closes the dial after the summon goes off (on release, so a cast on
	-- key-down still happens first). Runs in the secure environment.
	if ring.WrapScript then
		ring:WrapScript(b, "OnClick", [[
			if not down and owner:GetAttribute("closeafter") then owner:Hide() end
		]])
	end
	buttons[i] = b
	return b
end

local function Build()
	main = CreateFrame("Button", "WarlockPalSummon", UIParent, "SecureActionButtonTemplate")
	main:SetSize(db().size, db().size)
	main:SetScale(db().scale or 1) -- before placing it, so the saved spot matches
	main:SetFrameStrata("MEDIUM")
	main:RegisterForClicks("AnyUp", "AnyDown")
	main:EnableMouse(true)
	-- Left does nothing as an action (the snippet below opens the dial);
	-- right-click casts the last demon.
	main:SetAttribute("type2", "macro")
	main.icon = main:CreateTexture(nil, "ARTWORK")
	main.icon:SetAllPoints()
	main.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	main:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	main.border = main:CreateTexture(nil, "OVERLAY")
	main.border:SetPoint("TOPLEFT", -3, 3)
	main.border:SetPoint("BOTTOMRIGHT", 3, -3)
	main.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
	main.border:SetTexCoord(0.2, 0.8, 0.2, 0.8)
	ns:Roundify(main)
	main.arrow = main:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	main.arrow:SetPoint("BOTTOMRIGHT", -1, 1)
	main.arrow:SetText("+")
	main:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Summons")
		GameTooltip:AddLine("Left-click: open / close the dial", 1, 1, 1)
		local last = M:LastDemon()
		if last then GameTooltip:AddLine("Right-click: " .. SpellName(last), 1, 1, 1) end
		if not ns.db.locked then GameTooltip:AddLine("Drag to move it", 0.7, 0.7, 0.7) end
		GameTooltip:Show()
	end)
	main:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ns:Movable(main, "summon", { "CENTER", "CENTER", -260, -200 })

	-- The dial itself: a secure header (so the snippets can show and hide it
	-- in combat), sitting on the button.
	ring = CreateFrame("Frame", "WarlockPalSummonDial", main, "SecureHandlerBaseTemplate")
	ring:SetPoint("CENTER")
	ring:SetSize(1, 1)
	ring:Hide()
	-- While the dial is open, the rest of the dock fades back so the demon
	-- icons stand out (plain alpha changes: allowed in combat too).
	ring:HookScript("OnShow", function() if db().dim ~= false and ns.Dock then ns.Dock:Dim(true) end end)
	ring:HookScript("OnHide", function() if ns.Dock then ns.Dock:Dim(false) end end)
	-- A faint fel summoning circle (runes, a five-point star) running through
	-- the demon icons (ring shape only),
	-- fading in as the dial opens and turning slowly. Plain texture: no clicks.
	if ns:Art("dial_ring") then
		local t = ring:CreateTexture(nil, "BACKGROUND")
		t:SetTexture(ns:Art("dial_ring"))
		t:SetBlendMode("ADD")
		t:SetVertexColor(ns.FEL[1], ns.FEL[2], ns.FEL[3], 0.45)
		t:SetPoint("CENTER")
		local spin, open = t:CreateAnimationGroup(), t:CreateAnimationGroup()
		local rot = spin and spin:CreateAnimation("Rotation")
		local fade = open and open:CreateAnimation("Alpha")
		if rot and fade then
			rot:SetDegrees(360)
			rot:SetDuration(120)
			spin:SetLooping("REPEAT")
			fade:SetFromAlpha(0)
			fade:SetToAlpha(1)
			fade:SetDuration(0.25)
			ring:HookScript("OnShow", function() open:Play(); spin:Play() end)
			ring:HookScript("OnHide", function() spin:Stop() end)
		end
		ring.art = t
	end
	if ring.WrapScript then
		ring:WrapScript(main, "OnClick", [[
			if button == "LeftButton" then
				if not down then
					if owner:IsShown() then owner:Hide() else
						local other = owner:GetFrameRef("other")
						if other then other:Hide() end
						owner:Show()
					end
				end
				return false
			end
		]])
	end
	M.main, M.ring = main, ring
	-- the stones popout (Reminders) and this dial close each other
	local stones = _G.WarlockPalStonesDial
	if stones and ring.SetFrameRef and stones.SetFrameRef then
		ring:SetFrameRef("other", stones)
		stones:SetFrameRef("other", ring)
	end
end

---------------------------------------------------------------------------
-- Layout (out of combat only: secure buttons can't move or change then)
---------------------------------------------------------------------------

local pending

function M:Apply()
	if not main then return end
	if InCombatLockdown() then
		pending = true
		return
	end
	pending = false
	local size = db().size
	local docked = ns.Dock and ns.Dock:Btn("summon")
	main:SetSize(docked or size, docked or size)
	main:SetScale(docked and 1 or (db().scale or 1))
	ring:SetAttribute("closeafter", db().close and true or nil)

	local list = self:Visible()
	self.list = list
	local n = #list
	local layout = db().layout
	local radius = math.max(size * 1.3, n * (size + PAD) / (2 * math.pi))
	for i, s in ipairs(list) do
		local b = Button(i)
		SizeButton(b, size)
		b.entry = s
		b:SetSpell(SpellName(s))
		b:SetBright(true)
		b:ClearAllPoints()
		local dx, dy
		if layout == "ring" or not DIRS[layout] then
			local a = math.pi / 2 - (i - 1) * 2 * math.pi / n
			dx, dy = radius * math.cos(a), radius * math.sin(a)
		else
			local d = DIRS[layout]
			dx, dy = d[1] * i * (size + PAD), d[2] * i * (size + PAD)
		end
		b:SetPoint("CENTER", ring, "CENTER", dx, dy)
		b:Show()
	end
	for i = n + 1, #buttons do buttons[i]:Hide() end
	if ring.art then
		-- the art's circle is at 80% of the texture's radius
		local d = radius * 2 / 0.8
		ring.art:SetSize(d, d)
		ring.art:SetShown(n > 1 and (layout == "ring" or not DIRS[layout]))
	end

	local last = self:LastDemon()
	main:SetAttribute("macrotext2", last and ("/cast " .. SpellName(last)) or "")
	self:UpdateLooks()
	main:SetShown(db().show and n > 0)
end

-- Icons and glows only: allowed in combat.
function M:UpdateLooks()
	if not main then return end
	local last = self:LastDemon()
	main.icon:SetTexture((last and C.SpellIcon(SpellName(last))) or C.SpellIcon(688)
		or "Interface\\Icons\\Spell_Shadow_SummonImp")
	local fam = PetFamily()
	for i, b in ipairs(buttons) do
		local s = b.entry
		if i <= #self.list and s then
			b.glow:SetShown(fam ~= nil and s.family == fam)
		end
	end
end

-- Remembers which demon you summoned last (from the dial, a bar, anywhere).
function M:OnCast(unit, _, spellId)
	if unit ~= "player" or C.IsSecret(spellId) then return end
	local name = C.SpellName(spellId)
	if not name then return end
	for _, s in ipairs(SUMMONS) do
		if s.demon and (s.id == spellId or SpellName(s) == name) then
			db().last = s.key
			self:UpdateLooks()
			self:Apply() -- right-click target; waits for combat to end if needed
			return
		end
	end
end

function M:OnPet()
	local fam = PetFamily()
	if fam then
		for _, s in ipairs(SUMMONS) do
			if s.demon and s.family == fam then
				if db().last ~= s.key then
					db().last = s.key
					self:Apply()
				end
				break
			end
		end
	end
	self:UpdateLooks()
end

function M:OnSpellsChanged() self:Apply() end

function M:ResetPosition()
	if InCombatLockdown() then return ns:Print("can't move frames in combat") end
	ns.db.pos.summon = nil
	ns:RestorePosition(main, "summon", { "CENTER", "CENTER", -260, -200 })
end

function M:Init()
	Build()
	ns:On("PLAYER_REGEN_ENABLED", function() if pending then M:Apply() end end)
	ns:On("SPELLS_CHANGED", function() M:Apply() end)
	ns:On("UNIT_PET", function(_, unit) if unit == "player" then M:OnPet() end end)
	ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, ...) M:OnCast(...) end)
	self:Apply()
end

---------------------------------------------------------------------------
-- Options page
---------------------------------------------------------------------------

ns.Shell:AddPage({
	key = "summon", label = "Summon dial", tool = true, order = 65,
	short = "one button that opens all your summons",
	desc = "One button for every summon you know: demons, rituals, Eye of Kilrogg and mounts. Left-click opens the dial (works in combat), right-click brings back your last demon.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the summon button", x, y, function() return db().show end, function(v) db().show = v; M:Apply() end,
			nil, true)
		y = y - 30
		local adv
		adv, y = ui.Advanced(f, x, y)
		f = adv -- the rest is under the fold
		ui.Check(f, "Fade the rest of the dock while the dial is open", x, y - 28, function() return db().dim ~= false end,
			function(v) db().dim = v; M:Apply() end, nil, true)
		ui.Check(f, "Close the dial after I pick one", x + 230, y, function() return db().close end,
			function(v) db().close = v; M:Apply() end, "Off: the dial stays open until you click the button again.", true)
		y = y - 60

		ui.Label(f, "Shape", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y - 4)
		for i, l in ipairs(LAYOUTS) do
			ui.Check(f, l.label, x + 60 + (i - 1) * 78, y, function() return db().layout == l.key end,
				function() db().layout = l.key; M:Apply() end, nil, true)
		end
		y = y - 32

		local sizeLabel = ui.Label(f, "")
		sizeLabel:SetPoint("TOPLEFT", x + 4, y - 4)
		ui.OnRefresh(function()
			sizeLabel:SetText(("Size: %d%%"):format(math.floor((db().scale or 1) * 100 + 0.5)))
		end)
		local function resize(d)
			if InCombatLockdown() then return ns:Print("can't resize in combat") end
			db().scale = math.min(2, math.max(0.5, (db().scale or 1) + d))
			M:Apply()
		end
		local minus = ui.Button(f, "-", 26, function() resize(-0.1) end)
		minus:SetPoint("TOPLEFT", x + 100, y)
		local plus = ui.Button(f, "+", 26, function() resize(0.1) end)
		plus:SetPoint("LEFT", minus, "RIGHT", 4, 0)
		local open = ui.Button(f, "Open the dial", 110, function()
			if InCombatLockdown() or not ring then return end
			ring:SetShown(not ring:IsShown())
		end)
		open:SetPoint("LEFT", plus, "RIGHT", 16, 0)
		local reset = ui.Button(f, "Reset position", 110, function() if main then M:ResetPosition() end end)
		reset:SetPoint("LEFT", open, "RIGHT", 6, 0)
		y = y - 36

		ui.Label(f, "Put on the dial", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y)
		y = y - 20
		for i, s in ipairs(SUMMONS) do
			local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
			local cb = ui.Check(f, s.name, x + 8 + col * 220, y - row * 24, function() return M:Wanted(s) end,
				function(v) db().hide[s.key] = (not v) or nil; M:Apply() end, nil, true)
			ui.OnRefresh(function()
				local known = M:Known(s)
				cb.label:SetText(known and SpellName(s) or (SpellName(s) .. " |cff777777(not learned)|r"))
			end)
		end
		y = y - math.ceil(#SUMMONS / 2) * 24 - 10

		ui.Note(f, "New summons appear when you train them. Unlock frames to drag the button; the dial follows.\n\n"
			.. "Keybinds: Esc > Options > Keybindings > AddOns > WarlockPal.", x, y, 440)
	end,
})
