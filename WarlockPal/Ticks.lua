-- Mana ticks: the five-second rule and the regen ("server") tick.
--
-- A thin strip on your mana bar (or anywhere you drag it):
--   gold fill  = the five-second rule: 5 seconds after a spell that costs
--                mana, before Spirit regen starts again; it drains to empty.
--   white spark = where the next regen tick lands. The tick timing is LEARNED
--                from your own mana and health going up, not assumed, because
--                sources disagree on whether Forever still ticks every 2
--                seconds or regenerates continuously like retail. If the
--                gains come continuously there are no ticks to time, and the
--                strip shows your regen per second instead.
-- Once learned, the spark keeps running in combat even if the game hides
-- your mana there (the tick is a fixed heartbeat).
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Ticks", "ticks")

local function db() return ns.db.ticks end
local MANA = C.MANA
local FSR = 5
local KEEP = 16       -- gains remembered per source
local SLOP = 0.25     -- seconds a tick may be off and still count as a tick

M.fsrEnd = 0
M.gains = { mana = {}, health = {}, drink = {} }
M.model = { mana = { kind = "learning", n = 0 }, health = { kind = "learning", n = 0 }, drink = { kind = "learning", n = 0 } }
M.last = {}           -- last readable value per source
M.casts = 0

---------------------------------------------------------------------------
-- Learning the tick from gains
---------------------------------------------------------------------------

local function median(t)
	local s = {}
	for i, v in ipairs(t) do s[i] = v end
	table.sort(s)
	return s[math.ceil(#s / 2)]
end

-- How far t is from a whole number of periods (seconds).
local function off(dt, period)
	local k = math.floor(dt / period + 0.5)
	if k < 1 then k = 1 end
	return math.abs(dt - k * period)
end

-- list: { {t=, amt=}, ... } oldest first. Returns a model table:
-- { kind = "learning"|"ticks"|"continuous"|"irregular", n, period, anchor, amt, rate }
function M.Learn(list, big, minN)
	if big then
		-- drink ticks are big; a regen trickle between them is not
		local mx = 0
		for _, g in ipairs(list) do if g.amt > mx then mx = g.amt end end
		local f = {}
		for _, g in ipairs(list) do if g.amt >= mx * 0.4 then f[#f + 1] = g end end
		list = f
	end
	local n = #list
	local d = {}
	for i = 2, n do
		local x = list[i].t - list[i - 1].t
		if x > 0.05 and x <= 6 then d[#d + 1] = x end
	end
	minN = minN or 4
	if n < minN or #d < minN - 1 then return { kind = "learning", n = n } end
	local med = median(d)
	if med < 0.7 then
		-- many small gains a second: continuous regen
		local span = list[n].t - list[1].t
		local sum = 0
		for i = 2, n do sum = sum + list[i].amt end
		return { kind = "continuous", n = n, rate = span > 0 and sum / span or nil }
	end
	local fit, total = 0, 0
	for _, x in ipairs(d) do
		if math.abs(x - med) <= SLOP then fit = fit + 1; total = total + x end
	end
	if fit < math.min(2, #d) then return { kind = "irregular", n = n } end
	-- whole tenths: a heartbeat is a round number, and rounding stops the
	-- spark drifting during long fights when the mana can't be read
	local period = math.floor(total / fit * 10 + 0.5) / 10
	local good = 0
	for _, x in ipairs(d) do if off(x, period) <= SLOP then good = good + 1 end end
	if good / #d < 0.6 then return { kind = "irregular", n = n } end
	-- anchor on the newest gain that sits on the beat
	local anchor, amts = nil, {}
	for i = n, 2, -1 do
		if off(list[i].t - list[i - 1].t, period) <= SLOP then
			anchor = anchor or list[i].t
			amts[#amts + 1] = list[i].amt
		end
	end
	return { kind = "ticks", n = n, period = period, anchor = anchor or list[n].t, amt = median(amts) }
end

-- The model that drives the spark: whichever source saw a tick last
-- (it's one heartbeat; the newest sighting has the least drift).
function M:Beat()
	local best, bsrc
	for _, src in ipairs({ "mana", "drink", "health" }) do
		local m = self.model[src]
		if m.kind == "ticks" and (not best or m.anchor > best.anchor) then best, bsrc = m, src end
	end
	return best, bsrc
end

-- Seconds to the next tick, and the period (nil if not known).
function M:NextTick(now)
	local m = self:Beat()
	if not m then return nil end
	local since = (now - m.anchor) % m.period
	return m.period - since, m.period
end

local function Eating()
	local found
	C.ForEachAura("player", "HELPFUL", function(a)
		if a.hidden or not a.name then return end
		if a.name == "Drink" or a.name == "Food" or a.name == "Refreshment" or a.name == "Food & Drink" then
			found = true
			return true
		end
	end)
	return found
end

function M:Gain(src, amt, now)
	local list = self.gains[src]
	list[#list + 1] = { t = now, amt = amt }
	while #list > KEEP do table.remove(list, 1) end
	local drink = src == "drink"
	self.model[src] = M.Learn(list, drink, drink and 3 or 4)
	self:SaveDiag(src)
end

-- What was seen, kept in the saved variables so it can be read from the
-- WTF folder after a reload (gap:amount pairs, newest last).
function M:SaveDiag(src)
	local m, list = self.model[src], self.gains[src]
	local d = {}
	for i = math.max(2, #list - 9), #list do
		d[#d + 1] = ("%.2f:+%d"):format(list[i].t - list[i - 1].t, math.floor(list[i].amt + 0.5))
	end
	db().diag = type(db().diag) == "table" and db().diag or {}
	db().diag[src] = ("%s %s n=%d | %s"):format(m.kind, m.period and ("%.1fs"):format(m.period)
		or (m.rate and ("%.1f/s"):format(m.rate) or ""), m.n or 0, table.concat(d, " "))
end

-- A spell that gives you mana or health on its own (not regen).
local NOT_REGEN = { [1454] = true, [1455] = true, [1456] = true, [11687] = true, [11688] = true, [11689] = true,
	[18220] = true, [18937] = true, [18938] = true }

function M:Seen(src, value, now)
	local prev = self.last[src]
	self.last[src] = value
	if not prev or value <= prev then return end
	if now - (self.lastOwnGain or 0) < 0.5 then return end -- Life Tap, Dark Pact
	if src == "health" then
		-- Drain Life, healthstones and heals land in combat; learn out of it
		if C.Test(UnitAffectingCombat, "player") or self.channeling then return end
	end
	if self.drinking then
		if src == "mana" then
			self:Gain("drink", value - prev, now)
			self:Float(value - prev, now)
		end
		return
	end
	self:Gain(src, value - prev, now)
	if src == "mana" then self:Float(value - prev, now) end
end

function M:ReadMana(now)
	local v = C.Number(UnitPower, "player", MANA)
	self.manaReadable = v ~= nil
	if v then self:Seen("mana", v, now) else self.last.mana = nil end
end

function M:ReadHealth(now)
	local v = C.Number(UnitHealth, "player")
	if v then self:Seen("health", v, now) else self.last.health = nil end
end

---------------------------------------------------------------------------
-- The five-second rule
---------------------------------------------------------------------------

local costCache = {}

-- true / false when the spell's cost can be read (cached, since the game
-- may hide it in combat), nil when it can't.
function M.CostsMana(id)
	if type(id) ~= "number" or C.IsSecret(id) then return nil end
	if costCache[id] ~= nil then return costCache[id] end
	local fn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
	if not fn then return nil end
	local ok, costs = pcall(fn, id)
	if not ok or type(costs) ~= "table" or C.IsSecret(costs) then return nil end
	local mana = false
	for _, c in ipairs(costs) do
		local kind, cost = c.type, c.cost or c.minCost
		if not C.IsSecret(kind, cost) and kind == MANA and type(cost) == "number" and cost > 0 then mana = true end
	end
	costCache[id] = mana
	return mana
end

local FREE_NAMES -- Life Tap, Shoot (wand), Dark Pact: no mana spent
local function FreeByName(id)
	if not FREE_NAMES then
		FREE_NAMES = {}
		for _, s in ipairs({ { 1454, "Life Tap" }, { 5019, "Shoot" }, { 18220, "Dark Pact" } }) do
			FREE_NAMES[C.SpellName(s[1]) or s[2]] = true
		end
	end
	local name = type(id) == "number" and not C.IsSecret(id) and C.SpellName(id)
	return name and not C.IsSecret(name) and FREE_NAMES[name] or false
end

function M:OnCast(spellId, now)
	self.casts = self.casts + 1
	if type(spellId) == "number" and not C.IsSecret(spellId) and NOT_REGEN[spellId] then self.lastOwnGain = now end
	if FreeByName(spellId) then
		if C.SpellName(spellId) ~= (C.SpellName(5019) or "Shoot") then self.lastOwnGain = now end
		return
	end
	local mana = M.CostsMana(spellId)
	if mana == false then return end
	-- unknown cost (hidden): a warlock spell almost always costs mana
	self.fsrEnd = now + FSR
	self.fsrSounded = false
	local name = type(spellId) == "number" and not C.IsSecret(spellId) and C.SpellName(spellId)
	self.lastSpell = (name and not C.IsSecret(name)) and name or "a spell"
end

function M:FsrLeft(now)
	local left = self.fsrEnd - now
	return left > 0 and left or nil
end

---------------------------------------------------------------------------
-- The strip
---------------------------------------------------------------------------

local strip

local function Path(t, ...)
	for i = 1, select("#", ...) do
		if type(t) ~= "table" then return nil end
		t = t[(select(i, ...))]
	end
	return type(t) == "table" and t or nil
end

local function PlayerManaBar()
	local c = {
		Path(_G, "PlayerFrameManaBar"),
		Path(PlayerFrame, "manabar"),
		Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain", "ManaBarArea", "ManaBar"),
		Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain", "ManaBar"),
	}
	for i = 1, 4 do
		if c[i] and c[i].GetLeft then return c[i] end
	end
end

local function Rect(region)
	local ok, l, b, w, h = pcall(function() return region:GetLeft(), region:GetBottom(), region:GetWidth(), region:GetHeight() end)
	if not ok or C.IsSecret(l, b, w, h) or not (l and b and w and h) or w <= 0 then return nil end
	local sc = (region:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	return l * sc, b * sc, w * sc, h * sc
end

-- Looks: one quiet element at a time, drawn on the mana bar itself.
--   five-second rule: a thin gold line along the bar's bottom edge that
--     shrinks to nothing (regen is off while it's there)
--   after it: a soft spark sweeping the bar once per regen tick
--   drinking: the seconds to the next tick at the bar's right end, and a
--     soft flash across the bar as each tick lands
local SPARK = { 0.75, 0.9, 1 }
local GOLD = { 1, 0.8, 0.3 }
local FEL = { 0.55, 1, 0.45 }

local function Build()
	strip = CreateFrame("Frame", "WarlockPalTicks", UIParent)
	strip:SetFrameStrata("MEDIUM")
	strip:SetFrameLevel(60)
	strip:SetSize(150, 10)
	strip:EnableMouse(false)
	if strip.SetClipsChildren then strip:SetClipsChildren(false) end
	-- only used when it has its own spot (not on the mana bar)
	strip.bg = strip:CreateTexture(nil, "BACKGROUND")
	strip.bg:SetAllPoints()
	strip.bg:SetColorTexture(0.06, 0.05, 0.08, 0.8)
	strip.edge = strip:CreateTexture(nil, "BORDER")
	strip.edge:SetPoint("TOPLEFT", -1, 1)
	strip.edge:SetPoint("BOTTOMRIGHT", 1, -1)
	strip.edge:SetColorTexture(0.24, 0.18, 0.3, 0.9)
	strip.fsr = strip:CreateTexture(nil, "ARTWORK")
	strip.fsr:SetPoint("BOTTOMLEFT")
	strip.fsr:SetHeight(2)
	strip.fsr:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.9)
	strip.flash = strip:CreateTexture(nil, "ARTWORK")
	strip.flash:SetAllPoints()
	strip.flash:SetColorTexture(1, 1, 1, 1)
	strip.flash:SetBlendMode("ADD")
	strip.flash:SetAlpha(0)
	strip.spark = strip:CreateTexture(nil, "OVERLAY")
	strip.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	strip.spark:SetBlendMode("ADD")
	strip.count = strip:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	strip.count:SetPoint("RIGHT", strip, "RIGHT", -3, 0)
	strip:Hide()
	strip:SetScript("OnUpdate", function() M:Draw(GetTime()) end)
	M.strip = strip
end

-- On the mana bar (by coordinates, never anchored to it), or where it was
-- dragged when "stick to my mana bar" is off.
function M:Place()
	if not strip then return end
	if db().stick ~= false then
		local mb = PlayerManaBar()
		local l, b, w, h = nil, nil, nil, nil
		if mb then l, b, w, h = Rect(mb) end
		if l then
			strip:EnableMouse(false)
			strip:ClearAllPoints()
			strip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
			strip:SetSize(w, h)
			strip.bg:Hide()
			strip.edge:Hide()
			strip.onBar = true
			strip.placed = "your mana bar"
			return
		end
	end
	if not strip.dragInit then
		strip.dragInit = true
		ns:Movable(strip, "ticks", { "CENTER", "CENTER", 0, -150 })
	else
		ns:RestorePosition(strip, "ticks", { "CENTER", "CENTER", 0, -150 })
	end
	strip:EnableMouse(true)
	strip:SetSize(db().width or 150, 8)
	strip.bg:Show()
	strip.edge:Show()
	strip.onBar = false
	strip.placed = "its own spot (drag to move)"
end

function M:Wanted(now)
	if db().show == false then return false end
	if (self.previewUntil or 0) > now then return true end
	if db().combat and not self.drinking and not C.Test(UnitAffectingCombat, "player") then return false end
	if db().hideFull ~= false and not self:FsrLeft(now) then
		local v, mx = C.Number(UnitPower, "player", MANA), C.Number(UnitPowerMax, "player", MANA)
		if v and mx and v >= mx then return false end
	end
	return true
end

function M:Update(now)
	self:ReadMana(now)
	self:FlushFloat(now)
	if not strip then return end
	if not self:Wanted(now) then strip:Hide() return end
	if not strip:IsShown() then
		strip:Show()
		self:Draw(now)
	end
	if not (self:FsrLeft(now)) and self.fsrEnd > 0 and not self.fsrSounded then
		self.fsrSounded = true
		if db().sound and ns.db.sound then PlaySound((SOUNDKIT and SOUNDKIT.MAP_PING) or 3175, "Master") end
	end
end

-- Every frame while shown, so the spark glides instead of stepping.
function M:Draw(now)
	local w, h = strip:GetWidth(), strip:GetHeight()
	local preview = (self.previewUntil or 0) > now
	local fsr = self:FsrLeft(now)
	if preview and not fsr and (self.previewUntil - now) > 6 then fsr = (self.previewUntil - now) - 6 end
	local nextIn, period = self:NextTick(now)
	if preview and not period then nextIn, period = 2 - (now % 2), 2 end
	local drinking = self.drinking or (preview and not fsr)

	-- five-second rule line
	if fsr and db().fsr ~= false then
		strip.fsr:SetWidth(math.max(1, w * fsr / FSR))
		strip.fsr:Show()
	else
		strip.fsr:Hide()
	end

	-- tick spark (hidden under the five-second rule: there's no regen to time)
	if period and db().spark ~= false and not (fsr and db().fsr ~= false) then
		local c = drinking and FEL or SPARK
		strip.spark:SetVertexColor(c[1], c[2], c[3])
		strip.spark:SetAlpha(0.8)
		strip.spark:SetSize(10, h * 2.2)
		strip.spark:ClearAllPoints()
		strip.spark:SetPoint("CENTER", strip, "LEFT", w * (1 - nextIn / period), 0)
		strip.spark:Show()
	else
		strip.spark:Hide()
	end

	-- a tick just landed: soft flash while drinking
	if period and self.prevNext and nextIn > self.prevNext + 0.05 then
		self.flashAt = now
		self.ticksSeen = (self.ticksSeen or 0) + 1
	end
	self.prevNext = nextIn
	local fa = self.flashAt and (now - self.flashAt) or 99
	if drinking and db().flash ~= false and fa < 0.4 then
		strip.flash:SetVertexColor(FEL[1], FEL[2], FEL[3])
		strip.flash:SetAlpha(0.35 * (1 - fa / 0.4))
	else
		strip.flash:SetAlpha(0)
	end

	-- seconds to the next tick
	local showCount = period and ((drinking and db().count ~= false) or db().countAlways)
	strip.count:SetText(showCount and ("%.1f"):format(nextIn) or "")
	if showCount then
		local c = drinking and FEL or SPARK
		strip.count:SetTextColor(c[1], c[2], c[3])
	end
end

---------------------------------------------------------------------------
-- Floating "+45 Mana" by your character, like the game's heal and damage
-- numbers. Gains are added up: one number per tick, or one every 2 seconds
-- if Forever's regen turns out to be continuous. Needs your mana readable:
-- if the game hides it in combat, there's no number to show then.
---------------------------------------------------------------------------

local floater
local FLOAT_TIME = 1.6

local function FloatColor() return 0.35, 0.6, 1 end

function M:Float(amt, now)
	if db().float == false then return end
	self.pend = (self.pend or 0) + amt
	self.pendFirst = self.pendFirst or now
	self.pendLast = now
end

function M:FlushFloat(now)
	if not self.pend then return end
	if now - self.pendLast < 0.25 and now - self.pendFirst < 1.95 then return end
	local n = math.floor(self.pend + 0.5)
	self.pend, self.pendFirst = nil, nil
	if n >= 1 then self:ShowFloat(n) end
end

-- The game's own scrolling combat text, when it's switched on.
local function GameCombatText(text, r, g, b)
	if type(CombatText_AddMessage) ~= "function" or not COMBAT_TEXT_SCROLL_FUNCTION then return false end
	local on = GetCVar and GetCVar("enableFloatingCombatText")
	if on ~= "1" then return false end
	return (pcall(CombatText_AddMessage, text, COMBAT_TEXT_SCROLL_FUNCTION, r, g, b))
end

local function BuildFloater()
	floater = CreateFrame("Frame", "WarlockPalManaFloat", UIParent)
	floater:SetSize(140, 30)
	floater:SetFrameStrata("HIGH")
	ns:Movable(floater, "ticksFloat", { "CENTER", "CENTER", 90, 40 })
	floater:EnableMouse(false)
	floater.box = floater:CreateTexture(nil, "BACKGROUND")
	floater.box:SetAllPoints()
	floater.box:SetColorTexture(0.3, 0.5, 1, 0.25)
	floater.box:Hide()
	floater.pool = {}
	floater:SetScript("OnUpdate", function(self)
		local now, busy = GetTime(), false
		for _, fs in ipairs(self.pool) do
			if fs.born then
				local age = now - fs.born
				if age >= FLOAT_TIME then
					fs.born = nil
					fs:Hide()
				else
					busy = true
					fs:ClearAllPoints()
					fs:SetPoint("BOTTOM", self, "CENTER", 0, age / FLOAT_TIME * 70)
					fs:SetAlpha(age < FLOAT_TIME - 0.5 and 1 or (FLOAT_TIME - age) / 0.5)
				end
			end
		end
		if not busy and (M.placeUntil or 0) < now then
			self.box:Hide()
			self:EnableMouse(false)
		end
	end)
	M.floater = floater
end

function M:OwnFloat(text, r, g, b)
	if not floater then BuildFloater() end
	local fs
	for _, f in ipairs(floater.pool) do
		if not f.born then fs = f break end
	end
	if not fs then
		fs = floater:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
		if _G.CombatTextFont then fs:SetFontObject(_G.CombatTextFont) end
		floater.pool[#floater.pool + 1] = fs
	end
	fs:SetText(text)
	fs:SetTextColor(r, g, b)
	fs.born = GetTime()
	fs:Show()
	floater:Show()
	return fs
end

function M:ShowFloat(n)
	local text = ("+%d %s"):format(n, MANA_LOW or "Mana")
	local r, g, b = FloatColor()
	self.lastFloat = n
	if db().floatWhere ~= "own" and GameCombatText(text, r, g, b) then
		self.floatVia = "the game's combat text"
		return
	end
	self.floatVia = "WarlockPal's own text"
	self:OwnFloat(text, r, g, b)
end

-- Shows the spot with a box for a while so it can be dragged.
function M:PlaceFloat()
	if not floater then BuildFloater() end
	self.placeUntil = GetTime() + 15
	floater.box:Show()
	floater:EnableMouse(true)
	self:OwnFloat("+45 " .. (MANA_LOW or "Mana"), FloatColor())
end

function M:Preview()
	self.previewUntil = GetTime() + 11
	if strip then strip:Show() end
end

---------------------------------------------------------------------------
-- What it sees (options page)
---------------------------------------------------------------------------

local function Describe(m, what)
	if m.kind == "ticks" then
		return ("|cff60ff60ticks every %.1fs|r, about +%d each"):format(m.period, math.floor((m.amt or 0) + 0.5))
	elseif m.kind == "continuous" then
		return ("|cff80c0ffcontinuous|r (no ticks), about +%d a second"):format(math.floor((m.rate or 0) + 0.5))
	elseif m.kind == "irregular" then
		return ("|cffffd060no steady beat yet|r (%d gains seen)"):format(m.n or 0)
	end
	return ("learning (%d gains seen) - %s"):format(m.n or 0, what)
end

function M:StatusText()
	local now = GetTime()
	local lines = {}
	local v, mx = C.Number(UnitPower, "player", MANA), C.Number(UnitPowerMax, "player", MANA)
	lines[#lines + 1] = "Your mana: " .. (v and mx and (v .. " / " .. mx) or "|cffffd060hidden from addons right now|r")
	lines[#lines + 1] = "Mana regen: " .. Describe(self.model.mana, "stand out of combat with mana not full, no casting")
	lines[#lines + 1] = "Drinking: " .. Describe(self.model.drink, "drink a water out of combat for a few seconds")
		.. (self.drinking and "  |cff8cff73(drinking now)|r" or "")
	lines[#lines + 1] = "Health regen (out of combat): " .. Describe(self.model.health, "stand out of combat with health not full")
	local fsr = self:FsrLeft(now)
	lines[#lines + 1] = "Five-second rule: " .. (fsr and ("|cffffc826%.1fs left|r (after %s)"):format(fsr, self.lastSpell or "a spell")
		or ("not on" .. (self.lastSpell and (" (last mana spell: " .. self.lastSpell .. ")") or "")))
	local nextIn, period = self:NextTick(now)
	local _, src = self:Beat()
	lines[#lines + 1] = "Next tick: " .. (period and ("%.1fs (beat from your %s)"):format(nextIn, src)
		or "unknown - no steady tick seen yet")
	lines[#lines + 1] = "Floating numbers: " .. (db().float == false and "off"
		or not v and "|cffffd060can't count right now (mana hidden)|r"
		or (self.lastFloat and ("last +%d, shown in %s"):format(self.lastFloat, self.floatVia or "?") or "none yet (mana not going up)"))
	lines[#lines + 1] = "Strip drawn on: " .. (strip and strip.placed or "?")
	return table.concat(lines, "\n")
end

---------------------------------------------------------------------------

function M:Init()
	Build()
	self:Place()
	local now = GetTime()
	self:ReadMana(now)
	self:ReadHealth(now)
	ns:On("UNIT_POWER_FREQUENT", function(_, unit, kind)
		if unit == "player" and (kind == nil or kind == "MANA") then M:ReadMana(GetTime()) end
	end)
	ns:On("UNIT_POWER_UPDATE", function(_, unit, kind)
		if unit == "player" and (kind == nil or kind == "MANA") then M:ReadMana(GetTime()) end
	end)
	ns:On("UNIT_HEALTH", function(_, unit) if unit == "player" then M:ReadHealth(GetTime()) end end)
	ns:On("UNIT_HEALTH_FREQUENT", function(_, unit) if unit == "player" then M:ReadHealth(GetTime()) end end)
	ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellId)
		if unit == "player" then M:OnCast(spellId, GetTime()) end
	end)
	ns:On("UNIT_SPELLCAST_CHANNEL_START", function(_, unit) if unit == "player" then M.channeling = true end end)
	ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit) if unit == "player" then M.channeling = false end end)
	ns:On("PLAYER_ENTERING_WORLD", function() M:Place(); M.drinking = Eating() end)
	ns:On("UNIT_AURA", function(_, unit) if unit == "player" then M.drinking = Eating() end end)
	self.drinking = Eating()
	if C_Timer.NewTicker then C_Timer.NewTicker(2, function() M:Place() end) end
end

ns.Shell:AddPage({
	key = "ticks", label = "Mana ticks", tool = true, order = 72,
	short = "five-second rule and next regen tick",
	desc = "Drawn on your mana bar: a thin gold line is the five-second rule after a mana spell (regen is off until it's gone), then a soft spark sweeps the bar once per regen (server) tick. While drinking it counts down to the next tick in green.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show mana ticks", x, y, function() return db().show ~= false end, function(v) db().show = v end)
		y = y - 26
		ui.Check(f, "Attach to my mana bar", x, y, function() return db().stick ~= false end,
			function(v) db().stick = v; M:Place() end,
			"Off: it gets its own spot you can drag (when frames are unlocked).", true)
		y = y - 26
		ui.Check(f, "Five-second rule (gold)", x, y, function() return db().fsr ~= false end, function(v) db().fsr = v end,
			"Fills after a spell that costs mana and drains over 5 seconds. Spirit regen starts again when it's empty.")
		y = y - 26
		ui.Check(f, "Next tick (spark)", x, y, function() return db().spark ~= false end, function(v) db().spark = v end,
			"Sweeps across once per regen tick and reaches the end as the tick lands. Shown once a steady tick has been seen.")
		y = y - 26
		ui.Check(f, "Countdown to the next tick while drinking", x, y, function() return db().count ~= false end, function(v) db().count = v end,
			"Green seconds at the right end of your mana bar while you drink, so you can time drinking to the server tick.")
		y = y - 26
		ui.Check(f, "Flash the bar as each tick lands while drinking", x, y, function() return db().flash ~= false end, function(v) db().flash = v end)
		y = y - 26
		ui.Check(f, "Countdown at other times too", x, y, function() return db().countAlways end, function(v) db().countAlways = v end)
		y = y - 26
		ui.Check(f, "Hide when my mana is full", x, y, function() return db().hideFull ~= false end, function(v) db().hideFull = v end)
		y = y - 26
		ui.Check(f, "Only in combat", x, y, function() return db().combat end, function(v) db().combat = v end)
		y = y - 26
		ui.Check(f, "Sound when the five-second rule ends", x, y, function() return db().sound end, function(v) db().sound = v end,
			"Needs Alert sounds on (General).")
		y = y - 30
		ui.Check(f, "Floating +mana numbers by my character", x, y, function() return db().float ~= false end,
			function(v) db().float = v end,
			"Each regen tick pops up as \"+45 Mana\", like your heal and damage numbers. Only works while the game lets addons read your mana.")
		y = y - 26
		ui.Check(f, "Use my own text instead of the game's combat text", x + 20, y, function() return db().floatWhere == "own" end,
			function(v) db().floatWhere = v and "own" or nil end,
			"Off: the number joins the game's scrolling combat text when that's switched on (Interface options). On, or when the game's is off: WarlockPal draws it at a spot you can move.")
		y = y - 30
		local place = ui.Button(f, "Move the number", 150, function() M:PlaceFloat() end)
		place:SetPoint("TOPLEFT", x + 160, y)
		local test = ui.Button(f, "Show it for a moment", 150, function() M:Preview() end)
		test:SetPoint("TOPLEFT", x, y)
		y = y - 34
		local statusHead = ui.Label(f, "Right now", "GameFontNormal")
		statusHead:SetPoint("TOPLEFT", x, y)
		local status = ui.Note(f, "", x + 8, y - 16, 440)
		y = y - 125
		ui.Note(f, "The tick is learned from your mana and health going up, so the spark appears after a few seconds "
			.. "of regen or drinking out of combat.", x, y, 440)
		local acc = 0
		f:SetScript("OnUpdate", function(_, elapsed)
			acc = acc + elapsed
			if acc < 0.25 then return end
			acc = 0
			local ok, text = pcall(M.StatusText, M)
			status:SetText(ok and text or tostring(text))
		end)
	end,
})
