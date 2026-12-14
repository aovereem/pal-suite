-- Item sets a warlock can wear, from wowhead.com/forever item-set pages
-- (Dec 13 2026). Bonuses are turned into stats the weights understand:
--   sp spell power, crit/hit/haste in PERCENT, int, stam, spirit, mp5, pen,
--   dmg = % more damage overall (scored as spell power: about 9 spell power
--   per 1% at level 60).
-- est = an effect, not a plain stat: the number is a rough guess of what it
-- is worth (e.g. "+12% Corruption damage" ~ 3% of an affliction warlock's
-- damage), so the tooltip says "estimated". 0-value bonuses (resistances,
-- armor, threat, procs that only heal) are listed but not scored.
-- level: the set is only obtainable at that level, whatever the pieces say
-- (Deathmist comes from a level 60 quest line); match: any listed item whose
-- name matches gets that level too (Forever has more Deathmist IDs).
-- tag: like BisData (D dungeon/crafted/world, P PvP, R raid, E endgame);
-- a piece that is also in BisData uses its own tag there.
-- Left out: priest/mage-only sets (Devout, Virtuous, Magister, Sorcerer),
-- Alliance PvP sets, Twilight Trappings (no stat bonus).
local _, ns = ...
ns.BIS_SETS = {
	{ id = 1954, name = "Heretic Raiment", tag = "E", pieces = { 240141, 240143, 240144, 240142, 240139, 240145, 240140, 240138 }, bonus = {
		{ n = 2, s = { dmg = 1.5 }, est = true, text = "Shadow and Fire non-periodic crits burn for 25% more over 4 sec" },
		{ n = 4, s = { dmg = 12 }, est = true, text = "Shadow Bolt, Haunt, Chaos Bolt, Shadow Cleave and Soul Fire deal 30% more to targets with your Corruption" },
		{ n = 6, s = { haste = 8 }, est = true, text = "Periodic crits grant 20% spell haste for 15 sec" },
	} },
	{ id = 1953, name = "Heretic Stitchings", tag = "E", pieces = { 240148, 240150, 240151, 240149, 240153, 240152, 240147, 240146 }, bonus = {
		{ n = 2, s = {}, text = "Shadow Cleave spreads Corruption (12 sec) to everything it hits" },
		{ n = 4, s = {}, text = "Heal for 10% of Corruption damage (100% with Drain Life up)" },
		{ n = 6, s = { dmg = 10 }, est = true, text = "Infernal Armor also adds 20% magical damage and lasts 10 sec longer (counted at half: you have to run Infernal Armor)" },
	} },
	{ id = 529, name = "Plagueheart Raiment", tag = "R", pieces = { 22510, 22511, 22506, 22509, 22505, 22504, 22508, 22507, 23063 }, bonus = {
		{ n = 2, s = {}, text = "Shadow Bolts can heal you for 270" },
		{ n = 4, s = { dmg = 3 }, est = true, text = "Corruption deals 12% more damage" },
		{ n = 6, s = {}, text = "Less threat from crits and DoTs" },
		{ n = 8, s = { mp5 = 3 }, est = true, text = "Life Tap costs 12% less health" },
	} },
	{ id = 499, name = "Doomcaller's Attire", tag = "R", pieces = { 21337, 21338, 21335, 21334, 21336 }, bonus = {
		{ n = 3, s = { dmg = 0.5 }, est = true, text = "Immolate deals 5% more damage" },
		{ n = 5, s = { mp5 = 5 }, est = true, text = "Shadow Bolt costs 15% less mana" },
	} },
	{ id = 481, name = "Demoniac's Threads", tag = "R", pieces = { 19605, 19957, 19848, 19849, 20033 }, bonus = {
		{ n = 2, s = { sp = 12 }, text = "+12 spell power" },
		{ n = 3, s = { dmg = 0.5 }, est = true, text = "Corruption deals 2% more damage" },
		{ n = 5, s = {}, text = "Death Coil cooldown 15% shorter" },
	} },
	{ id = 500, name = "Implements of Unspoken Names", tag = "R", pieces = { 21416, 21417, 21418 }, bonus = {
		{ n = 3, s = { sp = 3 }, est = true, text = "Your demon deals 5% more damage" },
	} },
	{ id = 536, name = "Regalia of Undead Cleansing", tag = "R", pieces = { 23091, 23084, 23085 }, bonus = {
		{ n = 3, s = { dmg = 0.5 }, est = true, text = "2% more damage to undead (counted as a quarter of fights)" },
	} },
	{ id = 421, name = "Bloodvine Garb", tag = "D", pieces = { 19682, 19683, 19684 }, bonus = {
		{ n = 3, s = { crit = 2 }, text = "+2% spell crit" },
	} },
	{ id = 520, name = "Ironweave Battlesuit", tag = "D", pieces = { 22306, 22311, 22313, 22302, 22304, 22305, 22303, 22301 }, bonus = {
		{ n = 2, s = {}, text = "+200 armor" },
		{ n = 3, s = { pen = 5 }, text = "+5 spell penetration" },
		{ n = 4, s = {}, text = "Silence and interrupts 10% less likely to hit you" },
		{ n = 5, s = { sp = 23 }, text = "+23 spell power" },
		{ n = 6, s = {}, text = "15% less damage while stunned" },
	} },
	{ id = 518, name = "Deathmist Raiment", tag = "D", level = 60, match = "^Deathmist ", pieces = { 22070, 22071, 22072, 22073, 22074, 22075, 22076, 22077 }, bonus = {
		{ n = 2, s = {}, text = "+8 all resistances" },
		{ n = 4, s = {}, text = "Chance to fear attackers" },
		{ n = 6, s = { sp = 23 }, text = "+23 spell power" },
		{ n = 8, s = {}, text = "+200 armor" },
	} },
	{ id = 1681, name = "Deathmist Raiment", tag = "D", level = 60, pieces = { 226927, 226928, 226926, 226925, 226924, 226923, 226922, 226921 }, bonus = {
		{ n = 2, s = {}, text = "+8 all resistances" },
		{ n = 3, s = { mp5 = 8 }, text = "+8 mana every 5 sec" },
		{ n = 4, s = {}, text = "Spellcasts can heal you for 270" },
		{ n = 5, s = {}, text = "Chance to fear attackers" },
		{ n = 6, s = { sp = 23 }, text = "+23 spell power" },
	} },
	{ id = 183, name = "Dreadmist Raiment", tag = "D", pieces = { 16702, 16703, 16699, 16701, 16700, 16704, 16698, 16705 }, bonus = {
		{ n = 2, s = {}, text = "+8 all resistances" },
		{ n = 3, s = { sp = 18 }, text = "+18 spell power" },
		{ n = 4, s = {}, text = "Chance to fear attackers" },
		{ n = 5, s = {}, text = "Spellcasts can heal you for 270" },
		{ n = 6, s = { mp5 = 8 }, text = "+8 mana every 5 sec" },
	} },
	{ id = 122, name = "Necropile Raiment", tag = "D", pieces = { 14631, 14629, 14632, 14633, 14626 }, bonus = {
		{ n = 2, s = { hit = 0.5 }, text = "+0.5% spell hit" },
		{ n = 3, s = { sp = 3 }, est = true, text = "Spells can steal 28 life" },
		{ n = 4, s = {}, text = "+5 all resistances" },
		{ n = 5, s = { sp = 23 }, text = "+23 spell power" },
	} },
	{ id = 81, name = "The Postmaster", tag = "D", pieces = { 13390, 13388, 13391, 13392, 13389 }, bonus = {
		{ n = 2, s = {}, text = "8% run speed" },
		{ n = 3, s = { sp = 23 }, text = "+23 spell power" },
		{ n = 4, s = {}, text = "Reflects a spell when low on health" },
		{ n = 5, s = { hit = 1 }, text = "+1% spell hit" },
	} },
	{ id = 2100, name = "Demonheart Raiment", tag = "D", pieces = { 280887, 280882, 280883, 280888, 280886, 280889 }, bonus = {
		{ n = 2, s = { hit = 1 }, text = "+1% spell hit" },
		{ n = 3, s = {}, text = "Banish casts 1.5 sec faster" },
		{ n = 4, s = { sp = 14 }, text = "+14 spell power (+21 more against demons)" },
		{ n = 5, s = { mp5 = 4 }, est = true, text = "Life Tap gives 20% more mana" },
	} },
	{ id = 1972, name = "Stormcloth Regalia", tag = "D", pieces = { 10010, 10011, 10020, 10032, 10038, 10039 }, bonus = {
		{ n = 3, s = { spirit = 10 }, text = "+10 spirit" },
		{ n = 6, s = { sp = 8 }, text = "+8 spell damage" },
	} },
	{ id = 2134, name = "Violet Sorcerer's Vestments", tag = "D", pieces = { 273051, 286988, 286987, 286989, 273044 }, bonus = {
		{ n = 2, s = {}, text = "+5 arcane resistance" },
		{ n = 3, s = { spirit = 10 }, text = "+10 spirit" },
		{ n = 4, s = { mp5 = 3 }, est = true, text = "Chance to keep 15% mana regen while casting" },
		{ n = 5, s = { sp = 5 }, est = true, text = "Chance to summon an arcane elemental" },
	} },
	{ id = 2133, name = "Rotmender's Raiment", tag = "D", pieces = { 286978, 286980, 271207, 271214, 286979 }, bonus = {
		{ n = 2, s = {}, text = "+5 shadow resistance" },
		{ n = 3, s = { int = 10 }, text = "+10 intellect" },
		{ n = 4, s = { mp5 = 1 }, est = true, text = "200 mana when below 15% (5 min cooldown)" },
		{ n = 5, s = {}, text = "Healing spells can heal more" },
	} },
	{ id = 2139, name = "Felheart Raiment", tag = "D", pieces = { 288831, 288832, 288833, 288834, 288835, 288836, 288837, 288838 }, bonus = {
		{ n = 3, s = {}, text = "Drain Life and Drain Mana gain 15% more" },
		{ n = 5, s = {}, text = "Your demon gains stamina and resistances" },
		{ n = 8, s = { mp5 = 5 }, est = true, text = "Shadow spells cost 15% less mana" },
	} },
	{ id = 391, name = "Warlord's Threads", tag = "P", pieces = { 272560, 272556, 272554, 272561, 272558, 272559 }, bonus = {
		{ n = 2, s = { stam = 20 }, text = "+20 stamina" },
		{ n = 3, s = { sp = 4 }, est = true, text = "Immolate casts 0.2 sec faster" },
		{ n = 6, s = { sp = 23 }, text = "+23 spell power" },
	} },
	{ id = 1734, name = "Warlord's Threads", tag = "P", pieces = { 231591, 231592, 231590, 231588, 231589, 231593 }, bonus = {
		{ n = 2, s = { stam = 20 }, text = "+20 stamina" },
		{ n = 3, s = { sp = 4 }, est = true, text = "Immolate casts 0.2 sec faster" },
		{ n = 6, s = { sp = 23 }, text = "+23 spell power" },
	} },
	{ id = 345, name = "Champion's Threads", tag = "P", pieces = { 272643, 272549, 272630, 272552 }, bonus = {
		{ n = 2, s = { sp = 23 }, text = "+23 spell power" },
		{ n = 4, s = { sp = 4 }, est = true, text = "Immolate casts 0.2 sec faster" },
		{ n = 6, s = { stam = 20 }, text = "+20 stamina" },
	} },
	{ id = 1760, name = "Champion's Threads", tag = "P", pieces = { 227099, 227098, 227090, 227092, 227097, 227094 }, bonus = {
		{ n = 2, s = { sp = 23 }, text = "+23 spell power" },
		{ n = 4, s = { sp = 4 }, est = true, text = "Immolate casts 0.2 sec faster" },
		{ n = 6, s = { stam = 20 }, text = "+20 stamina" },
	} },
	{ id = 541, name = "Champion's Dreadgear", tag = "P", pieces = { 22865, 22855, 23255, 23256, 22881, 22884 }, bonus = {
		{ n = 2, s = { sp = 23 }, text = "+23 spell power" },
		{ n = 4, s = { sp = 4 }, est = true, text = "Immolate casts 0.2 sec faster" },
		{ n = 6, s = { stam = 20 }, text = "+20 stamina" },
	} },
	{ id = 1633, name = "Blood Guard's Dreadweave", tag = "P", pieces = { 220907, 220905, 220909, 220908, 220906, 220904 }, bonus = {
		{ n = 3, s = { stam = 15 }, text = "+15 stamina" },
		{ n = 6, s = { sp = 18 }, text = "+18 spell power" },
	} },
	{ id = 485, name = "The Defiler's Intent", tag = "P", pieces = { 20176, 20159, 20163 }, bonus = {
		{ n = 2, s = { stam = 5 }, text = "+5 stamina" },
		{ n = 3, s = { crit = 1 }, text = "+1% spell crit" },
	} },
}
