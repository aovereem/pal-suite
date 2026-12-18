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
