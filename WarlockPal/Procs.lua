-- Shadow Trance (Nightfall): a big icon and a sound when your next Shadow
-- Bolt is instant, so the proc doesn't go to waste.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Procs", "procs")

local TRANCE_ID = 17941
local function db() return ns.db.procs end

local frame

function M:Find()
	local name = self.name
	local found
	C.ForEachAura("player", "HELPFUL", function(a)
		if a.hidden then return end
		if a.name == name or a.spellId == TRANCE_ID then found = a return true end
	end)
	return found
end

function M:Check()
	local a = self:Find()
	if a and not self.active then
		self.active = true
		self.expires = type(a.expires) == "number" and a.expires > 0 and a.expires or nil
		if db().sound and ns.db.sound then
			PlaySound((SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
		end
		if db().text then ns:Alert("trance", "SHADOW TRANCE - instant Shadow Bolt", 0.75, 0.4, 1, false, 1) end
	elseif not a then
		self.active = false
		self.expires = nil
	end
	frame:SetShown(self.active and db().icon)
end

function M:Update(now)
	if not (frame and frame:IsShown()) then return end
	frame:SetAlpha(0.7 + 0.3 * math.sin(now * 7))
	frame.time:SetText(self.expires and ns:FormatTime(math.max(0, self.expires - now)) or "")
end

function M:Init()
	self.name = C.SpellName(TRANCE_ID) or "Shadow Trance"
	frame = CreateFrame("Frame", "WarlockPalTrance", UIParent)
	frame:SetSize(64, 64)
	frame:EnableMouse(true)
	ns:Movable(frame, "trance", { "CENTER", "CENTER", 0, 120 })
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetAllPoints()
	frame.icon:SetTexture(C.SpellIcon(TRANCE_ID) or "Interface\\Icons\\Spell_Shadow_Twilight")
	ns:Roundify(frame)
	frame.time = frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	frame.time:SetPoint("TOP", frame, "BOTTOM", 0, -2)
	frame:Hide()
	self.frame = frame
	ns:On("UNIT_AURA", function(_, unit) if unit == "player" then M:Check() end end)
	ns:On("PLAYER_ENTERING_WORLD", function() M:Check() end)
end

function M:Test()
	frame:Show()
	self.expires = GetTime() + 10
	C_Timer.After(5, function() if not M.active then frame:Hide() end end)
end

ns.Shell:AddPage({
	key = "procs", label = "Shadow Trance", tool = true, order = 50,
	short = "alert when Nightfall makes Shadow Bolt instant",
	desc = "When Nightfall procs Shadow Trance, your next Shadow Bolt is instant. This makes sure you see it.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Big icon while it's up", x, y, function() return db().icon end,
			function(v) db().icon = v end, "A pulsing icon with the time left. Drag it (when unlocked) to move it.")
		y = y - 26
		ui.Check(f, "Text alert", x, y, function() return db().text end, function(v) db().text = v end)
		y = y - 26
		ui.Check(f, "Sound", x, y, function() return db().sound end, function(v) db().sound = v end,
			"Needs Alert sounds on (General).")
		y = y - 34
		local test = ui.Button(f, "Show the icon", 120, function() M:Test() end)
		test:SetPoint("TOPLEFT", x, y)
		y = y - 34
		ui.Note(f, "Needs the Nightfall talent (Affliction). If the game hides your buffs from addons in combat, "
			.. "this can't see the proc.", x, y, 440)
	end,
})
