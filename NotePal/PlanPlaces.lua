-- Dungeons the Tonight tab can suggest, copied from GroupPal's data (built 2026-12-15) so NotePal's Tonight tab works alone.
-- Dungeon list and levels: WoW Forever's game tables (LFGDungeons, ContentTuning). Entrances: QuestieDB (GPL-3.0), Forever coordinates.
local _, ns = ...
local P = {}
ns.PlanPlaces = P
-- { name, level the game tunes it for, instance map id, faction (-1 both, 0 Horde, 1 Alliance), other names... }
P.dungeons = {
{"Ragefire Chasm",13,389,0},
{"The Hall of Thanes",13,3065,-1,"Hall of Thanes"},
{"Ruins of Lordaeron",15,2999,-1},
{"The Deadmines",16,36,-1,"Deadmines"},
{"Wailing Caverns",17,43,-1},
{"Shadowfang Keep",18,33,-1},
{"Blackfathom Deeps",22,48,-1},
{"The Stockade",23,34,1,"Stormwind Stockade","Stormwind Stockades"},
{"Razorfen Kraul",24,47,-1},
{"Gnomeregan",25,90,-1},
{"Excavation Site: Wetlands",26,2998,-1},
{"City of Dalaran",28,2959,-1},
{"Scarlet Monastery",30,189,-1},
{"Razorfen Downs",34,129,-1},
{"The Drowned City",35,2970,-1},
{"Uldaman",35,70,-1},
{"Krol'dok Stronghold",40,3039,-1},
{"Maraudon",42,349,-1},
{"Zul'Farrak",42,209,-1,"Zul'Farak"},
{"The Temple of Atal'Hakkar",45,109,-1,"Sunken Temple"},
{"Alcaz Prison",48,2994,-1},
{"Blackrock Depths",48,230,-1},
{"Blackrock Spire",53,229,-1,"Lower Blackrock Spire","Upper Blackrock Spire"},
{"Dire Maul",54,429,-1,"Dire Maul - East","Dire Maul - West","Dire Maul - North"},
{"Blackmaw Hold",55,2974,-1},
{"Stratholme",55,329,-1},
{"Scholomance",57,289,-1},
{"The Shaper's Terrace",60,3001,-1},
}
-- first entrance of each: { name, uiMapID, x, y (map percent) }
P.entrances = {
{"Alcaz Prison",1445,75.27,14.09},
{"Blackfathom Deeps",1440,14.50,14.20},
{"Blackmaw Hold",1447,38.58,33.22},
{"Blackrock Depths",1427,34.80,85.30},
{"Blackrock Spire",1427,34.80,85.30},
{"City of Dalaran",1416,8.46,59.21},
{"Dire Maul",1444,59.20,45.10},
{"Excavation Site: Wetlands",1437,47.79,56.16},
{"Gnomeregan",1426,24.30,39.80},
{"Krol'dok Stronghold",2548,37.45,37.30},
{"Maraudon",1443,29.10,62.50},
{"Ragefire Chasm",1454,52.60,49.00},
{"Razorfen Downs",1413,49.00,93.90},
{"Razorfen Kraul",1413,42.90,90.20},
{"Ruins of Lordaeron",1458,72.41,11.37},
{"Scarlet Monastery",1420,82.60,33.80},
{"Scholomance",1422,69.70,73.20},
{"Shadowfang Keep",1421,44.80,67.80},
{"Stratholme",1423,26.52,10.36},
{"The Deadmines",1436,42.50,71.70},
{"The Drowned City",1434,21.24,27.81},
{"The Hall of Thanes",1455,27.63,47.83},
{"The Shaper's Terrace",1449,48.00,6.03},
{"The Stockade",1453,52.41,70.01},
{"The Temple of Atal'Hakkar",1435,69.90,53.50},
{"Uldaman",1418,44.60,12.10},
{"Wailing Caverns",1413,46.00,36.50},
{"Zul'Farrak",1446,38.70,20.10},
}
-- raids (gear only, weekly lockouts)
P.raids = { "Molten Core", "Onyxia's Lair", "Blackwing Lair", "Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj", "Naxxramas" }
