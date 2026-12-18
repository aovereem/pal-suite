-- Channel ticks: while you channel Drain Life, Drain Soul, Hellfire or Rain
-- of Fire, thin marks on your cast bar show where each tick lands, so you
-- can stop right after one instead of wasting a partial tick.
-- Tick counts are Forever's (Wowhead Forever tooltips, as listed by Warlock
-- Kit, Nov 2026). Ticks are evenly spaced, so the marks sit at 1/N, 2/N...
-- of the bar whatever your haste. (Idea from Warlock Kit; our own code.)
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Channel", "channel")

local function db() return ns.db.channel end

M.SPELLS = {
	{ key = "drainLife", name = "Drain Life", id = 689, ticks = 5 },
	{ key = "drainSoul", name = "Drain Soul", id = 1120, ticks = 5 },
	{ key = "hellfire", name = "Hellfire", id = 1949, ticks = 15 },
	{ key = "rainOfFire", name = "Rain of Fire", id = 5740, ticks = 4 },
}

local marks = {}
M.current = nil -- the spell entry being channelled

local function Bar()
	return _G.PlayerCastingBarFrame or _G.CastingBarFrame
end

-- The entry for a channel, by spell name (the game's own, in any language).
function M:Find(name)
	if type(name) ~= "string" or C.IsSecret(name) then return end
	for _, s in ipairs(self.SPELLS) do
		if name == (C.SpellName(s.id) or s.name) or name == s.name then return s end
	end
end

local function Mark(i, bar)
	local t = marks[i]
	if not t then
		t = bar:CreateTexture(nil, "OVERLAY", nil, 7)
		marks[i] = t
	end
	if t.GetParent and t:GetParent() ~= bar and t.SetParent then t:SetParent(bar) end
	return t
end

function M:Hide()
	for _, t in ipairs(marks) do t:Hide() end
	self.current = nil
end

function M:Show(s)
	local bar = Bar()
	if not bar or not db().on or db()[s.key] == false then return self:Hide() end
	self.current = s
	local w, h = bar:GetWidth(), bar:GetHeight()
	if not (w and w > 0) then return end
	-- the channel bar drains right to left: tick N lands N/ticks of the way
	-- through, at (1 - N/ticks) of the width from the left
	for i = 1, s.ticks - 1 do
		local t = Mark(i, bar)
		t:SetColorTexture(1, 1, 1, db().alpha or 0.8)
		t:SetSize(db().thick or 2, h)
		t:ClearAllPoints()
		t:SetPoint("CENTER", bar, "LEFT", w * (1 - i / s.ticks), 0)
		t:Show()
	end
	for i = s.ticks, #marks do marks[i]:Hide() end
end

function M:OnStart(unit, spellID)
	if unit ~= "player" then return end
	local name = UnitChannelInfo and UnitChannelInfo("player")
	local s = self:Find(name)
	if not s and spellID and not C.IsSecret(spellID) then s = self:Find(C.SpellName(spellID)) end
	if s then self:Show(s) else self:Hide() end
end

function M:Init()
	ns:On("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, _, spellID) M:OnStart(unit, spellID) end)
	ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit) if unit == "player" then M:Hide() end end)
end

ns.Shell:AddPage({
	key = "channel", label = "Channel ticks", tool = true, order = 74,
	short = "tick marks on your cast bar for Drain Life, Hellfire...",
	desc = "While you channel, thin marks on your cast bar show where each tick lands. Stop just after a mark and you lose nothing.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show tick marks", x, y, function() return db().on end, function(v) db().on = v; if not v then M:Hide() end end)
		y = y - 30
		local adv
		adv, y = ui.Advanced(f, x, y)
		f = adv -- the rest is under the fold
		for _, s in ipairs(M.SPELLS) do
			ui.Check(f, ("%s (%d ticks)"):format(C.SpellName(s.id) or s.name, s.ticks), x + 8, y,
				function() return db()[s.key] ~= false end, function(v) db()[s.key] = v end)
			y = y - 26
		end
		y = y - 8
		ui.Note(f, "Marks go on the game's own cast bar. Tick counts come from Wowhead's Forever data.", x, y, 440)
	end,
})
