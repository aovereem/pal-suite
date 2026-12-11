-- Spell and stat data. Spell names are looked up from the IDs at login so the
-- addon works in any client language.
local _, ns = ...
local C = ns.C

---------------------------------------------------------------------------
-- Crowd control
---------------------------------------------------------------------------
-- ranks: spell ID -> duration in seconds (the classic values; when the game
-- shows the real debuff, its duration is learned and used instead).
-- warn: seconds left at which you get an "ending" alert (0 = none).
-- pet: cast by your demon, not by you. aoe: no single target.
ns.CC = {
	{ key = "fear", ranks = { [5782] = 10, [6213] = 15, [6215] = 20 }, warn = 2,
	  color = { 0.75, 0.35, 1 }, breaks = "damage breaks it" },
	{ key = "banish", ranks = { [710] = 20, [18647] = 30 }, warn = 3,
	  color = { 0.3, 1, 0.45 } },
	{ key = "seduce", ranks = { [6358] = 15 }, warn = 2, pet = true,
	  color = { 1, 0.45, 0.75 }, breaks = "damage breaks it" },
	{ key = "enslave", ranks = { [1098] = 300, [11725] = 300, [11726] = 300 }, warn = 20,
	  color = { 1, 0.3, 0.2 } },
	{ key = "coil", ranks = { [6789] = 3, [17925] = 3, [17926] = 3 }, warn = 0,
	  color = { 1, 0.6, 0.2 } },
	{ key = "howl", ranks = { [5484] = 10, [17928] = 15 }, warn = 2, aoe = true,
	  color = { 0.75, 0.35, 1 } },
}

-- Fallback English names, used only if the game can't name the spell.
local FALLBACK = {
	fear = "Fear", banish = "Banish", seduce = "Seduction", enslave = "Enslave Demon",
	coil = "Death Coil", howl = "Howl of Terror",
}

ns.CC_BY_KEY, ns.CC_BY_ID, ns.CC_BY_NAME = {}, {}, {}

function ns:ResolveNames()
	for _, cc in ipairs(ns.CC) do
		local firstId
		for id in pairs(cc.ranks) do
			if not firstId or id < firstId then firstId = id end
			ns.CC_BY_ID[id] = cc
		end
		cc.firstId = firstId
		cc.name = C.SpellName(firstId) or FALLBACK[cc.key]
		cc.icon = C.SpellIcon(firstId)
		cc.maxDuration = 0
		for _, d in pairs(cc.ranks) do cc.maxDuration = math.max(cc.maxDuration, d) end
		ns.CC_BY_KEY[cc.key] = cc
		ns.CC_BY_NAME[cc.name] = cc
	end
end

---------------------------------------------------------------------------
-- Stat weights
---------------------------------------------------------------------------
-- Value of each stat relative to 1 spell power (= 1.0). Percent stats (crit,
-- hit, haste) are per 1%; rating items are converted to percent first.
--
-- Tuned for WoW Forever, where: DoTs can crit (crit is worth more to
-- Affliction than in old Classic), haste is a new stat that speeds casts and
-- the GCD but not DoT ticks, Life Tap scales with Spirit (so Spirit is mana),
-- demons scale with your gear (Stamina and spell power help Demonology more),
-- and crit/hit apply to all attack types. These are starting points: change
-- any of them in game with /wlp weight <stat> <value>.
ns.STATS = {
	{ key = "sp",     label = "Spell power" },
	{ key = "shadow", label = "Shadow damage" },
	{ key = "fire",   label = "Fire damage" },
	{ key = "crit",   label = "Crit %" },
	{ key = "hit",    label = "Hit %" },
	{ key = "haste",  label = "Haste %" },
	{ key = "int",    label = "Intellect" },
	{ key = "stam",   label = "Stamina" },
	{ key = "spirit", label = "Spirit" },
	{ key = "mp5",    label = "Mana per 5" },
	{ key = "pen",    label = "Spell penetration" },
	{ key = "wand",   label = "Wand DPS" },
}

ns.PROFILES = {
	affliction = {
		label = "Affliction",
		w = { sp = 1, shadow = 1, fire = 0.05, crit = 10, hit = 12, haste = 6,
		      int = 0.35, stam = 0.1, spirit = 0.2, mp5 = 0.6, pen = 0.3, wand = 0.3 },
	},
	demonology = {
		label = "Demonology",
		w = { sp = 1, shadow = 0.85, fire = 0.5, crit = 8, hit = 13, haste = 8,
		      int = 0.35, stam = 0.3, spirit = 0.2, mp5 = 0.6, pen = 0.3, wand = 0.3 },
	},
	destruction = {
		label = "Destruction",
		w = { sp = 1, shadow = 0.15, fire = 1, crit = 11, hit = 12, haste = 9,
		      int = 0.4, stam = 0.1, spirit = 0.15, mp5 = 0.6, pen = 0.3, wand = 0.3 },
	},
	leveling = {
		label = "Leveling",
		w = { sp = 1, shadow = 1, fire = 0.3, crit = 6, hit = 5, haste = 5,
		      int = 0.4, stam = 0.6, spirit = 0.5, mp5 = 0.8, pen = 0.1, wand = 2 },
	},
	pvp = {
		label = "PvP",
		w = { sp = 1, shadow = 0.9, fire = 0.5, crit = 8, hit = 8, haste = 8,
		      int = 0.3, stam = 0.9, spirit = 0.1, mp5 = 0.4, pen = 0.8, wand = 0.1 },
	},
}

-- Below max level, on top of your spec's weights (unless you set them
-- yourself): you wand a lot between DoTs, mobs are at your level so hit
-- matters less, and Stamina/Spirit keep you Life Tapping and Drain Tanking
-- instead of drinking. /wlp leveling turns this off.
ns.LEVELING_ADJUST = { wand = 1.2, stam = 0.5, spirit = 0.4, mp5 = 0.8, hit = 6, pen = 0.1 }

ns.PROFILE_ALIASES = {
	aff = "affliction", affliction = "affliction",
	demo = "demonology", demonology = "demonology",
	destro = "destruction", destruction = "destruction",
	level = "leveling", leveling = "leveling", lvl = "leveling",
	pvp = "pvp", auto = "auto",
}

-- Game item stat keys (C_Item.GetItemStats, the same in every language) ->
-- our stat. Matched exactly first, then by the patterns below.
ns.ITEM_STAT = {
	ITEM_MOD_INTELLECT_SHORT = "int",
	ITEM_MOD_STAMINA_SHORT = "stam",
	ITEM_MOD_SPIRIT_SHORT = "spirit",
	ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sp",
	ITEM_MOD_SPELL_DAMAGE_DONE = "sp",
	ITEM_MOD_SPELL_POWER_SHORT = "sp",
	ITEM_MOD_SPELL_POWER = "sp",
	ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "shadow",
	ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "fire",
	ITEM_MOD_CRIT_SPELL_RATING = "crit",
	ITEM_MOD_CRIT_SPELL_RATING_SHORT = "crit",
	ITEM_MOD_CRIT_RATING = "crit",
	ITEM_MOD_CRIT_RATING_SHORT = "crit",
	ITEM_MOD_HIT_SPELL_RATING = "hit",
	ITEM_MOD_HIT_SPELL_RATING_SHORT = "hit",
	ITEM_MOD_HIT_RATING = "hit",
	ITEM_MOD_HIT_RATING_SHORT = "hit",
	ITEM_MOD_HASTE_SPELL_RATING = "haste",
	ITEM_MOD_HASTE_SPELL_RATING_SHORT = "haste",
	ITEM_MOD_HASTE_RATING = "haste",
	ITEM_MOD_HASTE_RATING_SHORT = "haste",
	ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
	ITEM_MOD_MANA_REGENERATION = "mp5",
	ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
	ITEM_MOD_SPELL_PENETRATION_SHORT = "pen",
	ITEM_MOD_SPELL_PENETRATION = "pen",
	ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "wand", -- only counted on wands
}

-- Rating -> percent, for items that give rating instead of a flat percent.
-- Used only until the game tells us your own conversion (GetCombatRatingBonus).
ns.RATING_PER_PCT = { crit = 14, hit = 10, haste = 10 }
-- A rating stat at or below this is a classic "+1%" effect, not a rating.
ns.PERCENT_MAX = 6

-- Combat rating indices (CR_* globals when the client has them).
ns.CR = {
	crit = CR_CRIT_SPELL or 11,
	hit = CR_HIT_SPELL or 8,
	haste = CR_HASTE_SPELL or 20,
}
