-- The dock: WarlockPal's buttons in one place instead of all over the screen.
-- Two looks (db.dock.style):
--   "ring" (default): a round orb in the middle with your Soul Shard count,
--          the buttons floating round it, the cooldown bar and reminders
--          under it. No box.
--   "panel": the rows below inside a dark box.
--   top row: shard counter, Life Tap, Sacrifice, summon dial (fixed cells,
--            so a button that hides in a fight leaves its cell, not a shuffle)
--   then:    the cooldown bar, then the reminders row
--   above:   the Shadow Trance icon and the big text alerts
-- Each item can be taken out of the dock (Dock page); it then goes back to
-- its own spot. Secure buttons can only be moved out of combat, so the
-- layout is done then (at login, and after a change once the fight ends).
local _, ns = ...
local M = { members = {} }
ns.Dock = M

local function db() return ns.db.dock end

-- key: the frame's position key (ns:Movable / ns:RestorePosition).
M.ITEMS = {
	{ key = "shards", label = "Soul Shard counter", row = 1 },
	{ key = "lifetap", label = "Life Tap button", row = 1 },
	{ key = "panic", label = "Sacrifice button", row = 1 },
	{ key = "summon", label = "Summon dial", row = 1 },
	{ key = "banish", label = "Banish (on demons, elementals)", row = 1 },
	{ key = "enslave", label = "Subjugate Demon (on demons)", row = 1 },
	{ key = "stones", label = "Stones popout", row = 1 },
	{ key = "cooldowns", label = "Cooldown bar", row = 2 },
	{ key = "reminders", label = "Reminders", row = 3 },
	{ key = "trance", label = "Shadow Trance icon (above)", row = 0 },
	{ key = "pet", label = "Pet bar", row = 4, off = true },
	{ key = "tracker", label = "DoT tracker", row = 5, off = true },
}
local byKey = {}
for _, it in ipairs(M.ITEMS) do byKey[it.key] = it end

local PAD, GAP, LABEL = 8, 6, 16

function M:Holds(key)
	local it = byKey[key]
	if not it or not ns.db or not db().on then return false end
	local v = db().items[key]
	if v == nil then return not it.off end
	return v
end

local function Build()
	if M.frame then return M.frame end
	local f = CreateFrame("Frame", "WarlockPalDock", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(200, 120)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:SetFrameStrata("LOW")
	ns:ApplyBackdrop(f)
	-- a title strip to drag the dock by (the panel itself lets clicks through)
	local head = CreateFrame("Frame", nil, f)
	head:SetPoint("TOPLEFT", 0, 0)
	head:SetPoint("TOPRIGHT", 0, 0)
	head:SetHeight(14)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function()
		if not ns.db.locked and not InCombatLockdown() then ns.Kit.BeginMove(f) end
	end)
	head:SetScript("OnDragStop", function()
		ns.Kit.EndMove(f, function() ns:SavePosition(f, "dock") end)
	end)
	head.text = head:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	head.text:SetPoint("TOPLEFT", PAD, -2)
	head.text:SetText("WarlockPal")
	head.text:SetTextColor(0.58, 0.51, 0.79)
	f.head = head
	-- the orb (ring look): a purple ring round a dark disc, plain circles
	-- from the game's own round mask texture
	local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
	f.rim = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	f.rim:SetTexture(CIRCLE)
	f.rim:SetVertexColor(0.58, 0.51, 0.79, 0.95)
	f.disc = f:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.disc:SetTexture(CIRCLE)
	f.disc:SetVertexColor(0.06, 0.02, 0.1, 0.92)
	f.glow = f:CreateTexture(nil, "BACKGROUND", nil, 0)
	f.glow:SetTexture(CIRCLE)
	f.glow:SetVertexColor(0.45, 0.2, 0.75, 0.25)
	-- WarlockPal's own art (Art folder): a shadow-purple void with slow fel
	-- fire curling round it, a matte band held by four bone claws, and fel
	-- rune dashes along the band (they turn red when shards run low); the glass shine sits on the shard icon (LayoutRing)
	if ns:Art("orb_base") then
		f.art = true
		f.disc:SetTexture(ns:Art("orb_base"))
		f.disc:SetVertexColor(1, 1, 1, 1)
		f.rim:SetTexture(ns:Art("orb_frame"))
		f.rim:SetDrawLayer("ARTWORK", 1)
		f.rim:SetVertexColor(1, 1, 1, 1)
		f.runes = f:CreateTexture(nil, "ARTWORK", nil, 3)
		f.runes:SetTexture(ns:Art("orb_runes"))
		f.runes:SetBlendMode("ADD")
		f.swirl = f:CreateTexture(nil, "BACKGROUND", nil, 3)
		f.swirl:SetTexture(ns:Art("orb_swirl"))
		f.swirl:SetBlendMode("ADD")
		f.swirl:SetVertexColor(ns.FEL[1], ns.FEL[2], ns.FEL[3], 0.22)
		local spin = f.swirl:CreateAnimationGroup()
		local rot = spin and spin:CreateAnimation("Rotation")
		if rot then
			rot:SetDegrees(-360)
			rot:SetDuration(90)
			spin:SetLooping("REPEAT")
			spin:Play()
		end
	end
	-- the orb itself drags the dock (ring look)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function()
		if not ns.db.locked and not InCombatLockdown() then ns.Kit.BeginMove(f) end
	end)
	f:SetScript("OnDragStop", function()
		ns.Kit.EndMove(f, function() ns:SavePosition(f, "dock") end)
	end)
	ns:RestorePosition(f, "dock", { "CENTER", "CENTER", -260, -140 }, true)
	M.frame = f
	return f
end

-- A frame asks for its place (from ns:RestorePosition).
function M:Place(frame, key)
	self.members[key] = frame
	self:Layout()
end

local function Size(fr)
	local s = fr.GetScale and fr:GetScale() or 1
	return (fr:GetWidth() or 0) * s, (fr:GetHeight() or 0) * s, s
end

local function Put(fr, x, y, point)
	local _, _, s = Size(fr)
	fr:ClearAllPoints()
	fr:SetPoint(point or "TOPLEFT", M.frame, "TOPLEFT", x / s, -y / s)
end

-- Around the orb: angle in degrees (0 = right, 90 = up), at radius r.
local function Around(fr, deg, r)
	local _, _, s = Size(fr)
	local a = math.rad(deg)
	fr:ClearAllPoints()
	fr:SetPoint("CENTER", M.frame, "CENTER", math.cos(a) * r / s, math.sin(a) * r / s)
end

local ORB = 60          -- orb size
local CENTER = 40       -- the shard icon in the middle
local RING = { lifetap = 135, summon = 45, panic = 225, banish = 0, enslave = 315, stones = 90 } -- where each button floats

local function Style() return db().style or "ring" end

-- One size for every button in the ring look (db.dock.btn, default 30), so
-- nothing looks hodgepodged. nil when the frame isn't docked that way.
function M:Btn(key)
	if not (ns.db and db().on and Style() == "ring" and self:Holds(key)) then return nil end
	return db().btn or 30
end

-- Sizes the frames go back to when they leave the dock.
local OWN = {
	shards = function() return 34 end,
	lifetap = function() return 36 end,
	panic = function() return ns.db.panic.size or 44 end,
	banish = function() return 30 end,
	enslave = function() return 30 end,
	stones = function() return 30 end,
}

-- The ring is a shard gauge: one pip per shard you keep (up to "Keep at
-- most"), lit for each shard you hold. Red while you're under the low-shard
-- warning; gold pips past the cap are extras waiting to be deleted.
local MAXPIPS = 40
M.pips = {}

function M:Gauge()
	local f = self.frame
	if not (f and db().on and Style() == "ring" and db().gauge ~= false) then
		for _, p in ipairs(self.pips) do p:Hide() end
		if f and f.rim then M:RimColor(false) end
		return
	end
	local S = ns.Shards
	local count, limit, low = 0, 0, 0
	if S and S.loaded then
		count, limit = S.count or 0, S:Limit() or 0
		low = ns.db.shards.low or 0
	end
	local n = math.max(1, math.min(MAXPIPS, math.max(limit, count)))
	local r = ORB / 2 - 5
	local size = n > 24 and 3 or (n > 16 and 4 or 5)
	local lowNow = count < low
	for i = 1, n do
		local p = self.pips[i]
		if not p then
			p = f:CreateTexture(nil, "ARTWORK", nil, 2)
			p:SetTexture(ns:Art("pip") or ns.CIRCLE)
			self.pips[i] = p
		end
		-- clockwise from the top
		local a = math.rad(90 - (i - 0.5) * 360 / n)
		if f.art then
			-- soul shard crystals pointing outward
			p:SetSize(size + 2, size + 2)
			if p.SetRotation then p:SetRotation(a - math.pi / 2) end
		else
			p:SetSize(size, size)
		end
		p:ClearAllPoints()
		p:SetPoint("CENTER", f, "CENTER", math.cos(a) * r, math.sin(a) * r)
		if i <= count and i > limit then p:SetVertexColor(1, 0.75, 0.2, 1)     -- extra
		elseif i <= count and lowNow then p:SetVertexColor(1, 0.25, 0.25, 1)    -- low
		elseif i <= count then p:SetVertexColor(0.75, 0.4, 1, 1)                -- held
		else p:SetVertexColor(0.25, 0.2, 0.32, 0.9) end                         -- empty
		p:Show()
	end
	for i = n + 1, #self.pips do self.pips[i]:Hide() end
	self:RimColor(lowNow)
end

-- The orb's one edge: quiet normally, red only when shards run low.
function M:RimColor(low)
	local f = self.frame
	if not (f and f.rim) then return end
	if f.art then
		-- the art's band keeps its colour; its fel runes go red
		if low then f.runes:SetVertexColor(1, 0.2, 0.15, 0.9)
		else f.runes:SetVertexColor(ns.FEL[1], ns.FEL[2], ns.FEL[3], 0.9) end
	elseif low then f.rim:SetVertexColor(0.6, 0.12, 0.12, 1)
	else f.rim:SetVertexColor(0.22, 0.16, 0.3, 1) end
end

function M:LayoutRing(f)
	f:SetSize(ORB, ORB)
	if f.SetBackdropColor then f:SetBackdropColor(0, 0, 0, 0); f:SetBackdropBorderColor(0, 0, 0, 0) end
	f.head:Hide()
	f:EnableMouse(true)
	-- one thin rim round a dark disc; no outer halo
	f.rim:Show(); f.disc:Show(); f.glow:Hide()
	f.rim:SetPoint("CENTER")
	-- (the art's band sits at 80% of the texture so the horns fit outside it)
	if f.art then
		f.rim:SetSize(ORB * 1.25, ORB * 1.25)
		f.runes:Show(); f.runes:SetPoint("CENTER"); f.runes:SetSize(ORB * 1.25, ORB * 1.25)
	else
		f.rim:SetSize(ORB, ORB)
	end
	f.disc:SetPoint("CENTER")
	if f.art then f.disc:SetSize(ORB, ORB) else f.disc:SetSize(ORB - 3, ORB - 3) end
	if f.swirl then f.swirl:Show(); f.swirl:SetPoint("CENTER"); f.swirl:SetSize(ORB, ORB) end
	-- the shard counter is the orb's heart, dead centre
	local sh = self.members.shards
	if sh and self:Holds("shards") then
		sh:SetScale(1)
		sh:SetSize(CENTER, CENTER)
		sh:ClearAllPoints()
		sh:SetPoint("CENTER", f, "CENTER", 0, 0)
		-- glass shine over the whole orb (drawn by the shard icon, which sits
		-- above the orb)
		if f.art then
			if not self.shine then
				self.shine = sh:CreateTexture(nil, "OVERLAY", nil, 7)
				self.shine:SetTexture(ns:Art("orb_shine"))
			end
			self.shine:ClearAllPoints()
			self.shine:SetPoint("CENTER", f, "CENTER", 0, 0)
			self.shine:SetSize(ORB, ORB)
			self.shine:Show()
		end
	elseif self.shine then
		self.shine:Hide()
	end
	local btn = db().btn or 30
	for key, deg in pairs(RING) do
		local fr = self.members[key]
		if fr and self:Holds(key) then
			fr:SetScale(1)
			fr:SetSize(btn, btn)
			Around(fr, deg, ORB / 2 + btn / 2 + 4)
		end
	end
	-- under the orb: reminders (hidden in a fight), then cooldowns (centered)
	local below = ORB / 2 + btn * 0.7 + 16 -- (below the lower buttons and the "+N extra")
	for _, key in ipairs({ "reminders", "cooldowns", "pet", "tracker" }) do
		local fr = self.members[key]
		if fr and self:Holds(key) then
			local _, h, s = Size(fr)
			fr:ClearAllPoints()
			fr:SetPoint("TOP", f, "CENTER", 0, -below / s)
			below = below + math.max(h, 20) + (key == "reminders" and LABEL or GAP)
		end
	end
	self:Gauge()
	return ORB / 2
end

function M:Layout()
	if InCombatLockdown() then self.pending = true return end
	self.pending = false
	local f = Build()
	f:SetShown(db().on)
	if not db().on then
		self:Gauge()
		return
	end
	local above = 4
	if Style() == "ring" then
		self:LayoutRing(f)
		above = 8
		return self:LayoutAbove(f, above)
	end
	f.head:Show()
	f:EnableMouse(false)
	self:Gauge()
	for _, t in ipairs({ f.rim, f.disc, f.glow, f.swirl, f.runes, self.shine }) do t:Hide() end
	for key, own in pairs(OWN) do
		local fr = self.members[key]
		if fr then local n = own(); fr:SetSize(n, n) end
	end
	if f.SetBackdropColor then
		f:SetBackdropColor(0, 0, 0, db().panel and 0.6 or 0)
		f:SetBackdropBorderColor(0.58, 0.51, 0.79, db().panel and 0.7 or 0)
	end
	local y = 16
	local width = 160
	-- row 1: buttons side by side
	local x, tallest = PAD, 0
	for _, it in ipairs(self.ITEMS) do
		local fr = self.members[it.key]
		if it.row == 1 and fr and self:Holds(it.key) then
			local w, h = Size(fr)
			Put(fr, x, y)
			x = x + w + GAP + 4
			tallest = math.max(tallest, h)
		end
	end
	if tallest > 0 then
		y = y + tallest + LABEL
		width = math.max(width, x + PAD)
	end
	-- rows 2+: one frame each, full width
	for row = 2, 5 do
		for _, it in ipairs(self.ITEMS) do
			local fr = self.members[it.key]
			if it.row == row and fr and self:Holds(it.key) then
				local w, h = Size(fr)
				Put(fr, PAD, y)
				y = y + math.max(h, 20) + (row == 3 and LABEL or GAP)
				width = math.max(width, w + 2 * PAD)
			end
		end
	end
	f:SetSize(width, y + PAD - GAP)
	self:LayoutAbove(f, above)
end

-- Above the dock: the Trance icon, then the alerts.
function M:LayoutAbove(f, above)
	local tr = self.members.trance
	if tr and self:Holds("trance") then
		local _, h, s = Size(tr)
		tr:ClearAllPoints()
		tr:SetPoint("BOTTOM", f, "TOP", 0, (above + 14) / s) -- (its timer text sits under it)
		above = above + h + 18
	end
	local alert = ns.alertFrame
	if alert then
		alert:ClearAllPoints()
		if db().alerts then alert:SetPoint("BOTTOM", f, "TOP", 0, above)
		else alert:SetPoint("TOP", UIParent, "TOP", 0, -150) end
	end
end

-- Fades everything in the dock except the summon dial (while it's open),
-- or brings it back. Alpha only, so it works in combat.
local FADE = 0.2
-- keep: the member whose dial is open stays bright (default the summon dial)
-- Tracks every open dial, so two dials opening and closing in any order
-- never leave a button faded: a frame is faded only while some dial is open
-- and it isn't that dial's own button.
M.open = {}
function M:Dim(on, keep)
	keep = keep or "summon"
	self.open[keep] = on and true or nil
	local any = next(self.open) ~= nil
	self.dimmed = any
	local list = { { false, self.frame }, { false, ns.alertFrame } }
	for key, fr in pairs(self.members) do list[#list + 1] = { key, fr } end
	for _, e in ipairs(list) do
		local key, fr = e[1], e[2]
		if fr and fr.SetAlpha then
			local fade = any and not (key and self.open[key])
			if fade and not fr._undim then
				fr._undim = fr:GetAlpha() or 1
				fr:SetAlpha(fr._undim * FADE)
			elseif not fade and fr._undim then
				fr:SetAlpha(fr._undim)
				fr._undim = nil
			end
		end
	end
end

-- Hands a frame back to its own spot (taken out of the dock, or dock off).
function M:Release(key)
	local p = ns.placed[key]
	if p and OWN[key] and not InCombatLockdown() then local n = OWN[key](); p[1]:SetSize(n, n) end
	if key == "summon" and ns.Summon and ns.Summon.Apply then ns.Summon:Apply() end
	self.members[key] = nil
	if key == "shards" and self.shine then self.shine:Hide() end
	if p and not InCombatLockdown() then ns:RestorePosition(p[1], key, p[2], true) end
end

function M:Apply()
	if InCombatLockdown() then self.pending = true return ns:Print("the dock changes after this fight") end
	for _, it in ipairs(self.ITEMS) do
		local p = ns.placed[it.key]
		if p then
			if self:Holds(it.key) then self.members[it.key] = p[1] else self:Release(it.key) end
		end
	end
	if not db().on and ns.alertFrame then
		ns.alertFrame:ClearAllPoints()
		ns.alertFrame:SetPoint("TOP", UIParent, "TOP", 0, -150)
	end
	self:Layout()
	-- Banish / Subjugate only show while docked
	if ns.CCT and ns.CCT.UpdateRing then ns.CCT:UpdateRing() end
	if ns.Reminders and ns.Reminders.UpdateStones then ns.Reminders:UpdateStones() end
end

ns:On("PLAYER_REGEN_ENABLED", function() if M.pending then M:Apply() end end)
-- once every tool has set itself up: lay out (sizes are known by then)
ns:On("PLAYER_ENTERING_WORLD", function() if ns.db then M:Apply() end end)

ns.Shell:AddPage({
	key = "dock", label = "Dock", order = 5,
	short = "all the buttons round one movable orb",
	desc = "WarlockPal's buttons around one orb with your Soul Shard count (or in rows). Unlock frames to drag it all. Alerts show just above it.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Gather buttons into the dock", x, y, function() return db().on end,
			function(v) db().on = v; M:Apply() end, nil, true)
		y = y - 26
		ui.Check(f, "Round orb with the buttons floating round it", x, y, function() return Style() == "ring" end,
			function(v) db().style = v and "ring" or "panel"; M:Layout() end, "Off: rows of buttons in a box.", true)
		y = y - 26
		ui.Check(f, "Ring shows your shards (one dot each, red when low)", x + 16, y, function() return db().gauge ~= false end,
			function(v) db().gauge = v; M:Gauge() end, nil, true)
		y = y - 26
		ui.Label(f, "Button size", "GameFontHighlight"):SetPoint("TOPLEFT", x + 20, y - 3)
		local btnBox = ui.NumberBox(f, 40, function() return db().btn or 30 end, function(v)
			db().btn = math.max(20, math.min(48, math.floor(v))); M:Layout()
			if ns.Reminders and ns.Reminders.Refresh then ns.Reminders:Refresh() end
		end)
		btnBox:SetPoint("TOPLEFT", x + 110, y)
		y = y - 30
		ui.Check(f, "Dark panel behind them (box look)", x, y, function() return db().panel end,
			function(v) db().panel = v; M:Layout() end, nil, true)
		y = y - 26
		ui.Check(f, "Text alerts just above the dock", x, y, function() return db().alerts end,
			function(v) db().alerts = v; M:Layout() end, "Off: alerts show at the top middle of the screen.", true)
		y = y - 26
		ui.Check(f, "WarlockPal's own art (orb, rims, dial ring)", x, y, function() return ns.db.art ~= false end,
			function(v) ns.db.art = v; ns:Print("the new art shows after a reload (General > Reload UI)") end,
			"Off: plain circles. Changes after a reload (General > Reload UI).", true)
		y = y - 34
		ui.Label(f, "In the dock", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y)
		y = y - 20
		-- two columns, so the list fits the window
		local half = math.ceil(#M.ITEMS / 2)
		local top = y
		for i, it in ipairs(M.ITEMS) do
			if i == half + 1 then y = top end
			local cx = (i > half) and (x + 230) or (x + 8)
			ui.Check(f, it.label, cx, y, function() return M:Holds(it.key) or (not db().on and (db().items[it.key] ~= false) and not it.off) end,
				function(v) db().items[it.key] = v; M:Apply() end, nil, true)
			y = y - 26
		end
		y = top - half * 26 - 6
		ui.Note(f, "Anything left out goes back to its own spot. A tool you switch off leaves a gap until you reload.", x, y, 440)
	end,
})
