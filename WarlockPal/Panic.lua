-- Sacrifice panic button: while your Voidwalker is out, a button that
-- lights up when you or the Voidwalker drop low. Click it (or its keybind)
-- to cast the Voidwalker's Sacrifice.
--
-- The button is a secure action button so it works in combat. Its show/hide
-- runs on a state driver (Voidwalker out and alive), which the game handles
-- in combat. "Low" only changes how it looks (textures' alpha and glow,
-- which addons may change any time).
--
-- When the game hides health numbers from addons (secret values), the
-- percent can't be compared. Then each unit gets a hidden status bar fed the
-- raw (secret) health; the lit icon sits in a clip frame that starts where
-- the bar's fill ends, positioned so it only covers the button while health
-- is under the threshold. The game draws it; we never read the number.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Panic", "panic")

local SACRIFICE = { 7812, 19438, 19440, 19441, 19442, 19443 }
local FALLBACK_ICON = "Interface\\Icons\\Spell_Shadow_SacrificialShield"
local WIDE = 10000 -- reveal bar width in pixels: threshold precision ~ size / WIDE
local DRIVER = "[@pet,dead] hide; [pet:Voidwalker] show; hide"

local function db() return ns.db.panic end

local button, shield, reveals = nil, nil, {}
local HOME = { "CENTER", "CENTER", 330, -260 } -- out of the way, lower right of center
local preview = false

function M:SpellName()
	return C.SpellName(SACRIFICE[1]) or "Sacrifice"
end

function M:Icon()
	return C.SpellIcon(SACRIFICE[1]) or FALLBACK_ICON
end

-- The macro: [nomod] so a shift-drag to move it never sacrifices the pet.
function M:Macro()
	return "/cast [nomod] " .. self:SpellName()
end

---------------------------------------------------------------------------
-- Secret-health fallback: lit icon revealed by the game's own bar geometry
---------------------------------------------------------------------------

local function BuildReveal(unit)
	local size = button:GetWidth()
	local bar = CreateFrame("StatusBar", nil, button)
	bar:SetSize(WIDE, 2)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0, 0, 0, 0)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(1)
	bar:EnableMouse(false)
	-- the clip window runs from the end of the fill to the bar's right end
	local clip = CreateFrame("Frame", nil, bar)
	clip:SetPoint("LEFT", bar:GetStatusBarTexture(), "RIGHT")
	clip:SetPoint("RIGHT", bar, "RIGHT")
	clip:SetHeight(size * 2)
	if clip.SetClipsChildren then clip:SetClipsChildren(true) end
	clip:SetFrameLevel(button:GetFrameLevel() + 3)
	clip:EnableMouse(false)
	-- lit art pinned over the button: visible only inside the window
	local lit = clip:CreateTexture(nil, "ARTWORK")
	lit:SetPoint("TOPLEFT", button, "TOPLEFT")
	lit:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT")
	lit:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local glow = clip:CreateTexture(nil, "OVERLAY")
	glow:SetPoint("TOPLEFT", button, "TOPLEFT", -size * 0.35, size * 0.35)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", size * 0.35, -size * 0.35)
	glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	if button.round then
		ns:Mask(lit, button)
		local art = ns:Art("btn_lit")
		glow:SetTexture(art or ns.CIRCLE)
		if not art then glow:SetDrawLayer("BACKGROUND", 2) end
		glow:ClearAllPoints()
		glow:SetPoint("TOPLEFT", button, "TOPLEFT", -1.5, 1.5)
		glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1.5, -1.5)
	end
	glow:SetBlendMode(button.round and "BLEND" or "ADD")
	glow:SetVertexColor(1, 0.3, 0.2)
	local r = { unit = unit, bar = bar, clip = clip, lit = lit, glow = glow }
	bar:Hide()
	return r
end

-- Puts the bar so that fill end == button's left edge at `pct` health.
local function PlaceReveal(r, pct)
	r.bar:ClearAllPoints()
	r.bar:SetPoint("LEFT", button, "LEFT", -WIDE * pct / 100, 0)
	r.pct = pct
end

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------

M.CLICK_SNIPPET = [[
	if button == "Keybind" or not owner:GetAttribute("double") then return end
	if down then
		if self:GetAttribute("armed") then
			self:SetAttribute("firing", true)
			return
		end
		return false
	end
	if self:GetAttribute("firing") or self:GetAttribute("armed") then
		self:SetAttribute("firing", nil)
		self:SetAttribute("armed", nil)
		return
	end
	self:SetAttribute("armed", true)
	return false
]]
M.DISARM_SNIPPET = [[
	self:SetAttribute("armed", nil)
	self:SetAttribute("firing", nil)
]]

local function ShowTip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Panic: " .. M:SpellName())
	GameTooltip:AddLine((db().double and "Double-click" or "Click") .. ": your Voidwalker sacrifices itself and shields you.", 1, 1, 1, true)
	GameTooltip:AddLine("It lights up when you or the Voidwalker are low.", 0.8, 0.8, 0.8, true)
	if not ns.db.locked then GameTooltip:AddLine("Shift-drag to move it", 0.7, 0.7, 0.7) end
	GameTooltip:Show()
end

local function Build()
	local size = (ns.Dock and ns.Dock:Btn("panic")) or db().size or 44
	local b = CreateFrame("Button", "WarlockPalSacrifice", UIParent, "SecureActionButtonTemplate")
	b:SetSize(size, size)
	b:SetFrameStrata("MEDIUM")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:EnableMouse(true)
	b:SetAttribute("type", "macro")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b.glow = b:CreateTexture(nil, "OVERLAY")
	b.glow:SetPoint("TOPLEFT", -size * 0.35, size * 0.35)
	b.glow:SetPoint("BOTTOMRIGHT", size * 0.35, -size * 0.35)
	b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	b.glow:SetBlendMode("ADD")
	b.glow:SetVertexColor(1, 0.3, 0.2)
	b.glow:Hide()
	ns:Roundify(b)
	if b.round then b.glow:SetVertexColor(1, 0.3, 0.2) end
	b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
	b.label:SetTextColor(1, 0.35, 0.25)
	b:SetScript("OnEnter", ShowTip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)

	-- moving: shift-drag only (the macro does nothing with shift held)
	b:SetMovable(true)
	b:SetClampedToScreen(true)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function(self)
		if not ns.db.locked and not InCombatLockdown() and IsShiftKeyDown() then ns:StartDrag(self, "panic") end
	end)
	b:SetScript("OnDragStop", function(self) ns:StopDrag(self, "panic") end)
	ns:RestorePosition(b, "panic", HOME)
	button = b

	reveals.player = BuildReveal("player")
	reveals.pet = BuildReveal("pet")

	-- Click guard: a plain (non-secure) frame over the button that swallows
	-- mouse clicks while nobody is low. Plain frames can be shown and hidden
	-- any time, even in combat, so the button only takes clicks when lit.
	-- (The keybind still always works: that's a deliberate press.)
	shield = CreateFrame("Frame", nil, b)
	shield:SetAllPoints(b)
	shield:SetFrameLevel(b:GetFrameLevel() + 10)
	shield:EnableMouse(true)
	shield:RegisterForDrag("LeftButton")
	shield:SetScript("OnDragStart", function()
		if not ns.db.locked and not InCombatLockdown() and IsShiftKeyDown() then ns:StartDrag(b, "panic") end
	end)
	shield:SetScript("OnDragStop", function() ns:StopDrag(b, "panic") end)
	shield:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Panic: " .. M:SpellName())
		GameTooltip:AddLine("Locked: clicks do nothing until you or your Voidwalker are low.", 1, 1, 1, true)
		if not ns.db.locked then GameTooltip:AddLine("Shift-drag to move it", 0.7, 0.7, 0.7) end
		GameTooltip:Show()
	end)
	shield:SetScript("OnLeave", function() GameTooltip:Hide() end)
	M.shield = shield

	-- Double-click lock (fails closed): the secure snippet below cancels a
	-- mouse click unless it's the second click in a row while the pointer
	-- stays on the button. It runs in the game's secure code, so it works in
	-- combat and doesn't depend on reading health (which the game may hide).
	-- Each click arrives as a press and a release; the first click's press and
	-- release are both cancelled (the release arms it), the second goes through.
	-- Moving off the button or it hiding disarms. The keybind ("Keybind"
	-- button) skips the lock: pressing a key is never an accident.
	local guard = CreateFrame("Frame", "WarlockPalSacrificeLock", b, "SecureHandlerBaseTemplate")
	M.lock = guard
	if guard.WrapScript then
		guard:WrapScript(b, "OnClick", M.CLICK_SNIPPET)
		guard:WrapScript(b, "OnLeave", M.DISARM_SNIPPET)
		guard:WrapScript(b, "OnHide", M.DISARM_SNIPPET)
	end
end

-- Out of combat only: macro, icon, size, thresholds, show/hide driver.
function M:Apply()
	if not button or InCombatLockdown() then
		self.pendingApply = true
		return
	end
	self.pendingApply = false
	local d = db()
	button:SetAttribute("macrotext", self:Macro())
	button:SetAttribute("armed", nil)
	button:SetAttribute("firing", nil)
	if self.lock then self.lock:SetAttribute("double", d.double and true or nil) end
	local icon = self:Icon()
	button.icon:SetTexture(icon)
	for _, r in pairs(reveals) do
		r.lit:SetTexture(icon)
		r.clip:SetHeight(button:GetWidth() * 2)
	end
	PlaceReveal(reveals.player, d.player or 35)
	PlaceReveal(reveals.pet, d.pet or 30)
	if preview then
		if UnregisterStateDriver then UnregisterStateDriver(button, "visibility") end
		button:Show()
	elseif RegisterStateDriver then
		RegisterStateDriver(button, "visibility", DRIVER)
	end
end

-- Moving mode: show the button even with no Voidwalker out.
function M:SetPreview(on)
	if InCombatLockdown() then return end
	preview = on and true or false
	self:Apply()
end

function M:Previewing() return preview end

function M:ResetPosition()
	if InCombatLockdown() or not button then return end
	ns.db.pos.panic = nil
	ns:RestorePosition(button, "panic", HOME)
end

---------------------------------------------------------------------------
-- Low check, every tick
---------------------------------------------------------------------------

-- Returns low (true/false), or nil when the game hides this unit's health.
local function Low(unit, threshold)
	local pct = C.Pct(UnitHealth, UnitHealthMax, unit)
	if not pct then return nil end
	return pct < threshold, pct
end

local function FeedReveal(r, on)
	if not on then
		r.bar:Hide()
		return
	end
	r.bar:Show()
	pcall(function()
		r.bar:SetMinMaxValues(0, UnitHealthMax(r.unit))
		r.bar:SetValue(UnitHealth(r.unit))
	end)
end

local wasLow = false

function M:Update(now)
	if not button or not button:IsShown() then
		wasLow = false
		return
	end
	local d = db()
	local exists = C.Test(UnitExists, "pet")
	local meLow, mePct, petLow, petPct
	if d.usePlayer then meLow, mePct = Low("player", d.player or 35) end
	if d.usePet and exists then petLow, petPct = Low("pet", d.pet or 30) end
	-- hidden numbers: let the reveal bars light it instead
	FeedReveal(reveals.player, d.usePlayer and meLow == nil)
	FeedReveal(reveals.pet, d.usePet and exists and petLow == nil)

	local low = (meLow == true) or (petLow == true)
	if preview and not exists then low = true end
	-- guard: off when lit, or when the numbers are hidden and we can't tell
	local unknown = (d.usePlayer and meLow == nil) or (d.usePet and exists and petLow == nil)
	shield:SetShown(d.guard and not low and not unknown)
	local pulse = 0.55 + 0.45 * math.abs(math.sin((now or GetTime()) * 4))
	button.icon:SetAlpha(low and 1 or (d.idle and 0.35 or 0))
	button.icon:SetDesaturated(not low)
	button.glow:SetShown(low)
	button.glow:SetAlpha(pulse)
	for _, r in pairs(reveals) do r.glow:SetAlpha(pulse) end
	if button:GetAttribute("armed") then
		button.label:SetText("click again!")
	elseif low then
		button.label:SetText(meLow and petLow and "both low!" or (meLow and "you're low!") or (petLow and "pet low!") or "")
	else
		button.label:SetText("")
	end
	if low and not wasLow and d.alert and C.Test(UnitAffectingCombat, "player") then
		ns:Alert("sacrifice", M:SpellName() .. "!", 1, 0.35, 0.25, true, 6)
	end
	wasLow = low
end

function M:Init()
	Build()
	ns:On("PLAYER_REGEN_ENABLED", function() if M.pendingApply then M:Apply() end end)
	ns:On("SPELLS_CHANGED", function() M:Apply() end)
	ns:On("UNIT_PET", function(_, unit) if unit == "player" then M:Apply() end end)
	self:Apply()
end

---------------------------------------------------------------------------
-- Options page (opened from the minimap button)
---------------------------------------------------------------------------

local function Clamp(v) return math.max(1, math.min(99, math.floor(v + 0.5))) end

ns.Shell:AddPage({
	key = "panic", label = "Sacrifice button", tool = true, order = 62,
	short = "panic button: Voidwalker's Sacrifice when you or it are low",
	desc = "While your Voidwalker is out, a button that lights up and glows when you or your Voidwalker get low. Click it to make the Voidwalker cast Sacrifice and shield you. Works in combat.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Light up when I'm low", x, y, function() return db().usePlayer end, function(v) db().usePlayer = v end)
		y = y - 30
		ui.Label(f, "I'm low under", "GameFontHighlight"):SetPoint("TOPLEFT", x + 30, y - 3)
		local me = ui.NumberBox(f, 36, function() return db().player or 35 end,
			function(v) db().player = Clamp(v); M:Apply() end)
		me:SetPoint("TOPLEFT", x + 160, y)
		ui.Note(f, "% health", x + 202, y - 4, 200)
		y = y - 32
		ui.Check(f, "Light up when my Voidwalker is low", x, y, function() return db().usePet end, function(v) db().usePet = v end)
		y = y - 30
		ui.Label(f, "Voidwalker low under", "GameFontHighlight"):SetPoint("TOPLEFT", x + 30, y - 3)
		local pet = ui.NumberBox(f, 36, function() return db().pet or 30 end,
			function(v) db().pet = Clamp(v); M:Apply() end)
		pet:SetPoint("TOPLEFT", x + 160, y)
		ui.Note(f, "% health", x + 202, y - 4, 200)
		y = y - 34
		ui.Check(f, "Show it faintly when nobody's low", x, y, function() return db().idle end, function(v) db().idle = v end,
			"Off: the button is invisible until someone is low (it can still be clicked where it sits).")
		y = y - 26
		ui.Check(f, "Big alert and sound when it lights up (in combat)", x, y, function() return db().alert end, function(v) db().alert = v end)
		y = y - 26
		ui.Check(f, "Only clickable when someone is low", x, y, function() return db().guard end, function(v) db().guard = v end,
			"Clicks on the button do nothing until you or your Voidwalker are under the limit. When the game hides health numbers (often in combat) this can't tell, so the double-click lock below is the real safety. The keybind always works.")
		y = y - 26
		ui.Check(f, "Needs a double-click", x, y, function() return db().double end, function(v) db().double = v; M:Apply() end,
			"A single click never casts: click twice in a row on the button. Works in combat, whatever the game hides. The keybind casts with one press.", true)
		y = y - 34

		ui.Label(f, "Size", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local size = ui.NumberBox(f, 36, function() return db().size or 44 end, function(v)
			db().size = math.max(24, math.min(96, math.floor(v + 0.5)))
			if button and not InCombatLockdown() then button:SetSize(db().size, db().size) end
		end)
		size:SetPoint("TOPLEFT", x + 50, y)
		local move = ui.Button(f, "Show it to move it", 130, function() M:SetPreview(not M:Previewing()) end)
		move:SetPoint("TOPLEFT", x + 110, y + 1)
		ui.OnRefresh(function() move:SetText(M:Previewing() and "Done moving" or "Show it to move it") end)
		local reset = ui.Button(f, "Reset position", 110, function() M:ResetPosition() end)
		reset:SetPoint("LEFT", move, "RIGHT", 6, 0)
		y = y - 36

		ui.Note(f, "The button only appears while your Voidwalker is out and alive. With \"Needs a double-click\" on, a stray click does nothing. Hold Shift and drag it to move it "
			.. "(Shift-clicking never casts, so you can't sacrifice by accident while moving it).\n\n"
			.. "Keybind: Esc > Options > Keybindings > AddOns > WarlockPal (Sacrifice panic button).", x, y, 440)
	end,
})
