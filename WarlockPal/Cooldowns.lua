-- Cooldown bar: a row of icons for your longer cooldowns (Death Coil, Howl
-- of Terror, Shadow Ward, Fel Domination...), each with a swipe and its time
-- left. Either only while they cool down, or always (ready ones bright).
-- In a fight the game may hide cooldowns from addons; then the bar keeps
-- counting from what it last read, or from your cast and the length it
-- learned. (Idea from Warlock Kit; our own code.)
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Cooldowns", "cooldowns")

local function db() return ns.db.cooldowns end

-- len: a fallback length (sec) until one is read from the game.
M.LIST = {
	{ key = "deathCoil", id = 6789, name = "Death Coil", len = 120 },
	{ key = "howl", id = 5484, name = "Howl of Terror", len = 40 },
	{ key = "shadowWard", id = 6229, name = "Shadow Ward", len = 30 },
	{ key = "felDom", id = 18708, name = "Fel Domination", len = 300 },
	{ key = "amplify", id = 18288, name = "Amplify Curse", len = 180 },
	{ key = "soulFire", id = 6353, name = "Soul Fire", len = 60 },
	{ key = "inferno", id = 1122, name = "Inferno", len = 3600 },
	{ key = "ritualDoom", id = 18540, name = "Ritual of Doom", len = 3600 },
	{ key = "shadowburn", id = 17877, name = "Shadowburn", len = 15, off = true },
	{ key = "conflagrate", id = 17962, name = "Conflagrate", len = 10, off = true },
}

local GCD = 1.6
local holder
local icons = {}
M.rec = {}   -- key -> { start, duration } last known
M.known = {} -- key -> spell name in the book

local function Wanted(def)
	local v = db().spells[def.key]
	if v == nil then return not def.off end
	return v
end

function M:RefreshKnown()
	local k = {}
	for _, def in ipairs(self.LIST) do
		local name = C.SpellName(def.id) or def.name
		if name and C.KnownByName(name) then k[def.key] = name end
	end
	self.known = k
end

-- start, duration from the game (0, 0 = ready), or nil when it won't say.
local function Read(name)
	local ok, s, d
	if C_Spell and C_Spell.GetSpellCooldown then
		ok, s, d = pcall(function()
			local info = C_Spell.GetSpellCooldown(name)
			if info then return info.startTime, info.duration end
		end)
	elseif GetSpellCooldown then
		ok, s, d = pcall(GetSpellCooldown, name)
	end
	if not ok or C.IsSecret(s, d) or type(s) ~= "number" or type(d) ~= "number" then return nil end
	if d <= GCD or s <= 0 then return 0, 0 end
	return s, d
end

-- Seconds left on one (0 = ready), start, duration.
function M:Left(def, now)
	local name = self.known[def.key]
	if not name then return end
	local s, d = Read(name)
	if s then
		if d > 0 then
			self.rec[def.key] = { s, d }
			db().lens[def.key] = math.floor(d + 0.5)
		else
			self.rec[def.key] = nil
		end
	end
	local r = self.rec[def.key]
	if not r then return 0 end
	local left = r[1] + r[2] - now
	if left <= 0 then self.rec[def.key] = nil return 0 end
	return left, r[1], r[2]
end

-- Your cast: start its cooldown now if the game won't tell us.
function M:OnCast(unit, spellID)
	if unit ~= "player" or not spellID or C.IsSecret(spellID) then return end
	local name = C.SpellName(spellID)
	if not name or C.IsSecret(name) then return end
	for _, def in ipairs(self.LIST) do
		if self.known[def.key] == name then
			local s = Read(name)
			if not s then
				self.rec[def.key] = { GetTime(), db().lens[def.key] or def.len }
			end
		end
	end
end

local function Icon(i)
	local f = icons[i]
	if f then return f end
	f = CreateFrame("Frame", nil, holder)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints()
	f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
	f.cd:SetAllPoints()
	if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(true) end
	ns:Roundify(f)
	if f.round then
		-- a round swipe to match the round icon
		if f.cd.SetSwipeTexture then pcall(f.cd.SetSwipeTexture, f.cd, ns.CIRCLE) end
		if f.cd.SetUseCircularEdge then pcall(f.cd.SetUseCircularEdge, f.cd, true) end
	end
	f.time = f:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	f.time:SetPoint("CENTER", 0, 0)
	icons[i] = f
	return f
end

function M:Update(now)
	if not holder then return end
	if not db().show then holder:Hide() return end
	holder:Show()
	local size = (ns.Dock and ns.Dock:Btn("cooldowns")) or db().size or 32
	local n = 0
	for _, def in ipairs(self.LIST) do
		if self.known[def.key] and Wanted(def) then
			local left, s, d = self:Left(def, now)
			if left and (left > 0 or db().always) then
				n = n + 1
				local f = Icon(n)
				f:SetSize(size, size)
				f:ClearAllPoints()
				f:SetPoint("LEFT", (n - 1) * (size + 4), 0)
				f.icon:SetTexture(C.SpellIcon(self.known[def.key]) or C.SpellIcon(def.id))
				f.icon:SetDesaturated(left > 0)
				if left > 0 then
					if f.started ~= s then f.cd:SetCooldown(s, d); f.started = s end
					f.time:SetText(ns:FormatTime(left))
				else
					if f.started then f.cd:Clear(); f.started = nil end
					f.time:SetText("")
				end
				f:Show()
			end
		end
	end
	for i = n + 1, #icons do icons[i]:Hide() end
	holder:SetSize(math.max(1, n) * (size + 4), size)
end

function M:OnSpellsChanged() self:RefreshKnown() end

function M:Init()
	holder = CreateFrame("Frame", "WarlockPalCooldowns", UIParent)
	holder:SetSize(32, 32)
	holder:EnableMouse(true)
	ns:Movable(holder, "cooldowns", { "CENTER", "CENTER", 0, -200 })
	self:RefreshKnown()
	ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID) M:OnCast(unit, spellID) end)
end

ns.Shell:AddPage({
	key = "cooldowns", label = "Cooldown bar", tool = true, order = 76,
	short = "row of icons for Death Coil, Howl, Shadow Ward...",
	desc = "Your longer cooldowns as a row of icons with time left. Unlock frames to drag it.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the cooldown bar", x, y, function() return db().show end, function(v) db().show = v end)
		y = y - 30
		local adv
		adv, y = ui.Advanced(f, x, y)
		f = adv -- the rest is under the fold
		ui.Check(f, "Always show the icons (ready ones bright)", x, y, function() return db().always end,
			function(v) db().always = v end, "Off: an icon shows only while that spell cools down.")
		y = y - 30
		ui.Label(f, "Icon size", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local sizeBox = ui.NumberBox(f, 40, function() return db().size or 32 end, function(v)
			db().size = math.max(16, math.min(64, math.floor(v)))
		end)
		sizeBox:SetPoint("TOPLEFT", x + 84, y)
		y = y - 32
		ui.Label(f, "Which cooldowns", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y)
		y = y - 20
		for i, def in ipairs(M.LIST) do
			local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
			ui.Check(f, C.SpellName(def.id) or def.name, x + 8 + col * 220, y - row * 26,
				function() return Wanted(def) end, function(v) db().spells[def.key] = v end)
		end
		y = y - math.ceil(#M.LIST / 2) * 26 - 8
		ui.Note(f, "Only spells you know show up. If the game hides cooldowns in combat, it counts from your cast.", x, y, 440)
	end,
})
