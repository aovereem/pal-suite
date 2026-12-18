-- MapPal dungeon extras, made by tools/maps/build_extras.py from CMaNGOS classic-db spawns + QuestieDB ranks.
-- RARES[id] = { {name, x, y, z, level} }: rare spawns (they may not be up). CHESTS[id] = { {name, x, y, z, spots} }: places a chest can spawn.
local _, ns = ...
local DM = ns.DungeonMap
DM.RARES = DM.RARES or {}
DM.CHESTS = DM.CHESTS or {}
DM.CHESTS[36] = {
	{ "Large Battered Chest", -312.0, -477.5, 49.6, 1 },
	{ "Large Battered Chest", -300.9, -532.5, 49.4, 1 },
	{ "Large Battered Chest", -209.2, -602.7, 19.3, 1 },
	{ "Large Battered Chest", -155.3, -913.9, 10.3, 1 },
	{ "Large Battered Chest", -121.3, -810.2, 17.0, 1 },
	{ "Large Battered Chest", -77.7, -788.6, 26.1, 1 },
	{ "Large Battered Chest", -63.1, -797.0, 39.0, 1 },
}
DM.CHESTS[43] = {
	{ "Large Battered Chest", -313.3, -235.1, -62.8, 1 },
	{ "Large Battered Chest", -95.1, -311.1, -61.8, 1 },
	{ "Large Battered Chest", -79.5, -32.6, -59.1, 1 },
	{ "Large Battered Chest", -49.9, 370.6, -59.7, 1 },
	{ "Large Battered Chest", -10.5, -272.4, -66.2, 1 },
	{ "Large Battered Chest", 1.2, -44.9, -65.5, 1 },
	{ "Large Battered Chest", 29.6, 531.8, -57.0, 1 },
	{ "Large Battered Chest", 46.7, -166.3, -82.2, 1 },
}
DM.RARES[47] = {
	{ "Razorfen Spearhide", 2206.0, 1644.8, 85.9, 30 },
}
DM.CHESTS[48] = {
	{ "Pitted Iron Chest", -330.5, 212.0, -69.7, 1 },
}
DM.CHESTS[70] = {
	{ "Baelog's Chest", -356.0, 112.8, -43.2, 1 },
	{ "Large Mithril Bound Chest", -150.2, 201.8, -49.9, 1 },
	{ "Large Mithril Bound Chest", -73.5, 265.3, -47.6, 1 },
	{ "Shadowforge Cache", 21.2, 413.9, -45.0, 1 },
}
DM.CHESTS[189] = {
	{ "Doan's Strongbox", 131.8, -432.6, 18.5, 1 },
}
DM.CHESTS[209] = {
	{ "Witch Doctor's Chest", 1908.1, 1018.0, 11.5, 1 },
}
DM.CHESTS[229] = {
	{ "Doomrigger's Coffer", 67.1, -297.4, 91.4, 1 },
}
DM.CHESTS[230] = {
	{ "Chest of The Seven", 1265.8, -285.1, -78.2, 1 },
	{ "Dark Coffer", 803.9, -356.4, -47.5, 1 },
	{ "Relic Coffer", 796.3, -350.2, -48.9, 1 },
	{ "Relic Coffer", 797.0, -342.9, -48.9, 1 },
	{ "Relic Coffer", 800.5, -354.7, -48.9, 1 },
	{ "Relic Coffer", 801.5, -338.6, -48.9, 2 },
	{ "Relic Coffer", 805.9, -359.3, -48.9, 1 },
	{ "Relic Coffer", 810.2, -330.4, -48.9, 1 },
	{ "Relic Coffer", 810.2, -363.7, -48.9, 1 },
	{ "Relic Coffer", 817.2, -364.3, -48.9, 2 },
	{ "Relic Coffer", 826.0, -356.1, -48.9, 2 },
}
DM.CHESTS[289] = {
	{ "Old Treasure Chest", 167.4, 99.0, 104.7, 1 },
}
DM.CHESTS[329] = {
	{ "Malor's Strongbox", 3617.5, -3130.6, 135.7, 1 },
}
DM.CHESTS[409] = {
	{ "Cache of the Firelord", 756.9, -1180.7, -118.6, 1 },
}
DM.CHESTS[429] = {
	{ "Fengus's Chest", 380.6, 260.1, 11.4, 1 },
	{ "Knot Thimblejack's Cache", 583.6, 523.4, -25.4, 1 },
	{ "The Prince's Chest", 116.1, 638.8, -48.5, 1 },
}
DM.CHESTS[509] = {
	{ "Scarab Coffer", -9694.6, 1653.4, 22.5, 1 },
	{ "Scarab Coffer", -9541.1, 1585.0, 26.6, 1 },
	{ "Scarab Coffer", -9519.0, 2003.0, 109.0, 1 },
	{ "Scarab Coffer", -9344.3, 1191.3, 22.0, 1 },
	{ "Scarab Coffer", -9121.0, 2180.5, 24.9, 1 },
	{ "Scarab Coffer", -9090.7, 1501.0, 24.4, 1 },
	{ "Scarab Coffer", -9007.0, 1988.6, 32.2, 1 },
	{ "Scarab Coffer", -8938.4, 1860.1, 3.2, 1 },
	{ "Scarab Coffer", -8772.1, 2003.6, 21.9, 1 },
	{ "Scarab Coffer", -8713.4, 1543.3, 32.2, 1 },
}
DM.CHESTS[531] = {
	{ "Large Scarab Coffer", -9242.9, 1567.7, -77.4, 1 },
	{ "Large Scarab Coffer", -9203.9, 1961.3, -50.2, 1 },
	{ "Large Scarab Coffer", -9201.1, 1486.5, -95.2, 1 },
	{ "Large Scarab Coffer", -9161.6, 1579.3, -79.9, 1 },
	{ "Large Scarab Coffer", -9106.1, 1502.9, -100.0, 1 },
	{ "Large Scarab Coffer", -8928.1, 1823.6, -18.9, 1 },
	{ "Large Scarab Coffer", -8882.0, 1347.2, -92.6, 1 },
	{ "Large Scarab Coffer", -8674.7, 1594.6, -86.1, 1 },
	{ "Large Scarab Coffer", -8583.6, 1287.9, -68.9, 1 },
	{ "Large Scarab Coffer", -8561.1, 1989.5, -3.1, 1 },
	{ "Large Scarab Coffer", -8134.1, 1125.4, -86.3, 1 },
}
DM.CHESTS[533] = {
	{ "Four Horsemen Chest", 2516.6, -2946.8, 245.6, 1 },
}

-- Forever's own dungeons: boss spots { x, y [, page], z = ground height, note = tooltip line }. From ForeverDungeonJournal's
-- measured map calibration (Systems/DungeonPosition.lua, world -> its map), inverted to world yards; positions only, none of its files.
-- Approximate: its pins are hand-placed on its own maps.
DM.BOSSGUESS = {
	[3039] = { -- Krol'dok Stronghold
		["Slavecrusher Grox"] = { -7551.2, -3811.0 },
		["Twilight Commander Zarmok"] = { -7503.2, -4083.8 },
		["Handler Ashka / War Handler Ashka"] = { -7259.7, -4465.6 },
		["Nar'gurk"] = { -7312.7, -4020.2 },
		["Bossman Toof"] = { -7145.1, -4457.6 },
		["Overseer Mugg / Overlord Mugg"] = { -6870.2, -4579.2 },
		["Kroog"] = { -7090.1, -4258.0 },
	},
	[3001] = { -- The Shaper's Terrace
		["Titanosaur"] = { -5663.4, -777.7 },
		["Cinder"] = { -5868.3, -848.3 },
		["Vitrix"] = { -5568.7, -1322.5 },
		["Tor'Rel"] = { -5647.6, -1494.8 },
		["Direhorn Matriarch"] = { -5843.9, -1750.9 },
		["Thunderhoof"] = { -5965.4, -1473.3 },
		["Bolt"] = { -5934.8, -1215.2 },
		["Venomridge"] = { -5864.1, -1147.7 },
		["Snowtalon"] = { -5423.1, -808.1 },
		["Nanaya"] = { -5832.8, -1608.1 },
	},
	[2970] = { -- The Drowned City
		["Zul'Alai"] = { -13361.3, 2460.7 },
		["Primeval Elemental"] = { -13484.2, 2604.3 },
		["Umbra"] = { -13663.1, 2728.5 },
		["\"Pyromancer\" Braxton"] = { -13121.9, 2816.0 },
		["Var'Taka"] = { -13498.6, 2782.8 },
		["Captain Dreadrise"] = { -13093.1, 2727.7 },
		["Deathless Guardians / Deathless Marrow"] = { -13319.1, 3073.9 },
		["Min'loth the Serpent"] = { -13322.4, 3342.2 },
		["Gill"] = { -13291.8, 2903.0 },
	},
	[2974] = { -- Blackmaw Hold
		["Impaan the Imprisoner"] = { 3378.6, 3558.7 },
		["Moontouched Wanderer"] = { 3301.8, 3313.0 },
		["Bonesnout the Unbroken"] = { 3360.0, 3336.1 },
		["Withermaw"] = { 3735.2, 3384.2, note = "Approximate spot, in the caves below" },
		["Tunnelweb Matriarch"] = { 3737.9, 3416.5, note = "Approximate spot, in the caves below" },
		["Unbound Spirit"] = { 3267.3, 2896.7, note = "Approximate spot, in the caves below" },
		["Elder Shaman Bloodmane"] = { 3663.5, 2870.4, note = "Approximate spot, in the caves below" },
		["Blackmaw Behemoth"] = { 3471.8, 2940.8, note = "Approximate spot, in the caves below" },
		["Gortek the Apprentice"] = { 3480.1, 3024.7, note = "Approximate spot, in the caves below" },
		["Varrox Bleakhoof"] = { 3482.6, 2999.5, note = "Approximate spot, in the caves below" },
	},
	[2998] = { -- Excavation Site: Wetlands
		["Saltspine"] = { -3790.5, -2090.7 },
		["Shadetooth"] = { -3877.6, -1853.3 },
		["Relic Guardian"] = { -4004.4, -1877.5 },
		["Highland Horror"] = { -3819.6, -1648.9 },
	},
	[3065] = { -- Hall of Thanes
		["Faldrim Anvilmar"] = { 60.6, 1.9, z = 501.5 },
		["Infurnus / Magmatus"] = { 169.3, -197.6, z = 486 },
		["Plunder"] = { 148.0, 1.1, z = 500 },
		["Durgen Dirgehammer"] = { 345.5, 2.4, z = 500.5 },
	},
	[2999] = { -- Ruins of Lordaeron
		["Witherfang"] = { 1694.5, 58.7, z = 62 },
		["The Baron"] = { 1508.0, 149.2, z = 61.5 },
		["Viktor the Vile"] = { 1498.3, 391.8, z = 62.2 },
		["The Abandoned"] = { 1591.3, 348.5, z = 61.5 },
		["Bjork"] = { 1793.2, 423.3, z = 62 },
		["Rath'mael"] = { 1527.2, 306.9, z = 61.5 },
		["Lordaeron Captain"] = { 1739.9, 266.1, z = 60.5 },
	},
	[2959] = { -- City of Dalaran
		["Atrexis the Grave Knight"] = { 241.0, 296.8, note = "Approximate spot, in the sewers below" },
		["Lyn the Ignored"] = { 215.3, 183.9, note = "Approximate spot, in the sewers below" },
		["Mana Devourer"] = { 96.8, 356.6 },
		["Fel Ancient"] = { 242.0, 313.4 },
		["Unstable Sentinel"] = { 361.1, 256.2 },
		["Arcanic Enigma"] = { 327.0, 184.7 },
		["Arcane Anomaly"] = { 70.2, 228.6 },
		["Shade of the Archmage"] = { 429.7, 384.1 },
	},
	[2994] = { -- Alcaz Island Prison
		["Overseer Wrex"] = { -8892.1, 2883.7, 2, z = 13 },
		["The Questioner"] = { -8764.3, 2849.6, 2, z = 13 },
		["Tidemistress Ca'zass"] = { -8800.7, 2965.6, 1, z = 17.2 },
		["Katerina the Cleaner"] = { -8808.0, 2966.0, 2, z = 5.8 },
		["Blazeroar"] = { -8895.5, 2964.7, 2, z = 5.8 },
	},
}

