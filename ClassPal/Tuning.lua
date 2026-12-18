-- Your own stat tuning, per character: scale any stat weight of your spec up or down
-- (ClassPalCharDB.scale[spec][stat]), and caps the game tells us about: once your hit
-- reaches the cap, more hit is worth almost nothing; once a tank's defense reaches the
-- crit cap, more defense counts for less. Gear.Weights applies both.
local _, ns = ...
local U = ns.U
local T = {}
ns.Tuning = T

-- the scale steps a click walks through
T.STEPS = { 0, 0.25, 0.5, 0.75, 1, 1.25, 1.5, 2, 3 }

T.LABEL = {
	sp = "Spell power", spd = "Spell damage", heal = "Healing", fire = "Fire damage", frost = "Frost damage",
	shadow = "Shadow damage", arcane = "Arcane damage", nature = "Nature damage", holy = "Holy damage",
	ap = "Attack power", rap = "Ranged attack power", fap = "Attack power in forms",
	str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit",
	crit = "Crit rating", hit = "Hit rating", haste = "Haste rating", exp = "Expertise",
	pen = "Spell penetration", mp5 = "Mana per 5 sec", hp5 = "Health per 5 sec",
	def = "Defense", dodge = "Dodge", parry = "Parry", block = "Block", blockv = "Block value", armor = "Armor",
	dps = "Weapon damage", rdps = "Ranged weapon damage", wand = "Wand damage",
}

-- hit cap in percent against a raid boss (three levels above you)
T.HIT_CAP = { spell = 16, melee = 9, ranged = 9 }
-- game combat rating ids (CR_HIT_MELEE / RANGED / SPELL)
local CR_HIT = { melee = 6, ranged = 7, spell = 8 }

local function Char() return ns.char or {} end

-- which kind of hit this spec cares about: spell, melee or ranged
function T.HitKind(class, W)
	local w = W and W.w or {}
	if (w.rap or 0) > 0 or (w.rdps or 0) > 1 then return "ranged" end
	local caster = (w.sp or 0) + (w.heal or 0) + (w.spd or 0)
	local melee = (w.ap or 0) + (w.str or 0) + (w.agi or 0)
	return caster > melee and "spell" or "melee"
end

-- your hit from gear and talents in percent, or nil when the game won't say
function T.HitNow(kind)
	local mod
	if kind == "spell" then mod = U.Number(GetSpellHitModifier) else mod = U.Number(GetHitModifier) end
	if mod and mod > 0 and mod < 1 then mod = mod * 100 end -- some clients answer 0.03 for 3%
	local rating = U.Number(GetCombatRatingBonus, CR_HIT[kind])
	if mod == nil and rating == nil then return nil end
	-- unverified on Forever whether the modifier already counts hit rating: take the larger
	-- (same as WarlockPal's character sheet) rather than counting it twice
	return math.max(mod or 0, rating or 0)
end

-- your defense skill, and the crit cap for your level (5 per level + 140)
function T.DefenseNow()
	if type(UnitDefense) ~= "function" then return nil end
	local ok, base, bonus = pcall(UnitDefense, "player")
	if not ok or type(base) ~= "number" or U.Secret(base, bonus) then return nil end
	return base + (type(bonus) == "number" and bonus or 0), U.Level() * 5 + 140
end

-- your multiplier for a stat of a spec (1 = as shipped)
function T.Scale(spec, stat)
	local s = Char().scale and Char().scale[spec]
	return s and s[stat] or 1
end

function T.SetScale(spec, stat, v)
	local c = ns.char
	if not c then return end
	c.scale = c.scale or {}
	c.scale[spec] = c.scale[spec] or {}
	if v == 1 then v = nil end
	c.scale[spec][stat] = v
	if not next(c.scale[spec]) then c.scale[spec] = nil end
	ns.Changed()
end

-- one step up (dir 1) or down (dir -1)
function T.Bump(spec, stat, dir)
	local cur, i = T.Scale(spec, stat), nil
	for n, v in ipairs(T.STEPS) do if math.abs(v - cur) < 0.001 then i = n end end
	if not i then i = 5 end
	i = math.max(1, math.min(#T.STEPS, i + dir))
	T.SetScale(spec, stat, T.STEPS[i])
end

function T.Reset(spec)
	if ns.char and ns.char.scale then ns.char.scale[spec] = nil end
	ns.Changed()
end

function T.Changed(spec)
	local s = Char().scale and Char().scale[spec]
	return s and next(s) ~= nil
end

-- caps on: the game's numbers adjust hit and defense
function T.CapsOn() return not ns.db or ns.db.caps ~= false end

-- what the caps do right now: { hit = factor, def = factor } plus words for the window
function T.Caps(class, W, level)
	local out, notes = {}, {}
	if not W or not T.CapsOn() then return out, notes end
	local w = W.w or {}
	if (w.hit or 0) > 0 then
		local kind = T.HitKind(class, W)
		local have = T.HitNow(kind)
		local cap = T.HIT_CAP[kind]
		if have then
			if level >= U.MaxLevel() and have >= cap then
				out.hit = 0.05
				notes.hit = ("capped: you have %.1f%% %s hit (cap %d%%), more counts almost nothing"):format(have, kind, cap)
			else
				notes.hit = ("%.1f%% of %d%% %s hit"):format(have, cap, kind)
			end
		end
	end
	if (w.def or 0) >= 1 then
		local def, cap = T.DefenseNow()
		if def then
			if def >= cap then
				out.def = 0.3
				notes.def = ("crit cap reached: defense %d of %d, more counts less"):format(def, cap)
			else
				notes.def = ("defense %d of %d (bosses can't crit you at %d)"):format(def, cap, cap)
			end
		end
	end
	return out, notes
end

-- apply your scaling and the caps to a weight table (Gear.Weights calls this)
function T.Apply(w, class, W, level)
	if not W then return w end
	local s = Char().scale and Char().scale[W.key]
	if s then for k, v in pairs(s) do if w[k] then w[k] = w[k] * v end end end
	local caps = T.Caps(class, W, level or U.Level())
	for k, f in pairs(caps) do if w[k] then w[k] = w[k] * f end end
	return w
end

-- rows for the Tuning tab: every stat the spec counts, biggest first
function T.Rows(class, level)
	local W = ns.Weights.For(class, ns.Profile())
	if not W then return {}, nil end
	local final = ns.Gear.Weights(class, ns.Profile(), level)
	local _, notes = T.Caps(class, W, level)
	local rows = {}
	for k, v in pairs(W.w) do
		rows[#rows + 1] = { stat = k, label = T.LABEL[k] or k, base = v, scale = T.Scale(W.key, k),
			now = final[k] or 0, note = notes[k] }
	end
	table.sort(rows, function(a, b) if a.base ~= b.base then return a.base > b.base end return a.stat < b.stat end)
	return rows, W
end
