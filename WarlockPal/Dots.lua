-- DoT kill bar: shades the part of the target's health that your DoTs will
-- still deal, and shows a skull when that's enough to kill it.
--
-- WoW Forever closes the combat log to addons, so DoTs are seen through
-- UNIT_SPELLCAST_SUCCEEDED, their remaining time through your debuffs on the
-- target (when the game shows them) or a timer, and their tick size through
-- UNIT_COMBAT: the damage numbers on your target. A tick is a hit of the DoT's
-- school landing when one of your DoTs is due to tick; those are averaged and
-- saved per spell rank. Until then the size comes from the spell tooltip plus
-- your spell damage.
--
-- The shading is drawn on our own frame laid over the target frame's health
-- bar (never attached to it: the target frame is protected in combat).
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Dots", "dots")

local SHADOW, FIRE = 32, 4
-- school mask -> GetSpellBonusDamage index
local BONUS_SCHOOL = { [2] = 2, [FIRE] = 3, [8] = 4, [16] = 5, [SHADOW] = 6, [64] = 7 }
local SCHOOL_BY_WORD = { Physical = 1, Holy = 2, Fire = 4, Nature = 8, Frost = 16, Shadow = 32, Arcane = 64 }
-- Channels say "damage over" too but stop when you stop channeling.
local CHANNELS = { ["Drain Soul"] = true, ["Drain Life"] = true, ["Drain Mana"] = true,
	["Hellfire"] = true, ["Rain of Fire"] = true }

-- id: a rank to get the name and icon from. every: seconds between ticks.
-- dur: duration when the tooltip doesn't say. coeff: share of your spell
-- damage the whole DoT gets (an estimate; learned ticks replace it).
-- color: the default colour of its slice of the band.
local DOTS = {
	{ key = "corruption", id = 172, school = SHADOW, every = 3, dur = 18, coeff = 1.0, fallback = "Corruption",
	  color = { 0.62, 0.3, 1 } },
	{ key = "agony", id = 980, school = SHADOW, every = 2, dur = 24, coeff = 1.0, curse = true, fallback = "Curse of Agony",
	  color = { 0.95, 0.2, 0.25 } },
	{ key = "siphon", id = 18265, school = SHADOW, every = 3, dur = 30, coeff = 0.5, fallback = "Siphon Life",
	  color = { 0.2, 0.85, 0.4 } },
	{ key = "immolate", id = 348, school = FIRE, every = 3, dur = 15, coeff = 0.65, fallback = "Immolate",
	  color = { 1, 0.5, 0.1 } },
	{ key = "doom", id = 603, school = SHADOW, every = 60, dur = 60, coeff = 2.0, curse = true, fallback = "Curse of Doom",
	  color = { 0.3, 0.45, 1 } },
}
-- Channels count only while you channel them, on the game's own channel
-- timing, so pushback and stopping early (moving, an interrupt) shrink what's
-- left. Low coefficients on purpose: better a skull a moment late than early.
local CHANNEL_DEFS = {
	{ key = "drainsoul", id = 1120, school = SHADOW, every = 3, dur = 15, coeff = 0.5, fallback = "Drain Soul",
	  channel = true, color = { 0.5, 0.2, 0.7 } },
	{ key = "drainlife", id = 689, school = SHADOW, every = 1, dur = 5, coeff = 0.5, fallback = "Drain Life",
	  channel = true, color = { 0.85, 0.3, 0.55 } },
	-- Forever's talent channel (no spell ID known to us: found by name)
	{ key = "wrack", school = SHADOW, every = 1, dur = 6, coeff = 0.5, fallback = "Wrack",
	  channel = true, color = { 0.4, 0.75, 0.95 } },
}
M.CHANNEL_DEFS = CHANNEL_DEFS
-- DoTs that Wrack makes tick twice as fast while you channel it
local SPED = { corruption = true, agony = true, siphon = true }
-- A DoT that failed to land this many times on one kind of mob (its NPC ID)
-- waits for its first tick there before it counts on the band.
local IMMUNE_AFTER = 2
-- Shadowburn: the low end of its tooltip plus this share of your fire damage.
local SHADOWBURN_ID, SHADOWBURN_COEFF = 17877, 0.43
-- colours for DoTs found on the fly (Forever's own new spells)
local EXTRA_COLORS = { { 0.2, 0.85, 0.9 }, { 1, 0.4, 0.8 }, { 0.85, 0.85, 0.2 }, { 0.6, 0.6, 0.6 }, { 0.55, 0.9, 0.3 } }
M.DOTS = DOTS

M.onUnit = {}    -- guid -> key -> { def, spellId, cast, start, expires, n, credited }
M.pending = {}   -- castGUID -> target name from UNIT_SPELLCAST_SENT
M.bonus = {}     -- school -> spell damage bonus, read out of combat
M.info = {}      -- spellId -> { total, dur } from the tooltip
M.names = {}     -- guid -> mob name (for the DoT tracker)
M.recent = {}    -- guid -> { keys = {key = def}, last = time } (for the DoT tracker)
M.status = { casts = 0, hits = 0, ticks = 0 }  -- what it has seen, for the options page

local floor, abs, min, max = math.floor, math.abs, math.min, math.max

local function db() return ns.db.dots end

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLIDE = 0.35 -- share of the gap closed per 0.1 sec (redrawn every frame)

local function Shade(tex, r, g, b, a) C.Shade(tex, r, g, b, a, db().flat) end

local function Short(n)
	if n >= 10000 then return ("%dk"):format(floor(n / 1000 + 0.5)) end
	if n >= 1000 then return ("%.1fk"):format(n / 1000) end
	return tostring(floor(n + 0.5))
end

---------------------------------------------------------------------------
-- Spell data
---------------------------------------------------------------------------

local function ReadBonus()
	if InCombatLockdown() then return end
	for school, idx in pairs(BONUS_SCHOOL) do
		local v = C.Number(GetSpellBonusDamage, idx)
		if v then M.bonus[school] = v end
	end
end

-- Total damage and duration from the spell's tooltip text.
-- Total damage and duration from tooltip text, in the wordings seen in the
-- various clients: "X Shadow damage over N sec", "X to Y ... over N sec",
-- "X Shadow damage every T sec for N sec", "X Shadow damage after 1 min".
function M.ParseDot(text, dur, every)
	text = text:gsub("(%d),(%d%d%d)", "%1%2")
	local total, d
	local lo, hi, d2 = text:match("(%d+) to (%d+) [%a ]-damage over (%d+) sec")
	if lo then total, d = (tonumber(lo) + tonumber(hi)) / 2, d2 end
	if not total then total, d = text:match("(%d+) [%a ]-damage over (%d+) sec") end
	if not total then
		local per, t, n = text:match("(%d+) [%a ]-damage every (%d+) sec[%.%a ]- for (%d+) sec")
		if per then
			total, d = tonumber(per) * math.floor(tonumber(n) / tonumber(t) + 0.01), n
		end
	end
	if not total then
		-- "Transfers 15 health every 3 sec. from the target ... for 30 sec."
		local per, t, n = text:match("(%d+) [%a ]-every (%d+) sec[^%d]- for (%d+) sec")
		if per then total, d = tonumber(per) * math.floor(tonumber(n) / tonumber(t) + 0.01), n end
	end
	if not total then
		-- "Transfers 10 health every 1 sec from the target to the caster. Lasts 5 sec."
		local per, t = text:match("(%d+) [%a ]-every (%d+) sec")
		local n = tonumber(text:match("[Ll]asts (%d+) sec")) or dur
		if per and n then total, d = tonumber(per) * math.floor(n / tonumber(t) + 0.01), n end
	end
	if not total then
		-- Wrack: "... for 6 sec, inflicting 60 Shadow damage every 1 sec"
		local n, per, t = text:match("for (%d+) sec, inflicting (%d+) [%a ]-damage every (%d+) sec")
		if n then total, d = tonumber(per) * math.floor(tonumber(n) / tonumber(t) + 0.01), n end
	end
	if not total then total = text:match("(%d+) [%a ]-damage after") end
	-- an upfront hit before the DoT part ("25 Fire damage and an additional ...")
	local dlo, dhi = text:match("(%d+) to (%d+) %a+ damage and")
	local direct = dlo and (tonumber(dlo) + tonumber(dhi)) / 2 or tonumber(text:match("(%d+) %a+ damage and"))
	return { total = tonumber(total), dur = tonumber(d) or dur, direct = direct }
end

local function Info(spellId, def)
	if M.info[spellId] then return M.info[spellId] end
	local ok, text = pcall(C.SpellText, spellId)
	if not ok or type(text) ~= "string" or C.IsSecret(text) or text == "" then return { dur = def.dur } end
	local info = M.ParseDot(text, def.dur, def.every)
	if info.total then M.info[spellId] = info end -- don't remember a failed read (text may not be loaded yet)
	M.lastText = text
	return info
end

-- Any other spell of yours whose tooltip reads like a DoT ("X Shadow damage
-- over N sec") is tracked too, so new or renamed DoTs work without an update.
function M:GenericDef(spellId, name)
	if CHANNELS[name] then return nil end
	local ok, text = pcall(C.SpellText, spellId)
	if not ok or type(text) ~= "string" or C.IsSecret(text) or text == "" then return nil, true end
	text = text:gsub("(%d),(%d%d%d)", "%1%2")
	local total, word, dur = text:match("(%d+) (%a+) damage over (%d+) sec")
	if not total then return nil end
	local every = tonumber(text:match("every (%d+) sec")) or 3
	local seen = db().seen
	seen[name] = seen[name] or { school = SCHOOL_BY_WORD[word] or SHADOW, every = every, dur = tonumber(dur), id = spellId }
	return self:AddGeneric(name, seen[name])
end

function M:AddGeneric(name, info)
	if self.byName[name] then return self.byName[name] end
	local n = 0
	for _ in pairs(self.extra) do n = n + 1 end
	local def = {
		key = name, name = name, id = info.id, school = info.school, every = info.every, dur = info.dur,
		coeff = 0.5 * min(1, info.dur / 15), color = EXTRA_COLORS[n % #EXTRA_COLORS + 1], generic = true,
		icon = info.id and C.SpellIcon(info.id) or nil,
	}
	self.extra[name] = def
	self.byName[name] = def
	return def
end

-- Every DoT we know, in a fixed order (the order of the slices on the band).
function M:AllDefs()
	local out = {}
	for _, d in ipairs(DOTS) do out[#out + 1] = d end
	for _, d in ipairs(CHANNEL_DEFS) do out[#out + 1] = d end
	local names = {}
	for name in pairs(self.extra or {}) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do out[#out + 1] = self.extra[name] end
	return out
end

M.COMBINED = { 0.7, 0.35, 1 }

-- The colour of a DoT's slice: its own when split, else the one band colour.
function M:Color(def)
	local c
	if db().split then c = db().colors[def.key] or def.color else c = db().combined or M.COMBINED end
	return c[1], c[2], c[3]
end

local function Ticks(def, dur)
	return max(1, floor(dur / def.every + 0.01))
end

-- Damage of one tick. The estimate comes from the tooltip plus your spell
-- damage; what's learned is how far off that estimate really is (a factor
-- per DoT), so gear changes show up at once. A DoT whose tooltip can't be
-- read keeps a learned plain number instead.
function M:TickSize(e, estimateOnly)
	if not e.def then return nil end
	local info = Info(e.spellId, e.def)
	local est
	if info.total then
		est = (info.total + (self.bonus[e.def.school] or 0) * e.def.coeff) / e.n
	end
	if estimateOnly then return est, false end
	local factor = db().factor and db().factor[e.def.name]
	if est and factor then return est * factor, true, factor end
	local learned = db().learned[e.spellId]
	if learned then return learned, true end
	return est, false
end

-- Learns from a real tick size: as a factor on the estimate when there is
-- one, else as a plain number. weight = how much the new reading counts.
function M:Learn(def, spellId, tick, weight)
	local est = self:TickSize({ spellId = spellId, def = def, n = Ticks(def, Info(spellId, def).dur or def.dur) }, true)
	if est and est > 0 then
		db().factor = db().factor or {}
		local f = tick / est
		local old = db().factor[def.name]
		db().factor[def.name] = math.floor(((old and (old * (1 - weight) + f * weight)) or f) * 1000 + 0.5) / 1000
	else
		local old = db().learned[spellId]
		db().learned[spellId] = math.floor((old and (old * (1 - weight) + tick * weight) or tick) + 0.5)
	end
end

---------------------------------------------------------------------------
-- Tracking
---------------------------------------------------------------------------

local function Hostile(unit)
	return C.Test(UnitExists, unit) and C.Test(UnitCanAttack, "player", unit) and not C.Test(UnitIsDeadOrGhost, unit)
end

-- What we file a mob's DoTs under: its GUID. Inside dungeons the game hides
-- mob GUIDs from addons, so there it's its nameplate ("plate:nameplate3"),
-- and with no nameplate either, just "target".
function M:Key(unit)
	local guid = C.GUID(unit)
	if guid then return guid end
	if not C.Test(UnitExists, unit) then return nil end
	if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
		local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, unit)
		if ok and type(p) == "table" and not C.IsSecret(p) then
			local token = p.namePlateUnitToken
			if type(token) ~= "string" and type(p.UnitFrame) == "table" then token = p.UnitFrame.unit end
			if type(token) == "string" and not C.IsSecret(token) then
				self.status.hiddenIds = true
				return "plate:" .. token
			end
		end
	end
	if unit == "target" or C.Test(UnitIsUnit, unit, "target") then
		self.status.hiddenIds = true
		return "target"
	end
end

-- Every nameplate on screen as { token = "nameplateN", plate = frame }.
-- Asked token by token: in dungeons the plate list hides which unit each
-- plate belongs to, but asking for a token's plate still works.
function M:PlateUnits()
	local out = {}
	if not C_NamePlate then return out end
	if C_NamePlate.GetNamePlateForUnit then
		for i = 1, 40 do
			local token = "nameplate" .. i
			if C.Test(UnitExists, token) then
				local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, token)
				if ok and type(p) == "table" and not C.IsSecret(p) then out[#out + 1] = { token = token, plate = p } end
			end
		end
		if #out > 0 then return out end
	end
	if C_NamePlate.GetNamePlates then
		local ok, plates = pcall(C_NamePlate.GetNamePlates)
		if ok and type(plates) == "table" then
			for _, p in ipairs(plates) do
				local token = type(p) == "table" and p.namePlateUnitToken
				if type(token) ~= "string" and type(p.UnitFrame) == "table" then token = p.UnitFrame.unit end
				if type(token) == "string" and not C.IsSecret(token) then out[#out + 1] = { token = token, plate = p } end
			end
		end
	end
	return out
end

-- What UNIT_COMBAT says when an attack did nothing. A DoT's own result comes
-- almost at once, so one of these on the mob right after a DoT cast means
-- the DoT didn't land. (Dodge and parry are melee only, never a spell.)
local AVOIDED = { MISS = true, RESIST = true, IMMUNE = true, EVADE = true, REFLECT = true, DEFLECT = true }
local OUTCOME_WINDOW, OUTCOME_LOOKBACK = 0.4, 0.25
M.lastAvoid = {}  -- key -> { at, action, school } of the last avoid on that mob
M.dropped = {}    -- recent drops, for the Debug page
M.flashAt = {}    -- key -> when a tick last landed (the band's end flashes)

local function Note(text)
	M.dropped[#M.dropped + 1] = text
	while #M.dropped > 5 do table.remove(M.dropped, 1) end
	local Dbg = ns.Debug
	if Dbg and Dbg.Log then Dbg:Log(text) end
end

local Tally -- this fight's tick count for a DoT (below)

function M:OnSent(unit, targetName, castGUID)
	if unit ~= "player" or not castGUID or C.IsSecret(castGUID) then return end
	if C.IsSecret(targetName) then targetName = nil end
	self.pending[castGUID] = { name = targetName, at = GetTime(), key = self:CastKey(targetName) }
	self.lastSent = self.pending[castGUID] -- a channel's start may not say which cast it was
end

-- "<NPC ID>:<spell>" for a DoT on a mob filed under a readable creature GUID;
-- nil for players, nameplates and hidden IDs (dungeons).
function M.KindKey(key, def)
	if type(key) ~= "string" or not def then return nil end
	local kind, npc = key:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
	if (kind == "Creature" or kind == "Vehicle") and npc then return npc .. ":" .. def.name end
end

-- A DoT landed on this kind of mob after all: it isn't immune.
function M:NotImmune(key, e)
	e.waiting = nil
	local k = M.KindKey(key, e.def)
	if k and db().immune[k] then db().immune[k] = nil end
end

-- Which mob a cast is going to, worked out when it's sent (an instant
-- DoT's success event comes a moment later, by when you may have tabbed or
-- moved the mouse). A normal cast goes to your target; only our mouseover
-- keybinds, or a cast whose target name matches the mouseover and not your
-- target, go to the mob under the mouse.
function M:CastKey(name)
	local now = GetTime()
	if self.keyAt and now - self.keyAt < 1 and Hostile("mouseover") then return self:Key("mouseover") end
	local function named(u) return Hostile(u) and (not name or C.Name(u) == name) end
	if named("target") then return self:Key("target") end
	if name and named("mouseover") then return self:Key("mouseover") end
	if name and named("focus") then return self:Key("focus") end
	if Hostile("target") then return self:Key("target") end
end

function M:OnSucceeded(unit, castGUID, spellId)
	if unit ~= "player" or C.IsSecret(spellId, castGUID) then return end
	local spellName = C.SpellName(spellId)
	local sent = castGUID and self.pending[castGUID]
	if castGUID then self.pending[castGUID] = nil end
	if not spellName or C.IsSecret(spellName) then return end
	if self.chanByName[spellName] then return end -- channels: OnChannelStart
	self:OnModifierCast(spellName, spellId, sent)
	local def = self.byName[spellName]
	if def == nil then
		local retry
		def, retry = self:GenericDef(spellId, spellName)
		-- not a DoT: don't parse it again (unless its text wasn't loaded yet)
		if not def and not retry then self.byName[spellName] = false end
	end
	self.status.lastSpell = spellName
	if not def then return end
	self.status.casts = self.status.casts + 1
	self.status.lastCast = spellName

	local name = sent and sent.name
	local guid = sent and sent.key or self:CastKey(name)
	if not guid then
		-- its ticks will be in the meter but not in our count
		if self.inCombat then (self.tally[def.name] or Tally({ def = def, spellId = spellId })).unsure = true end
		return
	end

	local now = GetTime()
	local list = self.onUnit[guid] or {}
	for _, old in pairs(list) do
		if old.def == def or (def.curse and old.def.curse) then self:Count(old, now) end
	end
	if self.inCombat then
		local t = Tally({ def = def, spellId = spellId })
		t.direct = t.direct + (Info(spellId, def).direct or 0)
	end
	self.onUnit[guid] = list
	self.names[guid] = name or self.names[guid] or C.Name("target")
	local r = self.recent[guid] or { keys = {} }
	self.recent[guid] = r
	r.keys[def.key] = def
	r.last = now
	if def.curse then
		for _, d in ipairs(DOTS) do
			if d.curse then list[d.key] = nil end
		end
	end
	local dur = Info(spellId, def).dur
	local prev = list[def.key]
	local e = {
		def = def, spellId = spellId, cast = now, start = now, expires = now + dur, key = guid,
		n = Ticks(def, dur), credited = {}, boost = self:TakeAmplify(def),
		previous = (prev and prev.def == def and prev.expires > now) and prev or nil,
	}
	local kind = M.KindKey(guid, def)
	if kind and (db().immune[kind] or 0) >= IMMUNE_AFTER then e.waiting = true end
	list[def.key] = e
	if SPED[def.key] and self:WrackOn(guid, now) then self:WrackDoubt(e) end
	-- its miss can come just before the cast event
	local a = self.lastAvoid[guid]
	if a and now - a.at <= OUTCOME_LOOKBACK then
		if a.school == def.school or (not a.school and a.action ~= "MISS") then
			self:DropMissed(guid, e, a.action:lower())
		elseif not a.school then
			e.doubtful = true
		end
	end
end

---------------------------------------------------------------------------
-- Learning real tick sizes. The game hides the damage numbers from addons
-- in combat, but after the fight Blizzard's damage meter says how much each
-- spell did. We count the ticks each DoT should have done this fight, and
-- total / ticks = the real tick size (resists, crits and buffs included).
---------------------------------------------------------------------------

M.tally = {}

function Tally(e)
	local name = e.def.name
	local t = M.tally[name]
	if not t then
		t = { ticks = 0, direct = 0, spellId = e.spellId }
		M.tally[name] = t
	end
	t.spellId = e.spellId
	return t
end

-- Adds the ticks a DoT has done since we last looked to this fight's count.
function M:Count(e, now)
	local upto = min(now, e.expires)
	local done = max(0, min(e.upto or e.n, floor((upto - e.start) / e.def.every + 0.001)))
	local new = done - (e.counted or 0)
	e.counted = done
	if new > 0 and self.inCombat then
		local t = Tally(e)
		t.ticks = t.ticks + new
		-- each tick weighed by the bonuses on it, so what's learned is the
		-- plain tick (Curse of the Elements, talents)
		local w = 0
		for k = done - new + 1, done do w = w + self:Factor(e, e.start + k * e.def.every) end
		t.wticks = (t.wticks or 0) + w
	end
end

function M:CountAll(now)
	for _, list in pairs(self.onUnit) do
		for _, e in pairs(list) do self:Count(e, now) end
	end
end

-- The damage meter's per-spell totals for the fight that just ended, by
-- spell name; nil + why when it can't be read (yet).
local function MeterTotals()
	local DM = C_DamageMeter
	if type(DM) ~= "table" or type(DM.GetCombatSessionSourceFromType) ~= "function" then return nil, "none" end
	if type(DM.IsDamageMeterAvailable) == "function" then
		local ok, on = pcall(DM.IsDamageMeterAvailable)
		if ok and on == false then return nil, "off" end
	end
	local dmgType = Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageDone or 0
	local current = Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current or 1
	local function readable(v)
		if C.IsSecret(v) or type(v) ~= "table" then return false end
		if type(canaccesstable) ~= "function" then return true end
		local ok, yes = pcall(canaccesstable, v)
		return ok and yes == true
	end
	local ok, totals, why = pcall(function()
		local src = DM.GetCombatSessionSourceFromType(current, dmgType, UnitGUID("player"))
		if not readable(src) or not readable(src.combatSpells) then return nil, "wait" end
		local list = src.combatSpells
		local n = #list
		if C.IsSecret(n) or n == 0 then return nil, "wait" end
		local out = {}
		for i = 1, n do
			local sp = list[i]
			if readable(sp) then
				if C.IsSecret(sp.totalAmount, sp.spellID) then return nil, "wait" end
				local name = C.SpellName(sp.spellID)
				if name and type(sp.totalAmount) == "number" then out[name] = (out[name] or 0) + sp.totalAmount end
			end
		end
		return out
	end)
	if not ok then return nil, "unreadable" end
	return totals, why
end
M.MeterTotals = MeterTotals

-- Turns this fight's tick counts + the meter's totals into learned tick sizes.
function M:LearnFromMeter(tally, totals)
	local learned, names = 0, {}
	for name, t in pairs(tally) do
		local total = totals[name]
		if total and t.ticks >= 2 and not t.unsure then
			local tick = (total - t.direct) / ((t.wticks and t.wticks > 0) and t.wticks or t.ticks)
			local def, est = self.byName[name] or self.chanByName[name], nil
			if def then
				est = self:TickSize({ spellId = t.spellId, def = def, n = Ticks(def, Info(t.spellId, def).dur or def.dur) }, true)
			end
			local sane = tick > 0 and (not est or est <= 0 or (tick / est > 0.33 and tick / est < 3))
			if sane then
				if def then self:Learn(def, t.spellId, tick, 0.5) end
				learned = learned + 1
				names[#names + 1] = name
			end
		end
	end
	self.status.meter = learned > 0 and ("learned " .. table.concat(names, ", ")) or "nothing to learn from"
	return learned
end

function M:AfterCombat(tally, tries)
	if InCombatLockdown() then return end
	local totals, why = MeterTotals()
	if not totals and why == "wait" and tries > 0 then
		C_Timer.After(0.5, function() M:AfterCombat(tally, tries - 1) end)
		return
	end
	if not totals then
		self.status.meter = "damage meter " .. (why == "wait" and "empty" or why)
		return
	end
	self:LearnFromMeter(tally, totals)
end

function M:OnCombatStart()
	self.inCombat = false
	self:CountAll(GetTime()) -- ticks before the pull aren't in the meter
	self.tally = {}
	self.inCombat = true
end

function M:OnCombatEnd()
	self:CountAll(GetTime())
	self.inCombat = false
	local tally = self.tally
	self.tally = {}
	if next(tally) then C_Timer.After(0.5, function() M:AfterCombat(tally, 20) end) end
end

-- Takes a DoT off a mob because it didn't land; a recast puts back the one
-- it replaced if that one is still ticking.
function M:DropMissed(key, e, why)
	local list = self.onUnit[key]
	if not list or list[e.def.key] ~= e then return end
	local prev = e.previous
	if prev and prev.expires > GetTime() then
		list[e.def.key] = prev
	else
		list[e.def.key] = nil
		if not next(list) then self.onUnit[key] = nil end
	end
	self.status.dropped = (self.status.dropped or 0) + 1
	Note(e.def.name .. " " .. self:RememberFail(key, e, why) .. ", dropped")
end

-- Remembers the kind of mob a DoT failed on: "immune" counts double; a DoT
-- that never ticked or never showed up as a debuff counts once, unless the
-- game said it was resisted or missed (bad luck, not immunity). Returns why,
-- with a note once that kind of mob counts as immune.
function M:RememberFail(key, e, why)
	if e.seen or e.channel then return why end
	local kind = M.KindKey(key, e.def)
	if not kind then return why end
	local weight = 0
	if why == "immune" then
		weight = 2
	elseif why:find("^never ticked") or why == "no debuff" then
		local a = self.lastAvoid[key]
		local luck = a and a.at >= e.cast - OUTCOME_LOOKBACK and (a.action == "RESIST" or a.action == "MISS")
		if not luck then weight = 1 end
	end
	if weight == 0 then return why end
	db().immune[kind] = min(5, (db().immune[kind] or 0) + weight)
	if db().immune[kind] >= IMMUNE_AFTER then
		why = why .. "; waiting for a first tick on this kind of mob from now on"
	end
	return why
end

-- An avoid on a mob: if a DoT was just cast on it, that DoT missed.
-- school is nil when the game hides it.
function M:OnAvoid(key, action, school, now)
	self.lastAvoid[key] = { at = now, action = action, school = school }
	self:CurseAvoided(key, action, school, now)
	local list = self.onUnit[key]
	if not list then return end
	local best
	for _, e in pairs(list) do
		if now - e.cast <= OUTCOME_WINDOW and not e.landed and (not best or e.cast > best.cast) then best = e end
	end
	if not best then return end
	if school and school ~= best.def.school then return end -- someone else's (the pet's melee)
	if not school and action == "MISS" then
		best.doubtful = true -- might be the pet: wait for its first tick instead
		return
	end
	self:DropMissed(key, best, action:lower())
end

-- Whether hits on this key reach us right now (UNIT_COMBAT only reports the
-- target, focus and nameplates on screen).
function M:Observable()
	local seen = {}
	for _, u in ipairs({ "target", "focus" }) do
		local k = C.Test(UnitExists, u) and self:Key(u)
		if k then seen[k] = true end
	end
	for _, pu in ipairs(self:PlateUnits()) do
		local k = self:Key(pu.token)
		if k then seen[k] = true end
	end
	return seen
end

-- A DoT that doesn't tick was resisted or the mob is immune: once two of
-- its ticks in a row went by with no hit of its school on its rhythm (one,
-- if a miss was heard right after the cast), drop it. Ticks while you
-- channel Drain Life don't count either way, since its own ticks look the
-- same. Only while the game shows us the hits' school at all.
M.channels = {} -- { from, to } spans of your channels

function M:Channeling(t)
	for _, c in ipairs(self.channels) do
		if t >= c.from - 0.3 and t <= (c.to or math.huge) + 0.3 then return true end
	end
	return false
end

function M:CheckTicks(now)
	if not self.ticksReadable then return end
	local seen
	for key, list in pairs(self.onUnit) do
		for _, e in pairs(list) do
			local due = min(e.n, floor((now - e.start - 0.6) / e.def.every))
			local from = (e.checked or 0) + 1
			-- channels end with their own stop event; a debuff we can see on
			-- the mob has landed
			if not e.fromAura and not e.channel and not e.onMob and due >= from then
				seen = seen or self:Observable()
				for k = from, due do
					if e.credited[k] then
						e.streak = 0
					elseif seen[key] and not self:Channeling(e.start + k * e.def.every) then
						e.streak = (e.streak or 0) + 1
					end
				end
				e.checked = due
				if (e.streak or 0) >= ((e.doubtful and not e.seen) and 1 or 2) then
					self:DropMissed(key, e, e.seen and "stopped ticking" or "never ticked (resisted or immune)")
				end
			end
		end
	end
end

function M:OnChannel(started)
	local now = GetTime()
	if started then
		table.insert(self.channels, { from = now })
		while #self.channels > 4 do table.remove(self.channels, 1) end
	elseif self.channels[#self.channels] and not self.channels[#self.channels].to then
		self.channels[#self.channels].to = now
	end
end

-- Your current channel's start and end (GetTime seconds), from the game.
local function ChannelTimes()
	if not UnitChannelInfo then return nil end
	local ok, name, _, _, startMs, endMs, _, _, _, spellId = pcall(UnitChannelInfo, "player")
	if not ok or C.IsSecret(name, startMs, endMs) or type(startMs) ~= "number" or type(endMs) ~= "number" then return nil end
	if C.IsSecret(spellId) or type(spellId) ~= "number" then spellId = nil end
	return name, startMs / 1000, endMs / 1000, spellId
end

-- Drain Soul / Drain Life started: their ticks count on the mob you channel
-- them on until the channel ends.
function M:OnChannelStart(castGUID, spellId)
	local cname, from, to, cid = ChannelTimes()
	if C.IsSecret(spellId) or type(spellId) ~= "number" then spellId = cid end
	local name = (spellId and C.SpellName(spellId)) or cname
	local def = type(name) == "string" and not C.IsSecret(name) and self.chanByName[name]
	if not def then return end
	-- straight from one channel into another: the first one ends now
	if self.current then self:OnChannelStop() end
	local now = GetTime()
	local sent = castGUID and not C.IsSecret(castGUID) and self.pending[castGUID]
	if not sent and self.lastSent and now - self.lastSent.at < 1.5 then sent = self.lastSent end
	local key = (sent and sent.key) or self:CastKey(nil)
	if not key then return end
	spellId = spellId or def.id
	local info = Info(spellId, def)
	local nominal = Ticks(def, info.dur or def.dur)
	local start = from or now
	local dur = (from and to and to > from) and (to - from) or (info.dur or def.dur)
	local list = self.onUnit[key] or {}
	self.onUnit[key] = list
	local e = {
		def = def, spellId = spellId, cast = now, start = start, expires = start + dur, key = key,
		n = nominal, upto = min(nominal, floor(dur / def.every + 0.05)), credited = {},
		channel = true, seen = true,
	}
	list[def.key] = e
	self.current = { key = key, e = e }
	if def.key == "wrack" then
		self.wrack = { key = key, to = e.expires }
		for k2, other in pairs(list) do
			if SPED[k2] and other.expires > now then self:WrackDoubt(other) end
		end
	end
	self.names[key] = self.names[key] or (sent and sent.name) or C.Name("target")
end

-- Pushback moves the channel's end; ticks keep their rhythm.
function M:OnChannelUpdate()
	local c = self.current
	if not c or not self.onUnit[c.key] or self.onUnit[c.key][c.e.def.key] ~= c.e then return end
	local _, _, to = ChannelTimes()
	if not to then return end
	local e = c.e
	e.expires = to
	e.upto = max(0, min(e.n, floor((to - e.start) / e.def.every + 0.05)))
	if e.def.key == "wrack" and self.wrack then self.wrack.to = to end
end

-- Stopped (finished, moved, interrupted, cancelled): nothing more comes.
function M:OnChannelStop()
	local c = self.current
	self.current = nil
	if c and c.e.def.key == "wrack" and self.wrack then self.wrack.to = min(self.wrack.to, GetTime()) end
	if not c or not self.onUnit[c.key] or self.onUnit[c.key][c.e.def.key] ~= c.e then return end
	local e, now = c.e, GetTime()
	e.upto = max(0, min(e.n, floor((now - e.start) / e.def.every + 0.05)))
	e.expires = min(e.expires, now)
end

-- A hit on a mob we can see. Its type and school say whether a DoT we just
-- cast landed and whether our DoTs are ticking; on the target, when the
-- number is readable (out of combat), it also tells us the tick size.
function M:OnCombat(unit, action, descriptor, amount, school)
	if type(unit) ~= "string" or C.IsSecret(unit) then return end
	if unit ~= "target" and unit ~= "focus" and not unit:find("^nameplate%d+$") then return end
	if unit == "target" then self.status.events = (self.status.events or 0) + 1 end
	if C.IsSecret(action) or type(action) ~= "string" then
		self.status.secret = true
		return
	end
	local key = self:Key(unit)
	if not key then return end
	local now = GetTime()
	if C.IsSecret(school) or type(school) ~= "number" then school = nil end
	if AVOIDED[action] then return self:OnAvoid(key, action, school, now) end
	if action ~= "WOUND" or not school then return end
	self.ticksReadable = true
	local list = self.onUnit[key]
	if not list then return end
	if self:Channeling(now) then return end -- could be Drain Life's own tick
	local best, bestK, bestGap
	for _, e in pairs(list) do
		if e.def.school == school then
			if now - e.cast <= OUTCOME_WINDOW then e.landed = true end -- its upfront hit (Immolate)
			local k = floor((now - e.start) / e.def.every + 0.5)
			local gap = abs(now - (e.start + k * e.def.every))
			if k >= 1 and k <= e.n and gap < 0.5 and not e.credited[k] and (not bestGap or gap < bestGap) then
				best, bestK, bestGap = e, k, gap
			end
		end
	end
	if not best then return end
	local readable = unit == "target" and not C.IsSecret(amount, descriptor) and type(amount) == "number" and amount > 0
	if unit == "target" and not readable then self.status.secret = true end
	local expect = readable and self:TickSize(best)
	if expect and (amount > expect * 3 or amount < expect / 3) then return end -- another spell
	best.credited[bestK] = true
	best.seen = true
	self.flashAt[key] = now
	self:NotImmune(key, best)
	if not readable then return end
	self.status.hits = self.status.hits + 1
	self.status.ticks = self.status.ticks + 1
	if descriptor == "CRITICAL" then return end -- crits would inflate the average
	self:Learn(best.def, best.spellId, amount / self:Factor(best, now), 0.3)
end

-- Drops everything filed under one key.
function M:Forget(key)
	local list = self.onUnit[key]
	if list then
		for _, e in pairs(list) do self:Count(e, GetTime()) end
	end
	self.onUnit[key] = nil
	self.recent[key] = nil
	self.names[key] = nil
	self.amp[key] = nil
	if self.samples then self.samples[key] = nil end
end

function M:OnDied(guid)
	if guid and not C.IsSecret(guid) then
		for _, e in pairs(self.onUnit[guid] or {}) do self:Count(e, GetTime()) end
		self.onUnit[guid] = nil
		self.recent[guid] = nil
		self.names[guid] = nil
		self.samples[guid] = nil
	end
end

-- Uses your debuffs on the target, when the game shows them, to correct the
-- timers and drop DoTs that were resisted, dispelled or ran out.
function M:CheckAuras(guid, now, unit)
	unit = unit or "target"
	local list = self.onUnit[guid]
	local seen, hidden = {}, false
	C.ForEachAura(unit, "HARMFUL|PLAYER", function(a)
		if a.hidden then hidden = true return true end
		if a.name then seen[a.name] = a end
	end)
	if hidden then return end
	self:CheckCurseAura(guid, seen, now)
	-- your DoTs on it that we didn't see you cast (missed cast event, cast
	-- before a reload, ...): pick them up from the debuff itself
	for auraName, a in pairs(seen) do
		local def = self.byName[auraName]
		if def and type(a.expires) == "number" and a.expires > now and not (list and list[def.key]) then
			list = list or {}
			self.onUnit[guid] = list
			local dur = (type(a.duration) == "number" and a.duration > 0) and a.duration or def.dur
			list[def.key] = {
				def = def, spellId = (type(a.spellId) == "number" and a.spellId) or def.id, cast = now, key = guid,
				start = a.expires - dur, expires = a.expires, n = Ticks(def, dur), credited = {},
				seen = true, fromAura = true, -- it's on the mob, so it landed
			}
			-- ticks it did before we saw it can't be counted
			local was = self.inCombat
			self.inCombat = false
			self:Count(list[def.key], now)
			self.inCombat = was
			if was then Tally(list[def.key]).unsure = true end
			self.names[guid] = self.names[guid] or C.Name(unit)
			local r = self.recent[guid] or { keys = {} }
			self.recent[guid] = r
			r.keys[def.key] = def
			r.last = now
			self.status.adopted = (self.status.adopted or 0) + 1
		end
	end
	if not list then return end
	for key, e in pairs(list) do
		local a = seen[e.def.name]
		if e.channel then
			-- its own start/stop events keep it right
		elseif a then
			if not e.onMob then
				e.onMob = true
				self:NotImmune(guid, e)
			end
			if type(a.expires) == "number" and a.expires > 0 then
				local dur = (type(a.duration) == "number" and a.duration > 0) and a.duration or (e.expires - e.start)
				e.expires = a.expires
				e.start = a.expires - dur
				e.n = Ticks(e.def, dur)
			end
		elseif now - e.cast > 1 then
			self:Count(e, now)
			list[key] = nil
			if not e.onMob then self:RememberFail(guid, e, "no debuff") end
		end
	end
end

-- Checks the debuffs on every hostile unit we can see: target, mouseover,
-- focus and nameplates.
function M:CheckAllAuras(now)
	local done = {}
	local function check(unit)
		if not Hostile(unit) then return end
		local guid = self:Key(unit)
		if not guid or done[guid] then return end
		done[guid] = true
		self:CheckAuras(guid, now, unit)
	end
	check("target")
	check("mouseover")
	check("focus")
	for _, pu in ipairs(self:PlateUnits()) do check(pu.token) end
end

-- Damage the DoTs on this unit will still do; also how many we can't size.
function M:Remaining(guid, now)
	local list = self.onUnit[guid]
	if not list then return 0, 0 end
	local total, unknown = 0, 0
	for key, e in pairs(list) do
		if now > e.expires + 0.3 then
			self:Count(e, now)
			list[key] = nil
		else
			local done = floor((now - e.start) / e.def.every + 0.001)
			local last = e.upto or e.n
			local left = max(0, min(last, last - done))
			if e.waiting and not e.seen then left = 0 end -- this kind of mob was immune: wait for a tick
			local tick = self:TickSize(e)
			if tick and left > 0 then
				-- each tick still to come, with the bonuses it will land with
				local sum = 0
				for k = last - left + 1, last do sum = sum + self:Factor(e, e.start + k * e.def.every) end
				-- Wrack: these tick twice as fast while you channel it (one
				-- extra tick fewer than that, to stay on the low side)
				local w = SPED[e.def.key] and not (e.waiting and not e.seen) and self:WrackOn(guid, now)
				if w then
					local extra = max(0, floor((min(w.to, e.expires) - now) / e.def.every) - 1)
					sum = sum + extra * self:Factor(e, now)
				end
				e.left = tick * sum
			else
				e.left = 0
			end
			if tick then total = total + e.left elseif left > 0 then unknown = unknown + 1 end
		end
	end
	if not next(list) then self.onUnit[guid] = nil end
	return total, unknown
end

---------------------------------------------------------------------------
-- Damage modifiers: things that make your DoTs hit harder for a while.
-- Learned tick sizes stay the plain tick; these multiply on top, tick by
-- tick, for the ticks that land while they last. (Ideas from DoesItDie's
-- notes on Forever's warlock; our own code. Unverified in game.)
--  * Curse of the Elements on the mob: more Magic damage taken (8% at the
--    rank seen in game; read from the tooltip). One curse per warlock per
--    mob, so any other curse of yours there ends it.
--  * Soul Siphon (talent): Drain Life, Drain Soul and Wrack +4% a rank per
--    Corruption, Agony or Siphon Life of yours on the mob, up to 3 of them.
--  * Shadow and Flame (talent): after Shadowburn, Fire +4% a rank for
--    20 sec; after Conflagrate, Shadow +4% a rank for 20 sec.
--  * Amplify Curse: your next Curse of Agony (within 30 sec) +50%.
--  * Wrack (a channel): Corruption, Agony and Siphon Life tick twice as fast
--    while you channel it. Fights where that happened don't teach those
--    DoTs a tick size (the meter has more ticks than we counted).
---------------------------------------------------------------------------

local CURSE_IDS = {
	elements = { 1490, 11721, 11722, 440892, 1311676, 1311677, 1311680 },
	other = { 702, 704, 1714, 18223, 980, 603, 1108, 6205, 7646, 11707, 11708 },
}
local ELEMENTS_BONUS = { [440892] = 0.04, [1311676] = 0.06, [1311677] = 0.08, [1311680] = 0.10 }
local CURSE_FALLBACK = {
	elements = { "Curse of the Elements" },
	other = { "Curse of Weakness", "Curse of Recklessness", "Curse of Tongues", "Curse of Exhaustion",
		"Curse of Agony", "Bane of Agony", "Curse of Doom", "Bane of Doom" },
}
local AMPLIFY_ID, CONFLAGRATE_ID = 18288, 17962
local TALENTS = {
	soulSiphon = { name = "Soul Siphon", per = 0.04, cap = 3 },
	shadowFlame = { name = "Shadow and Flame", per = 0.04 },
}
local SIPHONED = { drainsoul = true, drainlife = true, wrack = true }
local COUNTED = { corruption = true, agony = true, siphon = true }

M.amp = {}       -- key -> { bonus, expires, cast } Curse of the Elements on that mob
M.ampPrev = {}   -- key -> the one another curse just replaced (back if that curse missed)
M.buffs = {}     -- school -> when Shadow and Flame's bonus for it runs out
M.talents = {}   -- talent key -> rank

local curseKind -- spell name -> "elements" | "other"
local function CurseKind(name)
	if not curseKind then
		curseKind = {}
		for kind, ids in pairs(CURSE_IDS) do
			for _, id in ipairs(ids) do
				local n = C.SpellName(id)
				if n then curseKind[n] = kind end
			end
			for _, n in ipairs(CURSE_FALLBACK[kind]) do curseKind[n] = curseKind[n] or kind end
		end
	end
	return curseKind[name]
end
M.CurseKind = CurseKind

-- Talent ranks, by English name from the talent tree (out of combat).
function M:ReadTalents()
	if InCombatLockdown() then return end
	local found = {}
	if type(GetNumTalentTabs) == "function" and type(GetNumTalents) == "function" and type(GetTalentInfo) == "function" then
		local okT, tabs = pcall(GetNumTalentTabs)
		for tab = 1, (okT and type(tabs) == "number" and tabs or 0) do
			local okN, n = pcall(GetNumTalents, tab)
			for i = 1, (okN and type(n) == "number" and n or 0) do
				local ok, name, _, _, _, rank = pcall(GetTalentInfo, tab, i)
				if ok and type(name) == "string" and not C.IsSecret(name, rank) and type(rank) == "number" then
					found[name] = rank
				end
			end
		end
	end
	for key, t in pairs(TALENTS) do self.talents[key] = found[t.name] or 0 end
end

-- Shadow and Flame's multiplier on a school at time t.
function M:SchoolBuff(school, t)
	local r = self.talents.shadowFlame or 0
	local untilT = self.buffs[school]
	if r > 0 and untilT and t <= untilT then return 1 + r * TALENTS.shadowFlame.per end
	return 1
end

-- How much harder a tick of DoT e hits if it lands at time t.
function M:Factor(e, t)
	local f = e.boost or 1
	local key = e.key
	local a = key and self.amp[key]
	if a and t <= a.expires and e.def.school ~= 1 then f = f * (1 + a.bonus) end
	f = f * self:SchoolBuff(e.def.school, t)
	local r = self.talents.soulSiphon or 0
	if r > 0 and SIPHONED[e.def.key] and key and self.onUnit[key] then
		local n = 0
		for k, other in pairs(self.onUnit[key]) do
			if COUNTED[k] and other.expires >= t and not (other.waiting and not other.seen) then n = n + 1 end
		end
		f = f * (1 + min(n, TALENTS.soulSiphon.cap) * r * TALENTS.soulSiphon.per)
	end
	return f
end

-- Wrack being channeled on this mob right now, or nil.
function M:WrackOn(key, now)
	local w = self.wrack
	if w and w.key == key and now < w.to then return w end
end

function M:WrackDoubt(e)
	e.wracked = true
	if self.inCombat then Tally(e).unsure = true end
end

-- Amplify Curse's bonus for a DoT being cast now (used up), or nil.
function M:TakeAmplify(def)
	if def.key == "agony" and self.armed and GetTime() <= self.armed then
		self.armed = nil
		return 1.5
	end
end

-- Any spell of yours: curses, Amplify Curse, Shadow and Flame's triggers.
function M:OnModifierCast(name, spellId, sent)
	local now = GetTime()
	if name == (C.SpellName(AMPLIFY_ID) or "Amplify Curse") then
		self.armed = now + 30
		return
	end
	if name == (C.SpellName(SHADOWBURN_ID) or "Shadowburn") then self.buffs[FIRE] = now + 20 return end
	if name == (C.SpellName(CONFLAGRATE_ID) or "Conflagrate") then self.buffs[SHADOW] = now + 20 return end
	local kind = CurseKind(name)
	if not kind then return end
	local key = (sent and sent.key) or self:CastKey(sent and sent.name)
	-- Weakness and Exhaustion use up an armed Amplify Curse too (Agony takes
	-- it when its DoT is made)
	local agony
	for _, d in ipairs(DOTS) do if d.key == "agony" then agony = d end end
	if kind == "other" and self.armed and not (agony and name == agony.name) and not name:find("Doom") then
		self.armed = nil
	end
	if not key then return end
	if kind == "elements" then
		local bonus = ELEMENTS_BONUS[spellId]
		local ok, text = pcall(C.SpellText, spellId)
		if ok and type(text) == "string" and not C.IsSecret(text) then
			local pct = text:match("[Mm]agic damage taken by (%d+)%%")
			if pct then bonus = tonumber(pct) / 100 end
		end
		self.ampPrev[key] = nil
		self.amp[key] = { bonus = bonus or 0.04, expires = now + 300, cast = now }
	elseif self.amp[key] then
		self.ampPrev[key] = { amp = self.amp[key], at = now }
		self.amp[key] = nil
	end
end

-- A Shadow miss right after a curse: Curse of the Elements didn't land, or
-- the curse that would have replaced it didn't (so it's still there).
function M:CurseAvoided(key, action, school, now)
	if school and school ~= SHADOW then return end
	if not school and action == "MISS" then return end
	local a = self.amp[key]
	if a and now - a.cast <= OUTCOME_WINDOW then
		self.amp[key] = nil
		return
	end
	local p = self.ampPrev[key]
	if p and now - p.at <= OUTCOME_WINDOW then
		self.amp[key] = p.amp
		self.ampPrev[key] = nil
	end
end

-- With the debuffs readable: no Curse of the Elements on the mob = gone.
function M:CheckCurseAura(key, seen, now)
	local a = self.amp[key]
	if not a or now - a.cast < 1 then return end
	for auraName in pairs(seen) do
		if CurseKind(auraName) == "elements" then return end
	end
	self.amp[key] = nil
end

-- One line for the options page.
function M:ModifierText(key, now)
	local parts = {}
	local a = key and self.amp[key]
	if a and now <= a.expires then parts[#parts + 1] = ("Curse of the Elements +%d%%"):format(floor(a.bonus * 100 + 0.5)) end
	if self.talents.soulSiphon and self.talents.soulSiphon > 0 then parts[#parts + 1] = "Soul Siphon " .. self.talents.soulSiphon .. "/3" end
	if self.talents.shadowFlame and self.talents.shadowFlame > 0 then parts[#parts + 1] = "Shadow and Flame " .. self.talents.shadowFlame .. "/5" end
	if self.armed and now <= self.armed then parts[#parts + 1] = "Amplify Curse ready" end
	if key and self:WrackOn(key, now) then parts[#parts + 1] = "Wrack: DoTs ticking twice as fast" end
	return #parts > 0 and table.concat(parts, ", ") or "none"
end

---------------------------------------------------------------------------
-- Display
---------------------------------------------------------------------------

local overlay, ownBar, skull, sbIcon

-- What one Shadowburn hits for at the least: the low end of your best rank's
-- tooltip plus a share of your fire damage. nil when you don't know it or
-- the tooltip can't be read. Low on purpose: the icon may light a little late
-- but shouldn't light for a mob that survives.
function M:ShadowburnDamage()
	local name = C.SpellName(SHADOWBURN_ID) or "Shadowburn"
	if not C.KnownByName(name) then return nil end
	if not self.sbText then
		local id = SHADOWBURN_ID
		if C_Spell and C_Spell.GetSpellInfo then
			local ok, info = pcall(C_Spell.GetSpellInfo, name)
			if ok and type(info) == "table" and type(info.spellID) == "number" and not C.IsSecret(info.spellID) then
				id = info.spellID
			end
		end
		local ok, text = pcall(C.SpellText, id)
		if not ok or type(text) ~= "string" or C.IsSecret(text) or text == "" then return nil end
		text = text:gsub("(%d),(%d%d%d)", "%1%2")
		local lo = tonumber(text:match("(%d+) to %d+ %a+ damage")) or tonumber(text:match("(%d+) %a+ damage"))
		if not lo then return nil end
		self.sbText = { id = id, lo = lo }
	end
	return self.sbText.lo + (self.bonus[FIRE] or 0) * SHADOWBURN_COEFF
end

-- Whether a Shadowburn could be cast now as far as we can tell (a shard).
local function ShadowburnReady()
	local S = ns.Shards
	if S and S.loaded and S.count == 0 then return false end
	return true
end

-- t.a.b.c..., or nil as soon as a step isn't a table.
local function Path(t, ...)
	for i = 1, select("#", ...) do
		if type(t) ~= "table" then return nil end
		t = t[(select(i, ...))]
	end
	return type(t) == "table" and t or nil
end

local function FindHealthBar()
	local candidates = {
		Path(_G, "TargetFrameHealthBar"),
		Path(TargetFrame, "healthbar"),
		Path(TargetFrame, "TargetFrameContent", "TargetFrameContentMain", "HealthBarsContainer", "HealthBar"),
		Path(TargetFrame, "TargetFrameContent", "TargetFrameContentMain", "HealthBar"),
	}
	for i = 1, 4 do
		local b = candidates[i]
		if b and b.GetLeft then return b end
	end
end

local function FindPortrait()
	local p = Path(_G, "TargetFramePortrait") or Path(TargetFrame, "portrait")
		or Path(TargetFrame, "TargetFrameContainer", "Portrait")
	if p and p.GetCenter then return p end
end

-- A region's rectangle in UIParent coordinates, or nil.
local function Rect(region)
	local ok, l, b, w, h = pcall(function() return region:GetLeft(), region:GetBottom(), region:GetWidth(), region:GetHeight() end)
	if not ok or C.IsSecret(l, b, w, h) or not (l and b and w and h) or w <= 0 then return nil end
	local s = (region:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	return l * s, b * s, w * s, h * s
end

local function BuildOwnBar()
	local f = CreateFrame("Frame", "WarlockPalKillBar", UIParent, "BackdropTemplate")
	f:SetSize(200, 16)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if not ns.db.locked then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns:SavePosition(self, "kill")
		M:Place()
	end)
	ns:ApplyBackdrop(f)
	f.hp = CreateFrame("StatusBar", nil, f)
	f.hp:SetPoint("TOPLEFT", 3, -3)
	f.hp:SetPoint("BOTTOMRIGHT", -3, 3)
	f.hp:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f.hp:SetStatusBarColor(0.1, 0.75, 0.1)
	local p = ns.db.pos.kill
	f:ClearAllPoints()
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOP", UIParent, "CENTER", 0, -170) end
	f:Hide()
	ownBar = f
end

-- One band (slices + gold frame + number) laid over some health bar.
local function NewOverlay(name)
	local o = CreateFrame("Frame", name, UIParent)
	o:SetFrameStrata("MEDIUM")
	o:SetFrameLevel(50)
	o:SetSize(120, 12)
	o:Hide()
	-- the band: an anchor region, one slice per DoT inside it, and a gold
	-- outline round it when the DoTs will kill
	o.band = o:CreateTexture(nil, "BACKGROUND")
	o.band:SetColorTexture(0, 0, 0, 0)
	o.slices = {}
	o.gold = {}
	for i = 1, 4 do
		local t = o:CreateTexture(nil, "OVERLAY", nil, 3)
		t:SetColorTexture(1, 0.82, 0.1, 1)
		o.gold[i] = t
	end
	o.edge = o:CreateTexture(nil, "OVERLAY", nil, 2)
	o.edge:SetColorTexture(1, 1, 1, 0.9)
	o.edge:SetWidth(2)
	-- for when the game hides the target's health from addons: the game
	-- itself fills an invisible bar with the health, and the DoT slices are
	-- bars hung off the end of that fill, so we never need the number
	o.clip = CreateFrame("Frame", nil, o)
	o.clip:SetAllPoints(o)
	if o.clip.SetClipsChildren then o.clip:SetClipsChildren(true) end
	o.hpBar = CreateFrame("StatusBar", nil, o.clip)
	o.hpBar:SetAllPoints(o)
	o.hpBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	o.hpBar:SetStatusBarColor(0, 0, 0, 0)
	o.bars = {}
	o.top = CreateFrame("Frame", nil, o)
	o.top:SetAllPoints(o)
	o.top:SetFrameLevel(o:GetFrameLevel() + 20)
	o.text = o.top:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	o.text:SetPoint("CENTER", o, "CENTER", 0, 0)
	return o
end

-- A nameplate's health bar, or nil.
local function PlateHealthBar(p)
	local uf = Path(p, "UnitFrame")
	local bar = Path(uf, "healthBar") or Path(uf, "HealthBar") or Path(uf, "HealthBarsContainer", "healthBar")
		or Path(uf, "healthbar")
	if bar and bar.GetLeft then return bar end
end


-- Shows something only when the DoTs will kill, without the addon ever
-- knowing the (hidden) health: a very long invisible status bar with
-- max = health and value = DoT damage. Its fill reaches the bar's right end
-- only when damage >= health. The content rides the fill's right end, and
-- the window only shows the last stretch of the bar, so the content slides
-- into view exactly when the DoTs are lethal.
local REVEAL_LEN = 10000
local function Revealer(win)
	if win.SetClipsChildren then win:SetClipsChildren(true) end
	local bar = CreateFrame("StatusBar", nil, win)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(0, 0, 0, 0)
	bar:SetPoint("TOPRIGHT", win, "TOPRIGHT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, 0)
	bar:SetWidth(REVEAL_LEN)
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	local holder = CreateFrame("Frame", nil, bar)
	holder:SetPoint("TOPRIGHT", fill or bar, "TOPRIGHT", 0, 0)
	holder:SetPoint("BOTTOMRIGHT", fill or bar, "BOTTOMRIGHT", 0, 0)
	holder:SetWidth(win:GetWidth())
	win.revealBar, win.holder = bar, holder
	return holder
end

-- Feeds a revealer: hp = a plain number, or nil to use the game's (maybe
-- hidden) health of the target.
local function Reveal(win, dmg, hp, unit)
	win.holder:SetWidth(win:GetWidth())
	local ok = pcall(function()
		win.revealBar:SetMinMaxValues(0, hp or UnitHealth(unit or "target"))
		win.revealBar:SetValue(dmg)
	end)
	win:SetShown(ok and dmg > 0)
end

-- One band + skull per nameplate, parented to the plate so it moves, scales
-- and hides with it (the game reuses plate frames between mobs).
M.plateOverlays = {}
local function PlateOverlay(p, bar)
	local o = M.plateOverlays[p]
	if not o then
		o = NewOverlay(nil)
		o.plate = true -- see-through, no number, so the plate's own text stays readable
		o.skull = CreateFrame("Frame", nil, o)
		o.skull:SetSize(18, 18)
		o.skull:SetPoint("LEFT", o, "RIGHT", 22, 0)
		local h = Revealer(o.skull)
		o.skull.tex = h:CreateTexture(nil, "OVERLAY")
		o.skull.tex:SetAllPoints(h)
		o.skull.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
		M.plateOverlays[p] = o
	end
	if o.bar ~= bar then
		o.bar = bar
		pcall(o.SetParent, o, p)
		o:ClearAllPoints()
		o:SetAllPoints(bar)
		local ok, level = pcall(bar.GetFrameLevel, bar)
		if not ok or C.IsSecret(level) or type(level) ~= "number" then level = 200 end
		o:SetFrameLevel(level + 5)
		if o.top then o.top:SetFrameLevel(level + 25) end
	end
	return o
end

local function Build()
	overlay = NewOverlay("WarlockPalKillOverlay")

	-- "will die" text in the middle of the screen, shown the same way
	local warn = CreateFrame("Frame", "WarlockPalKillAlert", UIParent)
	warn:SetFrameStrata("HIGH")
	warn:SetSize(420, 28)
	warn:SetPoint("CENTER", UIParent, "CENTER", 0, 170)
	local wh = Revealer(warn)
	warn.text = wh:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	warn.text:SetAllPoints(wh)
	warn.text:SetTextColor(0.6, 1, 0.4)
	warn.text:SetText("Your DoTs will kill it")
	warn:Hide()
	M.warn = warn

	skull = CreateFrame("Frame", "WarlockPalKillSkull", UIParent)
	skull:SetFrameStrata("MEDIUM")
	skull:SetFrameLevel(51)
	skull:SetSize(30, 30)
	local sh = Revealer(skull)
	skull.tex = sh:CreateTexture(nil, "OVERLAY")
	skull.tex:SetAllPoints(sh)
	skull.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
	skull:Hide()

	-- Shadowburn icon above the skull: lit when one Shadowburn would kill
	sbIcon = CreateFrame("Frame", "WarlockPalShadowburn", UIParent)
	sbIcon:SetFrameStrata("MEDIUM")
	sbIcon:SetFrameLevel(51)
	sbIcon:SetSize(24, 24)
	sbIcon:SetPoint("BOTTOM", skull, "TOP", 0, 2)
	local bh = Revealer(sbIcon)
	sbIcon.tex = bh:CreateTexture(nil, "OVERLAY")
	sbIcon.tex:SetAllPoints(bh)
	sbIcon.tex:SetTexture(C.SpellIcon(SHADOWBURN_ID) or "Interface\\Icons\\Spell_Fire_SoulBurn")
	sbIcon:Hide()
	M.sbIcon = sbIcon

	BuildOwnBar()
end

-- Lays the overlay over the target frame's health bar (or our own bar).
-- Only our own frames are moved, and only by coordinates, so this is safe in
-- combat too; it's redone every second while a target is up.
function M:Place()
	if not overlay then return end
	local useOwn = db().ownBar
	local hb = not useOwn and FindHealthBar()
	self.status.frame = useOwn and "own bar (setting)" or (hb and (hb:GetName() or "target frame health bar") or "no target frame found: using own bar")
	if not hb then useOwn = true end
	self.usingOwn = useOwn
	if useOwn then
		overlay:ClearAllPoints()
		overlay:SetAllPoints(ownBar.hp)
		skull:ClearAllPoints()
		skull:SetSize(22, 22)
		skull:SetPoint("RIGHT", ownBar, "LEFT", -4, 0)
		self.placed = true
		return
	end
	local l, b, w, h = Rect(hb)
	if not l then
		self.status.frame = self.status.frame .. " (not on screen yet)"
		return
	end
	overlay:ClearAllPoints()
	overlay:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
	overlay:SetSize(w, h)
	self.placed = true

	skull:ClearAllPoints()
	local portrait = FindPortrait()
	local px, py
	if portrait then
		local pl, pb, pw, ph = Rect(portrait)
		if pl then px, py = pl + pw / 2, pb + ph / 2 end
	end
	if px then
		skull:SetSize(32, 32)
		skull:SetPoint("CENTER", UIParent, "BOTTOMLEFT", px, py)
	else
		skull:SetSize(22, 22)
		skull:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", l - 4, b + h / 2)
	end
end

function M:ApplyOwnBar()
	if ownBar then ownBar:SetShown(false) end
	self:Place()
end

local lastLethal
local parts

function M:Draw(now)
	local guid = Hostile("target") and self:Key("target")
	local dmg, unknown, hp, maxHp = 0, 0, nil, nil
	local preview = self.previewUntil and now < self.previewUntil
	parts = parts and wipe(parts) or {}
	if preview then
		-- one slice per DoT; health swings either side of their total
		local defs = self:AllDefs()
		for i = 1, min(#defs, 5) do
			parts[defs[i].key] = 1400 - i * 200
			dmg = dmg + parts[defs[i].key]
		end
		maxHp = 10000
		hp = dmg + 1200 * math.sin(now * 1.2)
	elseif guid then
		dmg, unknown = self:Remaining(guid, now)
		for _, e in pairs(self.onUnit[guid] or {}) do
			parts[e.def.key] = (parts[e.def.key] or 0) + (e.left or 0)
		end
		hp = C.Number(UnitHealth, "target")
		maxHp = C.Number(UnitHealthMax, "target")
	end

	-- our own bar (a plain frame, fine to show in combat); the game's health
	-- numbers go straight onto it, which works even when they're hidden from us
	if ownBar then
		ownBar:SetShown(self.usingOwn and (preview or guid) and true or false)
		if ownBar:IsShown() then
			if preview then
				ownBar.hp:SetMinMaxValues(0, maxHp)
				ownBar.hp:SetValue(hp)
			else
				pcall(function()
					ownBar.hp:SetMinMaxValues(0, UnitHealthMax("target"))
					ownBar.hp:SetValue(UnitHealth("target"))
				end)
			end
		end
	end

	local lethal = hp and maxHp and maxHp > 0 and hp > 0 and dmg > 0 and dmg >= hp or false
	local onFrame = db().onFrame ~= false and self.placed
	local onPlate = db().onPlate ~= false
	if dmg > 0 and onFrame then
		overlay.guid = preview and "preview" or guid
		lethal = self:Paint(overlay, dmg, unknown, hp, maxHp, lethal) or lethal
	else
		overlay:Hide()
	end
	self.lethalNow = lethal
	self:DrawPlates(now, onPlate and not preview, guid)

	-- skulls and the "will die" text show themselves only when lethal, even
	-- when the health is hidden from us (see Revealer)
	local pulse = 0.65 + 0.35 * math.sin(now * 6)
	local feedHp = preview and hp or nil
	if dmg > 0 and onFrame then
		Reveal(skull, dmg, feedHp)
		skull:SetAlpha(pulse)
	else
		skull:Hide()
	end
	-- Shadowburn: on its own, not counting the DoTs (they tick too slowly to
	-- matter for an instant)
	local sbd = self.sbDamage and self.sbDamage * self:SchoolBuff(FIRE, now)
	if preview and sbd then
		Reveal(sbIcon, hp + 1, hp)
	elseif not preview and db().shadowburn ~= false and sbd and guid and onFrame and ShadowburnReady() then
		Reveal(sbIcon, sbd, nil)
	else
		sbIcon:Hide()
	end
	if db().alert ~= false and (preview or guid) and dmg > 0 then
		Reveal(self.warn, dmg, feedHp)
	else
		self.warn:Hide()
	end
	if lethal and guid and lastLethal ~= guid then
		lastLethal = guid
		if db().sound and ns.db.sound then
			PlaySound((SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
		end
	end
end

-- The band and skull on every mob's nameplate that has your DoTs on it (or
-- only your target's, by option).
local plateParts = {}
function M:DrawPlates(now, on, targetGuid)
	local used = {}
	local n = 0
	local sbd = on and db().shadowburn ~= false and ShadowburnReady() and self.sbDamage
		and self.sbDamage * self:SchoolBuff(FIRE, now)
	if on then
		local pulse = 0.65 + 0.35 * math.sin(now * 6)
		for _, pu in ipairs(self:PlateUnits()) do
			local p, token = pu.plate, pu.token
			local guid = token and Hostile(token) and self:Key(token)
			if sbd and guid then
				local hb = PlateHealthBar(p)
				if hb then
					local icon = self:PlateShadowburn(p, hb)
					Reveal(icon, sbd, nil, token)
					used[icon] = true
				end
			end
			local bar = guid and self.onUnit[guid] and PlateHealthBar(p)
			if bar and (not db().plateTargetOnly or guid == targetGuid) then
				local dmg, unknown = self:Remaining(guid, now)
				if dmg > 0 then
					local o = PlateOverlay(p, bar)
					local pp = plateParts[p] or {}
					plateParts[p] = wipe(pp)
					for _, e in pairs(self.onUnit[guid] or {}) do
						pp[e.def.key] = (pp[e.def.key] or 0) + (e.left or 0)
					end
					o.parts, o.unit, o.guid = pp, token, guid
					local hp, maxHp = C.Number(UnitHealth, token), C.Number(UnitHealthMax, token)
					local lethal = hp and maxHp and maxHp > 0 and hp > 0 and dmg >= hp or false
					self:Paint(o, dmg, unknown, hp, maxHp, lethal)
					Reveal(o.skull, dmg, nil, token)
					o.skull:SetAlpha(pulse)
					used[o] = true
					n = n + 1
				end
			end
		end
	end
	for _, o in pairs(self.plateOverlays) do
		if not used[o] then o:Hide() end
	end
	for _, icon in pairs(self.plateSb) do
		if not used[icon] then icon:Hide() end
	end
	self.status.plates = n
end

-- A Shadowburn icon left of a nameplate's health bar, parented to the plate.
M.plateSb = {}
function M:PlateShadowburn(p, bar)
	local icon = self.plateSb[p]
	if not icon then
		icon = CreateFrame("Frame", nil, UIParent)
		icon:SetSize(16, 16)
		local h = Revealer(icon)
		icon.tex = h:CreateTexture(nil, "OVERLAY")
		icon.tex:SetAllPoints(h)
		icon.tex:SetTexture(C.SpellIcon(SHADOWBURN_ID) or "Interface\\Icons\\Spell_Fire_SoulBurn")
		self.plateSb[p] = icon
	end
	if icon.bar ~= bar then
		icon.bar = bar
		pcall(icon.SetParent, icon, p)
		icon:ClearAllPoints()
		icon:SetPoint("RIGHT", bar, "LEFT", -4, 0)
		local ok, level = pcall(bar.GetFrameLevel, bar)
		if not ok or C.IsSecret(level) or type(level) ~= "number" then level = 200 end
		icon:SetFrameLevel(level + 6)
	end
	return icon
end

function M:HideBars(o)
	for _, b in ipairs(o.bars) do b:Hide() end
	o.hpBar:Hide()
	if o.hpClip then o.hpClip:Hide() end
	if o.decor and o.decor:GetParent() == o.hpClip then o.decor:Hide() end
end

-- The band when the target's health is hidden from addons. The game's own
-- numbers go into status bars (which take hidden values); our DoT damage is
-- a plain number, so it goes in as usual. Returns true/false when it can
-- tell whether the DoTs are lethal, nil when even that is hidden.
function M:PaintHidden(o, dmg, P, now)
	P = P or (o.parts or parts)
	local okH = pcall(function()
		o.hpBar:SetMinMaxValues(0, UnitHealthMax(o.unit or "target"))
		o.hpBar:SetValue(UnitHealth(o.unit or "target"))
	end)
	if not okH then self:HideBars(o) return nil end
	o.hpBar:Show()
	local fill = o.hpBar.GetStatusBarTexture and o.hpBar:GetStatusBarTexture()
	-- the slices fill from the bar's left end and are clipped at the end of
	-- the health, so they never draw past it
	if not o.hpClip then
		o.hpClip = CreateFrame("Frame", nil, o.clip)
		if o.hpClip.SetClipsChildren then o.hpClip:SetClipsChildren(true) end
		o.hpClip:SetFrameLevel(o.clip:GetFrameLevel() + 1)
	end
	o.hpClip:ClearAllPoints()
	o.hpClip:SetPoint("TOPLEFT", o, "TOPLEFT", 0, 0)
	if fill then o.hpClip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0) else o.hpClip:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT", 0, 0) end
	o.hpClip:Show()
	-- cumulative slices: bar i covers the first i DoTs, back to front
	local cum, list = 0, {}
	for _, def in ipairs(self:AllDefs()) do
		local amount = P[def.key]
		if amount and amount > 0 then
			cum = cum + amount
			list[#list + 1] = { def = def, cum = cum }
		end
	end
	if #list == 0 and dmg > 0 then list[1] = { def = self:AllDefs()[1], cum = dmg } end
	local w, h = o:GetWidth(), o:GetHeight()
	local level = o.clip:GetFrameLevel() + 2
	for i, it in ipairs(list) do
		local b = o.bars[i]
		if not b then
			b = CreateFrame("StatusBar", nil, o.hpClip)
			b:SetStatusBarTexture(WHITE)
			local ft = b.GetStatusBarTexture and b:GetStatusBarTexture()
			if ft then
				b.div = b:CreateTexture(nil, "OVERLAY")
				b.div:SetColorTexture(0, 0, 0, 0.6)
				b.div:SetPoint("TOPRIGHT", ft, "TOPRIGHT")
				b.div:SetPoint("BOTTOMRIGHT", ft, "BOTTOMRIGHT")
				b.div:SetWidth(1)
			end
			o.bars[i] = b
		end
		b:ClearAllPoints()
		b:SetPoint("LEFT", o, "LEFT", 0, 0)
		b:SetSize(w, h)
		b:SetFrameLevel(level + #list - i)
		pcall(function()
			b:SetMinMaxValues(0, UnitHealthMax(o.unit or "target"))
			b:SetValue(it.cum)
		end)
		local r, g, bl = self:Color(it.def)
		b:SetStatusBarColor(r, g, bl, 0.9)
		Shade(b.GetStatusBarTexture and b:GetStatusBarTexture(), r, g, bl, o.plate and 0.55 or 0.9)
		if b.div then b.div:SetShown(i < #list) end
		b:Show()
	end
	for i = #list + 1, #o.bars do o.bars[i]:Hide() end
	-- outline, flash and shine over the whole band, clipped to the health
	local outer = o.bars[#list]
	local otex = outer and outer.GetStatusBarTexture and outer:GetStatusBarTexture()
	if otex then
		local d = self:Decorate(o, now or GetTime(), nil)
		d:SetParent(o.hpClip)
		d:SetFrameLevel(o.hpClip:GetFrameLevel() + #list + 5)
		d:ClearAllPoints()
		d:SetPoint("TOPLEFT", o, "TOPLEFT", 0, 0)
		d:SetPoint("BOTTOMRIGHT", otex, "BOTTOMRIGHT", 0, 0)
	elseif o.decor then
		o.decor:Hide()
	end
	-- lethal if the deepest slice reaches the end of the health; the game
	-- may hide where that is too
	local top = o.bars[#list]
	local tex = top and top.GetStatusBarTexture and top:GetStatusBarTexture()
	if not tex or not fill then return nil end
	local ok, r1, r2 = pcall(function() return tex:GetRight(), fill:GetRight() end)
	if not ok or C.IsSecret(r1, r2) or type(r1) ~= "number" or type(r2) ~= "number" then return nil end
	return r1 >= r2 - 0.5
end

---------------------------------------------------------------------------
-- The band's look: our colours, shaded top to bottom, thin dark lines
-- between DoTs and round the band, a flash at its end when a tick lands, a
-- slow shine across it, and amounts that glide instead of jumping.
---------------------------------------------------------------------------

-- The amounts drawn for one overlay: they move part of the way toward the
-- real ones each redraw, and grow in from nothing on a new mob.
function M:Glide(o, src, now)
	o.sm = o.sm or {}
	local sm = o.sm
	now = now or GetTime()
	local dt = max(0, min(0.5, now - (o.smAt or now)))
	o.smAt = now
	local step = 1 - (1 - GLIDE) ^ (dt / 0.1)
	if o.smGuid ~= o.guid then
		wipe(sm)
		o.smGuid = o.guid
	end
	local animate = db().animate ~= false
	for k, v in pairs(src) do
		local cur = sm[k] or 0
		if not animate or abs(v - cur) < 1 then sm[k] = v else sm[k] = cur + (v - cur) * step end
	end
	for k, cur in pairs(sm) do
		if not src[k] then
			if not animate or cur < 1 then sm[k] = nil else sm[k] = cur * (1 - step) end
		end
	end
	return sm
end

-- Outline, flash and shine, all inside a frame clipped to the band.
local function BandDecor(o)
	if o.decor then return o.decor end
	local d = CreateFrame("Frame", nil, o)
	if d.SetClipsChildren then d:SetClipsChildren(true) end
	d:SetFrameLevel(o:GetFrameLevel() + 15)
	d.lines = {}
	for i = 1, 4 do
		local t = d:CreateTexture(nil, "OVERLAY", nil, 2)
		t:SetColorTexture(0, 0, 0, 0.75)
		d.lines[i] = t
	end
	d.lines[1]:SetPoint("TOPLEFT"); d.lines[1]:SetPoint("TOPRIGHT"); d.lines[1]:SetHeight(1)
	d.lines[2]:SetPoint("BOTTOMLEFT"); d.lines[2]:SetPoint("BOTTOMRIGHT"); d.lines[2]:SetHeight(1)
	d.lines[3]:SetPoint("TOPLEFT"); d.lines[3]:SetPoint("BOTTOMLEFT"); d.lines[3]:SetWidth(1)
	d.lines[4]:SetPoint("TOPRIGHT"); d.lines[4]:SetPoint("BOTTOMRIGHT"); d.lines[4]:SetWidth(1)
	-- flash: a bright strip at the band's end
	d.flash = d:CreateTexture(nil, "OVERLAY", nil, 3)
	d.flash:SetTexture(WHITE)
	d.flash:SetPoint("TOPRIGHT"); d.flash:SetPoint("BOTTOMRIGHT"); d.flash:SetWidth(6)
	d.flash:SetBlendMode("ADD")
	d.flash:SetAlpha(0)
	-- shine: a soft light band sliding left to right
	d.shine = {}
	for i = 1, 2 do
		local t = d:CreateTexture(nil, "OVERLAY", nil, 1)
		t:SetTexture(WHITE)
		t:SetBlendMode("ADD")
		t:SetWidth(14)
		d.shine[i] = t
	end
	o.decor = d
	return d
end

local function Fade(tex, left, right)
	if CreateColor and tex.SetGradient then
		pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(1, 1, 1, left), CreateColor(1, 1, 1, right))
	elseif tex.SetGradientAlpha then
		pcall(tex.SetGradientAlpha, tex, "HORIZONTAL", 1, 1, 1, left, 1, 1, 1, right)
	end
end

-- Lays the decor over the band (anchored by the caller) and animates it.
function M:Decorate(o, now, width)
	local d = BandDecor(o)
	local animate = db().animate ~= false
	-- flash when one of this mob's DoTs just ticked
	local at = o.guid and self.flashAt[o.guid]
	local fa = (animate and at and now - at < 0.45) and (0.7 * (1 - (now - at) / 0.45)) or 0
	d.flash:SetAlpha(fa)
	-- shine every 4 seconds, across about 1.2 seconds
	local phase = (now % 4) / 1.2
	local w = (type(width) == "number" and not C.IsSecret(width) and width > 0) and width or (o:GetWidth() or 100)
	if animate and phase < 1 then
		local x = -28 + phase * (w + 56)
		d.shine[1]:ClearAllPoints(); d.shine[1]:SetPoint("TOPLEFT", d, "TOPLEFT", x, 0); d.shine[1]:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", x, 0)
		d.shine[2]:ClearAllPoints(); d.shine[2]:SetPoint("TOPLEFT", d.shine[1], "TOPRIGHT"); d.shine[2]:SetPoint("BOTTOMLEFT", d.shine[1], "BOTTOMRIGHT")
		Fade(d.shine[1], 0, 0.28); Fade(d.shine[2], 0.28, 0)
		d.shine[1]:Show(); d.shine[2]:Show()
	else
		d.shine[1]:Hide(); d.shine[2]:Hide()
	end
	d:Show()
	return d
end

-- Draws the band on one overlay. Returns whether it shows lethal.
function M:Paint(o, dmg, unknown, hp, maxHp, lethal)
	o.args = o.args or {}
	o.args.dmg, o.args.unknown, o.args.maxHp = dmg, unknown, maxHp
	local w, h = o:GetWidth(), o:GetHeight()
	local used = 0
	local P = self:Glide(o, o.parts or parts, GetTime())
	local shown = 0
	for _, v in pairs(P) do shown = shown + v end
	local now = GetTime()
	if hp and maxHp and maxHp > 0 and hp > 0 then
		-- the band grows from the empty (left) end of the bar, so it only
		-- shrinks as ticks land instead of sliding along with the health
		local dFrac = min(shown, hp) / maxHp
		local right = dFrac * w
		o.band:ClearAllPoints()
		o.band:SetPoint("TOPLEFT", o, "TOPLEFT", 0, 0)
		o.band:SetSize(max(1, right), h)
		-- slices, left to right from the start of the bar, in AllDefs order
		local x = 0
		local room = min(shown, hp)
		for _, def in ipairs(self:AllDefs()) do
			local amount = P[def.key]
			if amount and amount > 0 and room > 0 then
				local take = min(amount, room)
				room = room - take
				local sw = take / maxHp * w
				used = used + 1
				local t = o.slices[used]
				if not t then
					t = o:CreateTexture(nil, "OVERLAY", nil, 1)
					t:SetTexture(WHITE)
					t.div = o:CreateTexture(nil, "OVERLAY", nil, 2)
					t.div:SetColorTexture(0, 0, 0, 0.6)
					o.slices[used] = t
				end
				t:ClearAllPoints()
				t:SetPoint("TOPLEFT", o, "TOPLEFT", x, 0)
				t:SetSize(max(1, sw), h)
				local r, g, b = self:Color(def)
				Shade(t, r, g, b, o.plate and 0.55 or 0.9)
				t:Show()
				-- a thin line where the next DoT's slice starts
				t.div:ClearAllPoints()
				t.div:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, 0)
				t.div:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
				t.div:SetWidth(1)
				t.div:SetShown(room > 0)
				x = x + sw
			end
		end
		o.edge:ClearAllPoints()
		o.edge:SetPoint("TOPLEFT", o, "TOPLEFT", max(0, right - 1), 0)
		o.edge:SetHeight(h)
		o.edge:Show()
		-- gold frame round the band when lethal
		local g = o.gold
		g[1]:ClearAllPoints(); g[1]:SetPoint("BOTTOMLEFT", o.band, "TOPLEFT", -2, 0); g[1]:SetPoint("BOTTOMRIGHT", o.band, "TOPRIGHT", 2, 0); g[1]:SetHeight(2)
		g[2]:ClearAllPoints(); g[2]:SetPoint("TOPLEFT", o.band, "BOTTOMLEFT", -2, 0); g[2]:SetPoint("TOPRIGHT", o.band, "BOTTOMRIGHT", 2, 0); g[2]:SetHeight(2)
		g[3]:ClearAllPoints(); g[3]:SetPoint("TOPRIGHT", o.band, "TOPLEFT", 0, 0); g[3]:SetPoint("BOTTOMRIGHT", o.band, "BOTTOMLEFT", 0, 0); g[3]:SetWidth(2)
		g[4]:ClearAllPoints(); g[4]:SetPoint("TOPLEFT", o.band, "TOPRIGHT", 0, 0); g[4]:SetPoint("BOTTOMLEFT", o.band, "BOTTOMRIGHT", 0, 0); g[4]:SetWidth(2)
		for i = 1, 4 do g[i]:SetShown(lethal) end
		self:HideBars(o)
		local d = self:Decorate(o, now, right)
		d:SetParent(o)
		d:SetFrameLevel(o:GetFrameLevel() + 15)
		d:ClearAllPoints()
		d:SetPoint("TOPLEFT", o.band, "TOPLEFT")
		d:SetPoint("BOTTOMRIGHT", o.band, "BOTTOMRIGHT")
	else
		-- health hidden from addons: let the game place the band
		o.edge:Hide()
		for i = 1, 4 do o.gold[i]:Hide() end
		local seen = self:PaintHidden(o, dmg, P, now)
		if seen ~= nil then lethal = seen end
	end
	o.lethal = lethal
	for i = used + 1, #o.slices do
		o.slices[i]:Hide()
		if o.slices[i].div then o.slices[i].div:Hide() end
	end
	-- not on nameplates: it would sit on the plate's own name and health text
	o.text:SetText(db().numbers and not o.plate and (Short(dmg) .. (unknown > 0 and "+" or "")) or "")
	o:Show()
	return lethal
end

local auraAcc, placeAcc = 0, 0

function M:Update(now)
	-- nothing to watch (out of combat, no hostile target, no DoTs, not
	-- channeling): look once a second instead of ten times
	local idle = not self.inCombat and not next(self.onUnit) and not self.current
		and not (self.previewUntil and now < self.previewUntil) and not Hostile("target")
	if idle then
		self.idleN = (self.idleN or 0) + 1
		self.status.idle = true
		if self.idleN > 2 and self.idleN % 10 ~= 0 then return end
	else
		self.idleN = 0
		self.status.idle = false
	end
	auraAcc = auraAcc + 1
	if auraAcc >= 5 then
		auraAcc = 0
		self:CheckAllAuras(now)
		self:CheckTicks(now)
		for k, p in pairs(self.pending) do
			if now - p.at > 10 then self.pending[k] = nil end
		end
	end
	placeAcc = placeAcc + 1
	if placeAcc >= 10 then
		placeAcc = 0
		ReadBonus()
		if db().shadowburn ~= false then
			local ok, v = pcall(M.ShadowburnDamage, M)
			self.sbDamage = ok and v or nil
		else
			self.sbDamage = nil
		end
		if C.Test(UnitExists, "target") or (self.previewUntil and now < self.previewUntil) then self:Place() end
	end
	self:Draw(now)
end

function M:Preview()
	if not self.placed then self:Place() end
	self.previewUntil = GetTime() + 8
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------

-- The DoT tracking itself (no display). The DoT tracker tool uses it too,
-- so it runs when either tool is on.
function M:InitTracking()
	if self.tracking then return end
	self.tracking = true
	self.samples = {}
	self.byName = {}
	self.extra = {}
	for _, d in ipairs(DOTS) do
		d.name = C.SpellName(d.id) or d.fallback
		d.icon = C.SpellIcon(d.id)
		self.byName[d.name] = d
	end
	self.chanByName = {}
	for _, d in ipairs(CHANNEL_DEFS) do
		d.name = (d.id and C.SpellName(d.id)) or d.fallback
		d.icon = d.id and C.SpellIcon(d.id) or nil
		self.chanByName[d.name] = d
	end
	db().immune = db().immune or {}
	self:ReadTalents()
	for _, ev in ipairs({ "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_ENABLED" }) do
		ns:On(ev, function() M:ReadTalents() end)
	end
	for name, info in pairs(db().seen) do self:AddGeneric(name, info) end
	ReadBonus()
	self:BuildKeys()
	ns:On("UNIT_SPELLCAST_SENT", function(_, ...) M:OnSent(...) end)
	ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, ...) M:OnSucceeded(...) end)
	ns:On("UNIT_SPELLCAST_CHANNEL_START", function(_, unit, castGUID, spellId)
		if unit ~= "player" then return end
		M:OnChannel(true)
		M:OnChannelStart(castGUID, spellId)
	end)
	ns:On("UNIT_SPELLCAST_CHANNEL_UPDATE", function(_, unit) if unit == "player" then M:OnChannelUpdate() end end)
	ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(_, unit)
		if unit ~= "player" then return end
		M:OnChannel(false)
		M:OnChannelStop()
	end)
	ns:On("UNIT_COMBAT", function(_, ...) M:OnCombat(...) end)
	ns:On("UNIT_DIED", function(_, guid) M:OnDied(guid) end)
	ns:On("PARTY_KILL", function(_, _, guid) M:OnDied(guid) end)
	ns:On("PLAYER_REGEN_ENABLED", function() ReadBonus(); M:OnCombatEnd() end)
	ns:On("PLAYER_REGEN_DISABLED", function() M:OnCombatStart() end)
	ns:On("PLAYER_ENTERING_WORLD", function() wipe(M.onUnit); wipe(M.recent) end)
	-- in dungeons mobs are filed by nameplate; when the plate goes (the mob
	-- died or went out of range) the game gives that plate to another mob
	ns:On("NAME_PLATE_UNIT_REMOVED", function(_, token)
		if type(token) ~= "string" or C.IsSecret(token) then return end
		M:Forget("plate:" .. token)
	end)
	-- "target" (hidden GUID, no nameplate) means whatever you target next
	ns:On("PLAYER_TARGET_CHANGED", function()
		if M.onUnit.target then
			for _, e in pairs(M.onUnit.target) do M:Count(e, GetTime()) end
			M.onUnit.target = nil
			M.recent.target = nil
		end
	end)
	-- talents or gear change the tooltip numbers
	ns:On("SPELLS_CHANGED", function() wipe(M.info); M.sbText = nil end)
end

-- Keybinds (Esc > Options > Keybindings > AddOns > WarlockPal) that cast a
-- DoT on the mob under the mouse (or its nameplate), else on the target.
function M:BuildKeys()
	if InCombatLockdown() then return end
	for _, d in ipairs(DOTS) do
		local b = _G["WarlockPalDot_" .. d.key] or CreateFrame("Button", "WarlockPalDot_" .. d.key, UIParent, "SecureActionButtonTemplate")
		b:RegisterForClicks("AnyUp", "AnyDown")
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", "/cast [@mouseover,harm,nodead][] " .. d.name)
		if not b.wpHooked then
			b.wpHooked = true
			b:HookScript("PreClick", function() M.keyAt = GetTime() end)
		end
		_G["BINDING_NAME_CLICK WarlockPalDot_" .. d.key .. ":LeftButton"] = d.name .. " on mouseover (else target)"
	end
end

-- A summary of what the kill bar sees right now, for the options page.
function M:StatusText()
	local st = self.status
	local lines = {}
	lines[#lines + 1] = "Drawn on: " .. (st.frame or "?") .. (self.placed and "" or "  |cffff6060(not placed yet)|r")
		.. "; nameplates with a band: " .. (st.plates or 0) .. "/" .. #self:PlateUnits()
	local guid = Hostile("target") and self:Key("target")
	if not guid then
		lines[#lines + 1] = "Target: none (target a mob you've DoTted)"
	else
		local hp, maxHp = C.Number(UnitHealth, "target"), C.Number(UnitHealthMax, "target")
		lines[#lines + 1] = ("Target: %s, health %s"):format(C.Name("target") or "?",
			hp and maxHp and (hp .. " / " .. maxHp) or "|cffffd060hidden from addons|r (the game draws the band for us)")
		local list = self.onUnit[guid]
		if not list or not next(list) then
			lines[#lines + 1] = "DoTs tracked on it: none"
		else
			local now = GetTime()
			for _, e in pairs(list) do
				local tick, learned, factor = self:TickSize(e)
				lines[#lines + 1] = ("  %s: %s per tick (%s), %.0fs left%s"):format(e.def.name,
					tick and ("%d"):format(math.floor(tick + 0.5)) or "|cffff6060unknown|r",
					factor and ("learned: tooltip x%.2f"):format(factor) or (learned and "learned" or "estimate"),
					math.max(0, e.expires - now),
					(e.waiting and not e.seen) and "  |cffffd060not counted until it ticks (this kind of mob was immune)|r"
						or (e.channel and "  (channel)" or ""))
			end
		end
	end
	lines[#lines + 1] = ("Seen: %d DoT casts (last: %s; last spell: %s), %d picked up from debuffs, %d damage numbers on target, %d matched to ticks%s"):format(
		st.casts, st.lastCast or "none", st.lastSpell or "none", st.adopted or 0, st.events or 0, st.ticks,
		st.secret and ", |cffff6060numbers hidden|r" or "")
	if st.hiddenIds then
		lines[#lines + 1] = "|cffffd060Mob IDs are hidden here (dungeon): tracking mobs by their nameplates|r"
	end
	lines[#lines + 1] = "Learned from the damage meter after the last fight: " .. (st.meter or "no fight yet")
	lines[#lines + 1] = "Bonuses now: " .. self:ModifierText(guid, GetTime())
	local kinds = 0
	for _, v in pairs(db().immune) do if v >= IMMUNE_AFTER then kinds = kinds + 1 end end
	lines[#lines + 1] = ("Shadowburn: %s.  Immune mob types remembered: %d"):format(
		self.sbDamage and ("at least %d damage"):format(math.floor(self.sbDamage)) or "not known or tooltip unread", kinds)
	return table.concat(lines, "\n")
end

-- Between the 10-a-second updates, redraw the bands that are showing every
-- frame, so their glide, flash and shine run smoothly. Only drawing: the
-- amounts themselves come from the last update.
function M:DrawFrame(now)
	if db().animate == false then return end
	local preview = self.previewUntil and now < self.previewUntil
	if overlay and overlay:IsShown() and overlay.args and not preview then
		local a = overlay.args
		local hp = C.Number(UnitHealth, "target")
		self.lethalNow = self:Paint(overlay, a.dmg, a.unknown, hp, a.maxHp,
			hp and a.maxHp and a.maxHp > 0 and hp > 0 and a.dmg >= hp or false) or self.lethalNow
	end
	for _, o in pairs(self.plateOverlays) do
		if o:IsShown() and o.args and o.unit then
			local a = o.args
			local hp = C.Number(UnitHealth, o.unit)
			self:Paint(o, a.dmg, a.unknown, hp, a.maxHp, hp and a.maxHp and a.maxHp > 0 and hp > 0 and a.dmg >= hp or false)
		end
	end
end

function M:Init()
	self:InitTracking()
	Build()
	local fast = CreateFrame("Frame")
	local reported
	fast:SetScript("OnUpdate", function()
		local ok, err = pcall(M.DrawFrame, M, GetTime())
		if not ok and not reported then reported = true; ns:Report("Dots", err) end
	end)
	ns:On("PLAYER_TARGET_CHANGED", function() M:Place() end)
	ns:On("PLAYER_REGEN_ENABLED", function() M:Place() end)
	ns:On("PLAYER_ENTERING_WORLD", function() M:Place() end)
	self:Place()
end

-- The DoT kill bar page in the options window.
function M:BuildOptions(f, ui, top)
	local x, y = 8, top
	ui.Check(f, "Show the damage number", x, y, function() return db().numbers end,
		function(v) db().numbers = v end, "Write how much damage your DoTs still have to do on the band.")
	y = y - 26
	ui.Check(f, "Sound when my DoTs will finish the target", x, y, function() return db().sound end,
		function(v) db().sound = v end, "Plays once per mob, when the skull first shows. Needs Alert sounds on (General). Only works when the game lets addons see the mob's health.")
	y = y - 26
	ui.Check(f, "On nameplates", x, y, function() return db().onPlate ~= false end,
		function(v) db().onPlate = v end, "Draws the band and skull on the health bar over the heads of the mobs you've DoTted.")
	ui.Check(f, "On the target frame", x + 230, y, function() return db().onFrame ~= false end,
		function(v) db().onFrame = v end, "Draws the band on the target frame's health bar (top left), with the skull on its portrait.")
	y = y - 26
	ui.Check(f, "Nameplate: only my target", x + 28, y, function() return db().plateTargetOnly end,
		function(v) db().plateTargetOnly = v end, "Off: every mob with your DoTs gets the band on its nameplate.")
	y = y - 26
	ui.Check(f, "\"Your DoTs will kill it\" on screen", x, y, function() return db().alert ~= false end,
		function(v) db().alert = v end, "\"Your DoTs will kill it\" above the middle of the screen while your DoTs are enough to finish the target.")
	y = y - 26
	ui.Check(f, "Separate bar instead of the target frame", x, y, function() return db().ownBar end,
		function(v) db().ownBar = v; M:ApplyOwnBar() end,
		"For when you use other unit frames. Drag the bar to move it while frames are unlocked.", true)
	y = y - 26
	ui.Check(f, "Split the band by spell", x, y, function() return db().split end,
		function(v) db().split = v end, "Give each DoT its own coloured slice, so you can see Agony vs Corruption vs the rest. Off: one band in one colour.")
	ui.Check(f, "Animate the band", x + 230, y, function() return db().animate ~= false end,
		function(v) db().animate = v end, "The band glides to new amounts and grows in on a new mob, flashes at its end when a DoT ticks, and a soft shine crosses it now and then. Off: it jumps straight to each amount.")
	y = y - 26
	ui.Check(f, "Shadowburn icon when it would kill", x, y, function() return db().shadowburn ~= false end,
		function(v) db().shadowburn = v end,
		"Once you know Shadowburn: its icon shows above the skull, and left of each enemy nameplate, when one Shadowburn would finish that mob. "
		.. "Its damage is guessed on the low side (the smallest hit in the tooltip plus some of your spell damage), so it may light a little late "
		.. "but shouldn't light for a mob that lives. Hidden while you have no Soul Shard.")
	y = y - 30

	-- one colour for the whole band (combined view)
	local combinedLabel = ui.Label(f, "Band colour", "GameFontHighlight")
	combinedLabel:SetPoint("TOPLEFT", x + 32, y - 2)
	local combined = ui.Swatch(f, function()
		local c = db().combined or M.COMBINED
		return c[1], c[2], c[3]
	end, function(r, g, b) db().combined = { r, g, b } end)
	combined:SetPoint("TOPLEFT", x + 8, y)
	ui.OnRefresh(function()
		combined:SetShown(not db().split)
		combinedLabel:SetShown(not db().split)
	end)

	-- one row per DoT: colour (when split), name, learned tick size
	local ROWS = 10
	local rows = {}
	for i = 1, ROWS do
		local col, r = math.floor((i - 1) / 5), (i - 1) % 5
		local row = CreateFrame("Frame", nil, f)
		row:SetSize(225, 22)
		row.y = -r * 22
		row.x = x + 8 + col * 230
		local idx = i
		row.swatch = ui.Swatch(row, function()
			local def = row.def
			if not def then return 1, 1, 1 end
			local c = db().colors[def.key] or def.color
			return c[1], c[2], c[3]
		end, function(r2, g2, b2)
			if row.def then db().colors[row.def.key] = { r2, g2, b2 } end
		end)
		row.swatch:SetPoint("LEFT", 0, 0)
		row.text = ui.Label(row, "", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 24, 0)
		row.text:SetWidth(200)
		rows[idx] = row
	end
	local rowsTop = y
	ui.OnRefresh(function()
		local split = db().split
		local baseY = split and rowsTop or (rowsTop - 26)
		local defs = M:AllDefs()
		for i, row in ipairs(rows) do
			local def = defs[i]
			row.def = def
			if def then row.swatch.fill:SetVertexColor(M:Color(def)) end
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", f, "TOPLEFT", row.x, baseY + row.y)
			row:SetShown(def and true or false)
			row.swatch:SetShown(split)
			row.text:ClearAllPoints()
			row.text:SetPoint("LEFT", split and 24 or 0, 0)
			if def then
				local best
				for spellId, v in pairs(db().learned) do
					if C.SpellName(spellId) == def.name and (not best or v > best) then best = v end
				end
				local factor = db().factor and db().factor[def.name]
				row.text:SetText(def.name .. (factor and ("  |cff999999tooltip x%.2f|r"):format(factor)
					or (best and ("  |cff999999" .. best .. " per tick|r")) or ""))
			end
		end
	end)
	y = y - 26 - 5 * 22 - 12

	local sample = ui.Button(f, "Show sample", 110, function() M:Preview() end)
	sample:SetPoint("TOPLEFT", x, y)
	local resetC = ui.Button(f, "Reset colours", 110, function()
		wipe(db().colors)
		db().combined = nil
	end)
	resetC:SetPoint("LEFT", sample, "RIGHT", 6, 0)
	local forget = ui.Button(f, "Forget learned ticks", 150, function()
		wipe(db().learned); db().factor = {}; wipe(db().immune)
	end)
	forget:SetPoint("LEFT", resetC, "RIGHT", 6, 0)
	y = y - 34

	ui.Note(f, "Tick sizes start from the tooltips plus your spell damage, then are learned from the damage numbers on your "
		.. "target (grey next to each spell). Drain Soul and Drain Life count while you channel them. + after the number = a DoT not sized yet. "
		.. "Forget learned ticks also forgets which mobs were immune. Keys to cast each DoT on your mouseover: "
		.. "Esc > Options > Keybindings > AddOns > WarlockPal.", x, y, 450)
	y = y - 46
	local statusHead = ui.Label(f, "Right now", "GameFontNormal")
	statusHead:SetPoint("TOPLEFT", x, y)
	local status = ui.Note(f, "", x + 8, y - 16, 440)
	local acc = 0
	f:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + elapsed
		if acc < 0.5 then return end
		acc = 0
		local ok, text = pcall(M.StatusText, M)
		status:SetText(ok and text or tostring(text))
	end)
end
