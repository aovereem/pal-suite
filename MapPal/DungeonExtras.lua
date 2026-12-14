-- MapPal dungeon extras, made by tools/maps/build_extras.py from CMaNGOS classic-db spawns + Questie database (GPL-3.0) ranks.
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
