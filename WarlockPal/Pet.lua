-- Pet bar: your demon's health, an alert when it dies or gets low, and a
-- Health Funnel button that lights up when it needs healing.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Pet", "pet")

local function db() return ns.db.pet end

local frame, funnel

local function Build()
	local f = CreateFrame("Frame", "WarlockPalPet", UIParent, "BackdropTemplate")
	f:SetSize(170, 26)
	f:EnableMouse(true)
	ns:Movable(f, "pet", { "TOPLEFT", "CENTER", -435, -150 })
	ns:ApplyBackdrop(f)
	f.hp = CreateFrame("StatusBar", nil, f)
	f.hp:SetPoint("TOPLEFT", 4, -4)
	f.hp:SetPoint("BOTTOMRIGHT", -32, 4)
	f.hp:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f.hp:SetStatusBarColor(0.2, 0.85, 0.3)
	f.name = f.hp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.name:SetPoint("LEFT", 4, 0)
	f.pct = f.hp:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.pct:SetPoint("RIGHT", -4, 0)
	funnel = ns:SpellButton("WarlockPalFunnel", f, 22)
	funnel:SetPoint("RIGHT", -4, 0)
	funnel:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Click: " .. (self.spell or "Health Funnel"))
		GameTooltip:Show()
	end)
	funnel:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- shown only while you have a pet (works in combat too)
	if RegisterStateDriver then RegisterStateDriver(f, "visibility", "[nopet] hide; show") end
	frame = f
end

function M:Apply()
	if InCombatLockdown() or not frame then return end
	local spell = C.SpellName(755) or "Health Funnel"
	funnel:SetSpell(spell)
	funnel:SetShown(C.KnownByName(spell))
	if UnregisterStateDriver and not db().show then
		UnregisterStateDriver(frame, "visibility")
		frame:Hide()
	elseif RegisterStateDriver and db().show then
		RegisterStateDriver(frame, "visibility", "[nopet] hide; show")
	end
end

local hadPet, warnedLow = false, false

function M:Update(now)
	if not frame then return end
	local exists = C.Test(UnitExists, "pet")
	local dead = exists and C.Test(UnitIsDead, "pet")
	if hadPet and (not exists or dead) and dead and db().alertDead then
		ns:Alert("petdead", "Your demon died!", 1, 0.2, 0.2, true, 5)
	end
	hadPet = exists and not dead
	if not exists or not frame:IsShown() then return end

	local name = C.Name("pet")
	frame.name:SetText(name or "")
	-- raw numbers go straight onto the bar: fine even when hidden from us
	pcall(function()
		frame.hp:SetMinMaxValues(0, UnitHealthMax("pet"))
		frame.hp:SetValue(UnitHealth("pet"))
	end)
	local pct = C.Pct(UnitHealth, UnitHealthMax, "pet")
	frame.pct:SetText(pct and ("%d%%"):format(pct) or "")
	if pct then
		local low = pct < (db().low or 35)
		funnel:SetBright(low)
		frame.hp:SetStatusBarColor(low and 0.9 or 0.2, low and 0.25 or 0.85, low and 0.2 or 0.3)
		if low and not warnedLow and db().alertLow and C.Test(UnitAffectingCombat, "player") then
			ns:Alert("petlow", ("%s is low!"):format(name or "Your demon"), 1, 0.5, 0.2, true, 8)
		end
		warnedLow = low
	else
		funnel:SetBright(false)
	end
end

function M:Init()
	Build()
	ns:On("PLAYER_REGEN_ENABLED", function() M:Apply() end)
	ns:On("SPELLS_CHANGED", function() M:Apply() end)
	self:Apply()
end

ns.Shell:AddPage({
	key = "pet", label = "Pet bar", tool = true, order = 60,
	short = "demon health, alerts, Health Funnel button",
	desc = "A health bar for your demon with a Health Funnel button that lights up when it's low, plus alerts when it's low or dies.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the pet bar", x, y, function() return db().show end, function(v) db().show = v; M:Apply() end, nil, true)
		y = y - 26
		ui.Check(f, "Alert when my demon dies", x, y, function() return db().alertDead end, function(v) db().alertDead = v end)
		y = y - 26
		ui.Check(f, "Alert when it's low (in combat)", x, y, function() return db().alertLow end, function(v) db().alertLow = v end)
		y = y - 32
		ui.Label(f, "Low means under", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local low = ui.NumberBox(f, 36, function() return db().low or 35 end, function(v) db().low = math.max(1, math.min(99, v)) end)
		low:SetPoint("TOPLEFT", x + 130, y)
		ui.Note(f, "% health", x + 172, y - 4, 200)
		y = y - 34
		ui.Note(f, "Drag the bar (when frames are unlocked) to move it.", x, y, 440)
	end,
})
