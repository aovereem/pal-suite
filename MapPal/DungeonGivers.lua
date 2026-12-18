-- MapPal dungeon quest givers/turn-ins + boss portraits (generated 2026-12-15 by tools/maps/build_dgivers.py).
-- Sources: QuestieDB Forever quests (Questie, GPL-3.0); spots and display ids: CMaNGOS classic-db (GPL-3.0).
-- QUESTNPCS[instanceID] = { {name, x, y, z, give={questID...}, take={questID...}} }
-- QINFO[questID] = {name, minLevel, {all of these done}, {any of these done}}
-- BOSSDISPLAY[instanceID][boss name] = creature display id (portrait)
local _, ns = ...
local DM = ns.DungeonMap
DM.QUESTNPCS, DM.QINFO, DM.BOSSDISPLAY = {}, {}, {}
DM.QUESTNPCS[33] = {
	{ "Deathstalker Vincent", -218.0, 2150.8, 81.1, give={}, take={1098} },
}
DM.QUESTNPCS[47] = {
	{ "Willix the Importer", 2194.4, 1791.7, 65.6, give={1144}, take={1144} },
}
DM.QUESTNPCS[48] = {
	{ "Argent Guard Thaelrid", -531.6, 319.0, -50.0, give={6561}, take={1198} },
}
DM.QUESTNPCS[70] = {
	{ "Remains of a Paladin", -176.0, 169.2, -47.3, give={2318}, take={2284} },
	{ "The Discs of Norgannon", 161.8, 298.3, -51.4, give={2278,2280}, take={2278} },
}
DM.QUESTNPCS[90] = {
	{ "Kernobee", -618.8, 153.2, -199.7, give={2904}, take={} },
	{ "The Sparklematic 5200", -519.3, 163.1, -193.7, give={2949,2951,2952,2953}, take={2945,2951,2952,2953} },
	{ "The Sparklematic 5200", -550.0, 206.1, -193.7, give={4601,4603,4605}, take={4601,4603,4605} },
	{ "The Sparklematic 5200", -496.9, 185.1, -193.7, give={4602,4604,4606}, take={4602,4604,4606} },
}
DM.QUESTNPCS[109] = {
	{ "Essence Font", -634.4, -51.9, -90.8, give={}, take={3373} },
	{ "Altar of Hakkar", -420.8, 94.7, -174.2, give={}, take={3446} },
	{ "Idol of Hakkar", -476.3, 94.4, -189.7, give={}, take={3447} },
}
DM.QUESTNPCS[129] = {
	{ "Belnistrasz", 2610.7, 730.6, 54.7, give={3523,3525}, take={3523} },
	{ "Belnistrasz's Brazier", 2577.2, 947.1, 53.2, give={}, take={3525} },
}
DM.QUESTNPCS[189] = {
	{ "Vorrel Sengutz", 1786.2, 1119.5, 8.8, give={1051}, take={} },
}
DM.QUESTNPCS[229] = {
	{ "Bijou", -11.3, -551.1, 16.2, give={4982,4983}, take={4981,4982} },
	{ "Scarshield Infiltrator", 56.8, -400.3, 64.3, give={4742,4743}, take={4742,4743} },
	{ "Awbee", 70.5, -420.4, 110.8, give={5160}, take={} },
	{ "Warosh", 44.5, -372.6, 48.8, give={4867}, take={4867} },
	{ "Human Remains", -19.1, -362.0, -31.5, give={5103}, take={} },
	{ "Drakkisath's Brand", 41.7, -286.2, 111.0, give={}, take={7761} },
}
DM.QUESTNPCS[230] = {
	{ "Princess Moira Bronzebeard", 1384.6, -831.5, -87.6, give={4004}, take={4003} },
	{ "Commander Gor'shak", 372.2, -178.3, -70.0, give={3982,4001}, take={3981,3982} },
	{ "Mistress Nagmara", 874.4, -187.6, -43.6, give={4201}, take={4201} },
	{ "Private Rocknot", 891.2, -197.9, -43.6, give={4295}, take={4295} },
	{ "Lokhtos Darkbargainer", 912.5, -185.9, -43.6, give={6642,6643,6644,6645,6646}, take={6642,6643,6644,6645,6646,7604} },
	{ "Monument of Franclorn Forgewright", 525.1, -238.9, -41.0, give={}, take={3802} },
	{ "Spectral Chalice", 1224.6, -244.5, -85.1, give={4083}, take={4083} },
}
DM.QUESTNPCS[309] = {
	{ "Zanza the Restless", -12013.0, -1805.9, 81.1, give={8184,8186,8187,8188,8189,8190,8191,8192,9208,9209,9210}, take={8184,8186,8187,8188,8189,8190,8191,8192,9208,9209,9210} },
	{ "Battered Tackle Box", -11698.1, -1771.5, 12.6, give={8227}, take={} },
}
DM.QUESTNPCS[329] = {
	{ "Aurius", 3680.5, -3643.8, 140.0, give={5122,5125}, take={5122,5125} },
	{ "Menethil's Gift", 4032.8, -3350.6, 115.1, give={5464}, take={5463} },
}
DM.QUESTNPCS[389] = {
	{ "Maur Grimtotem", -148.1, 23.6, -38.6, give={5724}, take={5722} },
}
DM.QUESTNPCS[409] = {
	{ "Cache of the Firelord", 756.9, -1180.7, -118.6, give={7632}, take={} },
}
DM.QUESTNPCS[429] = {
	{ "Stomper Kreeg", 491.2, 97.4, -2.5, give={5528}, take={5528} },
	{ "Captain Kromcrush", 627.6, 481.7, 29.5, give={7703}, take={7703} },
	{ "Knot Thimblejack", 581.1, 523.3, -25.3, give={5518,5519,5525,7429}, take={5518,5519,5525,7429} },
	{ "Shen'dralar Ancient", 11.7, 396.1, 25.1, give={7461,7877}, take={7461} },
	{ "Lorekeeper Lydros", 164.3, 522.5, -48.4, give={7463,7483,7484,7485,7509,98685}, take={7463,7483,7484,7485,7507,7508,7509,7649,7650,7651,84555,98685} },
	{ "Lorekeeper Javon", 193.6, 514.8, -48.4, give={}, take={7504,7505,7506} },
	{ "Lorekeeper Mykos", 193.2, 473.2, -48.5, give={}, take={7501,7502,7503} },
	{ "Lorekeeper Kildrath", 135.2, 441.5, -48.5, give={}, take={7498,7499,7500} },
	{ "Falrin Treeshaper", 122.7, 444.6, -48.4, give={8949,8950,9015}, take={8948,8949,8950} },
	{ "Broken Trap", 558.8, 550.1, -25.4, give={1193}, take={1193} },
	{ "Treasure of the Shen'dralar", 129.5, 545.0, -48.5, give={}, take={7877} },
}
DM.QUESTNPCS[469] = {
	{ "Vaelastrasz the Corrupt", -7483.8, -1016.0, 408.7, give={8730}, take={} },
}
DM.QUESTNPCS[531] = {
	{ "Merithra of the Dream", -8652.1, 2020.9, 108.7, give={8790}, take={8790} },
	{ "Caelestrasz", -8660.6, 2022.3, 108.7, give={8802}, take={8801} },
	{ "Arygos", -8663.5, 2029.9, 108.7, give={8789}, take={8789} },
	{ "Andorgos", -8496.1, 1932.6, 135.7, give={8544,8561,8592,8594,8602,8623,8625,8632,8639,8641,8657,8659,8662,8664,8667,8669}, take={8544,8561,8592,8594,8602,8623,8625,8632,8639,8641,8657,8659,8662,8664,8667,8669,8784} },
	{ "Kandrostrasz", -8500.1, 1937.4, 135.8, give={8559,8560,8579,8593,8595,8596,8621,8624,8626,8631,8634,8637,8640,8658,8660,8663,8665,8668}, take={8559,8560,8579,8593,8595,8596,8621,8624,8626,8631,8634,8637,8640,8658,8660,8663,8665,8668} },
	{ "Vethsera", -8499.6, 1933.6, 135.7, give={8562,8603,8622,8633,8638,8656,8661,8666}, take={8562,8603,8622,8633,8638,8656,8661,8666} },
}
local Q = DM.QINFO
Q[1051] = { "Vorrel's Revenge", 25, {}, {} }
Q[1098] = { "Deathstalkers in Shadowfang", 18, {}, {} }
Q[1144] = { "Willix the Importer", 23, {}, {} }
Q[1193] = { "A Broken Trap", 56, {}, {} }
Q[1198] = { "In Search of Thaelrid", 18, {}, {} }
Q[2278] = { "The Platinum Discs", 40, {}, {} }
Q[2280] = { "The Platinum Discs", 40, {}, {2278} }
Q[2284] = { "Necklace Recovery, Take 2", 37, {}, {2283} }
Q[2318] = { "Translating the Journal", 37, {}, {2284} }
Q[2904] = { "A Fine Mess", 24, {}, {} }
Q[2945] = { "Grime-Encrusted Ring", 28, {}, {} }
Q[2949] = { "Return of the Ring", 28, {}, {2945} }
Q[2951] = { "The Sparklematic 5200!", 25, {}, {} }
Q[2952] = { "The Sparklematic 5200!", 25, {}, {2951,4601,4602} }
Q[2953] = { "More Sparklematic Action", 25, {}, {2952,4605,4606} }
Q[3373] = { "The Essence of Eranikus", 48, {}, {} }
Q[3446] = { "Into the Depths", 46, {}, {3444} }
Q[3447] = { "Secret of the Circle", 46, {}, {3444} }
Q[3523] = { "Scourge of the Downs", 32, {}, {} }
Q[3525] = { "Extinguishing the Idol", 32, {}, {3523} }
Q[3802] = { "Dark Iron Legacy", 48, {}, {3801} }
Q[3981] = { "Commander Gor'shak", 48, {}, {3906} }
Q[3982] = { "What Is Going On?", 48, {}, {3981} }
Q[4001] = { "What Is Going On?", 48, {}, {3982} }
Q[4003] = { "The Royal Rescue", 48, {}, {4002} }
Q[4004] = { "The Princess Saved?", 48, {}, {4003} }
Q[4083] = { "The Spectral Chalice", 40, {}, {} }
Q[4201] = { "The Love Potion", 50, {}, {} }
Q[4295] = { "Rocknot's Ale", 42, {}, {} }
Q[4601] = { "The Sparklematic 5200!", 25, {}, {} }
Q[4602] = { "The Sparklematic 5200!", 25, {}, {} }
Q[4603] = { "More Sparklematic Action", 25, {}, {2952,4605,4606} }
Q[4604] = { "More Sparklematic Action", 25, {}, {2955,4605,4606} }
Q[4605] = { "The Sparklematic 5200!", 25, {}, {2951,4601,4602} }
Q[4606] = { "The Sparklematic 5200!", 25, {}, {2951,4601,4602} }
Q[4742] = { "Seal of Ascension", 57, {}, {} }
Q[4743] = { "Seal of Ascension", 57, {}, {4742} }
Q[4867] = { "Urok Doomhowl", 55, {}, {} }
Q[4981] = { "Operative Bijou", 55, {}, {} }
Q[4982] = { "Bijou's Belongings", 55, {}, {4981} }
Q[4983] = { "Bijou's Reconnaissance Report", 55, {}, {4982} }
Q[5103] = { "Hot Fiery Death", 55, {}, {} }
Q[5122] = { "The Medallion of Faith", 55, {}, {} }
Q[5125] = { "Aurius' Reckoning", 55, {}, {5122} }
Q[5160] = { "The Matron Protectorate", 57, {}, {} }
Q[5463] = { "Menethil's Gift", 57, {}, {5462} }
Q[5464] = { "Menethil's Gift", 57, {}, {5463} }
Q[5518] = { "The Gordok Ogre Suit", 56, {}, {} }
Q[5519] = { "The Gordok Ogre Suit", 56, {}, {5518} }
Q[5525] = { "Free Knot!", 57, {}, {} }
Q[5528] = { "The Gordok Taste Test", 57, {}, {} }
Q[5722] = { "Searching for the Lost Satchel", 9, {}, {} }
Q[5724] = { "Returning the Lost Satchel", 9, {}, {5722} }
Q[6561] = { "Blackfathom Villainy", 18, {}, {} }
Q[6642] = { "Favor Amongst the Brotherhood, Dark Iron Ore", 60, {}, {} }
Q[6643] = { "Favor Amongst the Brotherhood, Fiery Core", 60, {}, {} }
Q[6644] = { "Favor Amongst the Brotherhood, Lava Core", 60, {}, {} }
Q[6645] = { "Favor Amongst the Brotherhood, Core Leather", 60, {}, {} }
Q[6646] = { "Favor Amongst the Brotherhood, Blood of the Mountain", 60, {}, {} }
Q[7429] = { "Free Knot!", 57, {}, {5525} }
Q[7461] = { "The Madness Within", 56, {}, {} }
Q[7463] = { "Arcane Refreshment", 60, {}, {} }
Q[7483] = { "Libram of Rapidity", 54, {}, {7481,7482} }
Q[7484] = { "Libram of Focus", 54, {}, {7481,7482} }
Q[7485] = { "Libram of Protection", 54, {}, {7481,7482} }
Q[7498] = { "Garona: A Study on Stealth and Treachery", 54, {}, {} }
Q[7499] = { "Codex of Defense", 54, {}, {} }
Q[7500] = { "The Arcanist's Cookbook", 54, {}, {} }
Q[7501] = { "The Light and How To Swing It", 54, {}, {} }
Q[7502] = { "Harnessing Shadows", 54, {}, {} }
Q[7503] = { "The Greatest Race of Hunters", 54, {}, {} }
Q[7504] = { "Holy Bologna: What the Light Won't Tell You", 54, {}, {} }
Q[7505] = { "Frost Shock and You", 54, {}, {} }
Q[7506] = { "The Emerald Dream...", 54, {}, {} }
Q[7507] = { "Nostro's Compendium", 60, {}, {} }
Q[7508] = { "The Forging of Quel'Serrar", 60, {}, {7507} }
Q[7509] = { "The Forging of Quel'Serrar", 60, {}, {7508} }
Q[7604] = { "A Binding Contract", 60, {}, {} }
Q[7632] = { "The Ancient Leaf", 60, {}, {} }
Q[7649] = { "Enchanted Thorium Platemail: Volume I", 60, {}, {} }
Q[7650] = { "Enchanted Thorium Platemail: Volume II", 60, {}, {} }
Q[7651] = { "Enchanted Thorium Platemail: Volume III", 55, {}, {} }
Q[7703] = { "Unfinished Gordok Business", 56, {}, {} }
Q[7761] = { "Blackhand's Command", 55, {}, {} }
Q[7877] = { "The Treasure of the Shen'dralar", 56, {}, {7461} }
Q[8184] = { "Presence of Might", 58, {}, {} }
Q[8186] = { "Death's Embrace", 58, {}, {} }
Q[8187] = { "Falcon's Call", 58, {}, {} }
Q[8188] = { "Vodouisant's Vigilant Embrace", 58, {}, {} }
Q[8189] = { "Presence of Sight", 58, {}, {} }
Q[8190] = { "Hoodoo Hex", 58, {}, {} }
Q[8191] = { "Prophetic Aura", 58, {}, {} }
Q[8192] = { "Animist's Caress", 58, {}, {} }
Q[8227] = { "Nat's Measuring Tape", 58, {}, {} }
Q[8544] = { "Conqueror's Spaulders", 60, {}, {8579} }
Q[8559] = { "Conqueror's Greaves", 60, {}, {8579} }
Q[8560] = { "Conqueror's Legguards", 60, {}, {8579} }
Q[8561] = { "Conqueror's Crown", 60, {}, {8579} }
Q[8562] = { "Conqueror's Breastplate", 60, {}, {8579} }
Q[8579] = { "Mortal Champions", 60, {}, {} }
Q[8592] = { "Tiara of the Oracle", 60, {}, {8579} }
Q[8593] = { "Trousers of the Oracle", 60, {}, {8579} }
Q[8594] = { "Mantle of the Oracle", 60, {}, {8579} }
Q[8595] = { "Mortal Champions", 60, {}, {8579} }
Q[8596] = { "Footwraps of the Oracle", 60, {}, {8579} }
Q[8602] = { "Stormcaller's Pauldrons", 60, {}, {8579} }
Q[8603] = { "Vestments of the Oracle", 60, {}, {8579} }
Q[8621] = { "Stormcaller's Footguards", 60, {}, {8579} }
Q[8622] = { "Stormcaller's Hauberk", 60, {}, {8579} }
Q[8623] = { "Stormcaller's Diadem", 60, {}, {8579} }
Q[8624] = { "Stormcaller's Leggings", 60, {}, {8579} }
Q[8625] = { "Enigma Shoulderpads", 60, {}, {8579} }
Q[8626] = { "Striker's Footguards", 60, {}, {8579} }
Q[8631] = { "Enigma Leggings", 60, {}, {8579} }
Q[8632] = { "Enigma Circlet", 60, {}, {8579} }
Q[8633] = { "Enigma Robes", 60, {}, {8579} }
Q[8634] = { "Enigma Boots", 60, {}, {8579} }
Q[8637] = { "Deathdealer's Boots", 60, {}, {8579} }
Q[8638] = { "Deathdealer's Vest", 60, {}, {8579} }
Q[8639] = { "Deathdealer's Helm", 60, {}, {8579} }
Q[8640] = { "Deathdealer's Leggings", 60, {}, {8579} }
Q[8641] = { "Deathdealer's Spaulders", 60, {}, {8579} }
Q[8656] = { "Striker's Hauberk", 60, {}, {8579} }
Q[8657] = { "Striker's Diadem", 60, {}, {8579} }
Q[8658] = { "Striker's Leggings", 60, {}, {8579} }
Q[8659] = { "Striker's Pauldrons", 60, {}, {8579} }
Q[8660] = { "Doomcaller's Footwraps", 60, {}, {8579} }
Q[8661] = { "Doomcaller's Robes", 60, {}, {8579} }
Q[8662] = { "Doomcaller's Circlet", 60, {}, {8579} }
Q[8663] = { "Doomcaller's Trousers", 60, {}, {8579} }
Q[8664] = { "Doomcaller's Mantle", 60, {}, {8579} }
Q[8665] = { "Genesis Boots", 60, {}, {8579} }
Q[8666] = { "Genesis Vest", 60, {}, {8579} }
Q[8667] = { "Genesis Helm", 60, {}, {8579} }
Q[8668] = { "Genesis Trousers", 60, {}, {8579} }
Q[8669] = { "Genesis Shoulderpads", 60, {}, {8579} }
Q[8730] = { "Nefarius's Corruption", 60, {}, {8555} }
Q[8784] = { "Secrets of the Qiraji", 60, {}, {} }
Q[8789] = { "Imperial Qiraji Armaments", 60, {}, {} }
Q[8790] = { "Imperial Qiraji Regalia", 60, {}, {} }
Q[8801] = { "C'Thun's Legacy", 60, {}, {} }
Q[8802] = { "The Savior of Kalimdor", 60, {}, {8801} }
Q[8948] = { "Anthion's Old Friend", 58, {}, {8947} }
Q[8949] = { "Falrin's Vendetta", 58, {}, {8948} }
Q[8950] = { "The Instigator's Enchantment", 58, {}, {8949} }
Q[9015] = { "The Challenge", 58, {}, {8950} }
Q[9208] = { "The Savage Guard - Arcanum of Protection", 60, {}, {} }
Q[9209] = { "The Savage Guard - Arcanum of Rapidity", 60, {}, {} }
Q[9210] = { "The Savage Guard - Arcanum of Focus", 60, {}, {} }
Q[84555] = { "Nostro's Compendium", 60, {}, {} }
Q[98685] = { "Libram of Binding", 54, {}, {7481,7482} }
DM.BOSSDISPLAY[33] = { ["Archmage Arugal"]=2353, ["Baron Silverlaine"]=3222, ["Commander Springvale"]=3223, ["Deathsworn Captain"]=3224, ["Fenrus the Devourer"]=2352, ["Odo the Blindwatcher"]=522, ["Razorclaw the Butcher"]=524, ["Rethilgore"]=524, ["Wolf Master Nandos"]=11179 }
DM.BOSSDISPLAY[34] = { ["Bazil Thredd"]=1621, ["Bruegal Ironknuckle"]=2142, ["Dextren Ward"]=2149, ["Hamhock"]=3250, ["Kam Deepfury"]=825, ["Targorr the Dread"]=517 }
DM.BOSSDISPLAY[36] = { ["Captain Greenskin"]=7113, ["Cookie"]=1305, ["Edwin VanCleef"]=2029, ["Gilnid"]=7124, ["Miner Johnson"]=556, ["Mr. Smite"]=2026, ["Rhahk'Zor"]=14403, ["Sneed's Shredder"]=1269 }
DM.BOSSDISPLAY[43] = { ["Deviate Faerie Dragon"]=1267, ["Disciple of Naralex"]=1941, ["Kresh"]=5126, ["Lord Cobrahn"]=4213, ["Lord Pythas"]=4214, ["Lord Serpentis"]=4215, ["Skum"]=4203, ["Verdan the Everliving"]=4256 }
DM.BOSSDISPLAY[47] = { ["Agathelos the Raging"]=2450, ["Aggem Thorncurse"]=6097, ["Blind Hunter"]=4735, ["Charlga Razorflank"]=4642, ["Death Speaker Jargba"]=4644, ["Earthcaller Halmgar"]=6102, ["Overlord Ramtusk"]=4652, ["Roogug"]=6110 }
DM.BOSSDISPLAY[48] = { ["Aku'mai"]=2837, ["Gelihast"]=1773, ["Ghamoo-ra"]=5027, ["Lady Sarevess"]=4979, ["Lorgus Jett"]=12822, ["Old Serra'kis"]=1816, ["Twilight Lord Kelris"]=4939 }
DM.BOSSDISPLAY[70] = { ["Ancient Stone Keeper"]=10798, ["Archaedas"]=5988, ["Baelog, Eric and Olaf"]=5710, ["Galgann Firehammer"]=6059, ["Grimlok"]=11165, ["Obsidian Sentinel"]=5285, ["Revelosh"]=5945 }
DM.BOSSDISPLAY[90] = { ["Crowd Pummeler 9-60"]=6774, ["Dark Iron Ambassador"]=6669, ["Electrocutioner 6000"]=6915, ["Mekgineer Thermaplugg"]=6980, ["Viscous Fallout"]=5497 }
DM.BOSSDISPLAY[109] = { ["Hazzas"]=9584, ["Jammal'an the Prophet"]=6708, ["Morphaz"]=7975, ["Ogom the Wretched"]=6709, ["Shade of Eranikus"]=7806, ["Spawn of Hakkar"]=4065 }
DM.BOSSDISPLAY[129] = { ["Amnennar the Coldbringer"]=7971, ["Glutton"]=7864, ["Lady Falther'ess"]=10698, ["Mordresh Fire Eye"]=8055, ["Ragglesnout"]=11382 }
DM.BOSSDISPLAY[189] = { ["Arcanist Doan"]=5266, ["Bloodmage Thalnos"]=11396, ["Haunting Phantasm"]=4629, ["Herod"]=2041, ["High Inquisitor Fairbanks"]=2605, ["High Inquisitor Whitemane"]=2043, ["Houndmaster Loksey"]=2040, ["Interrogator Vishas"]=2044, ["Scarlet Commander Mograine"]=2042 }
DM.BOSSDISPLAY[209] = { ["Antu'sul"]=7353, ["Chief Ukorz Sandscalp and Ruuzlu"]=6439, ["Dustwraith"]=9292, ["Gahz'rilla (bang the gong with the Mallet of Zul'Farrak)"]=7271, ["Hydromancer Velratha"]=6685, ["Sandarr Dunereaver"]=9291, ["Sergeant Bly and the prisoners (stairs event)"]=6433, ["Theka the Martyr"]=6696, ["Witch Doctor Zum'rah"]=6434, ["Zerillis"]=9293 }
DM.BOSSDISPLAY[229] = { ["Bannok Grimaxe"]=9668, ["Crystal Fang"]=9755, ["General Drakkisath"]=10115, ["Ghok Bashguud"]=11809, ["Goraluk Anvilcrack"]=10222, ["Halycon"]=9567, ["Highlord Omokk"]=11565, ["Jed Runewatcher"]=9686, ["Mother Smolderweb"]=9929, ["Overlord Wyrmthalak"]=8711, ["Pyroguard Emberseer"]=2172, ["Quartermaster Zigris"]=9738, ["Shadow Hunter Vosh'gajin"]=9732, ["Spirestone Battle Lord"]=11576, ["Spirestone Butcher"]=11574, ["Spirestone Lord Magus"]=11578, ["The Beast"]=10193, ["War Master Voone"]=9733 }
DM.BOSSDISPLAY[230] = { ["Ambassador Flamelash"]=8329, ["Bael'Gar"]=12162, ["Doom'rel"]=8687, ["Emperor Dagran Thaurissan"]=8807, ["Fineous Darkvire"]=8704, ["General Angerforge"]=8756, ["Golem Lord Argelmach"]=8759, ["High Interrogator Gerstahn"]=8761, ["Houndmaster Grebmar"]=9212, ["Lord Incendius"]=1204, ["Lord Roccor"]=5781, ["Magmus"]=12162, ["Panzor the Invincible"]=8270, ["Phalanx"]=8177, ["Plugger Spazzring"]=8652, ["Princess Moira Bronzebeard"]=8705, ["Pyromancer Loregrain"]=8762, ["Ribbly Screwspigot"]=8667, ["Verek"]=9019, ["Warder Stilgiss"]=9089 }
DM.BOSSDISPLAY[249] = { ["Onyxia"]=8570 }
DM.BOSSDISPLAY[289] = { ["Doctor Theolen Krastinov"]=10901, ["Instructor Malicia"]=11069, ["Jandice Barov"]=11073, ["Lady Illucia Barov"]=11835, ["Lord Alexei Barov"]=11072, ["Lorekeeper Polkelt"]=11492, ["Marduk Blackpool"]=10248, ["Ras Frostwhisper"]=7919, ["Rattlegore"]=12073, ["The Ravenian"]=10433, ["Vectus"]=2606 }
DM.BOSSDISPLAY[309] = { ["Bloodlord Mandokir"]=11288, ["Gahz'ranka"]=15288, ["Hakkar"]=15295, ["High Priest Thekal"]=15216, ["High Priest Venoxis"]=15217, ["High Priestess Arlokk"]=15218, ["High Priestess Jeklik"]=15219, ["High Priestess Mar'li"]=15220, ["Jin'do the Hexxer"]=11311 }
DM.BOSSDISPLAY[329] = { ["Archivist Galford"]=10544, ["Aurius"]=10217, ["Baron Rivendare"]=10729, ["Baroness Anastari"]=10698, ["Cannon Master Willey"]=10674, ["Grand Crusader Dathrohan / Balnazzar"]=10545, ["Hearthsinger Forresten"]=10482, ["Magistrate Barthilas"]=10433, ["Maleki the Pallid"]=10546, ["Malor the Zealous"]=10458, ["Nerub'enkan"]=9793, ["Ramstein the Gorger"]=12818, ["Skul"]=2606, ["Stonespine"]=7856, ["The Unforgiven"]=10771 }
DM.BOSSDISPLAY[349] = { ["Celebras the Cursed"]=12350, ["Landslide"]=12293, ["Lord Vyletongue"]=12334, ["Meshlok the Harvester"]=9014, ["Noxxion"]=11172, ["Princess Theradras"]=12292, ["Razorlash"]=12389, ["Rotgrip"]=13589, ["Tinkerer Gizlock"]=7125 }
DM.BOSSDISPLAY[389] = { ["Bazzalan"]=2007, ["Jergosh the Invoker"]=11429, ["Oggleflint"]=11611, ["Taragaman the Hungerer"]=7970 }
DM.BOSSDISPLAY[409] = { ["Baron Geddon"]=12129, ["Garr"]=12110, ["Gehennas"]=13030, ["Golemagg the Incinerator"]=11986, ["Lucifron"]=13031, ["Magmadar"]=10193, ["Majordomo Executus"]=12029, ["Ragnaros"]=11121, ["Shazzrah"]=13032, ["Sulfuron Harbinger"]=13030 }
DM.BOSSDISPLAY[429] = { ["Alzzin the Wildshaper"]=14416, ["Captain Kromcrush"]=11564, ["Guard Fengus"]=11561, ["Guard Mol'dar"]=11561, ["Guard Slip'kik"]=11561, ["Hydrospawn"]=5489, ["Illyanna Ravenoak"]=11270, ["Immol'thar"]=14173, ["King Gordok"]=11583, ["Lethtendris"]=14378, ["Magister Kalendris"]=14384, ["Old Ironbark"]=13170, ["Prince Tortheldrin"]=11256, ["Pusillin"]=7552, ["Stomper Kreeg"]=11545, ["Tendris Warpwood"]=14383, ["Tsu'zee"]=11250, ["Zevrim Thornhoof"]=11335 }
DM.BOSSDISPLAY[469] = { ["Broodlord Lashlayer"]=14308, ["Chromaggus"]=14367, ["Ebonroc"]=6377, ["Firemaw"]=6377, ["Flamegor"]=6377, ["Nefarian"]=11380, ["Razorgore the Untamed"]=10115, ["Vaelastrasz the Corrupt"]=13992 }
DM.BOSSDISPLAY[509] = { ["Ayamiss the Hunter"]=15431, ["Buru the Gorger"]=15654, ["General Rajaxx"]=15376, ["Kurinnaxx"]=15742, ["Moam"]=15392, ["Ossirian the Unscarred"]=15432 }
DM.BOSSDISPLAY[531] = { ["Battleguard Sartura"]=15583, ["C'Thun"]=15787, ["Fankriss the Unyielding"]=15743, ["Ouro"]=15509, ["Princess Huhuran"]=15739, ["The Prophet Skeram"]=15345, ["Viscidus"]=15686 }
DM.BOSSDISPLAY[533] = { ["Anub'Rekhan"]=15931, ["Gluth"]=16064, ["Gothik the Harvester"]=16279, ["Grand Widow Faerlina"]=15940, ["Grobbulus"]=16035, ["Heigan the Unclean"]=16309, ["Instructor Razuvious"]=16582, ["Kel'Thuzad"]=15945, ["Loatheb"]=16110, ["Maexxna"]=15928, ["Noth the Plaguebringer"]=16590, ["Patchwerk"]=16174, ["Sapphiron"]=16033, ["Thaddius"]=16137 }
DM.BOSSDISPLAY[2959] = { ["Mana Elemental"]=14253 }
