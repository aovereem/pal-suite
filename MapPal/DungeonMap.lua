-- Maps for dungeons the game shows no map for, made from the game's own minimap
-- tiles (tools/maps). Opens by itself when you enter one (setting), or from the menu.
-- Your arrow shows only if the game tells addons where you are in there; what it
-- does tell is kept in MapPalDB.dungeonProbe so the next maps can use it.
local _, ns = ...
local U = ns.U
local DM = {}
ns.DungeonMap = DM

local function S() return ns.db.settings end
local SKULL = 311238
local DOOR = 1488824 -- entrances: the game's own dungeon-entrance map icon (Interface\\Minimap\\Dungeon_Icon)
local RAMP_UP, RAMP_DOWN = 293773, 293770 -- the up/down markers MapPal's indoor routes use
local STAIRS = "Interface\\AddOns\\MapPal\\Maps\\Stairs" -- a staircase drawn for MapPal
local ROUTE_PREFIX = "MapPalD"
local CHEST = 308481 -- the world map treasure chest (Interface\\WorldMap\\TreasureChest_64)
local GATE = 130944 -- the game's padlock (Interface\\ChatFrame\\UI-ChatFrame-LockIcon)
local QUEST = "Interface\\GossipFrame\\AvailableQuestIcon"
local OBJECTIVE = "Interface\\QuestFrame\\UI-Quest-BulletPoint" -- quest objectives: "!" now means a quest you can accept
local TURNIN = "Interface\\GossipFrame\\ActiveQuestIcon"
-- doors and gates you can't just walk through: where they stand (CMaNGOS classic-db gameobjects) and what opens them
-- (warcraft.wiki.gg "Blackrock Depths Regions", icy-veins / expcarry WoW Forever BRD guides, Dec 2026)
DM.GATES = {
	-- raids: doors and events that decide the order (from the game's own door objects and the usual guides)
	[409] = {
		{ 1091.9, -467.0, -105.1, "Way in", "Attunement to the Core: once done, Lothos Riftwaker at Blackrock Mountain ports you in. Otherwise walk in through Blackrock Depths (the Molten Bridge)." },
		{ 758.1, -1176.1, -118.6, "Majordomo Executus", "Appears once the seven Runes of Warding (near Magmadar, Gehennas, Garr, Shazzrah, Geddon, Golemagg and Sulfuron) are doused with Aqual Quintessence." },
		{ 838.5, -829.8, -232.0, "Ragnaros", "Talk to Majordomo Executus in Ragnaros' lair after beating him: he summons Ragnaros." },
	},
	[249] = {
		{ 30.9, -54.1, -5.0, "Way in", "You need the Drakefire Amulet in your bags (Horde: the Warlord's Command chain; Alliance: the Great Masquerade)." },
	},
	[469] = {
		{ -7672.3, -1107.1, 396.7, "Way in", "Blackhand's Command (from the Scarshield Quartermaster in Lower Blackrock Spire) lets you touch the Orb of Command." },
		{ -7639.0, -1084.0, 409.0, "Razorgore's room", "The doors shut while you fight; one of you controls Razorgore with the Orb of Domination to break the eggs." },
		{ -7511.0, -1095.0, 477.0, "Chromaggus' lever", "Pull the lever to open Chromaggus' gate." },
		{ -7588.3, -1261.9, 482.0, "Nefarian", "Talk to Lord Victor Nefarius to start the fight. Nefarian lands after his drakonids fall." },
	},
	[309] = {
		{ -11569.0, -1628.0, 41.0, "Gong of Bethekk", "Strike the gong to call High Priestess Arlokk." },
		{ -11887.0, -1890.0, 64.0, "Brazier of Madness", "Light it with Gurubashi Mojo Madness (an alchemy craft) to call the Edge of Madness boss; which one changes every two weeks." },
		{ -11688.0, -1737.0, 10.0, "Pagle's Pointe", "Fish here with a Mudskunk Lure to bring up Gahz'ranka. The spot on the map is a guess." },
		{ -11787.0, -1649.0, 54.0, "Hakkar", "Each high priest you kill takes away one of Hakkar's abilities." },
	},
	[509] = {
		{ -9130.0, 1602.0, 27.0, "General Rajaxx", "Coming near starts the waves; Lieutenant General Andorov and his Kaldorei Elite help if you talk to him first." },
		{ -9494.0, 2030.0, 105.0, "Ossirian the Unscarred", "Lead him to the crystals around his room: each one opens a weakness." },
	},
	[531] = {
		{ -8221.4, 2014.3, 129.1, "Way in", "The gates of Ahn'Qiraj must be open on your realm. The entrance is outside this picture, north of Skeram's terrace." },
		{ -8566.9, 2177.2, -4.0, "Bug Trio", "Optional. Which of the three dies last decides the loot." },
		{ -8000.2, 928.6, -51.9, "Viscidus", "Optional: a side room off Fankriss' tunnels. Frost him, then shatter him." },
		{ -9173.6, 2103.8, -64.8, "Ouro", "Optional: his mound past the Twin Emperors." },
	},
	[533] = {
		{ 3005.9, -3435.0, 293.9, "Entrance hall", "Each quarter's portal is here. The portal to Sapphiron opens when all four quarters are done." },
		{ 3144.0, -3572.0, 287.0, "Anub'Rekhan's gate", "Opens when Anub'Rekhan dies." },
		{ 3122.0, -3791.0, 274.0, "Faerlina's door", "Opens when Grand Widow Faerlina dies." },
		{ 3428.0, -3846.0, 310.0, "Maexxna's web", "Opens when Grand Widow Faerlina dies." },
		{ 2684.0, -3559.0, 262.0, "Noth's exit", "Opens when Noth dies." },
		{ 2772.0, -3737.0, 274.0, "Heigan's exit", "Opens when Heigan dies." },
		{ 3318.0, -3254.0, 293.0, "Patchwerk's exit", "Opens when Patchwerk dies." },
		{ 3339.0, -3101.0, 297.0, "Gluth's exit", "Opens when Gluth dies." },
		{ 3422.0, -3018.0, 296.0, "Thaddius' door", "Opens when Gluth dies." },
		{ 2692.0, -3361.0, 268.0, "Gothik's gate", "Shut during Gothik; opens when he dies." },
		{ 2588.0, -3017.0, 241.0, "Four Horsemen's door", "Opens when Gothik dies." },
		{ 3635.0, -5090.0, 143.0, "Kel'Thuzad's door", "Opens when Sapphiron dies." },
	},
	[230] = {
		{ 496.4, 16.0, -70.3, "Shadowforge Gate", "Locked. The Shadowforge Key opens it (Dark Iron Legacy: kill Fineous Darkvire for Ironfel), or a rogue with 250 lockpicking. No key? Go through the Ring of Law." },
		{ 569.6, -9.4, -70.3, "Shadowforge Gate", "Locked. The Shadowforge Key or 250 lockpicking opens it. No key? Go through the Ring of Law." },
		{ 607.7, -229.7, -52.9, "Ring of Law", "Stand in the middle to start the arena. The gates close until the last fighter dies, then the way up opens." },
		{ 870.7, -228.9, -43.8, "Grim Guzzler back door", "Can't be picked. Give Private Rocknot 6 Dark Iron Ale Mugs (from Plugger) and Phalanx breaks it, or finish The Love Potion and Nagmara opens it. Killing a patron makes the bar hostile and a patrol bashes it." },
		{ 1230.3, -205.2, -85.7, "Summoners' Tomb door", "Opens when the Seven are dead (talk to Doom'rel to start)." },
		{ 1262.8, -293.8, -78.2, "Summoners' Tomb door", "Opens when the Seven are dead (talk to Doom'rel to start)." },
		{ 1311.5, -343.1, -92.0, "The Lyceum", "Opens when the Seven are dead." },
		{ 1380.1, -555.9, -92.0, "Iron Hall doors", "Locked, can't be picked. Loot a Shadowforge Torch from a Flamekeeper and light both braziers (each guarded by a fire elemental)." },
		{ 1380.1, -710.5, -92.0, "Imperial Seat doors", "Open once Magmus is dead." },
		{ 412.2, -202.4, -65.0, "Prison cells", "The Prison Cell Key from High Interrogator Gerstahn opens the cells (Commander Gor'shak, Kharan Mighthammer)." },
		{ 560.5, -51.8, -60.1, "East Garrison Door", "Locked. The Shadowforge Key or a rogue's lockpick opens it." },
	},
	[329] = { -- Stratholme
		{ 3656.0, -3552.7, 137.5, "Elders' Square gate", "The only way between the live side (Festival Lane) and the dead side (Elders' Square). It starts closed. Not confirmed: it's said to open when Magistrate Barthilas runs through it after you pull him from the live side." },
		{ 3624.9, -3642.2, 138.4, "Service Entrance", "Locked from outside. The Key to the City (Magistrate Barthilas drops it) opens it, or 300 lockpicking, or a seaforium charge. First time? Come in through the main gate." },
		{ 3960.6, -3392.9, 119.7, "Slaughter Square gate", "Opens once all three ziggurats are cleared (Baroness Anastari, Nerub'enkan, Maleki the Pallid)." },
		{ 4032.8, -3388.8, 119.7, "Slaughterhouse door", "Part of the Baron event: after the ziggurats, Ramstein comes out, then the Black Guard. Then the way to Baron Rivendare opens." },
		{ 4032.7, -3364.5, 115.1, "Baron's door", "Opens after Ramstein and the Black Guard are dead. Dead Man's Plea: kill the Baron within 45 minutes to save Ysida." },
	},
	[289] = { -- Scholomance
		{ 174.4, 77.9, 104.8, "Viewing Room Door", "Locked. The Viewing Room Key from Rattlegore opens it." },
	},
	[429] = { -- Dire Maul
		{ 385.3, 374.2, -1.3, "Gordok Courtyard Door", "Locked. The Gordok Courtyard Key is in Fengus's Chest, in the room Guard Fengus patrols." },
		{ 491.2, 515.1, 29.5, "Gordok Inner Door", "Locked. The Gordok Inner Door Key drops from Guard Mol'dar, or 300 lockpicking, a seaforium charge or a Truesilver Skeleton Key." },
		{ -39.0, 813.7, -27.3, "Immol'thar's force field", "Destroy the five crystal pylons around the wing to drop it." },
	},
	[189] = { -- Scarlet Monastery
		{ 1933.7, -431.7, 18.7, "Armory door", "Locked. The Scarlet Key (from the Library) or a rogue's lockpick opens it." },
		{ 1070.0, 1399.1, 30.8, "Cathedral door", "Locked. The Scarlet Key (from the Library) or a rogue's lockpick opens it." },
		{ 1173.0, 1398.9, 32.0, "High Inquisitor's door", "Opens when Scarlet Commander Mograine dies: Whitemane comes out to raise him." },
	},
	[36] = { -- Deadmines
		{ -100.5, -668.8, 7.4, "Iron Clad Door", "Blow it open with Defias Gunpowder (the cannon on the ship's side), or a rogue's lockpick." },
	},
	[90] = { -- Gnomeregan
		{ -758.5, 260.4, -273.0, "Workshop Door", "Locked. The Workshop Key or a rogue's lockpick opens it." },
	},
	[109] = { -- Sunken Temple
		{ -518.2, -85.2, -74.5, "Force field", "Drops once the six troll bosses on the balconies are dead. Then Jammal'an's way is open." },
	},
	[48] = { -- Blackfathom Deeps
		{ -818.4, -200.6, -25.8, "Portal of Aku'mai", "Light the four Fires of Aku'mai in Twilight Lord Kelris's room (each one calls a wave) and this door to Aku'mai opens." },
	},
	[47] = { -- Razorfen Kraul
		{ 2060.4, 2015.7, 62.4, "Agathelos's ward", "Agathelos the Raging is sealed in: kill the Death's Head Seer and the two Ward Guardians first." },
	},
	[129] = { -- Razorfen Downs
		{ 2552.4, 857.0, 51.5, "Gong", "Ring it three times: two waves of spiders, then Tuten'kash comes out." },
		{ 2577.2, 947.1, 53.2, "Belnistrasz's idol", "Escort Belnistrasz here (quest Extinguishing the Idol) and hold off the waves; Plaguemaw the Rotting comes at the end." },
	},
	[70] = { -- Uldaman
		{ -234.6, 294.8, -47.6, "Ironaya's chamber", "Combine the Gni'kiv Medallion (the Lost Dwarves' chest) and the Shaft of Tsol (Revelosh) into the Staff of Prehistoria, use it at the machine above the little town, and kill Ironaya. Her chamber is the way on." },
	},
	[229] = { -- Blackrock Spire
		{ 113.8, -258.9, 91.6, "Emberseer's room", "Upper Spire: 3 or more of you click the Blackrock Altar to wake Pyroguard Emberseer. The way on opens when he dies. Getting into Upper Spire needs a Seal of Ascension on one of you." },
	},
	[209] = { -- Zul'Farrak
		{ 1854.5, 1142.9, 16.1, "End door", "Free Sergeant Bly's group, survive the fight on the stairs, and Weegli Blastfuse blows this door open." },
	},
	[33] = { -- Shadowfang Keep
		{ -129.0, 2166.2, 129.2, "Sorcerer's Gate", "Fenrus the Devourer guards the way to Arugal's chambers: it opens once he's dead." },
		{ -118.1, 2161.9, 155.7, "Arugal's Lair", "Wolf Master Nandos guards the door to Arugal's room: kill him and it opens." },
		{ -251.2, 2116.4, 81.2, "Prison cells", "Kill Rethilgore and the prisoners are let out. Deathstalker Adamant (Horde) or Sorcerer Ashcrombe (Alliance) then opens the courtyard door." },
		{ -242.6, 2159.1, 90.6, "Courtyard Door", "Opened by the prisoner you freed (Deathstalker Adamant for the Horde), or a rogue's lockpick." },
	},
}
-- a checked order for a full run (names; bosses not listed follow in map order)
local ORDER = {
	[230] = { "High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar", "Bael'Gar", "Pyromancer Loregrain", "Fineous Darkvire", "Lord Incendius",
		"Warder Stilgiss", "Verek", "General Angerforge", "Golem Lord Argelmach", "Hurley Blackbreath", "Phalanx", "Plugger Spazzring", "Ribbly Screwspigot",
		"Ambassador Flamelash", "Doom'rel", "Magmus", "Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" },
	[289] = { "Blood Steward of Kirtonos", "Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper",
		"Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling" },
	[329] = { "Skul", "Hearthsinger Forresten", "The Unforgiven", "Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar",
		"Magistrate Barthilas", "Stonespine", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Ramstein the Gorger", "Baron Rivendare" },
	[389] = { "Oggleflint", "Taragaman the Hungerer", "Jergosh the Invoker", "Bazzalan" },
	[43] = { "Lady Anacondra", "Kresh", "Lord Cobrahn", "Lord Pythas", "Skum", "Lord Serpentis", "Verdan the Everliving", "Disciple of Naralex", "Mutanus the Devourer" },
	[36] = { "Rhahk'Zor", "Sneed's Shredder", "Gilnid", "Blow open the Iron Clad Door", "Mr. Smite", "Captain Greenskin", "Edwin VanCleef", "Cookie" },
	[33] = { "Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal" },
	[48] = { "Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Baron Aquanis", "Twilight Lord Kelris", "Old Serra'kis", "Aku'mai" },
	[34] = { "Targorr the Dread", "Kam Deepfury", "Hamhock", "Bazil Thredd", "Dextren Ward" },
	[90] = { "Grubbis", "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg" },
	[47] = { "Roogug", "Aggem Thorncurse", "Death Speaker Jargba", "Overlord Ramtusk", "Agathelos the Raging", "Charlga Razorflank" },
	[129] = { "Tuten'kash", "Mordresh Fire Eye", "Glutton", "Amnennar the Coldbringer" },
	[70] = { "Baelog, Eric and Olaf", "Revelosh", "Ironaya", "Obsidian Sentinel", "Ancient Stone Keeper", "Galgann Firehammer", "Grimlok", "Archaedas" },
	[209] = { "Theka the Martyr", "Antu'sul", "Witch Doctor Zum'rah", "Sergeant Bly", "Nekrum and Sezz'ziz", "Chief Ukorz Sandscalp", "Hydromancer Velratha", "Gahz'rilla" },
	[109] = { "Atal'alarion", "Spawn of Hakkar", "Jammal'an the Prophet", "Ogom the Wretched", "Avatar of Hakkar", "Morphaz", "Hazzas", "Shade of Eranikus" },
	[429] = { "Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper", "Old Ironbark",
		"Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin", "Tsu'zee",
		"Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "King Gordok" },
	-- raids: the usual full-clear order (optional bosses where people usually take them)
	[409] = { "Lucifron", "Magmadar", "Gehennas", "Garr", "Shazzrah", "Baron Geddon", "Golemagg the Incinerator", "Sulfuron Harbinger", "Majordomo Executus", "Ragnaros" },
	[469] = { "Razorgore the Untamed", "Vaelastrasz the Corrupt", "Broodlord Lashlayer", "Firemaw", "Ebonroc", "Flamegor", "Chromaggus", "Nefarian" },
	[309] = { "High Priestess Jeklik", "High Priest Venoxis", "High Priestess Mar'li", "Bloodlord Mandokir", "Edge of Madness", "Gahz'ranka", "High Priest Thekal", "High Priestess Arlokk", "Jin'do the Hexxer", "Hakkar" },
	[509] = { "Kurinnaxx", "General Rajaxx", "Moam", "Buru the Gorger", "Ayamiss the Hunter", "Ossirian the Unscarred" },
	[531] = { "The Prophet Skeram", "Bug Trio", "Battleguard Sartura", "Fankriss the Unyielding", "Viscidus", "Princess Huhuran", "Twin Emperors", "Ouro", "C'Thun" },
	[533] = { "Anub'Rekhan", "Grand Widow Faerlina", "Maexxna", "Noth the Plaguebringer", "Heigan the Unclean", "Loatheb", "Patchwerk", "Grobbulus", "Gluth", "Thaddius",
		"Instructor Razuvious", "Gothik the Harvester", "The Four Horsemen", "Sapphiron", "Kel'Thuzad" },
} -- boss routes shared with your group
-- parts of a dungeon people usually run on their own: their own way in (nth entrance spot on the map) and boss order
local PRESETS = {
	[189] = { -- each wing is its own run (pages 1-4)
		{ name = "Graveyard", door = 1, pages = { 1 }, tip = "Graveyard wing: Vishas, then Bloodmage Thalnos.", bosses = { "Interrogator Vishas", "Haunting Phantasm", "Bloodmage Thalnos" } },
		{ name = "Library", door = 2, pages = { 2 }, tip = "Library wing: Houndmaster Loksey, then Arcanist Doan.", bosses = { "Houndmaster Loksey", "Arcanist Doan" } },
		{ name = "Armory", door = 3, pages = { 3 }, tip = "Armory wing: Herod at the end.", bosses = { "Herod" } },
		{ name = "Cathedral", door = 4, pages = { 4 }, tip = "Cathedral wing: Mograine, then Whitemane, then Fairbanks.", bosses = { "Scarlet Commander Mograine", "High Inquisitor Whitemane", "High Inquisitor Fairbanks" } },
	},
	[429] = { -- Dire Maul: three wings (East pages 1-2, North 3, West 4-5)
		{ name = "East", door = 1, pages = { 1, 2 }, tip = "Warpwood Quarter. Pusillin drops the Crescent Key (opens West and North). Talk to Old Ironbark after Zevrim to open Alzzin's door.",
			bosses = { "Pusillin", "Lethtendris", "Hydrospawn", "Zevrim Thornhoof", "Old Ironbark", "Alzzin the Wildshaper" } },
		{ name = "West", door = 5, pages = { 4, 5 }, tip = "Capital Gardens (Crescent Key). Turn off the five pylons to reach Immol'thar and Prince Tortheldrin.",
			bosses = { "Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin" } },
		{ name = "North", door = 3, pages = { 3 }, tip = "Gordok Commons (Crescent Key). For a tribute run, leave the guards alive and only kill King Gordok.",
			bosses = { "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "King Gordok" } },
	},
	[229] = { -- Blackrock Spire
		{ name = "Lower Spire", door = 1, pages = { 2, 3 }, tip = "Lower Blackrock Spire, 5 players.",
			bosses = { "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener", "Urok Doomhowl", "Overlord Wyrmthalak" } },
		{ name = "Upper Spire", door = 1, pages = { 1 }, tip = "Upper Blackrock Spire, 10 players. One of you needs the Seal of Ascension for the door.",
			bosses = { "Pyroguard Emberseer", "Solakar Flamewreath", "Goraluk Anvilcrack", "Warchief Rend Blackhand", "The Beast", "General Drakkisath" } },
	},
	[349] = { -- Maraudon
		{ name = "Orange", door = 2, tip = "Orange crystals (Ambershard): Noxxion, then Razorlash.", bosses = { "Noxxion", "Razorlash" } },
		{ name = "Purple", door = 1, tip = "Purple crystals (Shadowshard): Lord Vyletongue, then Celebras in Poison Falls.", bosses = { "Lord Vyletongue", "Celebras the Cursed" } },
		{ name = "Inside", door = 1, tip = "Earth Song Falls, down to Princess Theradras. The Scepter of Celebras portal skips the front.", bosses = { "Tinkerer Gizlock", "Landslide", "Rotgrip", "Princess Theradras" } },
	},
	[329] = {
		{ name = "Live side", door = 1, tip = "In through the main gate: the Scarlet half, ending at Balnazzar.",
			bosses = { "Skul", "Hearthsinger Forresten", "The Unforgiven", "Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar" } },
		{ name = "Dead side", door = 2, tip = "In through the Service Entrance (Key to the City): the ziggurats, Ramstein and Baron Rivendare.",
			bosses = { "Magistrate Barthilas", "Stonespine", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Ramstein the Gorger", "Baron Rivendare" } },
	},
	[533] = { -- Naxxramas: each wing is its own night for many raids; Sapphiron and Kel'Thuzad come with the full run
		{ name = "Spider", door = 1, tip = "Arachnid Quarter: Anub'Rekhan, Grand Widow Faerlina, Maexxna.", bosses = { "Anub'Rekhan", "Grand Widow Faerlina", "Maexxna" } },
		{ name = "Plague", door = 1, tip = "Plague Quarter: Noth, Heigan, Loatheb.", bosses = { "Noth the Plaguebringer", "Heigan the Unclean", "Loatheb" } },
		{ name = "Construct", door = 1, tip = "Construct Quarter: Patchwerk, Grobbulus, Gluth, Thaddius.", bosses = { "Patchwerk", "Grobbulus", "Gluth", "Thaddius" } },
		{ name = "Military", door = 1, tip = "Military Quarter: Razuvious, Gothik, then the Four Horsemen.", bosses = { "Instructor Razuvious", "Gothik the Harvester", "The Four Horsemen" } },
	},
}
DM.PRESETS = PRESETS
-- a boss spot's name matches a list name (spots can read "Grand Crusader Dathrohan / Balnazzar")
local function NameIs(spotName, want)
	return spotName == want or (spotName and spotName:find(want, 1, true)) and true or false
end

-- world x (north) / y (west) of the image's top-left corner, yards per pixel
DM.MAPS = {
	[329] = {
		name = "Stratholme", tex = "Interface\\AddOns\\MapPal\\Maps\\Stratholme", px = 1024,
		paper = {
			sheets = {
				{ name = "Live side", ui = 317, art = "Interface\\WorldMap\\stratholme\\stratholme1_", top = 3809.45, left = -2911.96, w = 705.72,
					mask = "z0J/V6A5S/V69776E/V96A46E/VS18C/QX1B9/QX1B9/Qj9/Mn9/MC1a9/Mn9/MkC/MkC/MlB/Nm9/Oo6/Pn6/Po5/Qo4/Ro3/RC2a3/RC2E3J3/RC3D3J3/SB691M3/S85B3L4/16M75B3FA/17M62VB/17UUC/17USE/17UQG/17UPH/cOI/cOI/cOI/cOI/cOI/cOI/dIN/dIN/eHN/E5LIM/C9MJI/C9MJI/C9MKH/C9MKH/C9NJH/C9QGH/D7RGH/E5UDI/n8N/z0J/z0J/z0J/z0J" },
				{ name = "Dead side", ui = 318, art = "Interface\\WorldMap\\stratholme\\stratholme2_", top = 4169.45, left = -2961.96, w = 1005.72,
					mask = "z0J/UBd/UBd/REA6N/RXK/QYK/QZJ/QaI/QaI/QaI/QaI/QaI/QZJ/RXK/RVM/RYJ/C6AXJ/C7AWJ/C88XJ/C87YJ/C87bG/7G4dE/7G472VD/7718463VD/5918355VD/5I355VD/5I355VD/562A355QI/562A355QI/562ADPJ/DAENK/DAELM/eFP/eDR/l8P/gEO/gEO/gGM/gGM/gGM/a51GM/99396MM/8N5MM/8N562EM/8Q173DM/8Q176AM/8Q1B48M/8Q1B48M/86153B1B47N/85D81B46O/Q63B45P/d7Y/z0J/z0J" },
			},
			place = { ["3393,-3380"] = { 1 }, ["3591,-3643"] = { 2 }, ["3621,-3127"] = { 1 }, ["3574,-2937"] = { 1 }, ["3456,-3103"] = { 1 }, ["3416,-3044"] = { 1 }, ["3719,-3427"] = { 1 }, ["3596,-3510"] = { 1 }, ["3604,-3487"] = { 1 }, ["3663,-3619"] = { 2 }, ["3681,-3644"] = { 2 }, ["3842,-3615"] = { 2 }, ["3855,-3716"] = { 2 }, ["4036,-3648"] = { 2 }, ["3840,-3498"] = { 2 }, ["3965,-3435"] = { 2 }, ["4036,-3336"] = { 2 } },
		},
		top = 4266.667, left = -2810.417, ypp = 1.041667,
		spots = {
			{ "Main gate", 3392.9, -3380.0, "door" },
			{ "Service entrance", 3590.9, -3643.2, "door" },
			{ "Malor the Zealous", 3621.1, -3126.8, loot = "8932:6.14,8766:2.66,13444:2.1,13446:2" },
			{ "Cannon Master Willey", 3573.6, -2937.3, loot = "21524:100,13380:20,13381:20,13382:20,16708:20,18721:20,22403:20,22404:20,22405:20,22406:20,22407:20,12839:6" },
			{ "Archivist Galford", 3456.0, -3103.4, loot = "22206:100,13386:22,13387:22,16692:22,18716:22,12811:18,22897:14,13385:12" },
			{ "Grand Crusader Dathrohan / Balnazzar", 3415.8, -3044.5, loot = "13250:100,13353:20,12103:20,13359:20,13369:20,18717:20,18720:20,13348:19.8,13358:19.8,13360:19.8,16725:19.8,18718:19.8", also = "Balnazzar" },
			{ "The Unforgiven", 3718.5, -3426.7, loot = "13174:80:q,13404:20,13405:20,13408:20,13409:20,16717:20" },
			{ "Hearthsinger Forresten", 3595.8, -3509.9, loot = "13174:80:q,13378:20,13379:20,13383:20,13384:20,16682:20", rare = true },
			{ "Skul", 3603.6, -3486.8, loot = "22526:57,13394:33.3,13395:33.3,13396:33.3", rare = true },
			{ "Magistrate Barthilas", 3663.2, -3619.1, loot = "13174:80:q,12382:100,23198:16.7,13376:16.7,18722:16.7,18725:16.7,18726:16.7,18727:16.7" },
			{ "Aurius", 3680.5, -3643.8 },
			{ "Stonespine", 3841.9, -3615.0, loot = "13397:33.3,13399:33.3,13954:33.3", rare = true },
			{ "Baroness Anastari", 3855.3, -3715.8, loot = "13174:80:q,13514:20,13534:20,13535:20,13537:20,13538:20,13539:20,16704:20,18728:20,18729:20,18730:20" },
			{ "Maleki the Pallid", 4035.8, -3647.8, loot = "13509:20,13524:20,13525:20,13526:20,13527:20,13528:20,16691:20,18734:20,18735:20,18737:20,12833:6" },
			{ "Nerub'enkan", 3839.6, -3497.9, loot = "13174:80:q,22525:47,13508:20,13529:20,13530:20,13531:20,13532:20,13533:20,16675:20,18738:20,18739:20,18740:20" },
			{ "Ramstein the Gorger", 3964.6, -3435.4, loot = "15880:100:q,13174:80:q,12735:100,13372:14.7,13373:14.7,13374:14.7,13375:14.7,13515:14.7,18723:14.7,16737:12" },
			{ "Baron Rivendare", 4035.8, -3336.3, loot = "13251:100:q,13174:80:q,22408:20,22409:20,22410:20,22411:20,22412:20,13340:14.1,13344:14.1,13345:14.1,13346:14.1,13349:14.1" },
		},
	},
	[209] = {
		name = "Zul'Farrak", tex = "Interface\\AddOns\\MapPal\\Maps\\ZulFarrak", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 219, art = "Interface\\WorldMap\\zulfarrak\\zulfarrak", top = 2052.08, left = 1625.00, w = 1383.33,
					mask = "z0J/z015D/L6658796C/B64J5A77B/A74J3C7A8/A73K2G4A8/893d3A8/893d3A8/893d3A8/893e2A8/8uG/8uG/9tG/9uF/9vE/9wD/9wD/CtD/CtD/CtD/BuD/7zC/7zC/7zC/7zC/7zC/7zC/9xC/9yB/9yB/9yB/9yB/AxB/AxB/CtD/BvC/AwC/AwC/AwC/AwC/AxB/CvB/CvB/HqB/HqB/LmB/LmB/LlC/M52R1BC/TR1AD/TQ2AD/T51H66G/aF76G/z0J" },
			},
		},
		top = 1986.0, left = 1378.5, ypp = 0.766602,
		spots = {
			{ "Entrance", 1212.7, 842.0, "door" },
			{ "Theka the Martyr", 1778.5, 859.0, loot = "10660:100:q,9523:55:q" },
			{ "Antu'sul", 1815.8, 670.4, loot = "9523:55:q,9640:35,9641:35,9639:20,9379:10,9243:2" },
			{ "Witch Doctor Zum'rah", 1912.2, 1016.1, loot = "18083:40,18082:20,9243:2" },
			{ "Chief Ukorz Sandscalp and Ruuzlu", 1726.7, 1018.3, loot = "9523:55:q,9476:30,9477:20,9478:20,9479:20,11086:10,9243:2", also = "Ruuzlu" },
			{ "Hydromancer Velratha", 1680.5, 1225.1, loot = "9234:100:q,10661:100:q" },
			{ "Gahz'rilla (bang the gong with the Mallet of Zul'Farrak)", 1664.0, 1212.0, loot = "8707:100:q,9467:50,9469:50" },
			{ "Sergeant Bly and the prisoners (stairs event)", 1882.9, 1299.3, loot = "8548:100:q" },
			{ "Nekrum and Sezz'ziz (after the stairs event)", 1858.0, 1268.0, loot = "9471:100:q,9523:55:q,9470:25,9473:25,9474:25,9475:25,9243:2" },
			{ "Sandarr Dunereaver", 1518.6, 984.9, loot = "9523:55:q,9243:2.12", rare = true },
			{ "Dustwraith", 1627.5, 1186.8, loot = "9523:55:q,12471:18.6", rare = true },
			{ "Zerillis", 1707.9, 881.4, loot = "9523:55:q,12470:18.7", rare = true },
		},
	},
	-- one instance, four wings: one page each (the game's subzone picks the page when it can)
	[189] = {
		name = "Scarlet Monastery",
		paper = {
			sheets = {
				{ name = "Graveyard", ui = 302, art = "Interface\\WorldMap\\scarletmonastery\\scarletmonastery1_", top = 2030.18, left = 1567.97, w = 619.98,
					mask = "z0J/N6B6Y/K9B66AI/K9B66AI/K94D6AI/K93F5AI/KR5AI/KR96I/SJX/SJX/S617c/S6k/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/Y7d/Y7d/Y7d/G5D715X/EB9716W/EB962649J/EE66261C658/BH2A2J586/BH258I586/BH258I586/BH258I586/BH2Y286/EE2I1F367/EB996FG/EB996FG/G6C98DG/G5D98DG/Y7BCG/Y7H6G/w7F/w7F/w7F/w7F/w7F/x5G/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J" },
				{ name = "Library", ui = 303, art = "Interface\\WorldMap\\scarletmonastery\\scarletmonastery2_", top = 307.37, left = -162.27, w = 320.19,
					mask = "z0J/79F736X/7AE727X/7AE727X/7C5E28W/7F2E2887H/7F2O4C15A/9D2826264J9/9D2826354K8/9D2826BL8/9DB7AM8/9BB9AM8/9BB9AM8/9BB9AM8/9BB9AM8/D7B9C82A8/D7C8D72A8/D7E6MA8/D79BMA8/D79B16EB8/D79B16EB8/D79B16EB8/D79B16EB8/D88B16EB8/DR16EC7/DRLC7/DRKD7/DRKD7/DRKD7/DRKD7/DB49NC8/DB4AMB9/I55BLB9/I55CKC8/I64CKD7/IMKD7/IMKE6/IMKE6/ILLE6/IGQE6/IFRE6/M5XE6/yE6/yE6/yE6/zC7/z017B/z0J/z0J/z0J/z0J/z0J/z0J/z0J" },
				{ name = "Armory", ui = 304, art = "Interface\\WorldMap\\scarletmonastery\\scarletmonastery3_", top = 2009.10, left = 50.27, w = 612.69,
					mask = "z0J/IA7828R/DF7918R/CG7918D86/CG3D18D86/CW18D86/CW18D86/CPA66F6/H52DB53I6/ODICD/OCFGD/O7KGD/pGD/pGD/pCH/pCH/pCH/rAH/rDE/rDE/rDE/rDE/rDE/sCE/rDE/rDE/rDE/rDE/rDE/rDE/rCF/pCH/pCH/pCH/pCH/pCH/pCH/q8K/n9M/n9M/n9M/n9M/n9M/n9M/n9M/n9M/n9M/n9M/mAM/mAM/m5R/m5R/m5R/z0J" },
				{ name = "Cathedral", ui = 305, art = "Interface\\WorldMap\\scarletmonastery\\scarletmonastery4_", top = 1281.29, left = 1743.99, w = 703.30,
					mask = "z0J/P5N9I/O7LAI/O765AAI/O7669AI/OA189AI/OA189AI/S618b/S618b/S618b/S617c/aBX/aCW/bBW/bBW/g6W/g6W/15z0D/16z0C/19z09/19z09/1Bz07/1Bz07/1BK7f/2AJ827W/2DF927W/2DF927W/2DF927W/2DFIW/5BE51BX/B5K8a/B5E518a/B5EEa/97EEa/95G61AX/1625GHX/1715HGX/1715MBX/17SBX/17QDX/17QAa/Q62Aa/PJa/OLZ/OLZ/OLZ/OLZ/OLZ/Q666a/Q6m/Q6m/Q6m/Q6m/z0J" },
			},
			place = { ["1687,1050"] = { 1 }, ["1787,1124"] = { 1 }, ["1797,1283"] = { 1 }, ["1800,1240"] = { 1 }, ["1820,1417"] = { 1 }, ["254,-207"] = { 2 }, ["120,-261"] = { 2 }, ["148,-429"] = { 2 }, ["1608,-319"] = { 3 }, ["1965,-432"] = { 3 }, ["853,1319"] = { 4 }, ["1159,1354"] = { 4 }, ["1154,1398"] = { 4 }, ["1202,1399"] = { 4 } },
		},
		pages = {
			{ name = "Graveyard", tex = "Interface\\AddOns\\MapPal\\Maps\\SM_Graveyard", px = 1024, top = 2047.5, left = 1495.0, ypp = 0.522461,
				zones = { "Chamber of Atonement", "Forlorn Cloister", "Honor's Tomb" },
				spots = {
					{ "Entrance", 1687.3, 1050.1, "door" },
					{ "Interrogator Vishas", 1786.5, 1124.4, loot = "7682:10,5805:2:q" },
					{ "Haunting Phantasm", 1797.2, 1283.1 },
					{ "Rare: Azshir, Ironspine or the Fallen Champion", 1800.0, 1240.0, loot = "7708:33.3,7709:33.3,7731:33.3,7686:33.3,7687:33.3,7688:33.3,7689:33.3,7690:33.3,7691:33.3", rare = true },
					{ "Bloodmage Thalnos", 1820.3, 1416.7, loot = "7684:50,7685:50" },
				} },
			{ name = "Library", tex = "Interface\\AddOns\\MapPal\\Maps\\SM_Library", px = 1024, top = 375.0, left = -130.0, ypp = 0.341797,
				zones = { "Huntsman's Cloister", "Gallery of Treasures", "Athenaeum" },
				spots = {
					{ "Entrance", 253.7, -206.6, "door" },
					{ "Houndmaster Loksey", 119.9, -260.9, loot = "7756:60,7710:10,5805:2:q" },
					{ "Arcanist Doan", 148.3, -428.7, loot = "7711:25,7712:25,7713:25,7714:25,5805:2:q" },
				} },
			{ name = "Armory", tex = "Interface\\AddOns\\MapPal\\Maps\\SM_Armory", px = 1024, top = 2010.0, left = -135.0, ypp = 0.478516,
				zones = { "Training Grounds", "Footman's Armory", "Crusader's Armory", "Hall of Champions" },
				spots = {
					{ "Entrance", 1608.1, -318.9, "door" },
					{ "Herod", 1965.1, -431.6, loot = "7718:35,7719:35,7717:15,10330:15,5805:2:q" },
				} },
			{ name = "Cathedral", tex = "Interface\\AddOns\\MapPal\\Maps\\SM_Cathedral", px = 1024, top = 1250.0, left = 1617.5, ypp = 0.444336,
				zones = { "Chapel Gardens", "Crusader's Chapel" },
				spots = {
					{ "Entrance", 853.2, 1319.2, "door" },
					{ "High Inquisitor Fairbanks", 1158.9, 1354.3, loot = "19507:33.3,19508:33.3,19509:33.3" },
					{ "Scarlet Commander Mograine", 1153.9, 1398.4, loot = "7726:40,7723:22.5,7724:22.5,10330:15,5805:2:q" },
					{ "High Inquisitor Whitemane", 1202.1, 1399.1, loot = "7720:40,7722:40,7721:20,5805:2:q" },
				} },
		},
	},
	-- first indoor map: drawn from the cave's own 3D floors (tools/maps/plan.py), lighter = higher,
	-- lava left off the floor, dashed edges where a path runs underneath
	[389] = {
		name = "Ragefire Chasm", tex = "Interface\\AddOns\\MapPal\\Maps\\RagefireChasm", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 213, art = "Interface\\WorldMap\\ragefire\\ragefire1_", top = 39.62, left = 452.87, w = 738.86,
					mask = "z0J/98G94BN/8C7G3CM/4G2bL/4G2cK/4G2cK/4G2cK/4F365RK/4DKNK/aMM/76MC1AM/67MNM/5AKNM/3CKNM/3CKNM/3CKNM/2DKNM/2DKNM/2DKOL/2AEXL/2G6ZL/2G5aL/2G5aL/2G4bL/2G4bL/28353cL/28353cL/2G3cL/2G2dL/2G2Q2BL/2G2Q2CK/2G2Q2DJ/3F2Q2DJ/3F2Q1EJ/3E4O2EJ/4C5O2617J/5B5N3626J/2E5M46R/1F5M55R/17274Lc/17274Kd/17274If/17292Gh/2ag/6Wg/6Wg/6Wg/6B2Jg/892Jg/983Ig/975Gh/NDi/P7m/z0J" },
			},
		},
		top = 15.742, left = 301.027, ypp = 0.424805,
		key = {
			{ 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" },
			{ text = "Dashed edge: a path runs underneath" },
		},
		spots = {
			{ "Stairs", -87.0, -34.8, "stairs", up = "north", climb = 13 },
			{ "Ramp", -305.2, -9.9, "stairs", up = "west", climb = 12 },
			{ "Stairs", -237.2, 181.8, "stairs", up = "southeast", climb = 10 },
			{ "Ramp", -159.7, 13.2, "stairs", up = "north", climb = 10 },
			{ "Stairs", -300.9, 234.4, "stairs", up = "west", climb = 8 },
			{ "Stairs", -248.8, 77.6, "stairs", up = "west", climb = 5 },
			{ "Stairs", -275.2, 110.7, "stairs", up = "northeast", climb = 4 },
			{ "Entrance", 0.8, -8.2, "door" },
			{ "Oggleflint", -147.5, 38.7 },
			{ "Taragaman the Hungerer", -244.7, 150.1, loot = "14540:100:q,14148:40,14149:40,14145:20" },
			{ "Jergosh the Invoker", -376.8, 209.2, loot = "14147:40,14150:40,14151:20" },
			{ "Bazzalan", -384.9, 146.0 },
		},
	},
	-- 1.17.0: the rest, drawn the same way (tools/maps/gen_dungeons.py). Where one map would hide
	-- too much under itself, one page per floor (others a faint shadow) or per wing; floor = z range.
	[34] = {
		name = "The Stockade", tex = "Interface\\AddOns\\MapPal\\Maps\\Stockade", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 225, art = "Interface\\WorldMap\\thestockade\\thestockade1_", top = 220.63, left = 189.82, w = 378.15,
					mask = "z0J/b6b/T537a/TFa/I74F35S/H84F35S/H84F35S/77385D45S/6A187B45S/6A1E58a/6S28a/6T1845R/6H1B184BL/6G1C184CK/8R184C36B/EL265C37A/BQ191C28A/BQ1M28A/AR1L38A/AR1N18A/A92G1N18A/A91I1M18A/A82f17B/A82f25C/A73f388/B54b797/Kh197/QB3X7/R78V7/ba7/bC6I7/bC69G/bC68H/a9A7I/ZAA7I/YCA6I/WGW/WHV/VIV/VIV/VIV/VIV/VIV/VIV/VIV/VIV/WGW/YCY/ZAZ/ZAZ/a8a/z0J/z0J/z0J" },
			},
		},
		top = 274.391, left = 155.198, ypp = 0.30127,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", 49.0, 0.5, "door" },
			{ "Targorr the Dread", 159.6, 1.3, loot = "3630:100:q" },
			{ "Kam Deepfury", 142.6, -71.9, loot = "3640:100:q,2280:1.18" },
			{ "Hamhock", 105.5, -105.8 },
			{ "Bazil Thredd", 92.0, -134.4, loot = "2926:100:q,2909:80:q" },
			{ "Dextren Ward", 166.8, 134.8, loot = "3628:100:q,2909:40:q" },
			{ "Bruegal Ironknuckle", 160.1, 45.7, loot = "2909:80:q,2941:33.3,2942:33.3,3228:33.3", rare = true },
		},
	},
	[43] = {
		name = "Wailing Caverns", tex = "Interface\\AddOns\\MapPal\\Maps\\WailingCaverns", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 279, art = "Interface\\WorldMap\\wailingcaverns\\wailingcaverns1_", top = 214.17, left = 560.53, w = 936.48,
					mask = "z0J/U557K67/T648EE5/T648DF5/LG28DI2/LG29CI2/KI19CI2/KI19CI2/965I19D52A2/6B3I19L92/5D2I15Q73/3F2Hh/2G2Hh/1H1Jg/1cf/1ed/1ed/1fc/1ha/1nU/1oT/1oT/1pS/2qQ/2qQ/2rP/3rO/4qO/4sM/4D6aL/4D7aK/4D8C1NJ/7AMNI/89LOI/97MPH/A5NPH/cPH/cC49H/dE28H/dE19H/P59E19H/P59OH/P59OH/P59OH/P59NI/P59NI/dNI/dNI/dMJ/dB18L/eAU/e8W/f7W/z0J" },
			},
		},
		top = 357.93, left = 543.0, ypp = 0.895752,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Ramp", 2.5, 438.6, "stairs", up = "southeast", climb = 25 },
			{ "Ramp", -354.2, 249.8, "stairs", up = "south", climb = 20 },
			{ "Stairs", -191.5, 257.5, "stairs", up = "north", climb = 16 },
			{ "Ramp", -322.6, 314.1, "stairs", up = "southwest", climb = 15 },
			{ "Ramp", -8.5, 467.4, "stairs", up = "north", climb = 13 },
			{ "Ramp", -329.2, 293.6, "stairs", up = "southwest", climb = 12 },
			{ "Stairs", -359.3, 213.1, "stairs", up = "south", climb = 8 },
			{ "Stairs", -221.0, 235.3, "stairs", up = "northwest", climb = 6 },
			{ "Stairs", -193.1, -267.0, "stairs", up = "northeast", climb = 6 },
			{ "Stairs", -93.0, 207.1, "stairs", up = "southwest", climb = 5 },
			{ "Entrance", -158.4, 131.6, "door" },
			{ "Lord Cobrahn", -151.1, 414.4, loot = "9738:100:q,6465:60,6460:20,10410:20" },
			{ "Kresh", -64.4, 319.1, loot = "6443:80:q,13245:10" },
			{ "Lord Pythas", 36.8, -241.1, loot = "9740:100:q,6473:60,6472:40" },
			{ "Skum", -283.6, -310.9, loot = "6443:80:q,6448:50,6449:50" },
			{ "Lord Serpentis", -118.8, -25.1, loot = "9741:100:q,5970:25,6459:25,6469:25,10411:25" },
			{ "Verdan the Everliving", -81.9, 32.3, loot = "6443:80:q,6630:40,6631:40,6629:20" },
			{ "Deviate Faerie Dragon", 4.0, -48.8, loot = "6443:80:q,5243:50,6632:50", rare = true },
			{ "Disciple of Naralex", -135.0, 125.4 },
			{ "Mutanus the Devourer", 150.9, 262.8, late = true, tip = "Event: comes while the Disciple wakes Naralex." },
			{ "Lady Anacondra", -54.4, 269.7, late = true, tip = "Approximate spot" },
		},
	},
	[48] = {
		name = "Blackfathom Deeps", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackfathomDeeps", px = 1024,
		paper = {
			sheets = {
				{ name = "Upper caves", ui = 221, art = "Interface\\WorldMap\\blackfathomdeeps\\blackfathomdeeps1_", top = -87.67, left = 502.92, w = 884.22,
					mask = "z0J/LB15GAG/LIFAG/LKDAG/LLCAG/LLCAG/LLCAG/OIc/O828c/P745P59/P7X69/P6Y69/zA9/m57B9/l76B9/l766E/5618R766E/5GKD65F/5G27254DQ/5W49I57/5jI57/5jI57/5jA5357/5jA5357/6iA5F/6iA5F/7hA5F/BO3AW/EM2BI58/EM2BH86/EN1BH95/EZH95/EZH95/FN1AH95/EbF95/EP2BH74/DQ3AI64/DQ49I64/DQ67I64/DP77I64/DKD6I55/DKE5S/DIn/FGB5X/L998X/LD58X/NB58X/NB58X/NB58X/R758X/R6l/z0J/z0J/z0J" },
				{ name = "Moonshrine and Aku'mai", ui = 222, art = "Interface\\WorldMap\\blackfathomdeeps\\blackfathomdeeps2_", top = -337.67, left = 302.92, w = 884.22,
					mask = "z0J/N6p/KE891AI/KF791AI/KF791AI/KF791AI/KF791AI/K915L6I/z0J/S5l/S5l/P8l/O9l/OAk/OCi/OCi/OCi/PBi/R9i/S7j/S7L5J/S7ICF/S7ICF/R8ICF/R8ICF/R7JCF/R7JCF/R6K9I/NAL6K/NBK6K/NDJ5K/MFI5K/MGg/MIe/MJd/MRV/NQV/NQV/NQV/LSV/LSV/LVG66/LV454A5/LD1H463A5/MC1R3A5/R71R3A5/S52R3A5/ZD1D765/ZC2D765/bA2C865/c845E65/z0J/z0J/z0J" },
				{ name = "The Forgotten Pool", ui = 223, art = "Interface\\WorldMap\\blackfathomdeeps\\blackfathomdeeps3_", top = -687.67, left = 2.93, w = 284.23,
					mask = "z0J/N6p/KE891AI/KF791AI/KF791AI/KF791AI/KF791AI/K9158946I/gBR/eEQ/dGP/R92HP/QB1HP/PC1OI/NE1OI/MeI/LfI/KgI/JK1LJ/JK1HN/IK2IM/HL2IM/HL2IM/GM2IM/GL3IM/FL5HM/FL3JM/FK1MM/FhM/FgN/FgN/FfO/FeP/FcR/FZU/FYV/IUW/ISY/IQa/IKg/FIl/FHm/FHm/FHm/FGn/FEp/GEo/GEo/HDo/ICo/N7o/O6o/P5o/z0J" },
			},
			place = { ["-150,107"] = { 1 }, ["-442,212"] = { 1 }, ["-300,414"] = { 1 }, ["-413,41"] = { 1 }, ["-456,-40"] = { 2 }, ["-819,-156"] = { 2 }, ["-747,-169"] = { 2, 3 }, ["-848,-454"] = { 2 } },
		},
		top = -23.218, left = 429.132, ypp = 0.896484,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Stairs", -500.0, -13.9, "stairs", up = "east", climb = 5 },
			{ "Entrance", -150.2, 106.6, "door" },
			{ "Ghamoo-ra", -442.4, 211.8, loot = "6908:60,6907:40" },
			{ "Lady Sarevess", -299.9, 413.8, loot = "5952:80:q,888:40,11121:40,3078:20" },
			{ "Gelihast", -412.7, 40.9, loot = "6905:50,6906:50" },
			{ "Lorgus Jett", -455.8, -40.3 },
			{ "Baron Aquanis", -762.5, -69.1, late = true, tip = "Event: Horde only, touch the Fathom Stone in the water." },
			{ "Twilight Lord Kelris", -818.8, -155.6, loot = "5881:100:q,1155:60,6903:40" },
			{ "Old Serra'kis", -746.7, -169.4, loot = "6901:40,6902:30,6904:30" },
			{ "Aku'mai", -848.4, -453.9, loot = "6910:40,6911:40,6909:20" },
		},
	},
	[36] = {
		name = "The Deadmines", tex = "Interface\\AddOns\\MapPal\\Maps\\Deadmines", px = 1024,
		paper = {
			sheets = {
				{ name = "The mine", ui = 291, art = "Interface\\WorldMap\\thedeadmines\\thedeadmines1_", top = 35.33, left = -237.36, w = 559.26,
					mask = "z0J/m5R/SC86Q/SC8AM/J72C8AM/JL8AM/JL8FH/IM8FH/IAMDH/IAMDH/GCS7H/GAU8G/GAU9F/FBUAE/FCV8464/FCV9364/FCV9274/FGRI4/GGQJ3/IFSG3/HGSG3/HGSG3/HGNL3/HGNK4/HFOB274/JDO6855/JA86D6369/K986L79/KNL79/LM75979/LS15979/NH3615979/NQ15A69/NQ15A69/NQG69/OQF69/QQD69/QF1AS/RE1BR/VA1BR/V84AR/VC19R/VD18R/VOP/WOO/WOO/WOO/WOO/WOO/WOO/WOO/XB38P/X796P/z0J" },
				{ name = "Ironclad Cove", ui = 292, art = "Interface\\WorldMap\\thedeadmines\\thedeadmines2_", top = 65.33, left = -517.36, w = 499.26,
					mask = "z0J/j6T/T887S/T88AP/T88CN/TTM/TVK/QYK/PZK/PaJ/PaJ/PaJ/PaJ/PaJ/PaJ/Pa766/QZ766/QZ766/QZ766/QY866/Md766/MdJ/MdJ/MdJ/IhJ/HiJ/GjJ/Fk36A/Ek46A/Dl46A/8G2Y4A6/7H2Y4C4/7G4X4C4/6H5W4C4/68357V6A4/68GU6A4/59GT7A4/3CFS8A4/3DEQAA4/2GDOB95/2GAPAC5/2GANAD6/2GAJED6/2GAGHD6/2GAEJI1/2GACLI1/2GACLI1/2GF7MH1/3FF7QD1/3EH6QD1/4CoC2/69p77/z0667/z0J" },
			},
			place = { ["-15,-385"] = { 1 }, ["-192,-453"] = { 1 }, ["-153,-532"] = { 1 }, ["-309,-509"] = { 1 }, ["-178,-577"] = { 2 }, ["-23,-797"] = { 2 }, ["-64,-833"] = { 2 }, ["-87,-820"] = { 2 }, ["-69,-850"] = { 2 }, ["-108,-660"] = { 2 } },
		},
		top = 186.833, left = -338.417, ypp = 0.609375,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", -14.6, -385.5, "door" },
			{ "Rhahk'Zor", -191.7, -453.2, loot = "872:5" },
			{ "Miner Johnson", -153.1, -532.1, loot = "5443:49.2,5444:49.2", rare = true },
			{ "Sneed's Shredder", -309.3, -508.9, loot = "7365:100:q,1937:10" },
			{ "Gilnid", -178.0, -576.7, loot = "5199:55,1156:45" },
			{ "Mr. Smite", -22.8, -797.3, loot = "5192:40,5196:40,7230:20" },
			{ "Captain Greenskin", -64.1, -832.9, loot = "5201:40,5200:30,10403:30" },
			{ "Edwin VanCleef", -87.4, -819.9, loot = "3637:100:q,5193:30,5202:30,5191:20,10399:20" },
			{ "Cookie", -69.3, -850.1, loot = "5197:65,5198:35,11982:6.01" },
			-- an event is a stop of its own: the way on is shut until it's done (spot = the Defias Cannon)
			{ "Blow open the Iron Clad Door", -107.6, -659.7, "event", tip = "Pick up Defias Gunpowder from the crate just before, then use it on the Defias Cannon here: it blasts the Iron Clad Door open. A rogue can pick the lock instead." },
		},
	},
	[47] = {
		name = "Razorfen Kraul", tex = "Interface\\AddOns\\MapPal\\Maps\\RazorfenKraul", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 301, art = "Interface\\WorldMap\\razorfenkraul\\razorfenkraul1_", top = 2349.64, left = 2058.92, w = 736.45,
					mask = "z0J/P5O5L/L9259539H/L9259539H/L9259539H/L9259539H/L8359539H/L5V6H/z0J/z0J/z0J/hAR/F7379CR/D9388C45I/CL8C36I/CL8C39F/CL8A1GC/CL8X6/CGDY5/DFDY5/AHEZ4/A63BCY4/A63G152X4/7Y2X4/7Y2X4/7Y2X4/7Y2W5/6X5U6/5Y6D1D8/5Y6D2C8/5Y7C2C8/5Y7Q8/5F2H184J9/7C4547185FC/4FE6185FC/38T85FC/38T85DE/38T85CF/38T85AH/38gAH/46l6H/z0J/u6I/t7I/t7I/t7I/t7I/A9a7I/A9a7I/A9z/A9z/A9z/z0J/z0J" },
			},
		},
		top = 2402.891, left = 2040.673, ypp = 0.63208,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", 1942.3, 1544.2, "door" },
			{ "Aggem Thorncurse", 2082.3, 1463.5, loot = "5825:10:q" },
			{ "Death Speaker Jargba", 2146.4, 1411.2, loot = "5825:10:q,6682:40,6685:40,2816:20" },
			{ "Overlord Ramtusk", 2203.1, 1640.0, loot = "5825:10:q,6686:60,6687:40" },
			{ "Agathelos the Raging", 1994.4, 1976.4, loot = "6690:60,6691:40" },
			{ "Charlga Razorflank", 2190.4, 1864.3, loot = "5792:100:q,5793:100:q,5825:10:q,6693:40,6694:40,6692:20" },
			{ "Roogug", 2143.0, 1581.6, loot = "6841:100:q,5825:10:q" },
			{ "Blind Hunter", 2200.8, 1978.2, loot = "6695:33.3,6696:33.3,6697:33.3", rare = true },
			{ "Earthcaller Halmgar", 2118.6, 1695.3, loot = "5825:10:q,6688:50,6689:50", rare = true },
		},
	},
	[129] = {
		name = "Razorfen Downs", tex = "Interface\\AddOns\\MapPal\\Maps\\RazorfenDowns", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 300, art = "Interface\\WorldMap\\razorfendowns\\razorfendowns1_", top = 2682.55, left = 1279.94, w = 709.05,
					mask = "z0J/i825L/K6ENH/K6ENH/K6EOG/IBBOG/IC4UG/IOCAG/HQBAG/HQB9H/HQB9H/HY28J/HY2CF/HY2CF/IX2CF/IX2CF/KZ2BC/MX2B156/MP172I5/LY2J4/KA2N5G4/K93P3G4/K85P2G4/K86O2G4/IA4i4/HA5i4/Hw5/Gj1D5/Fa461D5/Fa462C5/FaDB5/FSO85/F53KO85/F53KO76/PNW/OPV/OG27V/OG27V/OG18V/OG18V/OG17W/PNW/RKX/RJY/RHa/RHa/S726b/z0J/z0J/z0J/z0J/z0J/z0J/z0J" },
			},
		},
		top = 2714.792, left = 1125.11, ypp = 0.487061,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", 2593.7, 1111.2, "door" },
			{ "Mordresh Fire Eye", 2466.6, 671.4, loot = "10769:33.3,10770:33.3,10771:33.3" },
			{ "Tuten'kash", 2520.5, 861.6, late = true, tip = "Event: ring the gong three times." },
			{ "Glutton", 2468.7, 1006.8, loot = "10772:50,10774:50" },
			{ "Ragglesnout", 2364.8, 904.5, loot = "10767:40,10768:40,10758:20", rare = true },
			{ "Amnennar the Coldbringer", 2403.4, 960.9, loot = "10420:100:q,10761:20,10762:20,10763:20,10764:20,10765:20" },
			{ "Lady Falther'ess", 2583.2, 695.9, loot = "23177:50,23178:50", rare = true }, -- Scourge Invasion only
		},
	},
	[70] = {
		name = "Uldaman", tex = "Interface\\AddOns\\MapPal\\Maps\\Uldaman", px = 1024,
		paper = {
			sheets = {
				{ name = "Uldaman", ui = 230, art = "Interface\\WorldMap\\uldaman\\uldaman1_", top = 204.31, left = 645.12, w = 893.67,
					mask = "z0J/T6j/SCe/SC9686B/SC4D58A/SC4D5B7/I64C4E4C6/I73C4E4C6/I82C4E4C6/IM4E6A6/ES3D2E6/EV176E7/EVDF7/EVCI5/EVBJ5/EVBK4/EVBK4/ESEK4/IOEK4/IOED164/IOGA354/IOFAD/KMF7G/KNEBC/LMECB/LMEDA/LMK7A/LMK7A/NJL7A/NIM89/KL37B99/KL1D4C9/KL1D2E9/K53R2E9/K52D1E1L3/K52S1D173/K51p3/K51p3/K51p3/K51p3/Qp3/Qp3/Qp3/RS1C183/TA2D29483/U94B28583/hB27665/fD36H/f976H/f9U/f9U/f9U/h7U/z0J" },
				{ name = "Khaz'goroth's Seat", ui = 231, art = "Interface\\WorldMap\\uldaman\\uldaman2_", top = 270.61, left = 545.12, w = 492.57,
					mask = "z0J/z0J/z0J/n686B/iD58A/iD5B7/iE4C6/iE4C6/iE4C6/iE6A6/jD6A6/k7R/z0J/z0J/z0J/k8Q/k8Q/k8Q/46a8Q/46VDQ/46SFR/46SIO/46RJO/46RKN/46RKN/46QLN/46QLN/aLN/aMM/aMM/bLM/bLM/dJM/65TIM/56TGO/56WCP/56WBQ/56X9R/56Z5T/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J" },
			},
			place = { ["-213,382"] = { 1 }, ["-229,46"] = { 1 }, ["-226,161"] = { 1 }, ["-353,117"] = { 1 }, ["-164,388"] = { 1 }, ["-38,221"] = { 1 }, ["-10,415"] = { 1 }, ["57,455"] = { 1 }, ["104,272"] = { 1, 2 } },
		},
		top = 188.805, left = 531.293, ypp = 0.547119,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Back entrance", -212.9, 382.4, "door" },
			{ "Entrance", -228.9, 46.1, "door" },
			{ "Revelosh", -225.6, 161.2, loot = "9387:25,9388:25,9389:25,9390:25" },
			{ "Baelog, Eric and Olaf", -353.0, 117.2, loot = "9401:10" },
			{ "Obsidian Sentinel", -163.8, 388.0, loot = "8053:100:q" },
			{ "Ancient Stone Keeper", -38.4, 221.3, loot = "9410:50,9411:50" },
			{ "Galgann Firehammer", -10.4, 414.7, loot = "11311:40,9412:20,9419:20,11310:20" },
			{ "Grimlok", 56.7, 455.3, loot = "7670:100:q,9414:40,9415:40,9416:20" },
			{ "Archaedas", 104.3, 272.3, loot = "7672:100:q,11118:60,9413:20,9418:20" },
			{ "Ironaya", -235.7, 309.6, late = true, tip = "Behind the sealed door: Staff of Prehistoria opens it." },
		},
	},
	[349] = {
		name = "Maraudon", tex = "Interface\\AddOns\\MapPal\\Maps\\Maraudon", px = 1024,
		paper = {
			sheets = {
				{ name = "Outer caves", ui = 280, art = "Interface\\WorldMap\\maraudon\\maraudon1_", top = 1200.00, left = 147.50, w = 975.00,
					mask = "z0J/O6BB9A9/N7BB9A9/N7BC8A9/N7BC8A9/N7BC8A9/N7362C999/N82M78A/OV86B/OVP/PUP/PUP/KZP/AjP/9jQ/8hT/8hT/8hT/8dX/8aa/8dX/8dX/9dC6E/BdA7D/Dc97D/Be97D/Bf87D/Bf69D/BtE/BsF/BsF/CrF/CrF/CrF/CrF/CrF/Gc28G/Gc19G/Gc19G/FnG/FnG/FjK/FQ1EO/FQ1536O/GTZ/GVX/GVX/GVX/GVX/GVX/GQc/GKi/HGl/z0J" },
				{ name = "Earth Song Falls", ui = 281, art = "Interface\\WorldMap\\maraudon\\maraudon2_", top = 883.33, left = 478.75, w = 1637.50,
					mask = "z0J/a726T/F68E26T/F68E27S/F95E27S/F95E27S/EB4D37S/DC5B56S/DDL5S/DEr/DEr/DEr/DEr/DFq/9Lo/8NP5J/6PP5J/6PP5J/6PP5J/6PP5J/6Np/6Oo/6U35a/6c8646C/6c8646C/6f5GC/6f5GC/6f5GC/6f5GC/7e96I/Ba96I/CZX/GVX/GVX/GVX/FWX/FWX/EYW/EYW/DZW/DaV/DaV/DaV/DaV/DaV/DaV/EZV/EZV/FXW/GWW/H68HW/W646W/W646W/z0J" },
			},
			place = { ["755,-618"] = { 1 }, ["1017,-458"] = { 1 }, ["1130,-191"] = { 1 }, ["979,-10"] = { 1 }, ["749,-220"] = { 1, 2 }, ["726,78"] = { 2 }, ["357,-185"] = { 2 }, ["135,-314"] = { 2 }, ["42,-66"] = { 2 }, ["28,83"] = { 2 }, ["632,-92"] = { 1 } },
		},
		top = 1173.138, left = 493.126, ypp = 1.305176,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Ramp", 293.5, -141.2, "stairs", up = "northeast", climb = 23 },
			{ "Ramp", 205.2, -128.1, "stairs", up = "northwest", climb = 22 },
			{ "Ramp", 182.9, -383.4, "stairs", up = "north", climb = 14 },
			{ "Ramp", 986.0, -346.0, "stairs", up = "southeast", climb = 14 },
			{ "Ramp", 813.7, -131.0, "stairs", up = "south", climb = 11 },
			{ "Ramp", 397.2, 143.4, "stairs", up = "north", climb = 10 },
			{ "Ramp", 369.1, 197.4, "stairs", up = "south", climb = 10 },
			{ "Ramp", -54.0, -376.5, "stairs", up = "west", climb = 10 },
			{ "Stairs", 780.5, -102.3, "stairs", up = "north", climb = 4 },
			{ "Purple crystal entrance", 755.1, -617.7, "door" },
			{ "Orange crystal entrance", 1016.8, -458.5, "door" },
			{ "Noxxion", 1130.4, -191.3, loot = "17702:100:q,17684:80:q,17744:40,17746:40,17745:20" },
			{ "Razorlash", 978.9, -10.2, loot = "17684:80:q,17748:25,17749:25,17750:25,17751:25" },
			{ "Lord Vyletongue", 748.9, -219.6, loot = "17703:100:q,17684:80:q,17752:33.3,17754:33.3,17755:33.3" },
			{ "Celebras the Cursed", 726.1, 78.0, loot = "17684:80:q,17738:33.3,17739:33.3,17740:33.3" },
			{ "Landslide", 356.7, -185.5, loot = "17684:80:q,17734:25,17736:25,17737:25,17943:25" },
			{ "Tinkerer Gizlock", 134.9, -313.7, loot = "17684:80:q,17717:33.3,17718:33.3,17719:33.3" },
			{ "Rotgrip", 42.1, -66.0, loot = "17684:80:q,17728:40,17732:40,17730:20" },
			{ "Princess Theradras", 27.9, 83.2, loot = "17684:80:q,17713:25,17714:25" },
			{ "Meshlok the Harvester", 632.1, -92.4, loot = "17684:80:q,17741:33.3,17742:33.3,17767:33.3", rare = true },
		},
	},
	[230] = {
		name = "Blackrock Depths", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackrockDepths", px = 1024,
		top = 1490.672, left = 327.352, ypp = 1.208984,
		-- area names: the game's own room names (WMO group names), at the middle of their rooms
		areas = {
			{ "Detention Block", 394.0, -123.0, -60.0 },
			{ "Halls of the Law", 582.0, -202.0, -69.0 },
			{ "East Garrison", 612.0, -113.0, -44.0 },
			{ "Ring of the Law", 614.0, -226.0, -25.0 },
			{ "Shrine of Thaurissan", 580.0, -265.0, -33.0 },
			{ "Dark Iron Highway", 669.0, 89.0, -22.0 },
			{ "Shadowforge City", 860.0, -264.0, -31.0 },
			{ "West Garrison", 724.0, -9.0, -43.0 },
			{ "The Grim Guzzler", 872.0, -171.0, -44.0 },
			{ "The Domicile", 804.0, -252.0, -40.0 },
			{ "The Black Vault", 826.0, -336.0, -44.0 },
			{ "Hall of Crafting", 952.0, -382.0, -54.0 },
			{ "Chamber of Enchantment", 1006.0, -248.0, -44.0 },
			{ "Mold Foundry", 1153.0, -176.0, -57.0 },
			{ "The Molten Bridge", 1209.0, -418.0, -26.0 },
			{ "The Lyceum", 1316.0, -354.0, -76.0 },
			{ "The Iron Hall", 1381.0, -633.0, -78.0 },
			{ "The Imperial Seat", 1381.0, -778.0, -77.0 },
			{ "The Molten Core", 1077.0, -544.0, -109.0 },
			{ "The Manufactory", 813.0, -7.0, -45.0 },
			{ "Summoners' Tomb", 1251.0, -237.0, -66.0 },
		},
		-- walkthrough notes for stops (quest = only while it's in your log)
		notes = {
			{ "Buy 6 Dark Iron Ale Mugs from Plugger and give them to Private Rocknot first: the bar's back door breaks open. Don't kill patrons or the whole bar turns on you.", at = "Plugger Spazzring" },
			{ "Take Ironfel to the Shrine of Thaurissan and place it there: Franclorn Forgewright gives you the Shadowforge Key.", at = "Fineous Darkvire", quest = 3802, qn = "Dark Iron Legacy" },
			{ "Talk to Doom'rel to start the Seven. The Lyceum and the Summoners' Tomb doors open when all seven are dead.", at = "Doom'rel" },
			{ "In the Lyceum: loot a Shadowforge Torch from a Flamekeeper and light both braziers to open the Iron Hall.", at = "Magmus" },
			{ "Next door is the Ring of Law: stand in its middle to start the arena; the way up opens when the last fighter dies.", at = "Houndmaster Grebmar" },
		},
		-- the game's own parchment map (reference only; uiMaps 242/243, placement from the game's UiMapAssignment)
		paper = {
			sheets = {
				{ name = "Detention Block", ui = 242, art = "Interface\\WorldMap\\BlackrockDepths\\BlackrockDepths1_", top = 1186.68, left = 522.34, w = 1407.06,
					areas = { "Detention Block", "Halls of the Law", "East Garrison", "Ring of the Law", "Dark Iron Highway", "Shadowforge City", "Hall of Crafting" } },
				{ name = "Shadowforge City", ui = 243, art = "Interface\\WorldMap\\BlackrockDepths\\BlackrockDepths2_", top = 1500.01, left = 572.34, w = 1507.06,
					areas = { "Shrine of Thaurissan", "West Garrison", "The Grim Guzzler", "The Domicile", "The Black Vault", "Chamber of Enchantment", "Mold Foundry", "The Molten Bridge", "The Lyceum", "The Iron Hall", "The Imperial Seat", "The Manufactory", "Summoners' Tomb", "The Molten Core" } },
			},
			-- the game's rooms (WMO groups): a mark shows on the sheet that draws its room. The game puts a few
			-- rooms on both sheets; each is listed once here, on the sheet whose art has its boss skull
			rooms = { { "Detention Block", 259, 430, -178, -39 }, { "Detention Block", 278, 452, -233, -140 }, { "Halls of the Law", 500, 555, -232, -164 }, { "Halls of the Law", 511, 667, -298, -217 }, { "Halls of the Law", 554, 675, -217, -110 }, { "Detention Block", 296, 447, -171, -91 }, { "East Garrison", 554, 639, -124, -33 }, { "Halls of the Law", 564, 629, -224, -156 }, { "Ring of the Law", 528, 691, -257, -106 }, { "East Garrison", 579, 590, -146, -104 }, { "Ring of the Law", 596, 642, -309, -231 }, { "Shrine of Thaurissan", 514, 646, -299, -230 }, { "East Garrison", 619, 693, -153, -117 }, { "Dark Iron Highway", 577, 762, -87, 265 }, { "Shadowforge City", 581, 1089, -526, 15 }, { "West Garrison", 651, 741, -22, 64 }, { "Shadowforge City", 828, 959, -342, -205 }, { "The Grim Guzzler", 807, 930, -236, -128 }, { "The Grim Guzzler", 865, 874, -231, -222 }, { "The Grim Guzzler", 832, 856, -143, -121 }, { "The Grim Guzzler", 879, 934, -178, -112 }, { "The Domicile", 745, 830, -325, -240 }, { "The Domicile", 810, 849, -259, -223 }, { "The Domicile", 774, 820, -258, -206 }, { "The Black Vault", 814, 862, -348, -301 }, { "Hall of Crafting", 884, 1020, -449, -315 }, { "Shadowforge City", 892, 902, -339, -328 }, { "Chamber of Enchantment", 933, 970, -237, -200 }, { "Chamber of Enchantment", 926, 1195, -388, -168 }, { "Mold Foundry", 1074, 1233, -242, -111 }, { "The Molten Bridge", 1084, 1333, -559, -277 }, { "The Lyceum", 1260, 1285, -318, -291 }, { "The Lyceum", 1275, 1315, -346, -306 }, { "The Iron Hall", 1346, 1415, -708, -557 }, { "The Imperial Seat", 1332, 1430, -848, -708 }, { "The Molten Core", 1056, 1120, -537, -448 }, { "The Molten Core", 895, 1234, -704, -486 }, { "The Manufactory", 724, 826, -52, 65 }, { "The Manufactory", 826, 870, -1, 45 }, { "The Manufactory", 808, 823, -59, -40 }, { "Summoners' Tomb", 1176, 1327, -322, -151 }, { "The Lyceum", 1275, 1487, -558, -305 }, { "Shadowforge City", 773, 853, -232, -152 }, { "West Garrison", 735, 771, -76, -1 }, { "Detention Block", 402, 586, -170, 39 }, { "The Black Vault", 795, 834, -367, -328 } },
		},
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", 456.9, 34.1, "door" },
			{ "Lord Roccor", 654.6, -172.4, loot = "11129:80:q,11631:25,11632:25,22234:25,22397:25,11630:16" },
			{ "High Interrogator Gerstahn", 310.6, -146.3, loot = "11624:25,11625:25,11626:25,22240:25" },
			{ "Houndmaster Grebmar", 607.7, -174.8, loot = "11623:35,11627:35,11628:15,11629:15" },
			{ "Bael'Gar", 702.4, 184.5, loot = "11802:32,11803:32,11805:18,11807:18" },
			{ "Lord Incendius", 893.5, -267.1, loot = "11126:100:q,21987:100:q,11129:80:q,11764:25,11765:25,11766:25,11767:25,19268:2" },
			{ "Fineous Darkvire", 960.0, -340.9, loot = "10999:100:q,11468:80:q,11839:25,11841:25,11842:25,22223:25" },
			{ "General Angerforge", 652.4, 21.4, loot = "11464:100:q,11468:80:q,11810:20,11816:20,11817:20,11820:20,11821:20" },
			{ "Golem Lord Argelmach", 846.8, 16.3, loot = "11268:100:q,11465:100:q,11468:80:q,11669:30.7,11822:30.7,11823:30.7,11819:8" },
			{ "Phalanx", 847.8, -230.1, loot = "11744:33.3,11745:33.3,22212:33.3" },
			{ "Plugger Spazzring", 888.5, -177.9, loot = "12791:33.3,12793:33.3" },
			{ "Ribbly Screwspigot", 878.5, -167.7, loot = "11313:100:q,11612:34" },
			{ "Ambassador Flamelash", 1009.8, -239.0, loot = "11129:80:q,11812:31,11814:31,11809:20,11832:17,11808:1" },
			{ "Magmus", 1380.7, -659.3, loot = "11746:20,11935:20,22208:20,22395:20,22400:20" },
			{ "Emperor Dagran Thaurissan", 1380.2, -831.6, loot = "11468:80:q,21524:100,11924:20,11928:20,11932:20,11934:20,22207:20,11815:19.8,11930:19.8,11931:19.8,11933:19.8,22204:19.8" },
			{ "Princess Moira Bronzebeard", 1384.6, -831.5, loot = "11468:80:q,22206:100,12553:25,12554:25,12556:25,12557:25" },
			{ "Pyromancer Loregrain", 530.2, -243.9, loot = "11747:26.7,11748:26.7,11749:26.7,11750:20" },
			{ "Warder Stilgiss", 823.4, -342.3, loot = "11782:25,11783:25,11784:25,22241:25" },
			{ "Verek", 821.7, -340.4, loot = "22242:13,11755:12" },
			{ "Doom'rel", 1281.1, -282.2 },
			{ "Panzor the Invincible", 1173.8, -187.8, loot = "11129:80:q,11785:25,11786:25,11787:25,22245:25", rare = true },
			{ "Hurley Blackbreath", 856.1, -149.8, late = true, tip = "Event: comes after you smash three Thunderbrew Lager kegs." },
		},
	},
	[289] = {
		name = "Scholomance", start = 1,
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Scholomance_Upper", px = 1024,
				top = 332.398, left = 249.822, ypp = 0.385986, floor = { 108.2, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the middle floor", 200.0, 114.5, "ramp", to = 2 },
					{ "Stairs down to the middle floor", 77.9, 152.7, "ramp", to = 2 },
					{ "Stairs down to the middle floor", 224.9, 198.1, "ramp", to = 2 },
					{ "Stairs down to the middle floor", 305.2, 93.3, "ramp", to = 2 },
					{ "Stairs", 222.0, 50.9, "stairs", up = "south", climb = 13 },
					{ "Stairs", 181.3, 50.4, "stairs", up = "north", climb = 13 },
					{ "Stairs", 262.2, 53.6, "stairs", up = "east", climb = 6 },
					{ "Entrance", 190.8, 126.3, "door" },
					{ "Blood Steward of Kirtonos", 164.9, -1.1, late = true },
				},
			},
			{
				name = "Middle floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Scholomance_Middle", px = 1024,
				top = 332.398, left = 249.822, ypp = 0.385986, floor = { 77.2, 108.2 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the upper floor", 200.0, 114.5, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", 77.9, 152.7, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", 224.9, 198.1, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", 305.2, 93.3, "ramp", to = 1, up = true },
					{ "Stairs", 75.5, 122.1, "stairs", up = "east", climb = 14 },
					{ "Stairs", 157.8, 44.2, "stairs", up = "south", climb = 14 },
					{ "Stairs", 80.4, 181.2, "stairs", up = "south", climb = 9 },
					{ "Stairs", 154.5, 198.7, "stairs", up = "west", climb = 7 },
					{ "Stairs", 124.3, 134.4, "stairs", up = "east", climb = 5 },
					{ "Jandice Barov", 268.2, 73.6, loot = "13725:100:q,16701:17,18335:1" },
					{ "Rattlegore", 137.1, 171.7, loot = "18782:40,16711:16,14528:14,14531:14,14537:14,14538:14,14539:14,18686:14" },
					{ "Marduk Blackpool", 150.4, 116.2, loot = "14576:7,18692:7" },
					{ "Vectus", 143.5, 99.1, loot = "14577:7,18691:7" },
					{ "Ras Frostwhisper", -25.1, 141.3, loot = "13626:100:q,13952:16.7,14340:16.7,14487:16.7,14502:16.7,14503:16.7,14522:16.7,14525:16.7,16689:16.7,18693:16.7,18694:16.7,18695:16.7,18696:16.7" },
					{ "Instructor Malicia", 86.7, -2.0, loot = "16710:5,14611:1.11,14612:1.11,14614:1.11,14615:1.11,14616:1.11,14620:1.11" },
					{ "Doctor Theolen Krastinov", 182.2, -95.4, loot = "16684:14,14611:1.11,14612:1.11,14614:1.11,14615:1.11,14616:1.11,14620:1.11,14621:1.11" },
					{ "Lorekeeper Polkelt", 274.9, 1.3, loot = "22206:100,16705:17,14611:1.11,14612:1.11,14614:1.11" },
					{ "Kirtonos the Herald", 309.7, 93.5, late = true, tip = "Event: Blood of Innocents on the brazier calls him." },
				},
			},
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Scholomance_Lower", px = 1024,
				top = 332.398, left = 249.822, ypp = 0.385986, floor = { -9999, 77.2 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "The Ravenian", 103.3, -1.7, loot = "16716:4,14611:1.11,14612:1.11,14614:1.11,14615:1.11" },
					{ "Lord Alexei Barov", 178.7, -91.0, loot = "16722:5,14611:3.7,14612:3.7,14614:3.7,14615:3.7,14616:3.7,14620:3.7,14621:3.7,14622:3.7,14623:3.7,14624:3.7" },
					{ "Lady Illucia Barov", 266.0, 0.9, loot = "14611:1.11,14612:1.11,14614:1.11,14615:1.11,14616:1.11,14620:1.11" },
					{ "Darkmaster Gandling", 180.8, -5.4, late = true, tip = "Event: comes once the six side-room bosses are dead." },
				},
			},
		},
	},
	[109] = {
		name = "Sunken Temple", start = 3,
		paper = {
			sheets = {
				{ name = "", ui = 220, art = "Interface\\WorldMap\\thetempleofatalhakkar\\thetempleofatalhakkar1_", top = -255.17, left = 442.76, w = 695.03,
					mask = "z0J/N5A59BH/NB4C2BH/NB3D2BH/NB3E1BH/NB3E1BH/NB3E1BH/bET/b725T/c5b/M5r/GCB5a/FF96Z/FG59Z/FI2AZ/FW15R/FiL/FiL/ClL/ClL/BmL/BrG/BsF/BsF/BsF/BsF/BsF/BrG/CmK/DpG/DpG/DM3RF/DM3RF/EL271LE/FJ282KE/FG584IE/FF686GE/FE788EE/H7C86GE/a95CI/a957N/a957N/a93BL/aOK/aOK/aOK/bNK/bNK/bNK/bNK/bNK/c91CK/c91CK/z0J" },
			},
		},
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\SunkenTemple_Upper", px = 1024,
				top = -262.241, left = 318.668, ypp = 0.44165, floor = { -68.8, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the middle floor", -387.9, 120.3, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -347.3, 123.0, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -549.7, 184.0, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -534.9, 150.3, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -586.0, 67.6, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -546.1, 68.5, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -382.8, 6.6, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -403.7, 43.0, "ramp", to = 2 },
					{ "Ramp", -497.0, 22.2, "stairs", up = "south", climb = 11 },
					{ "Ramp", -436.5, 168.1, "stairs", up = "north", climb = 11 },
				},
			},
			{
				name = "Middle floor", tex = "Interface\\AddOns\\MapPal\\Maps\\SunkenTemple_Middle", px = 1024,
				top = -262.241, left = 318.668, ypp = 0.44165, floor = { -108.8, -68.8 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the lower floor", -320.4, 70.0, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -368.2, 153.1, "ramp", to = 3 },
					{ "Stairs up to the upper floor", -387.1, 120.3, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -347.3, 123.0, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -549.7, 184.0, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -534.1, 151.0, "ramp", to = 1, up = true },
					{ "Stairs down to the lower floor", -567.0, 151.4, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -566.4, 36.3, "ramp", to = 3 },
					{ "Stairs up to the upper floor", -586.0, 67.6, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -546.1, 69.3, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -382.8, 6.6, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -403.7, 43.0, "ramp", to = 1, up = true },
					{ "Stairs down to the lower floor", -368.4, 25.0, "ramp", to = 3 },
					{ "Stairs", -367.1, 169.7, "stairs", up = "north", climb = 20 },
					{ "Stairs", -352.1, 46.9, "stairs", up = "east", climb = 19 },
					{ "Stairs", -581.9, 144.6, "stairs", up = "west", climb = 19 },
					{ "Stairs", -568.4, 19.8, "stairs", up = "south", climb = 19 },
					{ "Stairs", -367.0, 42.4, "stairs", up = "west", climb = 18 },
					{ "Jammal'an the Prophet", -426.7, -85.7, loot = "6212:100:q,6181:40:q,10806:33.2,10807:33.2,10808:33.2" },
					{ "Ogom the Wretched", -422.4, -90.3, loot = "6181:40:q,10803:33.2,10804:33.2,10805:33.2" },
					{ "Morphaz", -646.5, 122.1, loot = "20019:100:q,20022:100:q,20025:100:q,20085:100:q,10795:6.25,10796:6.25,10797:6.25,12243:6.25,12463:6.25,12464:6.25,12465:6.25,12466:6.25" },
					{ "Hazzas", -649.7, 131.6, loot = "10795:6.25,10796:6.25,10797:6.25,12243:6.25,12463:6.25,12464:6.25,12465:6.25,12466:6.25" },
					{ "Shade of Eranikus", -660.0, -34.0, loot = "10829:39.9,10833:39.9,10835:39.8,10836:39.8,10828:20,10837:20" },
					{ "Avatar of Hakkar", -466.9, 272.3, late = true, tip = "Event: Egg of Hakkar, then put out the four flames." },
				},
			},
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\SunkenTemple_Lower", px = 1024,
				top = -262.241, left = 318.668, ypp = 0.44165, floor = { -9999, -108.8 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the middle floor", -319.6, 70.0, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -352.6, 151.0, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -571.6, 166.0, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -579.1, 45.3, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -368.4, 24.3, "ramp", to = 2, up = true },
					{ "Stairs", -582.2, 145.6, "stairs", up = "west", climb = 20 },
					{ "Stairs", -352.0, 46.4, "stairs", up = "east", climb = 20 },
					{ "Stairs", -568.3, 20.0, "stairs", up = "south", climb = 20 },
					{ "Stairs", -366.5, 169.4, "stairs", up = "north", climb = 19 },
					{ "Stairs", -366.8, 40.1, "stairs", up = "west", climb = 18 },
					{ "Stairs", -567.0, 151.4, "stairs", up = "east", climb = 18 },
					{ "Stairs", -566.4, 36.3, "stairs", up = "northeast", climb = 17 },
					{ "Stairs", -368.2, 153.1, "stairs", up = "southwest", climb = 17 },
					{ "Stairs", -437.5, 95.2, "stairs", up = "north", climb = 15 },
					{ "Entrance", -315.9, 100.2, "door" },
					{ "Spawn of Hakkar", -467.6, -2.2, loot = "10801:50,10802:25" },
					{ "Atal'alarion", -466.5, 95.2, late = true, tip = "Event: step on the six statues in order." },
				},
			},
		},
	},
	[90] = {
		name = "Gnomeregan", start = 1,
		paper = {
			sheets = {
				{ name = "The Hall of Gears", ui = 226, art = "Interface\\WorldMap\\gnomeregan\\gnomeregan1_", top = -180.89, left = 491.90, w = 769.67,
					mask = "z0J/k5T/T5C6S/TB66S/TC47S/TD37S/TD2AQ/UC2AQ/Z72AQ/a62AQ/iAQ/B6SAP/8AS9P/6EQ9P/6EPAP/5FOBP/3HE63CP/3HD72DP/3HCNP/3IAJU/3J8JV/3J7KV/3J7KV/7F7KV/7F7KV/7F7KV/9D7KV/9D9IV/9D7K97F/9D7K97F/9D7A3878F/AC7A396AD/AB8A3A5BC/29198A3A5BC/1A191H3A3DC/1J2H3QC/1J2H3QC/1J2H3QC/1J2E9NC/1I3E9LE/1J5B9LE/7D5BJBE/7D5BO6E/5F5AQ5E/5F5Bi/5C9B46X/5CAA37X/5CB937X/6BC837X/A7D737X/B6E637X/e7X/e7X/z0J" },
				{ name = "Launch Bay", ui = 227, art = "Interface\\WorldMap\\gnomeregan\\gnomeregan2_", top = -200.89, left = 691.90, w = 769.67,
					mask = "z0J/k5T/T5C6S/T7A6S/T7A6S/T7A6S/T7A6S/U6A6S/l5S/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/j9Q/hBQ/hBQ/F9JBQ/CCJCP/CHECP/9LDC18G/8MDC18G/8MDC18G/8MDLG/8MDLG/8T8JG/7V7HI/7V7PA/7a2Q9/7H1I2Q9/7b1Q9/6c3O9/6c4N9/681T5M9/6U266L9/6G2AJI9/AA49KI9/9B1AMHA/9LOGA/9IRFB/9IREC/9Ir/BFs/CEs/H6v/z0J/z0J/z0J" },
				{ name = "Engineering Labs", ui = 228, art = "Interface\\WorldMap\\gnomeregan\\gnomeregan3_", top = -387.55, left = 741.90, w = 869.67,
					mask = "z0J/k5T/T5C6S/T7A6S/T7A6S/T7A6S/T7A6S/FB46A6S/FFH5S/FGn/DIn/DIn/D567n/D567n/D567n/O7n/N8n/N8n/HEn/FGn/FGn/FG16g/FNg/FNS68/GMR78/OER78/OER78/PCS78/PBT78/P9V69/Q895H69/R698F69/RD288D9/RO6E9/RP5E9/RR3E9/QS2F9/QiA/QaI/Q7482FI/Q7482FI/Q7573EI/Q7576AJ/Q757Z/QJZ/QJZ/RHa/RHa/WCa/WCa/Z8b/z0J/z0J/z0J" },
				{ name = "Tinkers' Court", ui = 229, art = "Interface\\WorldMap\\gnomeregan\\gnomeregan4_", top = -357.55, left = 942.67, w = 869.67,
					mask = "z0J/k5T/T5C6S/T7A6S/T7A6S/T7A6S/KGA6S/IIA6S/HGE5S/GIk/GJj/FKj/FKj/FKj/FKj/FKj/FKj/FKj/FKT6A/FKS7A/FKR8A/GJQ9A/GIR9A/HFT8B/IET8B/JCU8B/J8Z7B/K7Z7B/K7Z7B/K5b6C/L5s/L6r/L6r/L6r/L665g/L666f/X6f/X6B5P/X6AAL/Y58DK/lDK/cMK/cMK/cMK/cMK/cMK/iGK/iGK/jFK/mCK/nAL/z0J/z0J/z0J" },
			},
			place = { ["-329,-3"] = { 1 }, ["-734,2"] = { 3 }, ["-471,49"] = { 1 }, ["-549,501"] = { 2 }, ["-889,361"] = { 3 }, ["-531,670"] = { 4 }, ["-671,686"] = { 4 } },
		},
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Gnomeregan_Upper", px = 1024,
				top = -164.722, left = 760.99, ypp = 0.88623, floor = { -187, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the middle floor", -527.3, 219.9, "ramp", to = 2 },
					{ "Entrance", -329.1, -3.2, "door" },
					{ "Grubbis", -525.3, -105.7, late = true, tip = "Event: comes with Blastmaster Emi Shortfuse's escort." },
				},
			},
			{
				name = "Middle floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Gnomeregan_Middle", px = 1024,
				top = -164.722, left = 760.99, ypp = 0.88623, floor = { -273, -187 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the lower floor", -753.1, 422.4, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -656.3, 513.9, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -773.3, 272.4, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -819.8, 168.1, "ramp", to = 3 },
					{ "Stairs up to the upper floor", -527.3, 219.1, "ramp", to = 1, up = true },
					{ "Stairs", -552.3, 158.6, "stairs", up = "west", climb = 8 },
					{ "Stairs", -629.0, 386.1, "stairs", up = "southwest", climb = 8 },
					{ "Stairs", -639.8, 400.3, "stairs", up = "southwest", climb = 8 },
					{ "Stairs", -590.6, 68.6, "stairs", up = "southeast", climb = 7 },
					{ "Train Depot entrance", -733.6, 1.9, "door" },
					{ "Viscous Fallout", -471.4, 48.5, loot = "9454:55,9453:25,9452:20" },
					{ "Electrocutioner 6000", -549.4, 500.9, loot = "9309:5:q,9447:40,9448:40,9446:20" },
					{ "Crowd Pummeler 9-60", -889.1, 360.7, loot = "9309:5:q,9450:60,9449:40" },
				},
			},
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Gnomeregan_Lower", px = 1024,
				top = -164.722, left = 760.99, ypp = 0.88623, floor = { -9999, -273 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the middle floor", -753.1, 423.9, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -654.8, 513.1, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -684.1, 520.6, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -772.6, 272.4, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -820.6, 168.9, "ramp", to = 2, up = true },
					{ "Mekgineer Thermaplugg", -531.3, 670.2, loot = "9299:100:q,9309:5:q,9458:30,9461:30,9459:25,9492:15,4415:2" },
					{ "Dark Iron Ambassador", -670.9, 686.1, loot = "9455:33.3,9456:33.3,9457:33.3", rare = true },
				},
			},
		},
	},
	[33] = {
		name = "Shadowfang Keep", start = 3,
		paper = { -- 1.46: sheets cover our floors (pages), spots placed offline (/tmp/gen33.py, tools/maps/paper/gen_sheets_pages.py)
			sheets = {
				{ name = "Courtyard", ui = 310, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep1_", top = -84.93, left = 2356.20, w = 352.43, pages = { 2, 3 },
					mask = "z0J/OB8FM/NC8GL/NC8GL/NC8GL/NC8GL/NC8GL/N6F636L/O5G536L/s5L/z0J/z0J/Q7l/NAl/MBT6C/MBT6C/MBT6C/MBT6462/MBT6471/MDR6471/CPP6471/CP9975571/CQ8BF71/BR7CG61/BD3D5EL/AE3D4GK/AU4HJ/8A1L4HJ/6C3J4H35B/6B1P1H397/6B1h397/6B1C152L597/6B1I2L597/6B1I2L957/6B1D7KM/6B1D8JM/6B1D8JM/692E8JM/682FAHM/682FEDM/682EGBN/672EJ9N/852EM6N/474Dq/3A19v/3Jw/3Jw/3Jw/3Ix/4Hx/7Dy/9By/C8y/z0J" },
				{ name = "Long hall", ui = 311, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep2_", top = -161.60, left = 2359.98, w = 212.42, pages = { 3 },
					mask = "z0J/z0J/i6U/g8U/g8U/g8U/g8U/g8U/g7V/g6W/W556W/U846W/U935X/U9f/UAe/UAU55/UEP74/VDP74/PJP74/PJO84/PJO84/PIP75/PHQ75/PHQ66/PHc/ODh/OCi/NDi/NDi/NCj/MDj/MCk/LDk/LDk/LDk/LDk/LDk/LCl/LCl/LCl/HEn/HDo/HBq/HBq/HDM5N/HD1F1BM/HgL/HgL/HgL/IfL/N52J28L/r6L/r5M/z0J" },
				{ name = "Tower base", ui = 312, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep3_", top = -91.60, left = 2256.20, w = 152.43, pages = { 1, 2 },
					mask = "z0J/z0J/N5Q5L/N5P6L/N5P7K/N5P8J/N5P8J/r8J/r8J/t6J/i656J/i656J/ZF56J/ZF56J/YG55K/YHT/YJR/XPM/XPM/WQM/WQM/WC1DM/C6EQM/C9BQM/CABON/8ECNN/3M9MO/3M9MO/3M9MO/3M9MO/3N8LP/3N8LP/3NAHR/2OEDR/1PBGR/1PBFS/1PBFS/1PBET/1PBET/2OCDT/2O653AU/2N672AU/2M7729V/2M7729V/3K8GX/3IAGX/3648AFY/D7BFY/D6CFY/VFY/VFY/WEY/WDZ/z0J" },
				{ name = "Tower, lower", ui = 313, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep4_", top = -91.59, left = 2256.20, w = 152.43, pages = { 1, 2 },
					mask = "z0J/z0J/N5Q5L/N5P6L/N5P6L/N5P6L/N5P6L/r6L/s5L/z0J/z0J/X5g/W7f/W7A5Q/V995Q/SC95Q/RD95Q/56FSQ/56FQS/47FRR/47ESR/47DUQ/47DVP/47DVP/47DWO/4D7WO/4D7WO/4D7WO/4D7WO/4D7WO/2ACWO/1ADWO/1ADWO/1ADWO/1ADWO/19FUP/18GSR/37FRS/39EPT/39ENV/48FMV/48GCe/48HAf/48I925Y/48K716Y/48S6Y/48S6Y/57S6Y/56T6Y/f5Y/z0J/z0J/z0J/z0J" },
				{ name = "Tower, upper", ui = 314, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep5_", top = -91.59, left = 2256.20, w = 152.43, pages = { 1, 2 },
					mask = "z0J/z0J/N5Q5L/N5P6L/N5P6L/N5P6L/N5P6L/r6L/s5L/z0J/z0J/z0J/z0J/z0J/z0J/z0J/W5h/QBh/QBh/PCh/PC47W/OD49U/OB6AT/OG1DQ/OG1EP/OG1EP/OG3DO/OG88O/OG88O/O91688O/O9E9O/OE99O/OI3BO/OJ1CO/OVP/PUP/PTQ/PTQ/QQS/QPT/RNU/SCe/TAf/U9f/W7f/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J/z0J" },
				{ name = "Tower top", ui = 315, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep6_", top = -50.26, left = 2279.20, w = 198.43, pages = { 1, 2 },
					mask = "z0J/z0J/N5Q5L/N5P6L/N5JCL/N5IDL/N5HEL/jFK/iII/iLF/iND/iOC/iOC/hPC/hPC/hPC/gQC/gPD/fQD/fPE/eQE/eQE/eQE/eQE/eQE/dQF/dPG/dPG/dOH/cPH/cOI/aQI/aJP/aJP/aJP/aJP/aHR/aGS/aGS/aGS/aGS/bET/bET/bDU/b9Y/a9Z/a9Z/a8a/a8a/a8a/b7a/b6b/b6b/z0J" },
				{ name = "Ramparts", ui = 316, art = "Interface\\WorldMap\\shadowfangkeep\\shadowfangkeep7_", top = -96.60, left = 2296.20, w = 272.43, pages = { 2 },
					mask = "z0J/z0J/N5Q5L/N51I66L/N51I66L/N51I66L/N51I66L/TI66L/UG85L/UGY/d6Z/W526Z/U726Z/U735Z/U7h/U7h/U8g/V7g/W9d/W9d/W9d/W9d/W9d/W965S/X865S/X865S/Z657R/k9P/k9P/kCM/kDL/kDL/mDJ/oBJ/j547J/i665J/i665J/g8U/f9U/bCV/aHR/R62LO/R62MN/R71MN/RUN/RUN/RUN/RUN/TSN/VQN/WPN/dA17N/p5O/z0J" },
			},
			place = { ["-121,2162"] = { 3, 4, 6 }, ["-77,2152"] = { 6 }, ["-223,2259"] = { 1 }, ["-237,2146"] = { 1, 7 }, ["-136,2169"] = { 6 }, ["-192,2125"] = { 1, 7 }, ["-228,2111"] = { 1 }, ["-252,2123"] = { 1 }, ["-203,2258"] = { 1, 2 }, ["-275,2297"] = { 2 } },
		},
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\ShadowfangKeep_Upper", px = 1024,
				top = -48.674, left = 2339.574, ypp = 0.272461, floor = { 137.8, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the middle floor", -162.3, 2192.2, "ramp", to = 2 },
					{ "Wolf Master Nandos", -120.7, 2162.0, loot = "3748:60,6314:40" },
					{ "Archmage Arugal", -76.8, 2152.4, loot = "5442:100:q,6324:40,6392:40,6220:20" },
				},
			},
			{
				name = "Middle floor", tex = "Interface\\AddOns\\MapPal\\Maps\\ShadowfangKeep_Middle", px = 1024,
				top = -48.674, left = 2339.574, ypp = 0.272461, floor = { 89.8, 137.8 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the upper floor", -161.5, 2192.2, "ramp", to = 1, up = true },
					{ "Stairs down to the lower floor", -298.5, 2294.6, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -235.0, 2174.4, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -179.4, 2257.5, "ramp", to = 3 },
					{ "Commander Springvale", -222.6, 2259.4, loot = "3191:50,6320:50" },
					{ "Odo the Blindwatcher", -236.7, 2146.1, loot = "6319:60,6318:40" },
					{ "Fenrus the Devourer", -135.6, 2168.7, loot = "6340:70,3230:30" },
					{ "Deathsworn Captain", -192.0, 2124.5, loot = "6641:60,6642:40", rare = true },
				},
			},
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\ShadowfangKeep_Lower", px = 1024,
				top = -48.674, left = 2339.574, ypp = 0.272461, floor = { -9999, 89.8 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the middle floor", -280.3, 2307.2, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -235.0, 2174.4, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -179.4, 2257.5, "ramp", to = 2, up = true },
					{ "Stairs", -253.0, 2132.3, "stairs", up = "southwest", climb = 6 },
					{ "Stairs", -205.3, 2122.7, "stairs", up = "southwest", climb = 6 },
					{ "Stairs", -192.7, 2139.9, "stairs", up = "west", climb = 5 },
					{ "Entrance", -228.2, 2111.4, "door" },
					{ "Rethilgore", -252.1, 2123.1 },
					{ "Razorclaw the Butcher", -202.6, 2258.0, loot = "6226:45,6633:45,1292:10" },
					{ "Baron Silverlaine", -275.3, 2297.3, loot = "6323:70,6321:30" },
				},
			},
		},
	},
	[229] = {
		name = "Blackrock Spire", start = 2,
		paper = { -- 1.46.1: the game's Lower Spire sheet (blackrockspire3) + its classic Upper Spire sheet (blackrockspire7, no uiMap), same bounds
			sheets = {
				{ name = "Lower Spire", ui = 252, art = "Interface\\WorldMap\\blackrockspire\\blackrockspire3_", top = 304.40, left = 10.59, w = 886.84,
					mask = "z0J/tCD/O8NCD/O8NCD/O8NCD/O919CCD/NO8CD/NOB8E/NOX/NOX/NOX/NOX/NOX/NOX/PRS/OTR/OWO/OWO/OWO/OWO/UQO/UQO/URN/URN/URN/U77DN/R87FN/OH1FN/OXN/OXN/OXN/OXN/PWN/PWN/PE1HN/PB4GO/PB5DQ/OC2ES/ORT/OOW/OOW/OOW/PNW/QMW/QKY/QKY/QA26a/Q9j/Q9j/Q8k/Q7l/z0J/z0J/z0J" },
				{ name = "Upper Spire", art = "Interface\\WorldMap\\blackrockspire\\blackrockspire7_", top = 304.40, left = 10.59, w = 886.84,
					mask = "z0J/tCD/O8NCD/O8NCD/O8NCD/O919CCD/NO8CD/NOB8E/NOX/NOX/NOX/NOX/NOX/NOX/PRS/OTR/OWO/OWO/OWO/OWO/UQO/UQO/URN/URN/URN/U77DN/R87FN/OH1FN/OXN/OXN/OXN/OXN/PWN/PWN/PE1HN/PB4GO/PB5DQ/OC2ES/ORT/OOW/OOW/OOW/PNW/QMW/QKY/QKY/QA26a/Q9j/Q9j/Q8k/Q7l/z0J/z0J/z0J" },
			},
			place = { ["-191,-476"] = { 1 }, ["-23,-486"] = { 1 }, ["145,-258"] = { 2 }, ["87,-554"] = { 2 }, ["37,-286"] = { 2 }, ["141,-249"] = { 2 }, ["78,-227"] = { 1, 2 }, ["-23,-301"] = { 1 }, ["-121,-482"] = { 1 }, ["-135,-566"] = { 1 }, ["-194,-338"] = { 1 }, ["-37,-387"] = { 1 }, ["-50,-298"] = { 1 }, ["-138,-469"] = { 1 }, ["-52,-307"] = { 1 }, ["-59,-321"] = { 1 }, ["-10,-459"] = { 1 }, ["-75,-405"] = { 1 }, ["210,-397"] = { 2 }, ["51,-266"] = { 2 }, ["-24,-392"] = { 1 } },
		},
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackrockSpire_Upper", px = 1024,
				top = 242.699, left = -157.308, ypp = 0.462158, floor = { 77.8, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the middle floor", -224.2, -315.9, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -167.5, -436.0, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -56.2, -372.2, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -56.9, -432.2, "ramp", to = 2 },
					{ "Stairs down to the middle floor", -65.2, -483.9, "ramp", to = 2 },
					{ "Stairs down to the middle floor", 224.3, -273.9, "ramp", to = 2 },
					{ "Stairs", -29.5, -512.7, "stairs", up = "southeast", climb = 8 },
					{ "Stairs", 95.2, -359.0, "stairs", up = "west", climb = 6 },
					{ "Stairs", 185.7, -366.2, "stairs", up = "northwest", climb = 4 },
					{ "Stairs", 52.2, -242.5, "stairs", up = "southwest", climb = 4 },
					{ "Quartermaster Zigris", -191.1, -475.6, loot = "22138:80:q,13252:16,13253:14,12835:10" },
					{ "Overlord Wyrmthalak", -22.6, -486.2, loot = "16786:80:q,13161:20,13162:20,13163:20,16679:20,22321:20,13143:2" },
					{ "Pyroguard Emberseer", 144.6, -258.1, loot = "17322:100:q,21988:100:q,12905:20,12926:20,12927:20,12929:20,16672:20,23320:8" },
					{ "The Beast", 87.4, -554.1, loot = "12709:20,12963:20,12964:20,12965:20,12966:20,12967:20,12968:20,12969:20,16729:20,22311:20,24101:13,19227:5" },
					{ "General Drakkisath", 36.5, -286.0, loot = "16663:100:q,22253:25,22267:25,22268:25,22269:25,12602:24.8,13098:24.8,13141:24.8,13142:24.8,16666:11.1,16674:11.1,16688:11.1,16690:11.1,16700:11.1" },
					{ "Jed Runewatcher", 144.6, -257.9, loot = "22138:80:q,12604:33.3,12605:33.3,12930:33.3", rare = true },
					{ "Goraluk Anvilcrack", 141.0, -249.4, loot = "22138:80:q,21525:100,18779:15,12728:14.3,12834:14.3,12837:14.3,13498:14.3,13502:14.3,18047:14.3,18048:14.3" },
					{ "Warchief Rend Blackhand", 210.1, -397.5, late = true, tip = "Event: talk to Lord Victor Nefarius. Rend rides in on Gyth after the waves." },
					{ "Solakar Flamewreath", 51.1, -266.1, late = true, tip = "Event: use the Father Flame in the rookery." },
				},
			},
			{
				name = "Middle floor", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackrockSpire_Middle", px = 1024,
				top = 242.699, left = -157.308, ypp = 0.462158, floor = { -6.2, 77.8 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the upper floor", -223.4, -315.9, "ramp", to = 1, up = true },
					{ "Stairs down to the lower floor", -121.4, -528.9, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -75.1, -531.6, "ramp", to = 3 },
					{ "Stairs down to the lower floor", -4.3, -503.1, "ramp", to = 3 },
					{ "Stairs up to the upper floor", -167.5, -436.0, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -56.9, -371.4, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -56.9, -431.4, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -65.2, -482.4, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", 223.6, -274.7, "ramp", to = 1, up = true },
					{ "Stairs", 100.3, -439.6, "stairs", up = "northwest", climb = 26 },
					{ "Ramp", -111.4, -553.9, "stairs", up = "east", climb = 19 },
					{ "Stairs", 43.7, -414.6, "stairs", up = "northwest", climb = 18 },
					{ "Stairs", 41.7, -301.3, "stairs", up = "west", climb = 13 },
					{ "Ramp", -167.9, -395.6, "stairs", up = "east", climb = 12 },
					{ "Stairs", 79.2, -239.3, "stairs", up = "east", climb = 11 },
					{ "Stairs", 89.4, -455.3, "stairs", up = "northwest", climb = 7 },
					{ "Stairs", -60.2, -513.2, "stairs", up = "northwest", climb = 6 },
					{ "Stairs", 49.4, -254.9, "stairs", up = "north", climb = 5 },
					{ "Stairs", 31.0, -328.8, "stairs", up = "north", climb = 5 },
					{ "Entrance", 78.4, -226.8, "door" },
					{ "Highlord Omokk", -22.8, -300.7, loot = "21982:40:q,13166:16.7,13167:16.7,13168:16.7,13169:16.7,13170:16.7,16670:16.7" },
					{ "Shadow Hunter Vosh'gajin", -121.2, -482.2, loot = "13352:100:q,12654:30,12626:21,13255:21,13257:21,16712:21,12651:8,12653:8" },
					{ "Mother Smolderweb", -135.5, -565.9, loot = "13213:35,13244:35,13183:15,16715:15" },
					{ "Halycon", -193.9, -338.1, loot = "13211:28.7,13212:28.7,22313:28.7,13210:14" },
					{ "Gizrul the Slavener", -164.5, -339.8, late = 3, tip = "Event: comes after Halycon dies." },
					{ "Spirestone Butcher", -37.0, -387.1, loot = "21982:40:q,12608:50,13286:50", rare = true },
					{ "Ghok Bashguud", -50.3, -298.1, loot = "22138:80:q,13198:33.3,13203:33.3,13204:33.3", rare = true },
					{ "Crystal Fang", -138.3, -469.0, loot = "13184:33.3,13185:33.3,13218:33.3", rare = true },
					{ "Spirestone Battle Lord", -52.4, -306.9, loot = "21982:40:q,13285:60,13284:40", rare = true },
					{ "Spirestone Lord Magus", -58.9, -320.8, loot = "21982:40:q,13261:33.3,13282:33.3,13283:33.3", rare = true },
					{ "Urok Doomhowl", -24.0, -391.9, late = true, tip = "Event: Omokk's Head on a Roughshod Pike." },
				},
			},
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackrockSpire_Lower", px = 1024,
				top = 242.699, left = -157.308, ypp = 0.462158, floor = { -9999, -6.2 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the middle floor", -121.4, -528.2, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -75.1, -531.6, "ramp", to = 2, up = true },
					{ "Stairs up to the middle floor", -4.3, -503.1, "ramp", to = 2, up = true },
					{ "Ramp", -23.8, -381.8, "stairs", up = "northeast", climb = 13 },
					{ "Stairs", -4.4, -531.4, "stairs", up = "west", climb = 12 },
					{ "Stairs", -75.2, -503.2, "stairs", up = "east", climb = 12 },
					{ "Stairs", 43.6, -536.9, "stairs", up = "north", climb = 9 },
					{ "Stairs", -156.4, -508.8, "stairs", up = "southeast", climb = 9 },
					{ "War Master Voone", -10.0, -458.6, loot = "13173:100,21524:100,12582:20,13177:20,13179:20,16676:20,22231:20" },
					{ "Bannok Grimaxe", -74.7, -405.2, loot = "22138:80:q,12621:33.3,12634:33.3,12637:33.3,12838:5", rare = true },
				},
			},
		},
	},
	[429] = {
		name = "Dire Maul", start = 1,
		paper = {
			sheets = {
				{ name = "Gordok Commons", ui = 235, art = "Interface\\WorldMap\\diremaul\\diremaul1_", top = 1050.00, left = 887.50, w = 1275.00,
					mask = "z0J/c515G78/b615DA8/bCDD5/bCDE4/P66CDE4/JE48HE4/IF5735CB4/HH5618CA4/GJB8E66/G919B8Q/G838AEL/G757AFK/G667AFK/G6497IK/G7397JJ/G7397MG/G8297SA/G8297T9/H7375W9/H7375W9/I7176W9/IF6W9/IF6W9/IF6VA/FICOB/EHEMD/EHE6T/EHE5U/EGo/EFp/EDr/EF2ZE/EF1bD/E6181bD/EF1bD/EF1bD/HC1bD/HJ25171735D/HJ1697L/II1697L/JH1697L/JH1697L/JH1697L/JH1696M/KG25J5D/OC2516B6D/UL1FD/UL1FD/UL1FD/UL1FD/UL1FD/VH5ED/z0J" },
				{ name = "Capital Gardens", ui = 236, art = "Interface\\WorldMap\\diremaul\\diremaul2_", top = 200.00, left = 650.00, w = 525.00,
					mask = "z0J/Q865C6H/OB567AH/OB567AH/OB567AH/951K2T176/861K2T176/771I4I47176/771I4I47176/771I4I47176/763916681765366/7657E6O56/76AA667AI/76AAJAI/76AA667AI/76AA667AI/76AA397AI/76AA392FI/76C83927F56/76N927F65/76N657F92/76N657FA1/76M757FA1/76M7RA1/76M7RA1/76M7W51/76M7c/76N6R56/76N6R65/76L7S65/76L7S65/76L8R65/76L8R65/76L8R56/76L8RA1/76N6RA1/76N6RA1/76N6RA1/7BI9OA1/7HC9OA1/7IB9OA1/7IC8OA1/7IC8OA1/7IC8OA1/7IC8OA1/761AD9NA1/76473649N92/7dM75/7dM66/7dM66/7cN66/8bN57/9Yb/z0J" },
				{ name = "Court of the Highborne", ui = 237, art = "Interface\\WorldMap\\diremaul\\diremaul3_", top = 175.00, left = 718.75, w = 487.50,
					mask = "z0J/JB86D5I/JE577AI/JE577AI/JE577AI/JE577AI/JE577AI/R6l/R6l/R6l/S5l/m5R/J58LR/J65NR/J65NR/J65NR/J74NR/J74NR/K646i/K646i/K646i/K556i/U6i/U617a/U617a/U617a/U617a/U617a/U626a/U6i/U6i/U6i/U6i/U5j/z0J/K565i/K56636Y/K56637X/K56637X/K56637X/V637X/f6X/g5X/z0J/z0J/g5X/ONX/KRX/KRX/KRX/KRX/KQY/z0J/z0J" },
				{ name = "Prison of Immol'thar", ui = 238, art = "Interface\\WorldMap\\diremaul\\diremaul4_", top = 250.00, left = 1075.00, w = 750.00,
					mask = "z0J/z0J/oEG/oE358/oE268/oE268/h52E268/h61D368/h656668/h656668/NH36H68/NJ16H68/NQH68/GX1717168/Fv8/Ew8/Ew8/Bz8/By9/AT1IM/AmM/9nM/9H4A1HM/9G6UJ/8ECRJ/8EC51LJ/8DJLJ/8C578LJ/8C488KK/8C48AIK/A958AIK/A958AHL/8C48AHL/8C48AHL/8C484MM/8DEMN/8ECFV/8ECFV/9EBFV/AF9FV/CH5FV/CH5FV/CH6EV/DG6EV/EF6EV/GCAA37M/HV38L/HU48L/HU48L/HU48L/JS57L/K81B2566L/N565E5M/z0J" },
				{ name = "Warpwood Quarter", ui = 239, art = "Interface\\WorldMap\\diremaul\\diremaul5_", top = 251.67, left = -100.00, w = 800.00,
					mask = "z0J/c7I98/b86M7/b85N7/XC5Q4/XC5Q4/XB6Q4/48C81B6Q4/4D691B8B2B4/4D69a75/4D6A1AP56/4D6A1DX/5C6A1EW/5G3OW/5G4NW/5G4RE68/3I4RE77/2J4REA4/2E9REA4/2EJ51BEB3/2EPAGA3/2EQO293/3DF75N293/3DF77L293/3D25887K2A2/3D16897J482/3D163EDC582/47662FEB582/47662FEA772/47662FV63/47653GV53/47EGd/46FGd/46F647c/46Q6c/46F746c/46F836c/46F836c/55F835d/55F8l/47D9l/48C7n/48C7n/4999n/497Bn/4B4CV5D/4B4CV5D/5A4BW5D/6948Z5D/7846b5D/77z05/z0J/z0J/z0J" },
				{ name = "Shrine of Eldretharr", ui = 240, art = "Interface\\WorldMap\\diremaul\\diremaul6_", top = 450.00, left = 112.50, w = 975.00,
					mask = "z0J/N6G526M/N7AA17M/N79B17M/N79B17M/N79B17M/N75B58L/YB69K/Y6BAJ/X7BAJ/W8BHC/TBBHC/SCCGC/SBGDC/SBGDC/SBGDC/RBI5J/QCg/QED6L/QFC6L/Q637B6L/K516381537L/J61XL/I76SL/I76RM/I76RM/I67RM/I68OO/I6EFR/I8HAR/I8HAR/I8HAR/I8K7R/J7s/L5s/z0J/e8W/eAU/eAU/eAU/eAU/f9U/f8V/z0J/z0J/z0J/g5X/f6X/e7X/e7X/e7X/e6Y/e5Z/z0J" },
			},
			place = { ["48,-154"] = { 5, 6 }, ["86,-198"] = { 5, 6 }, ["-5,-441"] = { 5, 6 }, ["11,-837"] = { 5 }, ["-35,-448"] = { 6 }, ["5,-438"] = { 5 }, ["275,-427"] = { 6 }, ["-72,-283"] = { 5 }, ["255,-19"] = { 1 }, ["411,-3"] = { 1 }, ["491,97"] = { 1 }, ["357,258"] = { 1 }, ["550,534"] = { 1 }, ["628,482"] = { 1 }, ["830,481"] = { 1 }, ["-84,544"] = { 2 }, ["33,159"] = { 2 }, ["-66,160"] = { 2 }, ["14,476"] = { 3 }, ["33,576"] = { 2, 4 }, ["-38,812"] = { 4 }, ["133,626"] = { 4 }, ["129,562"] = { 4 } },
		},
		pages = {
			{
				name = "East, upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\DireMaul_East_Upper", px = 1024,
				top = 438.395, left = -140.891, ypp = 0.692139, floor = { -15, 9999 }, zones = { "Warpwood Quarter" },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the lower floor", -89.2, -489.5, "ramp", to = 2 },
					{ "Stairs down to the lower floor", 3.3, -685.9, "ramp", to = 2 },
					{ "East entrance", 47.5, -153.7, "door" },
					{ "Pusillin", 86.2, -197.9, loot = "18261:100:q" },
					{ "Lethtendris", -5.5, -441.1, loot = "18426:100:q,18301:30,18302:30,18325:30,18311:10" },
				},
			},
			{
				name = "East, lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\DireMaul_East_Lower", px = 1024,
				top = 438.395, left = -140.891, ypp = 0.692139, floor = { -9999, -15 }, zones = { "Warpwood Quarter" },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the upper floor", -102.7, -496.8, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", 3.3, -685.9, "ramp", to = 1, up = true },
					{ "Ramp", 262.2, -344.8, "stairs", up = "west", climb = 10 },
					{ "East back door (Lariss Pavilion)", 10.6, -837.0, "door" },
					{ "Zevrim Thornhoof", -35.0, -448.0, loot = "18306:20,18308:20,18313:20,18319:20,18323:20" },
					{ "Hydrospawn", 4.6, -438.4, loot = "18299:100:q,18305:25,18307:25,18317:20,18322:20,18324:10,19268:2" },
					{ "Alzzin the Wildshaper", 274.8, -427.3, loot = "18309:20,18310:20,18312:20,18314:20,18315:20,18318:20,18321:20,18326:20,18327:20,18328:20" },
					{ "Old Ironbark", -72.2, -283.3 },
				},
			},
			{
				name = "North", tex = "Interface\\AddOns\\MapPal\\Maps\\DireMaul_North", px = 1024,
				top = 938.49, left = 620.024, ypp = 0.744873, zones = { "Gordok Commons", "Halls of Destruction" },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "North entrance", 254.9, -19.5, "door" },
					{ "Guard Mol'dar", 410.7, -3.2, loot = "18450:7.69,18451:7.69,18458:7.69,18459:7.69,18460:7.69,18462:7.69,18463:7.69,18464:7.69,18493:7.69,18494:7.69,18496:7.69" },
					{ "Stomper Kreeg", 491.2, 97.4, loot = "18425:40" },
					{ "Guard Fengus", 356.8, 258.3, loot = "18450:12.5,18451:12.5,18458:12.5,18459:12.5,18460:12.5,18462:12.5,18463:12.5,18464:12.5" },
					{ "Guard Slip'kik", 550.4, 533.7, loot = "18450:7.69,18451:7.69,18458:7.69,18459:7.69,18460:7.69,18462:7.69,18463:7.69,18464:7.69,18493:7.69,18494:7.69,18496:7.69,18497:7.69" },
					{ "Captain Kromcrush", 627.6, 481.7, loot = "18502:25,18503:25,18505:25,18507:25" },
					{ "King Gordok", 829.7, 481.3, loot = "21982:40:q,18520:25,18521:25,18522:25,18523:25,18524:25,18525:25,18526:25,18527:25,18780:9,19258:7" },
				},
			},
			{
				name = "West, upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\DireMaul_West_Upper", px = 1024,
				top = 495.045, left = 977.33, ypp = 0.812256, floor = { -1.5, 9999 }, zones = { "Capital Gardens", "Court of the Highborne", "Prison of Immol'thar" },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the lower floor", 125.7, 485.7, "ramp", to = 2 },
					{ "Stairs", 133.5, 518.0, "stairs", up = "west", climb = 22 },
					{ "Illyanna Ravenoak", -84.3, 544.0, loot = "22206:100,18347:25,18349:25,18383:25,18386:25" },
				},
			},
			{
				name = "West, lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\DireMaul_West_Lower", px = 1024,
				top = 495.045, left = 977.33, ypp = 0.812256, floor = { -9999, -1.5 }, zones = { "Capital Gardens", "Court of the Highborne", "Prison of Immol'thar" },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the upper floor", 125.7, 485.0, "ramp", to = 1, up = true },
					{ "Stairs", 13.9, 435.1, "stairs", up = "east", climb = 19 },
					{ "West side door", 33.1, 159.0, "door" },
					{ "West entrance", -65.7, 159.6, "door" },
					{ "Tendris Warpwood", 14.4, 475.8, loot = "18352:25,18353:25,18390:25,18393:25" },
					{ "Magister Kalendris", 33.1, 575.6, loot = "18350:20,18351:20,18371:20,18374:20,18397:20" },
					{ "Immol'thar", -38.1, 812.4, loot = "18370:20,18372:20,18377:20,18379:20,18381:20,18384:20,18385:20,18389:20,18391:20,18394:20" },
					{ "Prince Tortheldrin", 132.6, 625.9, loot = "21525:100,18373:20,18375:20,18376:20,18378:20,18380:20,18382:20,18388:20,18392:20,18395:20,18396:20" },
					{ "Tsu'zee", 128.6, 561.8, loot = "18345:33.3,18346:33.3,18387:33.3" },
				},
			},
		},
	},
	-- 1.18.0: Forever's own dungeons. Outdoor ones from the game's minimap art, indoor ones drawn from
	-- their buildings. No public spawn data covers them yet, so no boss spots (spots = {}).
	[2970] = {
		name = "The Drowned City", tex = "Interface\\AddOns\\MapPal\\Maps\\DrownedCity", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Zul'Alai", npc = 258905, loot = "274598:-1,274599:-1,274600:-1" },
			{ "Var'Taka", npc = 258924, loot = "274601:-1,274602:-1,274613:-1" },
			{ "Captain Dreadrise", npc = 260042, loot = "274603:-1,274604:-1,274605:-1" },
			{ "Deathless Guardians / Deathless Marrow", npc = 260202, loot = "274606:-1,274607:-1,274614:-1" },
			{ "Primeval Elemental", npc = 263886, loot = "274611:-1,274612:-1,274615:-1" },
			{ "Min'loth the Serpent", npc = 260243, loot = "274608:-1,274609:-1,274610:-1" },
			{ "\"Pyromancer\" Braxton", npc = 260468, loot = "286650:-1,286651:-1", rare = true },
			{ "Umbra", npc = 264172, loot = "286658:-1,286662:-1", rare = true },
			{ "Gill", npc = 264177, loot = "286646:-1,286649:-1", rare = true },
		},
		top = -12526.667, left = 3540.0, ypp = 1.549479,
		spots = {
			{ "Entrance", -13301.1, 2198.9, "door" },
		},
	},
	[2974] = {
		name = "Blackmaw Hold", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackmawHold", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Withermaw", npc = 247195, loot = "280062:-1,280063:-1,280064:-1" },
			{ "Impaan the Imprisoner", npc = 247206, loot = "280056:-1,280057:-1,280058:-1" },
			{ "Elder Shaman Bloodmane", npc = 247209, loot = "280068:-1,280069:-1,280070:-1,286415:-1" },
			{ "Bonesnout the Unbroken", npc = 247198, loot = "280059:-1,280060:-1,280061:-1" },
			{ "Varrox Bleakhoof", npc = 247234, loot = "272027:-1,280074:-1,280075:-1,280076:-1" },
			{ "Blackmaw Behemoth" },
			{ "Unbound Spirit", npc = 247231, loot = "280071:-1,280072:-1,280073:-1" },
			{ "Mopes", npc = 247412, loot = "280081:-1,280082:-1", rare = true },
			{ "Tunnelweb Matriarch", npc = 250034, loot = "280085:-1,280086:-1", rare = true },
			{ "Moontouched Wanderer", npc = 269104, loot = "280079:-1,280080:-1", rare = true },
			{ "Gortek the Apprentice", npc = 269111, loot = "280077:-1,280078:-1", rare = true },
			{ "Sabella No-Eyes", npc = 269151, loot = "280083:-1,280084:-1", rare = true },
		},
		top = 4415.0, left = 4281.667, ypp = 1.852214,
		spots = {
			{ "Entrance", 3348.5, 3745.4, "door" },
		},
	},
	[2994] = {
		name = "Alcaz Prison", start = 2,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Overseer Wrex", npc = 255391, loot = "276732:-1,276733:-1,276734:-1" },
			{ "Tidemistress Ca'zass", npc = 255997, loot = "276735:-1,276736:-1,276737:-1" },
			{ "Katerina the Cleaner", npc = 257016, loot = "276738:-1,276739:-1,276740:-1" },
			{ "The Questioner", npc = 256236, loot = "276741:-1,276742:-1,276743:-1" },
			{ "Blazeroar", npc = 255702, loot = "276744:-1,276745:-1,276746:-1" },
		},
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\AlcazPrison_Upper", px = 1024,
				top = -8710.304, left = 3014.928, ypp = 0.220703, floor = { 15.8, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Entrance", -8798.4, 2846.5, "door" },
					{ "Stairs down to the lower floor", -8815.1, 2893.2, "ramp", to = 2 },
					{ "Stairs down to the lower floor", -8784.6, 2887.0, "ramp", to = 2 },
				},
			},
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\AlcazPrison_Lower", px = 1024,
				top = -8710.304, left = 3014.928, ypp = 0.220703, floor = { -9999, 15.8 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs up to the upper floor", -8816.1, 2892.7, "ramp", to = 1, up = true },
					{ "Stairs up to the upper floor", -8784.6, 2887.0, "ramp", to = 1, up = true },
				},
			},
		},
	},
	[2998] = {
		name = "Excavation Site: Wetlands", tex = "Interface\\AddOns\\MapPal\\Maps\\ExcavationSite", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Saltspine", npc = 260322, loot = "273022:-1,273023:-1,273024:-1" },
			{ "Shadetooth", npc = 260325, loot = "273025:-1,273026:-1,273027:-1" },
			{ "Highland Horror" },
			{ "Relic Guardian", npc = 260326, loot = "273028:-1,273029:-1,273030:-1" },
		},
		-- 1.37.0: redrawn from the game's terrain + buildings, cut to the dungeon itself (was the whole minimap area)
		top = -3261.501, left = -1391.999, ypp = 1.185547,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" } },
		spots = {
			{ "Entrance", -3722.7, -2410.5, "door" },
		},
	},
	[2999] = {
		name = "Ruins of Lordaeron", tex = "Interface\\AddOns\\MapPal\\Maps\\RuinsOfLordaeron", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Witherfang", npc = 250483, loot = "271201:-1,271202:-1,271203:-1" },
			{ "The Abandoned", npc = 250631, loot = "271207:-1,271208:-1,271216:-1" },
			{ "The Butcher" },
			{ "Lordaeron Captain" },
			{ "Viktor the Vile", npc = 256035, loot = "271211:-1,271212:-1,271218:-1" },
			{ "Bjork", npc = 256097, loot = "271209:-1,271210:-1,271217:-1" },
			{ "Rath'mael", npc = 250657, loot = "271213:-1,271214:-1,271215:-1" },
			{ "The Baron", npc = 250660, loot = "271204:-1,271205:-1,271206:-1", extra = true },
		},
		top = 1993.333, left = 620.0, ypp = 0.716146,
		spots = {
			{ "Entrance", 1797.0, 152.6, "door" },
		},
	},
	[3001] = {
		name = "Shaper's Terrace", tex = "Interface\\AddOns\\MapPal\\Maps\\ShapersTerrace", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Titanosaur", npc = 253201, loot = "280009:-1,280010:-1,280011:-1" },
			{ "Ravasaur Hunters" },
			{ "Thunderhoof", npc = 261812, loot = "280018:-1,280019:-1,280020:-1" },
			{ "Venomridge", npc = 261813, loot = "280015:-1,280016:-1,280017:-1" },
			{ "Direhorn Matriarch", npc = 262127, loot = "280021:-1,280022:-1,280045:-1" },
			{ "Cinder" },
			{ "King Op" },
			{ "Snowtalon" },
			{ "Bolt" },
			{ "Vitrix" },
			{ "Nanaya", npc = 261809, loot = "272028:-1,280023:-1,280024:-1,280025:-1" },
			{ "Tor'Rel", npc = 261811, loot = "280012:-1,280013:-1,280014:-1", extra = true },
		},
		top = -4640.0, left = 0.0, ypp = 2.083333,
		spots = {
			{ "Entrance", -5926.7, -975.3, "door" },
		},
	},
	[3039] = {
		name = "Krol'dok Stronghold", tex = "Interface\\AddOns\\MapPal\\Maps\\KroldokStronghold", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Slavecrusher Grox", npc = 258966, loot = "274995:-1,274996:-1,274997:-1" },
			{ "Twilight Commander Zarmok", npc = 258972, loot = "274998:-1,274999:-1,275000:-1" },
			{ "Handler Ashka / War Handler Ashka", npc = 259281, loot = "275001:-1,275002:-1,275003:-1" },
			{ "Nar'gurk", npc = 258964, loot = "275004:-1,275005:-1,275006:-1" },
			{ "Overseer Mugg / Overlord Mugg", npc = 258968, loot = "275007:-1,275008:-1,275009:-1,275010:-1" },
			{ "Kroog", npc = 262716, loot = "279857:-1,279863:-1", rare = true },
			{ "Bossman Toof", npc = 264773, loot = "286428:-1,286429:-1,286430:-1", extra = true },
		},
		top = -6133.333, left = -3200.0, ypp = 2.083333,
		spots = {
			{ "Entrance", -7597.6, -3712.6, "door" },
		},
	},
	[3065] = {
		name = "Hall of Thanes", tex = "Interface\\AddOns\\MapPal\\Maps\\HallOfThanes", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Faldrim Anvilmar", npc = 261306, loot = "270227:-1,271096:-1,271097:-1" },
			{ "Infurnus / Magmatus", npc = 261316, loot = "270230:-1,270231:-1,271095:-1" },
			{ "Plunder", npc = 261311, loot = "270228:-1,270229:-1,271098:-1" },
			{ "Durgen Dirgehammer", npc = 261319, loot = "270256:-1,270260:-1,270261:-1" },
		},
		top = 398.188, left = 239.704, ypp = 0.501953,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", -97.4, 1.0, "door" },
			{ "Stairs", 81.7, 48.5, "stairs", up = "east", climb = 11 },
			{ "Stairs", 81.7, -48.6, "stairs", up = "west", climb = 10 },
			{ "Stairs", 26.4, -48.5, "stairs", up = "west", climb = 10 },
			{ "Stairs", -11.9, -26.5, "stairs", up = "west", climb = 10 },
			{ "Stairs", -12.1, 26.9, "stairs", up = "east", climb = 10 },
			{ "Stairs", 26.4, 48.4, "stairs", up = "east", climb = 10 },
			{ "Stairs", 170.6, -34.8, "stairs", up = "east", climb = 6 },
			{ "Stairs", 115.2, -34.8, "stairs", up = "east", climb = 6 },
			{ "Stairs", 170.6, 33.9, "stairs", up = "west", climb = 5 },
			{ "Stairs", 115.2, 34.0, "stairs", up = "west", climb = 5 },
		},
	},
	-- 1.27.0: the classic raids (tools/maps/raids/gen_raids.py). Same look as the dungeons: game floor textures
	-- indoors, the game minimap around the walkable ground outdoors (Zul'Gurub, Ruins of Ahn'Qiraj).
	[409] = {
		name = "Molten Core", tex = "Interface\\AddOns\\MapPal\\Maps\\MoltenCore", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 232, art = "Interface\\WorldMap\\moltencore\\moltencore1_", top = 1303.06, left = -130.76, w = 1264.80,
					mask = "z0J/m5R/WB37D95/WC2F4A5/VU4D2/95FW4D2/869c4D2/869c4D2/868d892/778d892/7sA63/7f2BJ/7f2BJ/7f2BJ/7f1BK/I71M1BK/K52XK/K54VK/TVK/QYK/QVN/QVN/OXN/NXO/MYO/MYO/MYO/MXP/MX48D/NW49C/NW3BB/LY3BB/KZ2CB/Ja1DB/JoB/JkF/JkF/JkF/JkF/JkF/JpA/KoA/Lo9/Nm9/SN1J9/TM1J9/WJ1J9/XI2HA/YH4FA/YG6CC/ZF7AD/aE79E/aDV/z0J" },
			},
		},
		top = 1409.391, left = -277.708, ypp = 0.95874,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", 1091.9, -467.0, "door" },
			{ "Lucifron", 1000.2, -955.4, loot = "17329:100:q,20951:1:q,16805:33,16863:33,16800:20,16829:20,16837:20,16859:20,17109:20,17077:3.4,18861:3.4,18870:3.4,18872:3.4,18875:3.4" },
			{ "Magmadar", 1144.6, -1020.5, loot = "20951:1:q,16796:20,16810:20,16814:20,16822:20,17069:20,17073:20,18203:20,16835:16.7,16843:16.7,16847:16.7,16855:16.7,16867:16.7,17065:16.7" },
			{ "Gehennas", 898.1, -545.9, loot = "17331:100:q,20951:1:q,16812:25,16826:25,16839:25,16849:25,16860:25,16862:25,17077:5,18861:5,18870:5,18872:5,18875:5,18878:5" },
			{ "Garr", 679.8, -498.0, loot = "20951:1:q,16795:20,16808:20,16813:20,16821:20,17071:20,17105:20,18832:20,16834:16.7,16842:16.7,16846:16.7,16854:16.7,16866:16.7,17066:16.7" },
			{ "Shazzrah", 583.5, -799.8, loot = "17332:100:q,20951:1:q,16801:33.3,16831:33.3,16852:33.3,16803:25,16811:25,16824:25,17077:2.5,18861:2.5,18870:2.5,18872:2.5,18875:2.5,18878:2.5" },
			{ "Baron Geddon", 747.5, -981.7, loot = "20951:1:q,16797:33.3,16807:33.3,17110:33.3,16836:30,16844:30,16856:30,17010:14,18563:4,18252:1.4,18257:1.4,18259:1.4,18260:1.4,18264:1.4" },
			{ "Golemagg the Incinerator", 793.2, -998.3, loot = "20951:1:q,17203:37,16798:25,16809:25,16815:25,16820:25,17072:25,17103:25,18842:25,16833:20,16841:20,16845:20,16853:20,16865:20" },
			{ "Sulfuron Harbinger", 601.1, -1179.1, loot = "17330:100:q,20951:1:q,16816:33.3,16848:33.3,17074:33.3,16823:33,16868:33,17077:3.4,18861:3.4,18870:3.4,18872:3.4,18875:3.4,18878:3.4,18879:3.4" },
			{ "Majordomo Executus", 758.1, -1176.1 },
			{ "Ragnaros", 838.5, -829.8, loot = "19017:100:q,20951:1:q,16901:21,16909:21,16915:21,16922:21,16930:21,16938:21,16946:21,16954:21,16962:21,17063:20,17102:20,17106:20" },
		},
	},
	[249] = {
		name = "Onyxia's Lair", tex = "Interface\\AddOns\\MapPal\\Maps\\OnyxiasLair", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 248, art = "Interface\\WorldMap\\onyxiaslair\\onyxiaslair1_", top = 98.25, left = 111.38, w = 483.11,
					mask = "z0J/z0J/O5N6M/O5N7L/O5N7L/O8GBL/O8DEL/N97KL/LB7LK/LB7MJ/LB7NI/LB151NI/D62B1UH/C73fH/C74eH/C76cH/C77bH/C6996LH/C69C3MG/R6155KG/S5155KG/Y55LF/Y55ND/V67ND/V77MD/V78LD/V96LD/V96KE/VA5JF/Y76EJ/Y77DJ/Y74EL/Z63DN/iDN/iDN/cJN/cJN/cJN/cB26N/cB26N/dA26N/e8W/aGS/aHR/aIQ/aNL/a61HK/a63FK/a54FK/lDK/lDK/lDK/l8P/z0J" },
			},
		},
		top = 77.695, left = 26.177, ypp = 0.305664,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Stairs", -161.9, -161.2, "stairs", up = "northwest", climb = 15 },
			{ "Stairs", -111.4, -214.5, "stairs", up = "south", climb = 13 },
			{ "Stairs", 29.6, -73.7, "stairs", up = "west", climb = 11 },
			{ "Stairs", -103.0, -114.0, "stairs", up = "northwest", climb = 10 },
			{ "Stairs", -10.6, -173.8, "stairs", up = "northwest", climb = 5 },
			{ "Stairs", -10.7, -255.2, "stairs", up = "northeast", climb = 5 },
			{ "Stairs", -3.6, 4.6, "stairs", up = "northeast", climb = 5 },
			{ "Stairs", -47.9, -252.6, "stairs", up = "northeast", climb = 5 },
			{ "Stairs", -201.3, -187.2, "stairs", up = "southwest", climb = 4 },
			{ "Entrance", 30.9, -54.1, "door" },
			{ "Onyxia", -4.9, -217.2, loot = "18422:100,18423:100,18705:40,17067:25,17078:25,18205:25,18813:25,16900:21,16908:21,16914:21,16921:21,16929:21,16939:21,16947:21" },
		},
	},
	[469] = {
		name = "Blackwing Lair", start = 1,
		pages = {
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackwingLair_Lower", px = 1024,
				top = -7314.789, left = -813.502, ypp = 0.512695, floor = { -9999, 431.5 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Up to the upper floor", -7602.4, -904.6, "ramp", to = 2, up = true },
					{ "Entrance", -7672.3, -1107.1, "door" },
					{ "Razorgore the Untamed", -7571.7, -1088.2, loot = "16904:21,16911:21,16918:21,16926:21,16934:21,16935:21,16943:21,16951:21,16959:21" },
					{ "Vaelastrasz the Corrupt", -7483.8, -1016.0, loot = "16818:21,16903:21,16910:21,16925:21,16933:21,16936:21,16944:21,16952:21,16960:21" },
				},
			},
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackwingLair_Upper", px = 1024,
				top = -7314.789, left = -813.502, ypp = 0.512695, floor = { 431.5, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 178, 52, 22, "Lava" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs", -7425.3, -965.5, "stairs", up = "north", climb = 5 },
					{ "Stairs", -7702.0, -1058.4, "stairs", up = "southeast", climb = 5 },
					{ "Stairs", -7405.3, -994.5, "stairs", up = "east", climb = 5 },
					{ "Down to the lower floor", -7600.2, -902.4, "ramp", to = 1 },
					{ "Broodlord Lashlayer", -7573.9, -1035.2, loot = "20383:100:q,16898:21,16906:21,16912:21,16919:21,16927:21,16941:21,16949:21,16957:21,16965:21" },
					{ "Firemaw", -7433.4, -923.8, loot = "19394:14,19395:14,19396:14,19397:14,19343:12.5,19344:12.5,19365:12.5,19398:12.5,19399:12.5,19400:12.5,19401:12.5,19402:12.5,16899:4,16907:4" },
					{ "Ebonroc", -7358.2, -994.3, loot = "19345:18,19403:18,19405:18,19406:18,19407:18,19394:14,19395:14,19396:14,19397:14,19368:10,16899:4,16907:4,16913:4,16920:4" },
					{ "Flamegor", -7407.9, -1031.0, loot = "19430:20,19431:20,19432:20,19433:20,19394:14,19395:14,19396:14,19397:14,19357:10,19367:10,16899:4,16907:4,16913:4,16920:4" },
					{ "Chromaggus", -7515.3, -1029.6, loot = "16832:21,16902:21,16917:21,16924:21,16932:21,16937:21,16945:21,16953:21,16961:21,19385:20,19387:20,19388:20,19389:20,19386:16" },
					{ "Nefarian", -7588.3, -1261.9, loot = "19002:100,19003:100,16897:21,16905:21,16916:21,16923:21,16931:21,16942:21,16950:21,16958:21,16966:21,19375:20,19376:20", also = "Lord Victor Nefarius" },
				},
			},
		},
	},
	[531] = {
		name = "Temple of Ahn'Qiraj", start = 2,
		paper = {
			sheets = {
				{ name = "The Hive", ui = 319, art = "Interface\\WorldMap\\ahnqiraj\\ahnqiraj1_", top = -7659.29, left = 2915.62, w = 2777.54,
					mask = "z0J/O975Z/KE65B6I/KE47B6I/KE4A86I/KE4B58I/KE2D1CI/K5BQI/YSI/Y72JI/Y73II/Y55II/Y55II/V94HJ/VA3HJ/UB49Q/UB3AQ/TC39R/TC28T/TC17V/OH17V/OH17V/KK27V/JL18V/JL19U/JL19U/JVU/JVU/JVU/JVU/LTU/LWR/OTR/O54KR/S51JR/S51JR/S52HS/S57DR/O97DR/OC4DR/OTR/OTR/OTR/PH15W/O71Ac/JB46e/JA56e/JA56e/JA65e/JAp/K9p/z0J/z0J/z0J" },
				{ name = "Temple entrance", ui = 320, art = "Interface\\WorldMap\\ahnqiraj\\ahnqiraj2_", top = -8051.80, left = 2515.63, w = 977.56,
					mask = "z0J/O975Z/KE65B6I/KF55B6I/KG45B6I/KG45B6I/KG16D6I/KOC6I/NNY/N94BX/NA3DV/NB2FT/NB3ET/NC1FT/NST/PQT/PH17U/PH35U/PHc/REd/RD5CN/SD4CN/SD4CN/OH4HI/OH4HI/OH2KH/OG2LH/OdH/OdH/OdH/NeH/NE2OH/NE2NI/N6172MJ/N6173KK/O51SM/O54ON/O54IT/O54IT/XIT/XHU/YFV/XFW/XDY/B5FFY/B5DHY/B5DHY/B5DCd/B5DCd/TBe/TBe/UAe/z0J/z0J" },
				{ name = "C'Thun's chamber", ui = 321, art = "Interface\\WorldMap\\ahnqiraj\\ahnqiraj3_", top = -8335.13, left = 2315.63, w = 577.56,
					mask = "z0J/O975Z/KE65B6I/KE47B6I/KE29B6I/KPB6I/KND6I/K53FD6I/REd/RDe/RBg/RBg/RB35Y/RC16Y/SB16Y/TA16Y/TA16Y/TA15Z/U967S/UMS/UMS/UQO/UQO/UQO/UQO/VPO/WOO/XNO/WOO/WOO/WOO/WOO/TRO/SSO/SSO/SSO/SYI/SYI/TXI/TXI/TXI/YSI/YRJ/YQK/YQK/YPL/ZOL/bML/bKN/bIP/bHQ/g8U/g6W/z0J" },
			},
			place = { ["-8615,2064"] = { 1 }, ["-8567,2177"] = { 1 }, ["-8282,1689"] = { 1 }, ["-8085,1197"] = { 1 }, ["-8000,929"] = { 1 }, ["-8532,1697"] = { 1 }, ["-8945,1181"] = { 1 }, ["-9174,2104"] = { 1 }, ["-8579,1986"] = { 1, 2, 3 }, ["-8613,2064"] = { 1 }, ["-8221,2014"] = { 2 }, ["-8346,2081"] = { 1, 2, 3 } },
		},
		pages = {
			{
				name = "Lower floor", tex = "Interface\\AddOns\\MapPal\\Maps\\AQTemple_Lower", px = 1024,
				top = -7873.909, left = 2257.065, ypp = 1.445312, floor = { -9999, 112 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs", -9181.8, 1684.1, "stairs", up = "northwest", climb = 30 },
					{ "Stairs", -8070.5, 1093.5, "stairs", up = "east", climb = 27 },
					{ "Stairs", -8515.7, 2057.3, "stairs", up = "northwest", climb = 24 },
					{ "Stairs", -8965.2, 1868.5, "stairs", up = "north", climb = 18 },
					{ "Stairs", -8096.1, 1273.1, "stairs", up = "west", climb = 18 },
					{ "Stairs", -7997.5, 1162.4, "stairs", up = "north", climb = 17 },
					{ "Stairs", -8284.1, 1388.9, "stairs", up = "west", climb = 15 },
					{ "Stairs", -8059.3, 1259.7, "stairs", up = "northwest", climb = 14 },
					{ "Stairs", -8599.5, 1915.9, "stairs", up = "southeast", climb = 13 },
					{ "Stairs", -9145.9, 1525.6, "stairs", up = "northwest", climb = 13 },
					{ "Up to the upper floor", -8614.9, 2064.1, "ramp", to = 2, up = true },
					{ "Bug Trio", -8566.9, 2177.2, loot = "21603:22.5,21680:22.5,21681:22.5,21685:22.5,21692:15,21693:15,21694:15,21695:15,21696:15,21697:15,21232:9.75,21237:9.75,20727:2.84,20728:2.84", also = "Lord Kri" },
					{ "Battleguard Sartura", -8281.9, 1688.7, loot = "21648:18,21674:18,21675:18,21676:18,21678:18,21667:15,21668:15,21669:15,21670:15,21671:15,21672:15,21666:10,21673:10,21232:9.75" },
					{ "Fankriss the Unyielding", -8085.4, 1196.7, loot = "21627:18,21645:18,21647:18,21651:18,21652:18,21663:18,21664:18,21665:18,22396:18,22402:18,21635:10,21650:10,21232:9.75,21237:9.75" },
					{ "Viscidus", -8000.2, 928.6, loot = "20928:100,20932:100,21622:12.9,21623:12.9,21624:12.9,21625:12.9,21626:12.9,21677:12.9,22399:12.9,21232:9.75,21237:9.75,20727:2.84,20728:2.84,20729:2.84" },
					{ "Princess Huhuran", -8532.1, 1696.5, loot = "20928:100,20932:100,21616:15,21617:15,21618:15,21619:15,21620:15,21621:15,21232:9.75,21237:9.75,20727:2.84,20728:2.84,20729:2.84,20730:2.84" },
					{ "Twin Emperors", -8945.3, 1180.8, loot = "20930:100,21597:16.7,21598:16.7,21599:16.7,21600:16.7,21601:16.7,21602:16.7,20735:10,21232:5,21237:5,20727:1.43,20728:1.43,20729:1.43,20730:1.43", also = "Emperor Vek'lor" },
					{ "Ouro", -9173.6, 2103.8, loot = "20927:100,20931:100,21610:15,21611:15,21615:15,23557:15,23558:15,23570:15,21232:9.75,21237:9.75,20727:2.84,20728:2.84,20729:2.84,20730:2.84" },
					{ "C'Thun", -8578.8, 1986.2, loot = "22734:100:q,20929:100,20933:100,21221:100,21581:21,21582:21,21583:21,22732:21,21585:18.4,21586:18.4,21596:18.4,22730:18.4,22731:18.4,21579:15" },
				},
			},
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\AQTemple_Upper", px = 1024,
				top = -7873.909, left = 2257.065, ypp = 1.445312, floor = { 112, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs", -8340.0, 2037.5, "stairs", up = "southeast", climb = 13 },
					{ "Down to the lower floor", -8612.9, 2064.1, "ramp", to = 1 },
					{ "Entrance", -8221.4, 2014.3, "door" },
					{ "The Prophet Skeram", -8346.0, 2081.0, loot = "21698:18,21699:18,21700:18,21701:18,21702:18,21704:15,21705:15,21706:15,21707:15,21708:15,21814:15,22222:15,21128:10,21703:10" },
				},
			},
		},
	},
	[309] = {
		name = "Zul'Gurub", tex = "Interface\\AddOns\\MapPal\\Maps\\ZulGurub", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 233, art = "Interface\\WorldMap\\zulgurub\\zulgurub", top = -11308.33, left = -693.75, w = 1877.08,
					mask = "z0J/MPI78/Mc578/Md478/Md487/Md487/Kf487/KA1U487/KC1A1DA67/KC292CN/KC292CN/KC382CN/KC3HS/KC3GT/KC4FT/GZT/GZT/GZT/GgM/GgM/IeM/IeM/IeM/IeM/KVT/KVT/KVT/IXT/IRZ/IRZ/IRZ/IB4CZ/M75BZ/M779Z/M788Z/M7A6Z/M6C5Z/z0J/z0J/O526h/OD3555P/OD3555P/OD3555P/OD1755P/R92HH71/R65HF91/R72LD91/RXA91/QYA91/QYA91/QYA91/QL58A91/QI87B82/z0J" },
			},
		},
		top = -11438.999, left = -1090.667, ypp = 0.982422,
		spots = {
			{ "Entrance", -11916.6, -1243.5, "door" },
			{ "High Priestess Jeklik", -12291.9, -1380.1, loot = "19881:100:q,19716:15.2,19717:15.2,19718:15.2,19719:15.2,19720:15.2,19721:15.2,22711:10,22712:10,22713:10,22714:10,22715:10,22716:10,22718:10" },
			{ "High Priest Venoxis", -12029.8, -1707.9, loot = "19881:100:q,22216:100:q,19716:15.2,19717:15.2,19718:15.2,19719:15.2,19720:15.2,19721:15.2,22711:10,22712:10,22713:10,22714:10,22715:10,22716:10" },
			{ "High Priestess Mar'li", -12326.5, -1577.1, loot = "19881:100:q,19716:15.2,19717:15.2,19718:15.2,19719:15.2,19720:15.2,19721:15.2,22711:10,22712:10,22713:10,22714:10,22715:10,22716:10,22718:10" },
			{ "Bloodlord Mandokir", -12167.8, -1927.2, loot = "22637:100,19863:16.7,19866:16.7,19867:16.7,19870:16.7,19877:16.7,19893:16.7,19869:16.3,19873:16.3,19874:16.3,19878:16.3,19895:16.3,20038:16.3,19722:15" },
			{ "Edge of Madness", -11887.0, -1890.0 },
			{ "Gahz'ranka", -11688.0, -1737.0, loot = "22739:15,19944:10,19945:10" },
			{ "High Priest Thekal", -11700.8, -1998.9, loot = "19881:100:q,19716:15.2,19717:15.2,19718:15.2,19719:15.2,19720:15.2,19721:15.2,19896:14,19897:14,19898:14,19899:14,19901:14,20260:14,20266:14" },
			{ "High Priestess Arlokk", -11560.0, -1628.0, loot = "19881:100:q,19716:15.2,19717:15.2,19718:15.2,19719:15.2,19720:15.2,19721:15.2,22711:10,22712:10,22713:10,22714:10,22715:10,22716:10,22718:10" },
			{ "Jin'do the Hexxer", -11515.8, -1275.5, loot = "22637:100,19875:16.7,19884:16.7,19885:16.7,19886:16.7,19887:16.7,19888:16.7,19889:16.7,19890:16.7,19891:16.7,19892:16.7,19894:16.7,19929:16.7,19722:15" },
			{ "Hakkar", -11787.4, -1649.3, loot = "19802:100,19852:14.3,19853:14.3,19854:14.3,19855:14.3,19856:14.3,19857:14.3,19859:14.3,19861:14.3,19862:14.3,19864:14.3,19865:14.3,19876:14.3,20257:14.3" },
		},
	},
	[509] = {
		name = "Ruins of Ahn'Qiraj", tex = "Interface\\AddOns\\MapPal\\Maps\\RuinsOfAhnQiraj", px = 1024,
		paper = {
			sheets = {
				{ name = "", ui = 247, art = "Interface\\WorldMap\\ruinsofahnqiraj\\ruinsofahnqiraj", top = -8233.33, left = 3035.42, w = 2512.50,
					mask = "z0J/J6L556I/JB15262529I/JH26251EE/JH261MD/JH2TD/JH2TD/OC2L26D/FH6L35D/FG7KM/FG7K859/FL2K868/DO1K868/DO4H877/CP4G977/CQ3GA67/Cl867/Cl687/Cl65A/Bd1865A/Bd19587/Bn2D5/Bn2D5/Bo1D5/Bo1D5/8r1D5/861y5/8s576/8s2A6/8s2A6/8s2A6/8z056/B51v6/Hv6/Hw5/HQ1V5/Hw5/Ih1D5/964g4A5/965f775/967d3B5/968c3A6/969Y6A6/96253W4D6/H53W4D6/H5456K48B/H54V46D/H54V46D/QUO/QUO/QUO/TRO/fFO/z0J" },
			},
		},
		top = -8405, left = 2335, ypp = 1.36,
		spots = {
			{ "Entrance", -8436.5, 1519.2, "door" },
			{ "Kurinnaxx", -8824.5, 1629.5, loot = "22217:100:q,20885:40,20889:40,20727:14.9,20728:14.9,20729:14.9,20730:14.9,20731:14.9,20734:14.9,20736:14.9,20884:10,20888:10,21498:10,21499:10" },
			{ "General Rajaxx", -9129.7, 1602.5, loot = "20885:40,20889:40,20727:27.1,20728:27.1,20729:27.1,20730:27.1,20731:27.1,20734:27.1,20736:27.1,20884:10,20888:10,21492:10,21493:10,21214:7.44" },
			{ "Moam", -8845.5, 2260.1, loot = "20886:40,20890:40,20727:27.1,20728:27.1,20729:27.1,20730:27.1,20731:27.1,20734:27.1,20736:27.1,21455:20,21468:20,21469:20,21470:20,22220:15" },
			{ "Buru the Gorger", -9236.0, 1234.1, loot = "20727:27.1,20728:27.1,20729:27.1,20730:27.1,20731:27.1,20734:27.1,20736:27.1,20884:10,20885:10,20886:10,20888:10,20889:10,20890:10,21485:10" },
			{ "Ayamiss the Hunter", -9719.6, 1514.8, loot = "20884:30,20888:30,20727:27.1,20728:27.1,20729:27.1,20730:27.1,20731:27.1,20734:27.1,20736:27.1,20885:10,20886:10,20889:10,20890:10,21478:10" },
			{ "Ossirian the Unscarred", -9493.6, 2030.3, loot = "21220:100,20886:40,20890:40,20727:37.5,20728:37.5,20729:37.5,20730:37.5,20731:37.5,20734:37.5,20736:37.5,21452:18,21453:18,21454:18,21456:18" },
		},
	},
	[533] = {
		name = "Naxxramas", start = 1,
		paper = {
			sheets = {
				{ name = "Construct Quarter", ui = 162, art = "Interface\\WorldMap\\naxxramas\\naxxramas1_", top = 3615.83, left = -2640.27, w = 1093.83,
					mask = "z0J/19z09/198Co/197Do/197Do/196O78P/195gN/159gN/159hM/159hM/EiM/EiM/DjM/DiN/DiN/DiN/DiN/HeN/MXP/LYP/LZO/JbO/JbO/JbO/JcN/JdM/JdM/KcM/KcM/KcM/KB1RL/KB2QL/KB1RL/JeL/JeL/IU26O/ITX/IT25Q/IF1D25Q/IG7625Q/KF6625Q/KFE5Q/KFE5Q/KJY61/LI68I81/M71968H91/M7284AH91/NG4ECA1/SB4ECA1/SB4ECA1/SB4ECA1/SA9ACA1/z08A1/z0J" },
				{ name = "Arachnid Quarter", ui = 163, art = "Interface\\WorldMap\\naxxramas\\naxxramas2_", top = 3615.83, left = -3140.27, w = 1093.83,
					mask = "z0J/19z09/19e8M/19e8M/19e8M/19E9771EI/19DdI/15GeI/15GX16I/15DhI/JhI/JhI/JhI/JhI/JT2CI/NP27N/PN27N/PO17N/LcL/K91TL/K91TL/K91TL/IC1SL/IhJ/ID4QJ/ID4QJ/ID4QJ/ID4QJ/IF2PK/IgK/LdK/LdK/LK1IK/LK1IK/LH5HK/LH5HK/LG6HK/MF6GL/MF6GL/ND7619L/ND7619L/N9C519L/P7J7M/P6g61/P61597I81/V697H91/V84AH91/SB4ECA1/SB4ECA1/SB4ECA1/SB4ECA1/SA9ACA1/z08A1/z0J" },
				{ name = "Military Quarter", ui = 164, art = "Interface\\WorldMap\\naxxramas\\naxxramas3_", top = 3136.00, left = -2587.00, w = 1200.00,
					mask = "z0J/19z09/19z09/19z09/19z09/19z09/19z09/15z0D/15J5o/15G9H8O/MADBO/MBBCO/MBADO/MB9EO/MB2LO/MYO/MYO/LYP/LYP/LYP/LaN/LaN/LaN/LaN/LaN/LaN/LaN/LbM/LbM/ML2DM/ML2DM/ML2DM/ML2DM/ML1BP/MWQ/MWQ/MXP/OYM/OYM/OYM/OYM/OYM/OUQ/PPN61/P61LI81/P51877H91/V84AH91/SB4ECA1/SB4ECA1/SB4ECA1/SB4ECA1/SA9ACA1/z08A1/z0J" },
				{ name = "Plague Quarter", ui = 165, art = "Interface\\WorldMap\\naxxramas\\naxxramas4_", top = 3136.83, left = -3087.02, w = 1200.33,
					mask = "z0J/19z09/19z09/19z09/19z09/19z09/19z09/15z0D/15p6H/15I6IHF/N8HIE/N9GIE/ND453JD/ND462KC/NjC/MkC/MkC/MkC/MjD/MiE/NN1IF/NN2HF/NN2HF/NN2BL/NaL/MbL/MbL/MbL/MbL/MM1EL/MDACN/MDACN/MD9DN/MD8DO/MD8BQ/MH2DQ/PSR/PSR/OSS/NRU/NQV/NQV/NQV/NQO61/OTI81/PC3DH91/V84AH91/SB4ECA1/SB4ECA1/SB4ECA1/SB4ECA1/SA9ACA1/z08A1/z0J" },
				{ name = "All quarters", ui = 166, art = "Interface\\WorldMap\\naxxramas\\naxxramas5_", top = 3691.22, left = -2330.28, w = 2069.81,
					mask = "z0J/19z09/19A6W7F/19A9T8E/198mE/198mE/198mE/15CmE/15CmE/15CmE/IF2UF/LiF/KjF/KjF/KjF/KjF/KgI/KjF/LiF/LiF/OT2AF/NL452AF/NL452AF/NN252AF/N73E8AF/N73E8AF/O63F8DB/K98C7EA/KA7G3EA/KA1N1FA/KY1FA/KY1FA/KoA/MmA/LmB/KmC/KjF/KhH/KhH/KhH/KX28H/KX19H/MeI/MS2AB61/Me981/MF2LA91/MH1KA91/LI1K9A1/LI1K9A1/LI4ECA1/L61B4ECA1/L52A9ACA1/z08A1/z0J" },
				{ name = "Frostwyrm Lair", ui = 167, art = "Interface\\WorldMap\\naxxramas\\naxxramas6_", top = 3816.54, left = -4866.35, w = 655.94,
					mask = "z0J/19z09/19G9j/19G9j/19G9j/19G9F54C9/196739E63D9/15A748D72I5/15A73D6A2I5/15A73E5A2I5/G72I2A2I5/G62K1A2I5/OK19AB5/OK27D59/OK45R/OKa/PIb/N51Eb/NKb/NFg/NCj/NCj/Q9B7R/Q6ADP/Q6ADP/P68GP/P75LM/O93NL/OZL/OZL/OZL/OZL/OZL/PWN/RUN/RVM/RYJ/SXJ/VUJ/VUJ/VUJ/VTK/VPO/VPH61/WOF81/XMF91/XKH91/YIHA1/ZEKA1/ZBNA1/e6NA1/f5NA1/z08A1/z0J" },
			},
			place = { ["3012,-3434"] = { 5 }, ["3006,-3435"] = { 5 }, ["3317,-3476"] = { 2, 5 }, ["3353,-3620"] = { 2, 5 }, ["3503,-3919"] = { 2, 5 }, ["2678,-3485"] = { 4, 5 }, ["2795,-3709"] = { 4, 5 }, ["2909,-3999"] = { 4, 5 }, ["2756,-3098"] = { 3, 5 }, ["2642,-3388"] = { 3, 5 }, ["2524,-2951"] = { 3, 5 }, ["3309,-3232"] = { 1, 5 }, ["3253,-3311"] = { 1, 5 }, ["3283,-3157"] = { 1, 5 }, ["3508,-2931"] = { 1, 5 }, ["3498,-5350"] = { 6 }, ["3522,-5237"] = { 6 }, ["3746,-5113"] = { 6 } },
		},
		pages = {
			{
				name = "The four wings", tex = "Interface\\AddOns\\MapPal\\Maps\\Naxxramas", px = 1024,
				top = 3602.329, left = -2868.118, ypp = 1.164551,
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs", 3287.4, -3710.3, "stairs", up = "south", climb = 30 },
					{ "Stairs", 2813.1, -2985.6, "stairs", up = "north", climb = 27 },
					{ "Stairs", 2557.4, -3243.8, "stairs", up = "east", climb = 27 },
					{ "Stairs", 3215.1, -2986.3, "stairs", up = "north", climb = 26 },
					{ "Stairs", 3215.1, -3882.3, "stairs", up = "north", climb = 26 },
					{ "Stairs", 3453.7, -3644.8, "stairs", up = "east", climb = 26 },
					{ "Stairs", 3228.7, -3359.0, "stairs", up = "east", climb = 22 },
					{ "Stairs", 3453.8, -3228.4, "stairs", up = "west", climb = 20 },
					{ "Stairs", 3419.2, -2963.5, "stairs", up = "northwest", climb = 15 },
					{ "Stairs", 3477.4, -3020.3, "stairs", up = "northwest", climb = 15 },
					{ "To Sapphiron and Kel'Thuzad (portal)", 3012.0, -3434.0, "ramp", to = 2 },
					{ "Entrance", 3005.9, -3435.0, "door" },
					{ "Anub'Rekhan", 3316.5, -3476.2, loot = "22355:33.3,22362:33.3,22369:33.3,22726:30,22935:20,22936:20,22937:20,22938:20,22939:20" },
					{ "Grand Widow Faerlina", 3353.2, -3620.1, loot = "22355:33.3,22362:33.3,22369:33.3,22726:30,22806:20,22940:20,22941:20,22942:20,22943:20" },
					{ "Maexxna", 3503.0, -3919.2, loot = "22357:55.6,22364:55.6,22371:55.6,22726:30" },
					{ "Noth the Plaguebringer", 2678.0, -3485.1, loot = "22356:33.3,22363:33.3,22370:33.3,22726:30,22816:14.3,23005:14.3,23006:14.3,23028:14.3,23029:14.3,23030:14.3,23031:14.3" },
					{ "Heigan the Unclean", 2795.3, -3708.8, loot = "22356:33.3,22363:33.3,22370:33.3,22726:30,23019:20,23033:20,23035:20,23036:20,23068:20" },
					{ "Loatheb", 2909.4, -3999.5, loot = "22352:55.6,22359:55.6,22366:55.6,22726:30" },
					{ "Instructor Razuvious", 2755.6, -3098.0, loot = "22358:33.3,22365:33.3,22372:33.3,22726:30,23004:16.7,23009:16.7,23014:16.7,23017:16.7,23018:16.7,23219:16.7" },
					{ "Gothik the Harvester", 2642.2, -3388.4, loot = "22358:33.3,22365:33.3,22372:33.3,22726:30,23020:20,23021:20,23023:20,23032:20,23073:20" },
					{ "The Four Horsemen", 2524.3, -2951.3, also = "Highlord Mograine" },
					{ "Patchwerk", 3308.5, -3232.1, loot = "22354:33.3,22361:33.3,22368:33.3,22726:30,22815:20,22818:20,22820:20,22960:20,22961:20" },
					{ "Grobbulus", 3253.3, -3310.7, loot = "22354:33.3,22361:33.3,22368:33.3,22726:30,22803:20,22810:20,22967:20,22968:20,22988:20" },
					{ "Gluth", 3283.1, -3157.0, loot = "22726:30,22813:20,22981:20,22983:20,22994:20,23075:20,22354:8.33,22355:8.33,22356:8.33,22358:8.33,22361:8.33,22362:8.33,22363:8.33,22365:8.33" },
					{ "Thaddius", 3508.0, -2931.3, loot = "22353:55.6,22360:55.6,22367:55.6,22726:30" },
				},
			},
			{
				name = "Frostwyrm Lair", tex = "Interface\\AddOns\\MapPal\\Maps\\Naxxramas_Frostwyrm", px = 1024,
				top = 3790.121, left = -5022.711, ypp = 0.350098,
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs", 3512.4, -5170.9, "stairs", up = "west", climb = 8 },
					{ "Stairs", 3574.8, -5171.5, "stairs", up = "west", climb = 6 },
					{ "Back to the four wings (portal)", 3498.3, -5349.9, "ramp", to = 1, up = true },
					{ "Sapphiron", 3521.5, -5236.8, loot = "23545:50,23547:50,23548:50,23549:50,23040:20,23041:20,23043:20,23045:20,23046:20,23047:20,23048:20,23049:20,23050:20,23242:20" },
					{ "Kel'Thuzad", 3746.4, -5113.4, loot = "22733:100:q,22520:100,23059:21,23060:21,23061:21,23062:21,23063:21,23064:21,23065:21,23066:21,23067:21,22799:20,22819:20,22821:20" },
				},
			},
		},
	},
	-- 1.28.2: Forever's own raids, from the game's minimap art (Hyjal Summit: the mountain part of its map)
	[2981] = {
		name = "Hyjal Summit", tex = "Interface\\AddOns\\MapPal\\Maps\\HyjalSummit", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Anara Chillwind", npc = 249787, loot = "278221:-1,278299:-1,278300:-1,278301:-1,278302:-1,278303:-1,278304:-1,278305:-1,278306:-1,278307:-1,278309:-1,278310:-1,278311:-1,278524:-1,278538:-1,279487:-1" },
			{ "Bandalar, Summit Guardian", npc = 249790, loot = "278202:-1,278203:-1,278204:-1,278205:-1,278206:-1,278207:-1,278208:-1,278209:-1,278210:-1,278211:-1,278212:-1,278213:-1,278214:-1,278215:-1,278496:-1,278509:-1,278513:-1,278519:-1" },
			{ "Old Gloomlurker", npc = 250070, loot = "278226:-1,278227:-1,278413:-1,278414:-1,278416:-1,278417:-1,278418:-1,278419:-1,278420:-1,278421:-1,278422:-1,278424:-1,278425:-1,278426:-1,278503:-1,278508:-1,278510:-1,278514:-1" },
			{ "Tracker Stillwind", npc = 250074, loot = "278389:-1,278390:-1,278410:-1,278412:-1,279040:-1,279041:-1,279042:-1" },
			{ "Ancient of Decay", npc = 250076, loot = "278216:-1,278217:-1,278236:-1,278237:-1,278238:-1,278239:-1,278240:-1,278247:-1,278248:-1,278250:-1,278251:-1,278253:-1,278270:-1,278271:-1,278497:-1,278511:-1,279484:-1,279485:-1,279486:-1" },
			{ "Kathris", npc = 250077, loot = "278229:-1,278445:-1,278449:-1,278450:-1,278453:-1,278474:-1,278505:-1,279028:-1,279029:-1,279030:-1" },
			{ "Nythus the Dreambound", npc = 250078, loot = "278394:-1,278405:-1,278429:-1,278464:-1,278473:-1,278475:-1" },
			{ "Valdrus Blackthorne", npc = 250079, loot = "278427:-1,278481:-1,279482:-1,280207:-1,291869:-1" },
			{ "Vaelorian", npc = 250081, loot = "278218:-1,278255:-1,278256:-1,278257:-1,278258:-1,278259:-1,278260:-1,278263:-1,278264:-1,278267:-1,278268:-1,278269:-1,278526:-1,278539:-1,279489:-1" },
			{ "Lady Starsong", npc = 250083, loot = "278454:-1,278457:-1,279488:-1" },
			{ "Mave Whisperwind", npc = 250085, loot = "278407:-1,278409:-1,278447:-1" },
			{ "Elder Minderel", npc = 253861, loot = "278222:-1,278312:-1,278313:-1,278314:-1,278315:-1,278317:-1,278318:-1,278319:-1,278320:-1,278321:-1,278322:-1,278480:-1,278501:-1,278541:-1,278542:-1,278544:-1" },
			{ "Sylvestris Dusksong", npc = 257638, loot = "278219:-1,278220:-1,278272:-1,278273:-1,278274:-1,278275:-1,278277:-1,278278:-1,278280:-1,278294:-1,278295:-1,278296:-1,278297:-1,278298:-1,278537:-1,278546:-1,278547:-1" },
		},
		bossOrder = false, -- the game has no boss list for it: Wowhead's, in no set order
		top = -3622.9, left = 6185.8, ypp = 3.75,
		spots = {
		},
	},
	[3052] = {
		name = "The Barrow Deeps", tex = "Interface\\AddOns\\MapPal\\Maps\\BarrowDeeps", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Well of Sorrow", npc = 259866, loot = "277178:-1,278661:-1,278667:-1,278927:-1,278928:-1,278929:-1,278930:-1,278931:-1,278932:-1,278933:-1,279495:-1" },
			{ "Chillhowl", npc = 259867, loot = "277172:-1,278555:-1,278607:-1,278611:-1,278615:-1,278616:-1,278656:-1,278657:-1,278666:-1,279493:-1" },
			{ "Khalith the Dreadspinner", npc = 259902, loot = "277174:-1,278659:-1,278660:-1,278664:-1,278934:-1,278935:-1,278936:-1,278938:-1,278939:-1,278942:-1,279496:-1" },
			{ "Elder Tangleclaw", npc = 259904, loot = "277175:-1,278668:-1,278669:-1,278947:-1,278958:-1,278959:-1,278960:-1,278961:-1,278962:-1,278963:-1,279497:-1" },
			{ "Amethrax", npc = 259907, loot = "277179:-1,278614:-1,278658:-1,278662:-1,278663:-1,278914:-1,278918:-1,278919:-1,278920:-1,278921:-1,279494:-1" },
		},
		bossOrder = false, -- the game has no boss list for it: Wowhead's, in no set order
		top = 1456.3, left = 818.8, ypp = 1.5234,
		spots = {
		},
	},
	[2959] = {
		name = "City of Dalaran", tex = "Interface\\AddOns\\MapPal\\Maps\\CityOfDalaran", px = 1024,
		bosses = { -- spots on the map not known yet: the game's own boss list, in its order (rares after)
			{ "Arcane Anomaly", npc = 245999, loot = "273031:-1,273034:-1,273035:-1" },
			{ "Fel Ancient", npc = 246003, loot = "273037:-1,273038:-1,273039:-1" },
			{ "Mana Devourer", npc = 246008, loot = "273040:-1,273041:-1,273042:-1" },
			{ "Mana Elemental" },
			{ "Unstable Sentinel", npc = 246017, loot = "273046:-1,273047:-1,273048:-1" },
			{ "Lyn the Ignored", npc = 247032, loot = "273053:-1,273054:-1,273055:-1" },
			{ "Atrexis the Grave Knight", npc = 247126, loot = "273032:-1,273033:-1,273036:-1" },
			{ "Mana Wraith" },
			{ "Shade of the Archmage", npc = 246020, loot = "273049:-1,273051:-1,273052:-1" },
			{ "Arcanic Enigma", npc = 246016, loot = "273043:-1,273044:-1,273045:-1", extra = true },
		},
		top = 606.667, left = 713.333, ypp = 0.768229,
		spots = {
			{ "Entrance", 348.9, 442.0, "door" },
		},
	},
}

-- which level a spot is on: short label ("Lower"), tooltip line; nil on one-level maps
function DM.Height(m, spot)
	local L = m.levels
	if not (L and spot.z) or spot[4] == "door" or spot[4] == "ramp" then return nil, nil end
	local k = 1
	for _, c in ipairs(L.cuts) do if spot.z > c then k = k + 1 end end
	return L.names[k], L.names[k] .. " level" .. (k == L.home and " (same as the entrance)" or "")
end

-- what a spot is: "door", "link" (to another floor), "stairs" or "boss"
-- boss portrait: the game's round creature portrait in place of the skull (display ids in DungeonGivers.lua)
function DM.BossPortrait(tex, id, name)
	local d = DM.BOSSDISPLAY and DM.BOSSDISPLAY[id] and DM.BOSSDISPLAY[id][name]
	if not d or type(SetPortraitTextureFromCreatureDisplayID) ~= "function" then return false end
	return pcall(SetPortraitTextureFromCreatureDisplayID, tex, d) and true or false
end
-- the minimap-button gold ring around a portrait (b.ring made with the mark)
function DM.PortraitRing(b, on)
	if not on then b.ring:Hide(); return end
	local w = b:GetWidth() or 22
	b.ring:ClearAllPoints()
	b.ring:SetSize(w * 53 / 20, w * 53 / 20)
	b.ring:SetPoint("TOPLEFT", b, "TOPLEFT", -w * 7 / 20, w * 6 / 20)
	b.ring:Show()
end
function DM.Kind(spot)
	local k = spot[4]
	if k == "door" then return "door" elseif k == "ramp" then return "link" elseif k == "stairs" then return "stairs" end
	return "boss"
end
-- which groups of markers are shown (all on unless switched off in the Layers menu)
DM.LAYERS = { { "boss", "Bosses" }, { "rare", "Rare spawns" }, { "chest", "Chests" }, { "qgiver", "Quest pickups and turn-ins" }, { "quest", "Quest objectives" }, { "gate", "Doors and gates" }, { "door", "Entrances" }, { "link", "Ways to other floors" }, { "stairs", "Stairs on the same floor" }, { "area", "Area names" } }
DM.LAYER_OFF = { stairs = true, chest = true, quest = true, route = true } -- off until switched on: busy, and they don't change floor
function DM.LayerOn(key)
	local l = S().dungeonLayers
	-- 1.35: objectives became optional (off); forget an old saved "on" once
	if l and not S().questLayer135 then S().questLayer135 = true; l.quest = nil end
	-- 1.41: the boss route is a view you switch on (Route button), not on by default; forget an old saved "on" once
	if l and not S().routeView141 then S().routeView141 = true; l.route = nil end
	if l and l[key] ~= nil then return l[key] end
	return not DM.LAYER_OFF[key]
end
-- only the biggest climbs on a page get a stairs marker: at most 4, each 8 yd or more
DM.STAIRS_MAX, DM.STAIRS_MIN = 4, 8
function DM.BigStairs(m)
	if m._big then return m._big end
	local list = {}
	for _, s in ipairs(m.spots or {}) do
		if s[4] == "stairs" and (s.climb or 0) >= DM.STAIRS_MIN then list[#list + 1] = s end
	end
	table.sort(list, function(a, b) return (a.climb or 0) > (b.climb or 0) end)
	local keep = {}
	for i = 1, math.min(DM.STAIRS_MAX, #list) do keep[list[i]] = true end
	m._big = keep
	return keep
end
function DM.SetLayer(key, on)
	S().dungeonLayers = S().dungeonLayers or {}
	S().dungeonLayers[key] = on and true or false
	if DM.Redraw then DM.Redraw() end
end

-- every boss of a dungeon, page by page starting with the entrance floor: { spot, page }
function DM.Bosses(id)
	local mm = DM.MAPS[id]
	if not mm then return {} end
	local pages, out = DM.Pages(mm), {}
	local order = { mm.start or 1 }
	for p = 1, #pages do if p ~= order[1] then order[#order + 1] = p end end
	-- event bosses (s.late; late = 3 for ones added later still) come after the rest, so adding one never renumbers the saved path legs (keys = these indices)
	for pass = 1, 3 do
		for _, p in ipairs(order) do
			for _, s in ipairs(pages[p].spots or {}) do
				if DM.Kind(s) == "boss" and (s.late == true and 2 or s.late or 1) == pass then out[#out + 1] = { s, p } end
			end
		end
	end
	-- Forever's own dungeons: the game's boss list. Bosses with an approximate spot (DM.BOSSGUESS, DungeonExtras.lua)
	-- show on its page (default the first); the rest stay in the list only (page 0)
	local guess = DM.BOSSGUESS and DM.BOSSGUESS[id]
	for _, s in ipairs(mm.bosses or {}) do
		local g = guess and guess[s[1]]
		if g and not s[2] then s[2], s[3], s.z, s.guess, s.gnote = g[1], g[2], g.z, true, g.note end
		out[#out + 1] = { s, s[2] and (g and g[3] or 1) or 0 }
	end
	return out
end
-- the route: your own pick, one shared with you, or the suggested one (every boss that isn't a rare)
function DM.Route(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	local all = DM.Bosses(id)
	local sel = {}
	if r and r.sel then
		for _, i in ipairs(r.sel) do if all[i] then sel[#sel + 1] = i end end
	else
		sel = DM.Suggested(id, DM.DefaultPreset(id))
	end
	return sel, all, r and r.from, DM.RouteDoor(id)
end
-- which way in the route starts from (1 = the map's entrance; 2 = its second one, e.g. Stratholme's Service Entrance)
function DM.DefaultPreset(id)
	local prs = PRESETS[id]
	if not prs then return nil end
	local pg = S().dungeonMapPage and S().dungeonMapPage[id]
	for k, pr in ipairs(prs) do
		for _, q in ipairs(pr.pages or {}) do if q == pg then return k end end
	end
	return 1
end
function DM.RouteDoor(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	if r and r.sel then return r.door or 1 end
	return PRESETS[id] and PRESETS[id][DM.DefaultPreset(id)].door or 1
end
-- the preset the route came from, if it's still the untouched preset
function DM.RoutePreset(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	if r and r.sel then return r.preset end
	return DM.DefaultPreset(id)
end
-- path key of the start: 0 for the entrance, "d2" for the second way in
function DM.StartKey(door) return (door and door > 1) and ("d" .. door) or 0 end
-- the nth entrance spot on the map, and its page
function DM.Door(id, n)
	if not n or n <= 1 then return DM.Entrance(id) end
	local k = 0
	for q, pg in ipairs(DM.Pages(DM.MAPS[id])) do
		for _, s in ipairs(pg.spots or {}) do
			if s[4] == "door" then k = k + 1; if k == n then return s, q end end
		end
	end
	return DM.Entrance(id)
end
-- opened from an entrance on the world map: that way in's part of the dungeon (Dire Maul wing, Stratholme gate),
-- unless you picked bosses by hand, which stays
function DM.OpenAt(id, preset)
	local pr = preset and PRESETS[id] and PRESETS[id][preset]
	if not pr then return DM.Show(id) end
	local r = S().dungeonRoute and S().dungeonRoute[id]
	if not (r and r.sel) or r.preset then DM.UsePreset(id, preset) end
	return DM.Show(id, (not DM.PaperOn(id)) and pr.pages and pr.pages[1] or nil)
end
function DM.UsePreset(id, k)
	local pr = PRESETS[id] and PRESETS[id][k]
	if not pr then return end
	DM.SetRoute(id, DM.Suggested(id, k), nil, pr.door, k)
end
-- every boss but the rares, in the checked order where we have one (else map order)
local sugCache = {}
function DM.Suggested(id, preset)
	local ck = preset and (id .. ":" .. preset) or id
	if sugCache[ck] then local c = {}; for k, v in ipairs(sugCache[ck]) do c[k] = v end; return c end
	local all, sel = DM.Bosses(id), {}
	for i, b in ipairs(all) do if not b[1].rare then sel[#sel + 1] = i end end
	local pr = preset and PRESETS[id] and PRESETS[id][preset]
	local o = pr and pr.bosses or ORDER[id]
	if o then
		local function rank(i)
			for k, nm in ipairs(o) do if NameIs(all[i][1][1], nm) then return k end end
		end
		if pr then -- a part of the dungeon: only its bosses
			local keep = {}
			for _, i in ipairs(sel) do if rank(i) then keep[#keep + 1] = i end end
			sel = keep
		end
		table.sort(sel, function(a, b) return (rank(a) or 1000 + a) < (rank(b) or 1000 + b) end)
	elseif DM.PATHS and DM.PATHS[id] then
		-- no checked order: walk to the nearest boss next, by walking distance (bosses with no path go last, in map order)
		local function walk(a, b)
			local pts = DM.Leg(id, a, b)
			if not pts then return nil end
			local d = 0
			for k = 2, #pts do d = d + math.sqrt((pts[k][1] - pts[k - 1][1]) ^ 2 + (pts[k][2] - pts[k - 1][2]) ^ 2) end
			return d
		end
		local left, out, at = {}, {}, 0
		for _, i in ipairs(sel) do left[i] = true end
		while true do
			local best, bd
			for _, i in ipairs(sel) do
				if left[i] then
					local d = walk(at, i)
					if d and (not bd or d < bd) then best, bd = i, d end
				end
			end
			if not best then break end
			out[#out + 1] = best; left[best] = nil; at = best
		end
		for _, i in ipairs(sel) do if left[i] then out[#out + 1] = i end end
		sel = out
	end
	sugCache[ck] = sel
	local c = {}; for k, v in ipairs(sel) do c[k] = v end
	return c
end
-- move a boss one place earlier (-1) or later (+1) in your route
function DM.MoveInRoute(id, idx, dir)
	local sel, _, from = DM.Route(id)
	local cur = {}
	for k, i in ipairs(sel) do cur[k] = i end
	for k, i in ipairs(cur) do
		if i == idx then
			local j = k + dir
			if j >= 1 and j <= #cur then cur[k], cur[j] = cur[j], cur[k]; DM.SetRoute(id, cur, from) end
			return
		end
	end
end
-- doors on the way: gates within 8 yd of the route's walking paths
function DM.GatesOnRoute(id)
	local gates = DM.GATES[id]
	if not gates then return {} end
	local sel = DM.Route(id)
	local stops = { DM.StartKey(DM.RouteDoor(id)) }
	for _, i in ipairs(sel) do stops[#stops + 1] = i end
	local hit, out = {}, {}
	for k = 2, #stops do
		local pts = DM.Leg(id, stops[k - 1], stops[k])
		for _, p in ipairs(pts or {}) do
			for gi, g in ipairs(gates) do
				if not hit[gi] and (p[1] - g[1]) ^ 2 + (p[2] - g[2]) ^ 2 < 64 and math.abs((p[3] or g[3]) - g[3]) < 8 then
					hit[gi] = true; out[#out + 1] = g
				end
			end
		end
	end
	return out
end
function DM.SetRoute(id, sel, from, door, preset)
	S().dungeonRoute = S().dungeonRoute or {}
	if sel and not door then door = DM.RouteDoor(id) end -- edits keep the way in
	S().dungeonRoute[id] = sel and { sel = sel, from = from, door = (door and door > 1) and door or nil, preset = preset } or nil
	if DM.Redraw then DM.Redraw(id) end
	if DM.UpdateLegBar then DM.UpdateLegBar() end
	if DM.RefreshRoutePanel then DM.RefreshRoutePanel() end
end

-- the leg you're on: route stop number k (1 = first boss), drawn bright; the rest of the route is faint
function DM.NextStop(id)
	local sel = DM.Route(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	local k = (r and r.at) or 1
	return math.max(1, math.min(#sel, k)), #sel
end
function DM.SetNextStop(id, k)
	local sel = DM.Route(id)
	if #sel == 0 then return end
	S().dungeonRoute = S().dungeonRoute or {}
	local r = S().dungeonRoute[id]
	if not r then DM.SetRoute(id, sel); r = S().dungeonRoute[id] end
	r.at = math.max(1, math.min(#sel, k))
	-- show the leg you're on, filling the view (a player: Next zoomed out instead of showing the next journey)
	if DM.ShowLeg and DM.ShowLeg(id) then return end
	if DM.Redraw then DM.Redraw(id) end
	if DM.UpdateLegBar then DM.UpdateLegBar() end
end
-- a boss died: if it's on your route, the next leg starts from it
-- 1.43.2: the game hides creature names in dungeons, so a dead target's name is usually unreadable there, and
-- whether Forever sends ENCOUNTER_END for every boss is unknown. Tooltips only promise the auto step once it has
-- worked for you (settings.routeAutoVia = which signal did it).
function DM.AutoStepSeen() return S().routeAutoVia ~= nil end
function DM.BossDown(name, via)
	local id = DM.InstanceID()
	if not (id and DM.MAPS[id] and name) then return end
	local sel, all = DM.Route(id)
	for k, i in ipairs(sel) do
		if NameIs(all[i][1][1], name) and k >= DM.NextStop(id) then
			if k < #sel then DM.SetNextStop(id, k + 1) end
			S().routeAutoVia = via or "target"
			return k
		end
	end
end

-- a dungeon's pages: its wings, or just itself
function DM.Pages(m) return m.pages or { m } end
-- a Forever dungeon with bosses that have no spot at all (list only)
function DM.Unplaced(id)
	local mm = DM.MAPS[id]
	if not (mm and mm.bosses) then return false end
	for _, b in ipairs(DM.Bosses(id)) do if b[2] == 0 then return true end end
	return false
end

-- 0-1 on the image for a world spot
function DM.ToImage(m, wx, wy)
	return (m.left - wy) / m.ypp / m.px, (m.top - wx) / m.ypp / m.px
end

function DM.InstanceID()
	if not GetInstanceInfo then return nil end
	local id = select(8, GetInstanceInfo())
	return tonumber(id)
end

-- where the game says you are, if it says (nil inside most dungeons on modern clients)
function DM.PlayerWorld()
	if not UnitPosition then return nil end
	local ok, wx, wy, wz = pcall(function()
		local a, b, c = UnitPosition("player")
		if type(a) ~= "number" or type(b) ~= "number" then return nil end
		return a + 0, b + 0, type(c) == "number" and c + 0 or nil -- errors on secret values
	end)
	if ok and wx then return wx, wy, wz end
end

---------------------------------------------------------------------------
-- What's worth knowing about a boss, for you: best-in-slot drops (WarlockPal),
-- items you starred (QuestPal's Rewards tab), items your quests need, rares.
-- Every Pal is optional: each check just skips when its Pal isn't there.
---------------------------------------------------------------------------
local function Global(name) local t = rawget(_G, name); return type(t) == "table" and t or nil end
local function ItemName(id, fallback)
	local n = U.ItemInfo and U.ItemInfo(id) -- Forever has no global GetItemInfo
	return n or fallback or ("item " .. id)
end
local function Pct(p) if p < 0 then return "chance unknown" end return p >= 10 and ("%d%%"):format(math.floor(p + 0.5)) or ("%.1f%%"):format(p) end

function DM.Loot(spot)
	local out = {}
	for part in (spot.loot or ""):gmatch("[^,]+") do
		local id, p, q = part:match("^(%d+):([%d.]+)(:?q?)")
		if id then out[#out + 1] = { id = tonumber(id), pct = tonumber(p), quest = q == ":q" } end
	end
	return out
end

-- { lines = { {text, r, g, b} }, bis = bool, quest = bool, star = bool }
function DM.Notes(spot)
	local n = { lines = {} }
	local function add(t, r, g, b) n.lines[#n.lines + 1] = { t, r, g, b } end
	if spot.rare then add("Rare: may not be there every run", 0.75, 0.75, 1) end
	local wl, qp = Global("WarlockPalAPI"), Global("QuestPalDB")
	local wanted = qp and type(qp.wanted) == "table" and qp.wanted or nil
	for _, d in ipairs(DM.Loot(spot)) do
		local b = wl and type(wl.BisFor) == "function" and wl.BisFor(d.id)
		if b and not b.worn and (b.gain or 0) > 0 then
			n.bis = true
			add(("BiS #%d %s: %s (%s), +%d%% over yours"):format(b.rank, b.slot, ItemName(d.id, b.name), Pct(d.pct), math.floor((b.pct or 0) + 0.5)), 1, 0.82, 0)
		end
		if wanted and wanted[d.id] then
			n.star = true
			add(("Starred: %s (%s)"):format(ItemName(d.id), Pct(d.pct)), 1, 0.82, 0)
		end
		if ns.QuestItems and ns.QuestItems.LogQuestsFor then
			local qs = ns.QuestItems.LogQuestsFor(d.id)
			if qs[1] then
				n.quest = true
				add(("For your quest %s: %s"):format(qs[1].title or "?", ItemName(d.id)), 1, 1, 0.3)
			end
		end
	end
	return n
end

-- one chat line on entering: the bosses worth your time
function DM.EnterSummary(id)
	local m = DM.MAPS[id]
	if not m then return nil end
	local parts = {}
	local lists = {}
	for _, pg in ipairs(DM.Pages(m)) do lists[#lists + 1] = pg.spots end
	lists[#lists + 1] = m.bosses or {}
	for _, spots in ipairs(lists) do for _, sp in ipairs(spots) do
		if sp.loot then
			local n = DM.Notes(sp)
			local why = {}
			if n.bis then why[#why + 1] = "BiS" end
			if n.star then why[#why + 1] = "starred" end
			if n.quest then why[#why + 1] = "quest" end
			if #why > 0 then parts[#parts + 1] = sp[1] .. " (" .. table.concat(why, ", ") .. ")" end
		end
	end end
	if #parts == 0 then return nil end
	return m.name .. ": worth it for you: " .. table.concat(parts, "; ") .. (m.bosses and ". Hover them in the dungeon map's boss list." or ". Hover the bosses on the dungeon map.")
end

---------------------------------------------------------------------------
-- Quest targets inside a dungeon: who to kill, what to loot (and from whom), what to click,
-- for quests in your log, gone once the game says that part is done. Data: DungeonQuests.lua.
---------------------------------------------------------------------------
local function QL() return rawget(_G, "C_QuestLog") end
-- nil when the quest isn't in your log; else { complete = bool, objs = { {text, finished} } }
function DM.QuestState(q)
	local C = QL()
	local inLog = false
	if C and C.IsOnQuest then local ok, v = pcall(C.IsOnQuest, q); inLog = ok and v and true or false end
	if not inLog and C and C.GetLogIndexForQuestID then local ok, v = pcall(C.GetLogIndexForQuestID, q); inLog = ok and v and v > 0 or false end
	if not inLog and GetQuestLogIndexByID then local ok, v = pcall(GetQuestLogIndexByID, q); inLog = ok and v and v > 0 or false end
	if not inLog then return nil end
	local st = { complete = false, objs = {} }
	if C and C.IsComplete then local ok, v = pcall(C.IsComplete, q); st.complete = ok and v and true or false end
	if C and C.GetQuestObjectives then
		local ok, list = pcall(C.GetQuestObjectives, q)
		if ok and type(list) == "table" then
			for _, o in ipairs(list) do st.objs[#st.objs + 1] = { type(o.text) == "string" and o.text or "", o.finished and true or false } end
		end
	end
	return st
end
local function ObjName(o)
	if o.item then return o.t or ItemName(o.item) end
	return o.who ~= "?" and o.who or o.t
end
-- has the game marked this part done? (matched by name in the objective text)
local function PartDone(st, o)
	local nm = ObjName(o)
	if not nm then return false end
	nm = nm:lower()
	for _, g in ipairs(st.objs) do
		if g[1]:lower():find(nm, 1, true) then return g[2] end
	end
	return false
end
function DM.QuestLine(e, o, st)
	local what = ObjName(o) or "?"
	if o.k == "kill" then
		-- quest data files talks, rescues and escorts as "kill" too: trust the game's own wording
		local nm = (o.who ~= "?" and o.who or what)
		for _, g in ipairs(st and st.objs or {}) do
			if g[1]:lower():find(nm:lower(), 1, true) then
				if g[1]:lower():find("slain", 1, true) or g[1]:lower():find("killed", 1, true) then return ("Kill %s"):format(nm), e.n end
				return (g[1]:gsub(":%s*%d+%s*/%s*%d+%s*$", "")), e.n
			end
		end
		if #(st and st.objs or {}) == 0 then return ("Find %s"):format(nm), e.n end
		return ("Kill %s"):format(nm), e.n
	end
	if o.k == "loot" then return ("Loot %s from %s"):format(what, o.who), e.n end
	if o.item then return ("Take %s from the %s"):format(what, o.who), e.n end
	return ("Click the %s"):format(o.who), e.n
end
-- what your log needs here: { { x, y, z, who, lines = { "Kill X (Quest)" } } }, merged by place
-- quest givers and turn-ins inside the dungeon (DungeonGivers.lua): "!" you can accept, "?" ready to turn in,
-- grey "?" in your log but not complete yet
local function QDone(q)
	local C = QL()
	local f = C and type(C.IsQuestFlaggedCompleted) == "function" and C.IsQuestFlaggedCompleted or type(IsQuestFlaggedCompleted) == "function" and IsQuestFlaggedCompleted
	if not f then return false end
	local ok, v = pcall(f, q)
	return ok and v == true
end
function DM.QuestCanAccept(q)
	local info = DM.QINFO and DM.QINFO[q]
	if not info or QDone(q) or DM.QuestState(q) then return false end
	local lv = type(UnitLevel) == "function" and tonumber(UnitLevel("player")) or 0
	if lv < (info[2] or 0) then return false end
	for _, p in ipairs(info[3] or {}) do if not QDone(p) then return false end end
	if info[4] and #info[4] > 0 then
		local any = false
		for _, p in ipairs(info[4]) do if QDone(p) then any = true end end
		if not any then return false end
	end
	return true
end
function DM.QuestGiverMarks(id)
	local out = {}
	for _, g in ipairs(DM.QUESTNPCS and DM.QUESTNPCS[id] or {}) do
		local lines, ready, open, can = {}, false, false, false
		for _, q in ipairs(g.take or {}) do
			local st = DM.QuestState(q)
			local n = DM.QINFO[q] and DM.QINFO[q][1] or ("Quest " .. q)
			if st and st.complete then ready = true; lines[#lines + 1] = "Turn in: " .. n
			elseif st then open = true; lines[#lines + 1] = "|cffbbbbbbTurn in: " .. n .. " (not completed)|r" end
		end
		for _, q in ipairs(g.give or {}) do
			if DM.QuestCanAccept(q) then can = true; lines[#lines + 1] = "Accept: " .. (DM.QINFO[q][1]) end
		end
		if ready or can or open then
			out[#out + 1] = { g[2], g[3], g[4], name = g[1], lines = lines,
				icon = (ready or not can) and TURNIN or QUEST, grey = not ready and not can }
		end
	end
	return out
end
function DM.QuestTargets(id)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not list then return {} end
	local out, byKey = {}, {}
	for _, e in ipairs(list) do
		local st = DM.QuestState(e.q)
		if st and not st.complete then
			for _, o in ipairs(e.o) do
				if not PartDone(st, o) then
					local line, qn = DM.QuestLine(e, o, st)
					local text = line .. " |cffbbbbbb(" .. qn .. ")|r"
					for x, y, z in (o.at or ""):gmatch("([^,;]+),([^,;]+),([^,;]+),[^;]*") do
						x, y, z = tonumber(x), tonumber(y), tonumber(z)
						local key = math.floor(x / 12) .. ":" .. math.floor(y / 12) .. ":" .. math.floor(z / 10)
						local t = byKey[key]
						if not t then t = { x, y, z, o.who, lines = {}, seen = {}, quests = {} }; byKey[key] = t; out[#out + 1] = t end
						if not t.seen[text] then t.seen[text] = true; t.lines[#t.lines + 1] = text end
						t.quests[e.q] = true
					end
				end
			end
		end
	end
	return out
end
-- what a boss in the list still means for quests in your log: { "Loot X (quest)" ... }
function DM.BossQuests(id, name)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not (list and name) then return {} end
	local out, seen = {}, {}
	for _, e in ipairs(list) do
		local st
		for _, o in ipairs(e.o) do
			if o.who and o.who ~= "anyone" and NameIs(name, o.who) then
				st = st or DM.QuestState(e.q) or false
				if st and not st.complete and not PartDone(st, o) then
					local line, qn = DM.QuestLine(e, o, st)
					local t = line .. " (" .. qn .. ")"
					if not seen[t] then seen[t] = true; out[#out + 1] = t end
				end
			end
		end
	end
	return out
end
-- by name, for reminders: what a target (npc or object name) still gives your quests
function DM.NeedsFrom(id, name)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not (list and name) then return {} end
	local out = {}
	for _, e in ipairs(list) do
		local st
		for _, o in ipairs(e.o) do
			if o.who == name and o.k ~= "kill" then
				st = st or DM.QuestState(e.q) or false
				if st and not st.complete and not PartDone(st, o) then out[#out + 1] = { o = o, quest = e.n, q = e.q } end
			end
		end
	end
	return out
end

local frame, view, canvas, tex, arrow, spotPool, shownID, shownPage = nil, nil, nil, nil, nil, {}, nil, 1
DM.spotPool = spotPool -- read by tests
local picker -- the map list (Maps button / click the title)

-- redraw what's open (optionally only if it's this dungeon); used by the layer and route setters above
function DM.Redraw(id)
	if frame and frame:IsShown() and shownID and (not id or shownID == id) then DM.Show(shownID, shownPage) end
end
local VIEW, zoom, panX, panY = 512, 1, 0, 0
-- the parchment is wider than tall: the view is cut to its height (no black bands), bandTop = empty share above it
local viewH, bandTop = 512, 0
local arrowU, arrowV

-- every page of every map, for browsing outside a dungeon
function DM.All()
	local ids = {}
	for id in pairs(DM.MAPS) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b) return DM.MAPS[a].name < DM.MAPS[b].name end)
	local all = {}
	for _, id in ipairs(ids) do for p = 1, #DM.Pages(DM.MAPS[id]) do all[#all + 1] = { id, p } end end
	return all
end

-- the map picker: every map in three groups, dungeons by level (classic level ranges)
DM.LEVELS = { [389] = "13-18", [36] = "17-26", [43] = "17-24", [33] = "22-30", [48] = "24-32", [34] = "24-32", [90] = "29-38", [47] = "29-38",
	[189] = "34-45", [129] = "37-46", [70] = "41-51", [209] = "44-54", [349] = "46-55", [109] = "50-56", [230] = "52-60", [229] = "55-60",
	[429] = "55-60", [289] = "58-60", [329] = "58-60" }
DM.RAIDS = { 309, 409, 249, 509, 469, 531, 533, 2981, 3052 } -- roughly the order people go; then Forever's own raids
function DM.Groups()
	local raid, dung, other = {}, {}, {}
	for _, id in ipairs(DM.RAIDS) do if DM.MAPS[id] then raid[#raid + 1] = id end end
	local isRaid = {}; for _, id in ipairs(DM.RAIDS) do isRaid[id] = true end
	for id in pairs(DM.MAPS) do
		if not isRaid[id] then if DM.LEVELS[id] then dung[#dung + 1] = id else other[#other + 1] = id end end
	end
	local function lo(id) return tonumber(DM.LEVELS[id]:match("^(%d+)")) end
	table.sort(dung, function(a, b) if lo(a) ~= lo(b) then return lo(a) < lo(b) end return DM.MAPS[a].name < DM.MAPS[b].name end)
	table.sort(other, function(a, b) return DM.MAPS[a].name < DM.MAPS[b].name end)
	return { { "Dungeons", dung }, { "Raids", raid }, { "Forever's own dungeons", other } }
end

-- which wing you're in: from where the game puts you, else the subzone name, else the last one shown
function DM.PickPage(id)
	local m = DM.MAPS[id]
	local pages = DM.Pages(m)
	if #pages == 1 then return 1 end
	local wx, wy, wz
	if DM.InstanceID() == id then wx, wy, wz = DM.PlayerWorld() end
	if wx then
		local first
		for i, pg in ipairs(pages) do
			local u, v = DM.ToImage(pg, wx, wy)
			if u >= 0 and u <= 1 and v >= 0 and v <= 1 then
				-- floor pages share one picture: the height says which floor
				if not (pg.floor and wz) or (wz >= pg.floor[1] - 2 and wz < pg.floor[2] + 2) then return i end
				first = first or i
			end
		end
		if first then return first end
	end
	local _, parts = DM.HereRoom(id)
	local rp = parts and DM.RoomPage(parts)
	if rp and pages[rp] then return rp end
	local sub = GetSubZoneText and GetSubZoneText() or ""
	if sub ~= "" then
		for i, pg in ipairs(pages) do
			for _, z in ipairs(pg.zones or {}) do if z == sub then return i end end
		end
	end
	local last = S().dungeonMapPage and S().dungeonMapPage[id]
	return (last and pages[last]) and last or m.start or 1
end

---------------------------------------------------------------------------
-- Inside a dungeon the game may hide your x/y from addons, but it knows which of its
-- own dungeon maps (uiMap) you're on. Two more ways to show you, both guarded:
--  1. the uiMap position, if readable, turned into world yards;
--  2. the game's own arrow: a UnitPositionFrame laid over that uiMap's area on our
--     picture. The engine draws the arrow itself; we never see the numbers.
---------------------------------------------------------------------------
local function Plain(v)
	if type(v) ~= "number" then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end
function DM.UiMap()
	if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
	local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
	return ok and Plain(id) or nil
end
local function Vec(x, y) return CreateVector2D and CreateVector2D(x, y) or { x = x, y = y } end
-- world yards of a point on a uiMap (static map data, not your position)
function DM.MapToWorld(map, x, y)
	if not (C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
	local ok, _, pos = pcall(C_Map.GetWorldPosFromMapPos, map, Vec(x, y))
	if not ok or type(pos) ~= "table" then return nil end
	local wx, wy = pos.x, pos.y
	if (wx == nil or wy == nil) and pos.GetXY then wx, wy = pos:GetXY() end
	wx, wy = Plain(wx), Plain(wy)
	if wx and wy then return wx, wy end
end
function DM.MapPlayerWorld()
	local map = DM.UiMap()
	if not (map and C_Map.GetPlayerMapPosition) then return nil end
	local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
	if not ok or type(pos) ~= "table" then return nil end
	local okXY, x, y = pcall(function() if pos.GetXY then return pos:GetXY() end return pos.x, pos.y end)
	x, y = okXY and Plain(x), okXY and Plain(y)
	if not (x and y) or (x <= 0 and y <= 0) then return nil end
	return DM.MapToWorld(map, x, y)
end
local engine -- the UnitPositionFrame, false if the game won't make one
local function Try(f, name, ...)
	local fn = f[name]
	if type(fn) ~= "function" then return false end
	return (pcall(fn, f, ...))
end
function DM.EngineDot()
	if engine == nil then
		local ok, f = pcall(CreateFrame, "UnitPositionFrame", nil, canvas)
		engine = ok and f or false
		if engine then
			engine:SetFrameLevel(canvas:GetFrameLevel() + 15)
			Try(engine, "SetPinTexture", "player", "Interface\\WorldMap\\WorldMapArrow")
			Try(engine, "SetPinSize", "player", 24)
			Try(engine, "SetShouldShowUnits", "player", true)
			Try(engine, "SetPlayerPingTexture", 1, "Interface\\Minimap\\UI-Minimap-Ping-Center", 32, 32)
		end
	end
	return engine or nil
end
-- lay the engine's frame over the uiMap's corners on our picture; false if it can't
function DM.PlaceEngineDot(m, size)
	local map = DM.UiMap()
	local f = map and DM.EngineDot()
	if not f then if engine then engine:Hide() end return false end
	local ax, ay = DM.MapToWorld(map, 0, 0)
	local bx, by = DM.MapToWorld(map, 1, 1)
	if not (ax and bx) then f:Hide() return false end
	local u0, v0 = DM.ToImage(m, ax, ay)
	local u1, v1 = DM.ToImage(m, bx, by)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", canvas, "TOPLEFT", u0 * size, -v0 * size)
	f:SetPoint("BOTTOMRIGHT", canvas, "TOPLEFT", u1 * size, -v1 * size)
	if f.engineMap ~= map then Try(f, "SetUiMapID", map); f.engineMap = map end
	-- classic-style frames want the unit list each time
	if Try(f, "ClearUnits") then
		Try(f, "AddUnit", "player", "Interface\\WorldMap\\WorldMapArrow", 24, 24, 1, 1, 1, 1, 7, true)
		Try(f, "FinalizeUnits")
	end
	Try(f, "UpdatePlayerPins")
	f:Show()
	return true
end

local function Probe(id)
	local db = ns.db
	if not db then return end
	db.dungeonProbe = db.dungeonProbe or {}
	local wx, wy = DM.PlayerWorld()
	local best = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local pos
	if best and C_Map.GetPlayerMapPosition then
		local ok, p = pcall(C_Map.GetPlayerMapPosition, best, "player")
		pos = ok and p and p.x and true or false
	end
	local mx = DM.MapPlayerWorld()
	local cx = best and DM.MapToWorld(best, 0, 0)
	local okF, f = pcall(CreateFrame, "UnitPositionFrame")
	local methods = {}
	if okF and f then
		for _, n in ipairs({ "SetUiMapID", "AddUnit", "ClearUnits", "FinalizeUnits", "SetPinTexture", "SetPinSize", "UpdatePlayerPins", "SetShouldShowUnits", "SetPlayerPingTexture" }) do
			if type(f[n]) == "function" then methods[#methods + 1] = n end
		end
		f:Hide()
	end
	db.dungeonProbe[id] = { unitPosition = wx and true or false, x = wx, y = wy, uiMap = best, mapPosition = pos,
		mapWorld = mx and true or false, mapCorners = cx and true or false,
		engineFrame = (okF and f) and table.concat(methods, ",") or ("no: " .. tostring(f)),
		facing = (GetPlayerFacing and pcall(GetPlayerFacing)) and true or false, when = date and date("%Y-%m-%d %H:%M") }
end

-- window size: bigger by default (a player: "window is too small"); drag the corner grip, or Shift+wheel
DM.SCALE_DEFAULT, DM.SCALE_MAX = 1.5, 2.2
function DM.MapScale() return S().dungeonMapScale or DM.SCALE_DEFAULT end
local function Make()
	if frame then return end
	frame = CreateFrame("Frame", "MapPalDungeonMap", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(532, 556)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	if frame.SetToplevel then frame:SetToplevel(true) end
	frame:HookScript("OnHide", function(self) DM.docked = nil; self:SetFrameStrata("HIGH") end)
	frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		DM.docked = nil
		local x, y = self:GetLeft(), self:GetTop()
		if x and y then S().dungeonMapPos = { x, y } end
	end)
	if frame.SetBackdrop then
		frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	-- the title sits between the buttons (left) and the close button, so a long name can't run over them;
	-- the page arrows sit at the ends of that space
	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 282, -14)
	title:SetPoint("TOPRIGHT", -64, -14)
	title:SetJustifyH("CENTER")
	if title.SetWordWrap then title:SetWordWrap(false) end
	frame.title = title
	title:Hide() -- 1.41: the breadcrumb bar names the map
	-- breadcrumb bar, like the game's world map: "Dungeons > Scholomance v". The first part lists every map,
	-- the second the maps beside this one
	local bar = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	bar:SetPoint("TOPLEFT", 10, -7)
	bar:SetPoint("TOPRIGHT", -168, -7)
	bar:SetHeight(22)
	if bar.SetBackdrop then
		bar:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
		bar:SetBackdropColor(0.12, 0.06, 0.04, 0.95)
	end
	local function Crumb(onClick, drop)
		local b = CreateFrame("Button", nil, bar)
		b:SetHeight(20)
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.text:SetPoint("LEFT", 6, 0)
		if b.text.SetWordWrap then b.text:SetWordWrap(false) end
		if drop then
			b.arrow = b:CreateTexture(nil, "OVERLAY")
			b.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
			b.arrow:SetSize(12, 12)
			b.arrow:SetPoint("LEFT", b.text, "RIGHT", 3, -3)
		end
		b:SetScript("OnClick", onClick)
		return b
	end
	bar.top = Crumb(function() U.Guard("opening the map list", DM.TogglePicker) end)
	bar.top:SetPoint("LEFT", 2, 0)
	bar.sep = bar:CreateTexture(nil, "OVERLAY")
	bar.sep:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	bar.sep:SetSize(12, 12)
	bar.sep:SetPoint("LEFT", bar.top, "RIGHT", 0, 0)
	bar.map = Crumb(function(self) U.Guard("opening the map list", DM.ToggleSiblings, self) end, true)
	bar.map:SetPoint("LEFT", bar.sep, "RIGHT", 0, 0)
	for _, b in ipairs({ bar.top, bar.map }) do
		b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(self == bar.top and "Every dungeon and raid" or "Other maps here", 1, 1, 1); GameTooltip:Show() end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	frame.crumbs = bar
	-- the game's own breadcrumb bar (the world map's red arrows and frame) where this client has it; ours otherwise
	if not DM.NO_NAVBAR and type(NavBar_Initialize) == "function" and type(NavBar_AddButton) == "function" and type(NavBar_Reset) == "function" then
		local ok, nav = pcall(CreateFrame, "Frame", "MapPalDungeonNavBar", frame, "NavBarTemplate")
		if ok and nav then
			nav:SetPoint("TOPLEFT", 6, -3)
			nav:SetPoint("TOPRIGHT", -166, -3)
			nav:SetHeight(32)
			local home = { name = "Dungeons", OnClick = function() U.Guard("opening the map list", DM.TogglePicker) end }
			local ok2 = pcall(NavBar_Initialize, nav, "NavButtonTemplate", home, nav.home, nav.overflow)
			if ok2 then DM.navBar = nav; bar:Hide() else nav:Hide() end
		end
	end
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() frame:Hide() end)
	if UISpecialFrames then table.insert(UISpecialFrames, "MapPalDungeonMap") end -- Esc closes it
	-- arrows beside the title: other wings, or (outside) the other maps
	local function Nav(dir, x)
		local b = CreateFrame("Button", nil, frame)
		b:SetSize(24, 24)
		b:SetPoint("TOP", title, "TOP", 0, 6)
		b:SetPoint(dir < 0 and "RIGHT" or "LEFT", title, dir < 0 and "LEFT" or "RIGHT", x, 0)
		local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
		b:SetNormalTexture(base .. "Up"); b:SetPushedTexture(base .. "Down"); b:SetDisabledTexture(base .. "Disabled")
		b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		b:SetScript("OnClick", function() U.Guard("turning the dungeon map page", DM.Step, dir) end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tip or "", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return b
	end
	-- 1.41: no arrows by the title (the floor buttons on the left change floors; Maps picks another map)
	frame.prev, frame.next = nil, nil
	-- top-left: Layers (which markers show) and Route (which bosses, in what order, shared with the group)
	-- 1.41: buttons on the right (left of the close button), the breadcrumb bar on the left
	local function Small(text, x, onClick)
		local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		b:SetSize(62, 20)
		b:SetPoint("TOPRIGHT", x, -8)
		b:SetText(text)
		if b:GetFontString() then b:GetFontString():SetFontObject("GameFontNormalSmall") end
		b:SetScript("OnClick", onClick)
		return b
	end
	local layers = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	layers:SetFrameStrata("FULLSCREEN_DIALOG")
	layers:SetSize(220, 16 + #DM.LAYERS * 24)
	if layers.SetBackdrop then
		layers:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		layers:SetBackdropColor(0, 0, 0, 0.9)
	end
	layers.boxes = {}
	for i, l in ipairs(DM.LAYERS) do
		local cb = CreateFrame("CheckButton", nil, layers, "UICheckButtonTemplate")
		cb:SetSize(22, 22)
		cb:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 24)
		local t = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
		t:SetText(l[2])
		cb:SetScript("OnClick", function(self) U.Guard("switching map markers", DM.SetLayer, l[1], self:GetChecked()) end)
		layers.boxes[i] = cb
	end
	layers:Hide()
	frame.layers = layers
	frame.layersBtn = Small("Show", -102, function(self)
		if layers:IsShown() then layers:Hide() return end
		for i, l in ipairs(DM.LAYERS) do layers.boxes[i]:SetChecked(DM.LayerOn(l[1])) end
		layers:ClearAllPoints(); layers:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -2)
		layers:Show()
	end)
	frame.layersBtn:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Pick what the map shows", 1, 1, 1); GameTooltip:Show() end)
	frame.layersBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame.routeBtn = Small("Route", -38, function() U.Guard("switching the boss route", DM.ToggleRouteView) end)
	frame.routeBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(DM.LayerOn("route") and "Hide the boss route" or "Show the boss route", 1, 1, 1)
		GameTooltip:Show()
	end)
	frame.routeBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame.mapsBtn = nil -- 1.41: the breadcrumb bar picks maps
	-- 1.45: which kind of map: tabs under the window like the game's own panels (Drawn / 3D / Game map),
	-- only the kinds this map has. Our own buttons: the PanelTemplates_* calls only ever touch them.
	frame.viewTabs = {}
	local VIEWS = {
		{ "drawn", "Drawn", "MapPal's map", nil },
		{ "3d", "3D", "Floors stacked in 3D", nil },
		{ "game", "Game map", "The game's own map", "Bosses are numbered on it; walking lines only show on the drawn map." },
	}
	for i, v in ipairs(VIEWS) do
		local ok, t = pcall(CreateFrame, "Button", "MapPalDungeonMapTab" .. i, frame, "PanelTabButtonTemplate")
		-- the newer tab art has no slanted overlap: the game spaces these 3 px apart, else they cover each other
		if ok and t then t.gap = 3 end
		if not ok or not t then ok, t = pcall(CreateFrame, "Button", "MapPalDungeonMapTab" .. i, frame, "CharacterFrameTabButtonTemplate") end
		if not ok or not t then t = CreateFrame("Button", "MapPalDungeonMapTab" .. i, frame, "UIPanelButtonTemplate"); t:SetSize(70, 22) end
		t.view = v[1]
		t:SetID(i)
		t:SetText(v[2])
		if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0) end
		t:SetScript("OnClick", function(self) U.Guard("switching the map view", DM.SetView, self.view) end)
		t:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText(v[3], 1, 1, 1)
			if v[4] then GameTooltip:AddLine(v[4], 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		frame.viewTabs[i] = t
	end
	-- the title is a button too: click it to pick another map
	local tb = CreateFrame("Button", nil, frame)
	tb:SetPoint("TOPLEFT", title, "TOPLEFT", -4, 4); tb:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 4, -4)
	tb:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	tb:Hide() -- 1.41: the Maps button picks another map; the title is just the name
	frame:RegisterEvent("ZONE_CHANGED_INDOORS")
	frame:RegisterEvent("ZONE_CHANGED")
	for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE" }) do pcall(frame.RegisterEvent, frame, e) end
	frame:SetScript("OnEvent", function(self, event)
		if type(event) == "string" and event:find("^QUEST_") then
			-- quest marks follow your log: one redraw a moment after a burst of quest events
			if self:IsShown() and not DM.questRedraw and C_Timer and C_Timer.After then
				DM.questRedraw = true
				C_Timer.After(0.5, function() DM.questRedraw = nil; if frame:IsShown() and DM.Redraw then DM.Redraw() end end)
			end
			return
		end
		DM.RoomChanged()
	end)
	-- corner grip: drag to make the whole window bigger or smaller
	local grip = CreateFrame("Button", nil, frame)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -5, 5)
	grip:SetFrameLevel(frame:GetFrameLevel() + 50)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Drag to make the map bigger or smaller", 1, 1, 1); GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
	grip:SetScript("OnMouseDown", function(self)
		local x, y = GetCursorPosition()
		-- keep the top-left corner where it is while the size changes
		local l, t, s = frame:GetLeft(), frame:GetTop(), frame:GetScale()
		self.drag = { x, y, DM.MapScale(), l and l * s, t and t * s }
		self:SetScript("OnUpdate", function(g)
			local d = g.drag
			local cx, cy = GetCursorPosition()
			local ui = UIParent:GetEffectiveScale()
			local grow = ((cx - d[1]) - (cy - d[2])) / ui / 2 -- right and down = bigger
			local sc = math.max(0.6, math.min(DM.SCALE_MAX, d[3] * (1 + grow / 532)))
			S().dungeonMapScale = sc
			frame:SetScale(sc)
			if d[4] and d[5] then frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", d[4] / sc, d[5] / sc) end
		end)
	end)
	grip:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil); self.drag = nil end)
	frame.grip = grip
	-- the map sits in a clipped view: wheel zooms in on the pointer, drag looks around
	view = CreateFrame("Frame", nil, frame)
	view:SetSize(VIEW, VIEW)
	view:SetPoint("BOTTOM", 0, 10)
	if view.SetClipsChildren then view:SetClipsChildren(true) end
	canvas = CreateFrame("Frame", nil, view)
	canvas:SetSize(VIEW, VIEW)
	canvas:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
	tex = canvas:CreateTexture(nil, "ARTWORK")
	tex:SetAllPoints(canvas)
	view:EnableMouse(true)
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(self, d)
		if IsShiftKeyDown and IsShiftKeyDown() then -- Shift+wheel: whole window bigger or smaller
			local s = math.max(0.6, math.min(DM.SCALE_MAX, DM.MapScale() + d * 0.1))
			S().dungeonMapScale = s
			frame:SetScale(s)
			return
		end
		local cx, cy = VIEW / 2, viewH / 2
		if GetCursorPosition and self:GetLeft() then
			local x, y = GetCursorPosition()
			local sc = self:GetEffectiveScale()
			cx, cy = x / sc - self:GetLeft(), self:GetTop() - y / sc
		end
		DM.Zoom(zoom * (d > 0 and 1.25 or 0.8), cx, cy)
	end)
	view:SetScript("OnMouseDown", function(self, btn)
		if btn ~= "LeftButton" then return end
		if zoom <= 1 then frame:StartMoving(); frame.moving = true; return end
		local x, y = GetCursorPosition()
		self.drag = { x, y, panX, panY, self:GetEffectiveScale() }
	end)
	view:SetScript("OnMouseUp", function(self)
		if frame.moving then frame.moving = nil; frame:GetScript("OnDragStop")(frame) end
		self.drag = nil
	end)
	view:SetScript("OnUpdate", function(self)
		local g = self.drag
		if not g then return end
		local x, y = GetCursorPosition()
		panX, panY = g[3] - (x - g[1]) / g[5], g[4] + (y - g[2]) / g[5]
		DM.Layout()
	end)
	-- colour key for maps drawn by height
	local key = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	key:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 4, 4)
	key:SetFrameLevel(view:GetFrameLevel() + 20)
	if key.SetBackdrop then
		key:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		key:SetBackdropColor(0, 0, 0, 0.75)
	end
	key.rows = {}
	frame.key = key
	-- the leg you're on: "< Next: 6. Fenrus >" at the top of the map; the arrows move along the route
	local leg = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	leg:SetPoint("TOP", view, "TOP", 0, -4)
	leg:SetSize(320, 24)
	leg:SetFrameLevel(view:GetFrameLevel() + 20)
	if leg.SetBackdrop then
		leg:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		leg:SetBackdropColor(0, 0, 0, 0.8)
	end
	leg.text = leg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	leg.text:SetPoint("TOP", 0, -6); leg.text:SetWidth(250); leg.text:SetWordWrap(false)
	-- the walkthrough line: what to do at this stop (your quests here, events, tips)
	leg.sub = leg:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	leg.sub:SetPoint("TOP", leg.text, "BOTTOM", 0, -2); leg.sub:SetWidth(270); leg.sub:SetJustifyH("CENTER")
	leg:EnableMouse(true)
	leg:SetScript("OnEnter", function(self) U.Guard("showing the walkthrough", DM.LegTip, self) end)
	leg:SetScript("OnMouseUp", function() U.Guard("opening the boss list", DM.ToggleRoutePanel) end)
	leg:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local function LegBtn(dir)
		local b = CreateFrame("Button", nil, leg)
		b:SetSize(20, 20)
		b:SetPoint(dir < 0 and "TOPLEFT" or "TOPRIGHT", dir < 0 and 3 or -3, -2)
		local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
		b:SetNormalTexture(base .. "Up"); b:SetPushedTexture(base .. "Down"); b:SetDisabledTexture(base .. "Disabled")
		b:SetScript("OnClick", function() U.Guard("moving along the route", DM.SetNextStop, shownID, DM.NextStop(shownID) + dir) end)
		b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(dir < 0 and "Back one stop" or "Skip to the next stop", 1, 1, 1); if DM.AutoStepSeen() then GameTooltip:AddLine("It also moves on when a boss dies.", 0.7, 0.7, 0.7, true) end; GameTooltip:Show() end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return b
	end
	leg.prev, leg.next = LegBtn(-1), LegBtn(1)
	leg:Hide()
	frame.leg = leg
	arrow = canvas:CreateTexture(nil, "OVERLAY")
	arrow:SetSize(24, 24)
	arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
	arrow:Hide()
	local note = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	note:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 6, 6) -- under the map, clear of the Next bar at the top
	note:SetJustifyH("LEFT")
	frame.note = note
	local acc = 0
	frame:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc < 0.1 then return end
		acc = 0
		U.Guard("drawing your arrow on the dungeon map", DM.UpdateArrow)
	end)
	frame:Hide()
end

-- clicks on map marks: floor arrows turn the page, bosses go in/out of your route, quest marks open the quest
local function BossIndex(spot)
	if not (shownID and spot) then return nil end
	for i, b in ipairs(DM.Bosses(shownID)) do if b[1] == spot then return i end end
end
local function FirstQuest(self)
	local best
	for q in pairs(self.quests or {}) do if not best or q < best then best = q end end
	return best
end
function DM.ClickHint(self)
	if self.spot and self.spot.to then return nil end -- its own line says it
	if self.spot and BossIndex(self.spot) then
		local drop = DropPalAPI and (DropPalAPI.Boss or DropPalAPI.ShowEnemy) and self.spot[4] ~= "event" and "Click: loot and abilities. " or ""
		for _, i in ipairs(DM.Route(shownID)) do if i == BossIndex(self.spot) then return drop .. "Alt+click: take it off your route" end end
		return drop .. "Alt+click: add it to your route"
	end
	if FirstQuest(self) then return "Click: open the quest" end
end
function DM.OpenQuest(q)
	if U.InCombat() then U.MapSafe(function() DM.OpenQuest(q) end, "The quest"); return true end
	if QuestMapFrame_OpenToQuestDetails then return pcall(QuestMapFrame_OpenToQuestDetails, q) end
	if ToggleQuestLog and QuestMapFrame_ShowQuestDetails then
		if not (WorldMapFrame and WorldMapFrame:IsShown()) then pcall(ToggleQuestLog) end
		return pcall(QuestMapFrame_ShowQuestDetails, q)
	end
	return false
end
function DM.ClickSpot(self)
	if self.spot and self.spot.to then return DM.Show(shownID, self.spot.to) end
	local bi = self.spot and BossIndex(self.spot)
	if bi and not (IsAltKeyDown and IsAltKeyDown()) then -- plain click on a boss: DropPal's abilities + loot if it's loaded, never a route change
		if self.spot[4] ~= "event" then DM.ShowBossCard(self.spot[1]) end
		return
	end
	if bi then
		local sel, _, from = DM.Route(shownID)
		local keep, had = {}, false
		for _, i in ipairs(sel) do if i == bi then had = true else keep[#keep + 1] = i end end
		if not had then keep[#keep + 1] = bi end
		if not DM.LayerOn("route") then DM.SetLayer("route", true) end
		return DM.SetRoute(shownID, keep, nil)
	end
	local q = FirstQuest(self)
	if q then return DM.OpenQuest(q) end
end
local function Spot(i)
	local b = spotPool[i]
	if b then return b end
	b = CreateFrame("Frame", nil, canvas)
	b:SetSize(18, 18)
	b.icon = b:CreateTexture(nil, "OVERLAY")
	b.icon:SetAllPoints()
	b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.label:SetPoint("TOP", b, "BOTTOM", 0, 0)
	b.ring = b:CreateTexture(nil, "OVERLAY", nil, 1)
	b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b.ring:Hide()
	b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
	b.badge:SetSize(11, 11)
	b.badge:SetPoint("BOTTOMLEFT", b, "TOPRIGHT", -6, -6)
	b.glow = b:CreateTexture(nil, "BACKGROUND")
	b.glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	b.glow:SetBlendMode("ADD")
	b.glow:SetPoint("CENTER"); b.glow:SetSize(40, 40)
	b.glow:Hide()
	b:EnableMouse(true)
	b:SetScript("OnEnter", function(self)
		if self.spot then DM.HiliteRow(self.spot, true) end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.name or "", 1, 1, 1)
		if self.height then GameTooltip:AddLine(self.height, 0.8, 0.8, 0.8) end
		if self.spot and self.spot.to then GameTooltip:AddLine("Click to see that floor.", 0.6, 0.8, 1) end
		if self.note then GameTooltip:AddLine(self.note, 0.9, 0.9, 0.9, true) end
		for _, l in ipairs(self.qlines or {}) do GameTooltip:AddLine(l, 1, 0.82, 0, true) end
		if self.spot and self.spot[4] == "stairs" and self.spot.climb then
			GameTooltip:AddLine(("Climbs %d yd going %s."):format(self.spot.climb, self.spot.up or "up"), 0.8, 0.8, 0.8)
		end
		if self.spot and self.spot.loot then
			local n = DM.Notes(self.spot)
			for _, l in ipairs(n.lines) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], true) end
			if #n.lines == 0 then GameTooltip:AddLine("Nothing here you need.", 0.6, 0.6, 0.6) end
		end
		local hint = DM.ClickHint(self)
		if hint then GameTooltip:AddLine(hint, 0.6, 0.6, 0.6) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function(self) GameTooltip:Hide(); DM.HiliteRow(self.spot, false) end)
	b:SetScript("OnMouseUp", function(self)
		U.Guard("clicking the dungeon map", DM.ClickSpot, self)
	end)
	spotPool[i] = b
	return b
end

-- the route panel beside the map: tick the bosses you're doing; the leader can share the pick
local routePanel
-- the route list is the map's key (on the paper map only numbers show): hovering a row lights up its mark,
-- hovering a mark lights up its row
function DM.RoutePanel() return routePanel end
function DM.HiliteBoss(spot, on)
	for _, b in ipairs(spotPool) do
		local hit = on and spot and b.spot == spot and b:IsShown()
		b.glow:SetShown(hit and true or false)
	end
end
function DM.HiliteRow(spot, on)
	if not (routePanel and routePanel:IsShown() and shownID) then return end
	local all = DM.Bosses(shownID)
	for _, row in ipairs(routePanel.rows) do
		local hit = on and spot and row:IsShown() and all[row.idx] and all[row.idx][1] == spot
		row.lit = hit and true or false -- read by tests
		if hit then row:LockHighlight(); row.text:SetTextColor(1, 0.82, 0) else row:UnlockHighlight(); row.text:SetTextColor(1, 1, 1) end
	end
end
-- Sent and heard through PalKit's Kit.Comm, the one way every Pal shares (group channel only, queued).
local routeNet = ns.Kit.Comm.New({ prefix = ROUTE_PREFIX, channel = "GROUP",
	onMessage = function(_, text, _, short) U.Guard("reading a shared boss route", DM.ReceiveRoute, text, short or "Someone") end })
function DM.ShareRoute(id)
	if not ns.Kit.Comm.GroupChannel() then U.Print("Join a group first: the route goes to your party.") return false end
	local sel = DM.Route(id)
	local door = DM.RouteDoor(id)
	local msg = ("R1:%d:%d:%s"):format(id, #DM.Bosses(id), table.concat(sel, ",")) .. (door > 1 and (":d" .. door) or "")
	routeNet:Send(msg)
	U.Print(("Boss route for %s sent to your group (%d bosses)."):format(DM.MAPS[id].name, #sel))
	return true
end
function DM.ReceiveRoute(text, who)
	local id, count, list, door = text:match("^R1:(%d+):(%d+):([%d,]*):?d?(%d*)$")
	id, count, door = tonumber(id), tonumber(count), tonumber(door)
	if not (id and DM.MAPS[id]) then return end
	if count ~= #DM.Bosses(id) then U.Print(who .. " shared a boss route, but their MapPal has a different boss list. Update MapPal to see it.") return end
	local sel = {}
	for i in list:gmatch("%d+") do sel[#sel + 1] = tonumber(i) end
	DM.SetRoute(id, sel, who, door or 1)
	U.Print(("%s shared a boss route for %s: %d bosses. It's on your dungeon map."):format(who, DM.MAPS[id].name, #sel))
end
function DM.InitShare()
	if DM.shareReady then return end
	DM.shareReady = true
	routeNet:Init()
end
function DM.RefreshRoutePanel()
	local f = routePanel
	if not (f and f:IsShown() and shownID) then return end
	local id = shownID
	local sel, all, from = DM.Route(id)
	local on, order = {}, {}
	for k, i in ipairs(sel) do on[i] = true; order[i] = k end
	local multi = #DM.Pages(DM.MAPS[id]) > 1
	local rowsOrder = {}
	for _, i in ipairs(sel) do rowsOrder[#rowsOrder + 1] = i end
	for i = 1, #all do if not on[i] then rowsOrder[#rowsOrder + 1] = i end end
	for r, bi in ipairs(rowsOrder) do
		local b = all[bi]
		local row = f.rows[r]
		if not row then
			row = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
			row:SetSize(20, 20)
			row:SetPoint("TOPLEFT", 10, -34 - (r - 1) * 18)
			row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			row.text:SetPoint("LEFT", row, "RIGHT", 2, 0)
			row.text:SetWidth(170); row.text:SetJustifyH("LEFT"); row.text:SetWordWrap(false)
			row:SetScript("OnClick", function(self)
				local cur = DM.Route(shownID)
				local keep, add = {}, self:GetChecked()
				for _, i in ipairs(cur) do if i ~= self.idx then keep[#keep + 1] = i end end
				if add then keep[#keep + 1] = self.idx end -- joins at the end; the arrows move it
				U.Guard("changing the boss route", DM.SetRoute, shownID, keep)
			end)
			for k, dir in ipairs({ -1, 1 }) do
				local a = CreateFrame("Button", nil, row)
				a:SetSize(14, 14)
				a:SetPoint("LEFT", row, "RIGHT", 174 + (k - 1) * 14, 0)
				a:SetNormalTexture(dir < 0 and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up")
				a:SetPushedTexture(dir < 0 and "Interface\\Buttons\\Arrow-Up-Down" or "Interface\\Buttons\\Arrow-Down-Down")
				a:SetScript("OnClick", function() U.Guard("moving a boss in the route", DM.MoveInRoute, shownID, row.idx, dir) end)
				a:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(dir < 0 and "Do this boss earlier" or "Do this boss later"); GameTooltip:Show() end)
				a:SetScript("OnLeave", function() GameTooltip:Hide() end)
				if dir < 0 then row.up = a else row.down = a end
			end
			row:SetScript("OnEnter", function(self)
				local b = DM.Bosses(shownID)[self.idx]
				DM.HiliteBoss(b and b[1], true)
				U.Guard("showing a boss", DM.BossTip, self, shownID, self.idx)
			end)
			row:SetScript("OnLeave", function() GameTooltip:Hide(); DM.HiliteBoss(nil, false) end)
			f.rows[r] = row
		end
		row.idx = bi
		row:SetChecked(on[bi] and true or false)
		row.up:SetShown(on[bi] and order[bi] > 1 or false)
		row.down:SetShown(on[bi] and order[bi] < #sel or false)
		local page = multi and b[2] > 0 and DM.Pages(DM.MAPS[id])[b[2]].name or nil
		local label = (on[bi] and (order[bi] .. ". ") or "") .. b[1][1]
		if page then label = label .. " |cff999999(" .. page .. ")|r" end
		if b[1].rare then label = label .. " |cff999999(rare)|r" end
		if b[2] == 0 and #DM.BossQuests(id, b[1][1]) > 0 then label = label .. " |T132049:0|t" end
		row.text:SetText(label)
		row:Show()
	end
	for r = #rowsOrder + 1, #f.rows do f.rows[r]:Hide() end
	local gates = DM.GatesOnRoute(id)
	local gl = {}
	for _, g in ipairs(gates) do gl[#gl + 1] = g[4] end
	f.gates:SetText(#gl > 0 and ("Doors on the way (hover them on the map): " .. table.concat(gl, ", ")) or "")
	local gh = #gl > 0 and ((f.gates:GetStringHeight() or 24) + 6) or 0
	if type(gh) ~= "number" then gh = 30 end
	local prs = PRESETS[id]
	for k, b in ipairs(f.presetBtns) do
		local pr = prs and prs[k]
		b:SetShown(pr and true or false)
		if pr then b:SetText(pr.name); b.tip = pr.tip; b.k = k end
	end
	f.suggest:SetText(prs and "Full run" or "Suggested")
	local rows = prs and math.ceil(math.min(#prs, 4) / 2) or 0
	for k, b in ipairs(f.presetBtns) do
		b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12 + ((k - 1) % 2) * 98, 38 + (rows - 1 - math.floor((k - 1) / 2)) * 26)
	end
	f.status:ClearAllPoints(); f.status:SetPoint("BOTTOMLEFT", 14, 40 + rows * 26)
	local pk = DM.RoutePreset(id)
	f:SetHeight(math.max(140, 34 + #all * 18 + 66 + gh + rows * 26))
	local unplaced = DM.Unplaced(id)
	f.title:SetText(DM.MAPS[id].bosses and "Bosses" or "Boss route")
	f.status:SetText(from and ("Shared by " .. from) or unplaced and not (S().dungeonRoute and S().dungeonRoute[id]) and (DM.MAPS[id].bossOrder == false and "No set order known: tick them in the order you go.\nWhere they stand isn't on the map yet." or "The game's own boss order, rares left out.\nSome aren't on the map: no known spot.") or (pk and prs and prs[pk]) and ("Suggested: " .. prs[pk].name .. ", rares left out") or (S().dungeonRoute and S().dungeonRoute[id]) and "Your pick" or
		(ORDER[id] and "Suggested: a checked order for a full run, rares left out" or (DM.PATHS and DM.PATHS[id]) and "Suggested: nearest boss next, rares left out" or "Suggested: every boss except rares, in map order"))
	f.share:SetEnabled(ns.Kit.Comm.GroupChannel() and #sel > 0 and true or false)
end
-- hover a boss in the list: where it is, what it drops, why it matters to you
function DM.BossTip(row, id, idx)
	local b = DM.Bosses(id)[idx]
	if not b then return end
	local s = b[1]
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(s[1], 1, 0.82, 0)
	if b[2] == 0 then GameTooltip:AddLine("Not on the map yet: MapPal doesn't know where it stands.", 0.6, 0.6, 0.6, true) end
	if s.extra then GameTooltip:AddLine("Not in the game's own boss list: may be optional.", 0.6, 0.6, 0.6, true) end
	for _, l in ipairs(DM.Notes(s).lines) do GameTooltip:AddLine(l[1], l[2], l[3], l[4], true) end
	for _, l in ipairs(DM.BossQuests(id, s[1])) do GameTooltip:AddLine("Quest: " .. l, 1, 1, 0.3, true) end
	local loot = DM.Loot(s)
	if #loot > 0 then
		GameTooltip:AddLine("Drops:", 0.8, 0.8, 0.8)
		for k, d in ipairs(loot) do
			if k > 8 then GameTooltip:AddLine(("and %d more"):format(#loot - 8), 0.6, 0.6, 0.6) break end
			GameTooltip:AddLine("  " .. ItemName(d.id), 1, 1, 1)
		end
	end
	GameTooltip:AddLine("Tick it to put it on your route.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end
function DM.ToggleRoutePanel(auto)
	if not routePanel then
		local f = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetWidth(250)
		f:SetPoint("TOPLEFT", frame, "TOPRIGHT", -4, 0)
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		end
		local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		t:SetPoint("TOPLEFT", 14, -12)
		t:SetText("Boss route")
		f.title = t
		f.rows = {}
		f.status = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		f.status:SetPoint("BOTTOMLEFT", 14, 40)
		f.gates = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		f.gates:SetPoint("BOTTOMLEFT", f.status, "TOPLEFT", 0, 6)
		f.gates:SetWidth(222); f.gates:SetJustifyH("LEFT")
		local function Btn(text, x, onClick, tip)
			local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			b:SetSize(94, 22)
			b:SetPoint("BOTTOMLEFT", x, 12)
			b:SetText(text)
			b:SetScript("OnClick", onClick)
			b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(tip, 1, 1, 1, 1, true); GameTooltip:Show() end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
			return b
		end
		f.suggest = Btn("Suggested", 12, function()
			if PRESETS[shownID] then
				local sel = DM.Suggested(shownID)
				return U.Guard("resetting the boss route", DM.SetRoute, shownID, sel, nil, 1)
			end
			U.Guard("resetting the boss route", DM.SetRoute, shownID, nil)
		end, "Go back to the suggested route: every boss except rares, in a checked order where MapPal has one.")
		f.presetBtns = {}
		for k = 1, 4 do
			local b = Btn("", 12 + (k - 1) * 98, function(self) U.Guard("picking a part of the dungeon", DM.UsePreset, shownID, self.k) end, "")
			b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12 + (k - 1) * 98, 38)
			b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip or "", 1, 1, 1, 1, true); GameTooltip:Show() end)
			b:Hide()
			f.presetBtns[k] = b
		end
		f.share = Btn("Share", 110, function() U.Guard("sharing the boss route", DM.ShareRoute, shownID) end, "Send this route to your group. Anyone with MapPal sees it on their dungeon map.")
		f:Hide()
		routePanel = f
	end
	if routePanel:IsShown() then routePanel:Hide(); DM.PlaceBossCard(); return end
	routePanel:Show()
	DM.PlaceBossCard()
	-- opened by hand: the route view comes with it; opened by itself (a boss list for maps without boss spots): not
	if not auto and not DM.LayerOn("route") then DM.SetLayer("route", true) end
	DM.RefreshRoutePanel()
end

-- the boss route is a view: off, the map is just the map; on, the walking lines, numbers, stair letters and the
-- "Next" bar show (the bar's click opens the boss list)
function DM.ToggleRouteView()
	local on = not DM.LayerOn("route")
	if not on and routePanel and routePanel:IsShown() then routePanel:Hide(); DM.PlaceBossCard() end
	DM.SetLayer("route", on)
	if on and shownID then
		local sel = DM.Route(shownID)
		if #sel == 0 and not (routePanel and routePanel:IsShown()) then DM.ToggleRoutePanel() end
	end
end

-- 1.43.0: a click on a boss opens a short card pinned beside the map (a player: "super slimmed down to the important
-- stuff"): its best loot and its abilities, from DropPal. Without DropPal the click does nothing (MapPal works alone).
local bossCard
local CARD_ROWS, CARD_W = 8 + 6, 230
function DM.BossCard() return bossCard end
function DM.PlaceBossCard()
	if not bossCard then return end
	bossCard:ClearAllPoints()
	if routePanel and routePanel:IsShown() then bossCard:SetPoint("TOPLEFT", routePanel, "TOPRIGHT", -4, 0)
	else bossCard:SetPoint("TOPLEFT", frame, "TOPRIGHT", -4, 0) end
end
local function CardRow(f, i)
	local r = CreateFrame("Button", nil, f)
	r:SetSize(CARD_W - 28, 18)
	r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT")
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", r.icon, "RIGHT", 5, 0); r.text:SetPoint("RIGHT", -40, 0); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
	r.pct = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); r.pct:SetPoint("RIGHT")
	r:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local row = DM.cardRows[i]
		if row.kind == "item" and DM.cardFailed[row.id] then
			-- the game has no such item (yet): its tooltip would sit on "Retrieving item information"
			GameTooltip:SetText(row.name or ("item " .. row.id), 1, 1, 1)
			GameTooltip:AddLine("The game can't show this item yet.", 0.62, 0.62, 0.62, true)
		elseif row.kind == "item" then pcall(GameTooltip.SetItemByID, GameTooltip, row.id)
		elseif DM.cardRows[i].kind == "spell" then pcall(GameTooltip.SetSpellByID, GameTooltip, DM.cardRows[i].id) end
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:SetScript("OnClick", function()
		local row = DM.cardRows[i]
		if row.kind == "item" and row.link and HandleModifiedItemClick then pcall(HandleModifiedItemClick, row.link) end
	end)
	return r
end
DM.cardRows = {}
DM.cardFailed = {} -- item ids the game said it can't load (e.g. raids Forever hasn't opened)
local function CardHead(f, text)
	local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	h:SetText(text)
	return h
end
function DM.PaintBossCard()
	local f = bossCard
	if not (f and f:IsShown() and DM.cardWho) then return end
	local api = rawget(_G, "DropPalAPI")
	local ok, b = pcall(api.Boss, DM.cardWho, 8, 6)
	if not ok or not b then f:Hide(); return end
	f.title:SetText(DM.cardWho)
	local y = -36
	local i = 0
	local function Row(kind, id, icon, text, right, link)
		i = i + 1
		local r = f.rows[i]
		DM.cardRows[i] = { kind = kind, id = id, link = link, name = text }
		r.icon:SetTexture(icon or 134400); r.text:SetText(text); r.pct:SetText(right or "")
		r:ClearAllPoints(); r:SetPoint("TOPLEFT", 14, y); r:Show()
		y = y - 18
	end
	f.lootHead:ClearAllPoints(); f.lootHead:SetPoint("TOPLEFT", 14, y); y = y - 16
	for _, it in ipairs(b.drops) do
		local c = it.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it.quality]
		local hex = c and c.hex or "|cffffffff"
		Row("item", it.id, it.icon, hex .. (it.name or ("item " .. it.id)) .. "|r", Pct(it.pct), it.link)
	end
	if #b.drops == 0 then f.lootNone:Show(); f.lootNone:ClearAllPoints(); f.lootNone:SetPoint("TOPLEFT", 14, y); y = y - 16 else f.lootNone:Hide() end
	y = y - 6
	f.spellHead:ClearAllPoints(); f.spellHead:SetPoint("TOPLEFT", 14, y); y = y - 16
	for _, s in ipairs(b.spells) do Row("spell", s.id, s.icon, s.name) end
	if #b.spells == 0 then f.spellNone:Show(); f.spellNone:ClearAllPoints(); f.spellNone:SetPoint("TOPLEFT", 14, y); y = y - 16 else f.spellNone:Hide() end
	for k = i + 1, #f.rows do f.rows[k]:Hide() end
	if b.immune then
		f.immune:SetText("|cffff6060Immune:|r " .. b.immune)
		f.immune:ClearAllPoints(); f.immune:SetPoint("TOPLEFT", 14, y - 4); f.immune:Show()
		y = y - 6 - math.max(14, f.immune:GetStringHeight() or 14)
	else
		f.immune:Hide()
	end
	f:SetHeight(-y + 44)
	DM.cardLoading = b.loading > 0
end
-- the full page replaces the card (a player: too many windows) and comes up in front of the map, even when the map
-- is docked beside the world map (a higher layer); clicking the map brings it back to the front (toplevel)
function DM.CardJournal()
	local a = rawget(_G, "DropPalAPI")
	if not (a and a.ShowEnemy and DM.cardWho) then return end
	pcall(a.ShowEnemy, DM.cardWho)
	if bossCard then bossCard:Hide() end
	local j = rawget(_G, "DropPalEnemyFrame")
	if j and j.IsShown and j:IsShown() and frame then
		pcall(j.SetFrameStrata, j, frame:GetFrameStrata())
		pcall(j.Raise, j)
	end
end
function DM.ShowBossCard(who)
	local api = rawget(_G, "DropPalAPI")
	if not (api and api.Boss) then
		if api and api.ShowEnemy then pcall(api.ShowEnemy, who) end -- an older DropPal: its journal
		return false
	end
	if bossCard and bossCard:IsShown() and DM.cardWho == who then bossCard:Hide(); return true end
	if not bossCard then
		local f = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetWidth(CARD_W)
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		end
		f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.title:SetPoint("TOPLEFT", 14, -14); f.title:SetPoint("RIGHT", -30, 0); f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
		local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		x:SetPoint("TOPRIGHT", -4, -4)
		x:SetScript("OnClick", function() f:Hide() end)
		f.lootHead = CardHead(f, "Loot")
		f.spellHead = CardHead(f, "Abilities")
		f.lootNone = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.lootNone:SetText("No loot on record")
		f.spellNone = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.spellNone:SetText("No known abilities")
		f.immune = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		f.immune:SetWidth(CARD_W - 28); f.immune:SetJustifyH("LEFT")
		f.rows = {}
		for k = 1, CARD_ROWS do f.rows[k] = CardRow(f, k) end
		local more = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		more:SetSize(110, 22); more:SetPoint("BOTTOMLEFT", 12, 12); more:SetText("Full journal")
		more:SetScript("OnClick", function() DM.CardJournal() end)
		f.more = more
		local ev = CreateFrame("Frame", nil, f)
		ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
		-- 1.43.3: a failed load must not repaint: the repaint re-asked for the item, the hovered row's
		-- tooltip asked again, and it failed again, so the tooltip strobed (ErrorPal, AQ40 loot on Skeram)
		ev:SetScript("OnEvent", function(_, _, id, ok)
			if ok == false then if id then DM.cardFailed[id] = true end; return end
			if DM.cardLoading and not DM.cardQueued and C_Timer then
				DM.cardQueued = true
				C_Timer.After(0.3, function() DM.cardQueued = nil; U.Guard("drawing the boss card", DM.PaintBossCard) end)
			end
		end)
		f:Hide()
		bossCard = f
	end
	DM.cardWho = who
	DM.PlaceBossCard()
	bossCard:Show()
	DM.PaintBossCard()
	return bossCard:IsShown()
end
DM.pageBtns = {}
-- one button per floor (or wing, or parchment sheet) down the left side; the one you're on is lit.
-- The 3D view has its own (they also fit its floors), so these hide there.
function DM.PageButtons(id, page, paper)
	local pageBtns = DM.pageBtns
	local mm = DM.MAPS[id]
	local list = paper and mm.paper.sheets or DM.Pages(mm)
	local n = #list
	if n < 2 or (not paper and DM.Floors and DM.Floors.On(id)) then n = 0 end
	-- floors: highest first, the way they stack (pages are listed top floor first already)
	for i = 1, n do
		local b = pageBtns[i]
		if not b then
			b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
			b:SetHeight(22)
			b:SetPoint("TOPLEFT", view, "TOPLEFT", 6, -40 - (i - 1) * 26)
			b:SetFrameLevel(view:GetFrameLevel() + 25)
			if b:GetFontString() then b:GetFontString():SetFontObject("GameFontNormalSmall") end
			b:SetScript("OnClick", function(self) U.Guard("turning the dungeon map page", DM.Show, shownID, self.page) end)
			pageBtns[i] = b
		end
		b.page = i
		b:SetText(list[i].name ~= "" and list[i].name or ("Page " .. i))
		local fs = b:GetFontString()
		local w = fs and fs:GetStringWidth() or 0
		b:SetWidth(math.max(88, (tonumber(w) or 0) + 20))
		if i == page then b:LockHighlight() else b:UnlockHighlight() end
		if fs then if i == page then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end end
		b:Show()
	end
	for i = n + 1, #pageBtns do pageBtns[i]:Hide() end
	if frame.routeBtn then
		if DM.LayerOn("route") then frame.routeBtn:LockHighlight() else frame.routeBtn:UnlockHighlight() end
	end
end
-- the arrows turn the shown map's floors and wings; the Maps button picks another map
local function Browse()
	local id = shownID or DM.InstanceID()
	local all = {}
	if id and DM.MAPS[id] then
		local n = DM.PaperOn(id) and #DM.MAPS[id].paper.sheets or #DM.Pages(DM.MAPS[id])
		for p = 1, n do all[p] = { id, p } end
	end
	return all
end

function DM.Step(dir)
	local all = Browse()
	local at = 1
	for i, e in ipairs(all) do if e[1] == shownID and e[2] == shownPage then at = i end end
	local e = all[(at - 1 + dir) % #all + 1] -- goes round
	if e then DM.Show(e[1], e[2]) end
end

local function OnPageZ(m, z)
	if not (m.floor and z) then return true end
	return z >= m.floor[1] - 2 and z <= m.floor[2] + 2
end

---------------------------------------------------------------------------
-- Paper view: the game's own parchment map, for reference. Artists drew it, so walking
-- lines would drift off its corridors: it shows numbered stops and marks only, never routes.
-- A sheet is 12 tiles (4 x 3, 256 px) of which 1002 x 668 px are used; mm.paper.sheets
-- carries where the game places it (top/left = its north-west corner in world yards, w = width).
---------------------------------------------------------------------------
DM.PAPER_W, DM.PAPER_H = 1002, 668
local paperTiles = {}
DM.paperTiles = paperTiles
function DM.PaperImage(sheet)
	if not sheet._img then
		-- the sheet fills the square view's width and sits in its middle
		sheet._img = { top = sheet.top + sheet.w * (DM.PAPER_W - DM.PAPER_H) / DM.PAPER_W / 2, left = sheet.left, ypp = sheet.w, px = 1, sheet = sheet }
	end
	return sheet._img
end
-- the game's room a point is in: the smallest room box around it
function DM.PaperRoom(pp, x, y)
	local best, area
	for _, r in ipairs(pp.rooms or {}) do
		if x >= r[2] and x <= r[3] and y >= r[4] and y <= r[5] then
			local a = (r[3] - r[2]) * (r[5] - r[4])
			if not area or a < area then best, area = r[1], a end
		end
	end
	return best
end
-- where the sheet has drawing (not bare parchment): 80 x 54 cells, each row run-length coded
-- (alternating empty/drawn runs, one character each from RUN)
local RUN = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
local MASK_W, MASK_H = 80, 54
function DM.PaperMask(sheet)
	if sheet._mask then return sheet._mask end
	local rows = {}
	for row in (sheet.mask .. "/"):gmatch("([^/]*)/") do
		local r, on, i = {}, false, 0
		for c in row:gmatch(".") do
			local n = RUN:find(c, 1, true) - 1
			for _ = 1, n do i = i + 1; r[i] = on end
			on = not on
		end
		rows[#rows + 1] = r
	end
	sheet._mask = rows
	return rows
end
function DM.OnSheet(pp, sheet, x, y)
	local room = DM.PaperRoom(pp, x, y)
	if room then
		for _, a in ipairs(sheet.areas or {}) do if a == room then return true end end
		return false
	end
	local u, v = DM.ToImage(DM.PaperImage(sheet), x, y)
	local top = (DM.PAPER_W - DM.PAPER_H) / DM.PAPER_W / 2
	if not (u >= 0 and u <= 1 and v >= top and v <= 1 - top) then return false end
	if not sheet.mask then return true end
	local i, j = math.floor(u * MASK_W) + 1, math.floor((v - top) / (1 - 2 * top) * MASK_H) + 1
	local row = DM.PaperMask(sheet)[j]
	return row and row[i] and true or false
end
-- a map mark: the sheets worked out for it offline (by the art's own boss skulls), else where the sheet draws
function DM.SpotOnSheet(pp, sheet, k, s)
	local pl = pp.place and pp.place[("%d,%d"):format(math.floor(s[2] + 0.5), math.floor(s[3] + 0.5))]
	if pl then
		for _, i in ipairs(pl) do if i == k then return true end end
		return false
	end
	if #pp.sheets == 1 and not pp.rooms then
		local u, v = DM.ToImage(DM.PaperImage(sheet), s[2], s[3])
		return u >= 0 and u <= 1 and v >= 0 and v <= 1
	end
	return DM.OnSheet(pp, sheet, s[2], s[3])
end
-- sheets that each show some of our floors (pages): a mark at height z only on the sheets showing its floor
function DM.SheetHasFloor(id, sheet, z)
	if not (sheet.pages and z) then return true end
	local f = DM.FloorOf(id, z)
	if not f then return true end
	for _, p in ipairs(sheet.pages) do if p == f then return true end end
	return false
end
function DM.PaperOn(id)
	local mm = DM.MAPS[id or 0]
	return (mm and mm.paper and S().dungeonPaper) and true or false
end
function DM.PickSheet(id)
	local pp = DM.MAPS[id].paper
	local sheets = pp.sheets
	if DM.InstanceID() == id then
		local ui = DM.UiMap()
		for i, sh in ipairs(sheets) do if ui and sh.ui == ui then return i end end
		local wx, wy, wz = DM.PlayerWorld()
		if wx then for i, sh in ipairs(sheets) do if DM.OnSheet(pp, sh, wx, wy) and DM.SheetHasFloor(id, sh, wz) then return i end end end
		local sub = GetSubZoneText and GetSubZoneText() or ""
		if sub ~= "" then for i, sh in ipairs(sheets) do for _, a in ipairs(sh.areas or {}) do if a == sub then return i end end end end
	end
	local last = S().dungeonPaperSheet and S().dungeonPaperSheet[id]
	return (last and sheets[last]) and last or 1
end
-- what the shown picture is: a drawn page, or a paper sheet
function DM.Image(id, page)
	local mm = DM.MAPS[id]
	if DM.PaperOn(id) then
		local sh = mm.paper.sheets[page] or mm.paper.sheets[1]
		return DM.PaperImage(sh), sh
	end
	return DM.Pages(mm)[page] or mm
end
function DM.SetPaper(on)
	S().dungeonPaper = on and true or nil
	if shownID then DM.Show(shownID) end
end
-- the map kind shown: "drawn", "3d" (stacked floors) or "game" (the game's parchment)
function DM.View(id)
	if DM.PaperOn(id) then return "game" end
	if DM.Floors and DM.Floors.On(id) then return "3d" end
	return "drawn"
end
function DM.SetView(v)
	local was = DM.View(shownID)
	S().dungeonPaper = (v == "game") or nil
	if v == "3d" then S().dungeonFloors = true elseif v == "drawn" then S().dungeonFloors = nil end
	local _, _, id, page = DM.Parts()
	if not id then return end
	-- the game map's sheets aren't map pages: coming back from it, let the map pick its page
	if was == "game" then DM.Show(id) else DM.Show(id, page) end
end
function DM.ViewTabs(id)
	local tabs = frame and frame.viewTabs
	if not tabs then return end
	local mm = DM.MAPS[id or 0]
	local has = { drawn = true, ["3d"] = DM.Floors and DM.Floors.Has(id) or false, game = mm and mm.paper and true or false }
	local cur, prev, n = DM.View(id), nil, 0
	for _, t in ipairs(tabs) do
		t:ClearAllPoints()
		if has[t.view] then
			n = n + 1
			if prev then t:SetPoint("LEFT", prev, "RIGHT", t.gap or -16, 0) else t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, 7) end
			prev = t
		end
	end
	for _, t in ipairs(tabs) do
		-- one kind only: no tabs at all
		t:SetShown(has[t.view] and n > 1)
		if t.view == cur then
			if PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, t) else t:LockHighlight() end
		else
			if PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, t) else t:UnlockHighlight() end
		end
	end
end
local function ShowPaper(sheet)
	for i = 1, 12 do
		local t = paperTiles[i]
		if sheet then
			if not t then
				t = canvas:CreateTexture(nil, "ARTWORK")
				paperTiles[i] = t
			end
			t:SetTexture(sheet.art .. i)
			local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
			local w, h = math.min(256, DM.PAPER_W - col * 256), math.min(256, DM.PAPER_H - row * 256)
			t:SetTexCoord(0, w / 256, 0, h / 256)
			t.box = { col * 256 / DM.PAPER_W, (row * 256 + (DM.PAPER_W - DM.PAPER_H) / 2) / DM.PAPER_W, w / DM.PAPER_W, h / DM.PAPER_W }
			t:Show()
		elseif t then t:Hide() end
	end
end
function DM.Show(id, page)
	local mm = DM.MAPS[id]
	if not mm or not ns.db then return false end
	Make()
	local paper = DM.PaperOn(id)
	local pages = DM.Pages(mm)
	local sheet
	if paper then
		page = (page and mm.paper.sheets[page]) and page or DM.PickSheet(id)
		sheet = mm.paper.sheets[page]
	else
		page = (page and pages[page]) and page or DM.PickPage(id)
	end
	local m = paper and DM.PaperImage(sheet) or pages[page]
	local newMap = shownID ~= id
	shownID, shownPage = id, page
	S().dungeonMapLast = id
	if picker then picker:Hide() end
	if paper then
		S().dungeonPaperSheet = S().dungeonPaperSheet or {}
		S().dungeonPaperSheet[id] = page
	else
		S().dungeonMapPage = S().dungeonMapPage or {}
		S().dungeonMapPage[id] = page
	end
	frame:SetScale(DM.MapScale())
	-- 1.32.1: Earthborer (RFC trash) and Willix (RFK escort) were listed as bosses; saved picks used the old numbering
	if not S().bossFix1 then
		S().bossFix1 = true
		if S().dungeonRoute then S().dungeonRoute[389] = nil; S().dungeonRoute[47] = nil end
	end
	local p = not DM.docked and S().dungeonMapPos
	if p then frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2]) end
	if paper then frame.title:SetText(#mm.paper.sheets > 1 and (mm.name .. ": " .. sheet.name) or mm.name)
	else frame.title:SetText(#pages > 1 and (mm.name .. ": " .. m.name) or mm.name) end
	DM.ViewTabs(id)
	DM.Crumbs(id)
	local all, at = Browse(), 0
	for i, e in ipairs(all) do if e[1] == id and e[2] == page then at = i end end
	local function Tip(e)
		local x = DM.MAPS[e[1]]
		local list = DM.PaperOn(e[1]) and x.paper.sheets or DM.Pages(x)
		return #list > 1 and (x.name .. ": " .. list[e[2]].name) or x.name
	end
	DM.PageButtons(id, page, paper)
	if paper then tex:Hide() else tex:SetTexture(m.tex); tex:Show() end
	ShowPaper(sheet)
	-- a map whose bosses aren't drawn on it: open its boss list beside it, or nothing would show them
	if newMap and bossCard and bossCard:IsShown() then bossCard:Hide() end
	if newMap and routePanel and routePanel:IsShown() then DM.RefreshRoutePanel() end
	if newMap and DM.Unplaced(id) and not (routePanel and routePanel:IsShown()) then DM.ToggleRoutePanel(true) end
	-- 1.35.2: the route list no longer opens itself on paper (a player: overwhelming); the Route button opens it
	local n = 0
	local sel, all = DM.Route(id)
	local num = {}
	if DM.LayerOn("route") then for k, i in ipairs(sel) do num[all[i][1]] = k end end
	local targets = DM.LayerOn("quest") and DM.QuestTargets(id) or {}
	local spots = m.spots
	if not paper and mm.bosses then -- guessed spots of Forever's own bosses on this page
		spots = {}
		for _, sp in ipairs(m.spots or {}) do spots[#spots + 1] = sp end
		for _, b in ipairs(DM.Bosses(id)) do if b[2] == page and b[1].guess then spots[#spots + 1] = b[1] end end
	end
	if paper then
		spots = {}
		for _, pg in ipairs(pages) do
			for _, s in ipairs(pg.spots or {}) do
				local k = DM.Kind(s)
				if (k == "boss" or k == "door") and DM.SpotOnSheet(mm.paper, sheet, page, s) then spots[#spots + 1] = s end
			end
		end
	end
	local onBoss = {}
	for _, s in ipairs(spots) do if DM.Kind(s) == "boss" then onBoss[s[1]] = s end end
	local bossLines = {}
	for _, t in ipairs(targets) do
		local bs = onBoss[t[4]]
		if bs and (bs[2] - t[1]) ^ 2 + (bs[3] - t[2]) ^ 2 < 900 then
			t.onBoss = true
			bossLines[bs] = bossLines[bs] or {}
			for _, l in ipairs(t.lines) do bossLines[bs][#bossLines[bs] + 1] = l end
		end
	end
	for _, s in ipairs(spots) do
		local u, v = DM.ToImage(m, s[2], s[3])
		local kind = DM.Kind(s)
		local big = kind ~= "stairs" or DM.BigStairs(m)[s]
		if big and u >= 0 and u <= 1 and v >= 0 and v <= 1 and DM.LayerOn(kind == "boss" and s.rare and "rare" or kind) then
			n = n + 1
			local b = Spot(n)
			b.name, b.spot, b.note, b.qlines, b.quests = s[1], s, nil, bossLines[s], nil
			b.icon:SetTexture(kind == "door" and DOOR or kind == "link" and (s.up and RAMP_UP or RAMP_DOWN) or kind == "stairs" and STAIRS or s[4] == "event" and GATE or SKULL)
			if s.tip then b.note = s.tip end
			if s.guess then b.note = s.gnote or "Approximate spot" end
			local size = (kind == "link" or kind == "stairs") and 12 or 16
			b:SetSize(size, size)
			b.icon:SetDesaturated(s.rare and true or false)
			local face = kind == "boss" and s[4] ~= "event" and DM.BossPortrait(b.icon, id, s[1])
			if face then b:SetSize(16, 16) end
			DM.PortraitRing(b, face)
			local notes = s.loot and DM.Notes(s)
			if notes and (notes.bis or notes.star) then b.badge:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"); b.badge:Show()
			elseif (notes and notes.quest) or bossLines[s] then b.badge:SetTexture(QUEST); b.badge:Show()
			else b.badge:Hide() end
			local short, long = DM.Height(m, s)
			b.height = long
			local text = (kind == "link" or kind == "stairs") and "" or short and (s[1] .. " (" .. short .. ")") or s[1]
			if num[s] then text = num[s] .. ". " .. text end
			-- paper: the art is busy and its rooms are small, so only the stop number shows (the name is on hover
			-- and in the route list); names side by side would pile up on each other
			if paper then text = num[s] and tostring(num[s]) or "" end
			-- 1.53 (a player: names piled up, "largely illegible"): bosses show their portrait only, plus the stop
			-- number on a route; the name is on hover
			if kind == "boss" then text = num[s] and tostring(num[s]) or "" end
			b.label:SetFontObject(paper and "GameFontNormal" or "GameFontHighlightSmall")
			b.label:SetText(text)
			b.u, b.v = u, v
			b:Show()
		end
	end
	local function Extra(x, y, z, name, icon, size, note, qlines, label, quests, grey, onePage)
		if paper then
			if not DM.OnSheet(mm.paper, sheet, x, y) then return end
			if not DM.SheetHasFloor(id, sheet, z) then return end
		else
			local only = onePage and DM.SpotPage(id, x, y, z)
			if only then
				if only ~= page then return end
			elseif not OnPageZ(m, z) then return end
		end
		local u, v = DM.ToImage(m, x, y)
		if u < 0 or u > 1 or v < 0 or v > 1 then return end
		n = n + 1
		local b = Spot(n)
		b.name, b.spot, b.note, b.qlines, b.height, b.quests = name, nil, note, qlines, nil, quests
		b.icon:SetTexture(icon); b.icon:SetDesaturated(grey and true or false)
		b:SetSize(size, size)
		DM.PortraitRing(b, false)
		b.badge:Hide()
		b.label:SetFontObject("GameFontHighlightSmall")
		b.label:SetText(label or "")
		b.u, b.v = u, v
		b:Show()
	end
	if DM.LayerOn("gate") then
		for _, g in ipairs(DM.GATES[id] or {}) do Extra(g[1], g[2], g[3], g[4], GATE, 12, g[5]) end
	end
	if DM.LayerOn("rare") then
		for _, r in ipairs(DM.RARES and DM.RARES[id] or {}) do
			Extra(r[2], r[3], r[4], r[1], SKULL, 14, ("Rare spawn, level %d. It isn't always up."):format(r[5] or 0), nil, nil, nil, true)
		end
	end
	if DM.LayerOn("chest") then
		for _, c in ipairs(DM.CHESTS and DM.CHESTS[id] or {}) do
			Extra(c[2], c[3], c[4], c[1], CHEST, 14, "A chest can spawn here. Not every spot has one each run.")
		end
	end
	for _, t in ipairs(targets) do
		if not t.onBoss then Extra(t[1], t[2], t[3], t[4], OBJECTIVE, 14, nil, t.lines, nil, t.quests, nil, true) end
	end
	if DM.LayerOn("qgiver") then
		for _, g in ipairs(DM.QuestGiverMarks(id)) do Extra(g[1], g[2], g[3], g.name, g.icon, 14, nil, g.lines, nil, nil, g.grey, true) end
	end
	for i = n + 1, #spotPool do spotPool[i]:Hide() end
	DM.HiliteBoss(nil, false)
	-- area names (the game's own room names), small and quiet under the marks
	local na = 0
	if DM.LayerOn("area") and not paper then -- the parchment has its own names
		local rooms = DM.ROOMS and DM.ROOMS[id]
		for _, a in ipairs(rooms or m.areas or {}) do
			if (rooms and a[5] == page) or (not rooms and OnPageZ(m, a[4])) then
				local u, v = DM.ToImage(m, a[2], a[3])
				if u >= 0 and u <= 1 and v >= 0 and v <= 1 then
					na = na + 1
					local fs = DM.areaLabels[na]
					if not fs then
						fs = canvas:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
						fs:SetTextColor(0.85, 0.75, 0.5, 0.8); fs:SetShadowOffset(1, -1)
						DM.areaLabels[na] = fs
					end
					fs:SetText(a[1]:upper()); fs.u, fs.v = u, v; fs:Show()
				end
			end
		end
	end
	for i = na + 1, #DM.areaLabels do DM.areaLabels[i]:Hide() end
	DM.RoomHere(id, page, not paper and m or nil)
	DM.DrawRoute(id, page)
	DM.UpdateLegBar()
	DM.RefreshRoutePanel()
	DM.ShowKey(paper and {} or m)
	local aspect = paper and DM.PAPER_H / DM.PAPER_W or 1
	-- 1.54.1: the window keeps one size in every view (a player: resizing per tab was awful); a wide sheet sits centred
	viewH, bandTop = VIEW, (1 - aspect) / 2
	view:SetHeight(viewH)
	frame:SetHeight(556)
	zoom, panX, panY = 1, 0, 0
	DM.Layout()
	if DM.Floors then U.Guard("drawing the floors view", DM.Floors.Sync, id, page) end
	frame:Show()
	DM.UpdateArrow()
	return true
end
-- the window's parts, for the Floors view (DungeonFloors.lua)
function DM.Parts() return frame, view, shownID, shownPage, canvas end

-- zoom 1-6x, keeping the map point under (cx, cy) in the view where it was
function DM.Zoom(z, cx, cy)
	z = math.max(1, math.min(6, z))
	cx, cy = cx or VIEW / 2, cy or viewH / 2
	local mx, my = (panX + cx) / zoom, (panY + cy) / zoom -- map point at zoom 1
	local was = zoom
	zoom = z
	panX, panY = mx * zoom - cx, my * zoom - cy
	-- route dots stay evenly spaced on screen at any zoom (otherwise they spread out into loose specks)
	if was ~= zoom and shownID and frame and frame:IsShown() then U.Guard("drawing the boss route", DM.DrawRoute, shownID, shownPage) end
	DM.Layout()
end
function DM.ZoomLevel() return zoom, panX, panY end
-- opened from the world map: sit beside it (right, else left, else over its right edge) and leave it open.
-- Your own dragged position comes back the next time the window opens on its own.
function DM.DockBeside(other)
	if not (frame and frame:IsShown() and other and other.IsShown and other:IsShown()) then return end
	local oR, oL, oT = other:GetRight(), other:GetLeft(), other:GetTop()
	if not (oR and oL and oT) then return end
	local os, fs = other:GetEffectiveScale(), frame:GetEffectiveScale()
	local ui = UIParent:GetEffectiveScale()
	oR, oL, oT = oR * os, oL * os, oT * os -- screen pixels
	local w, screenW = frame:GetWidth() * fs, UIParent:GetWidth() * ui
	local x
	if oR + w <= screenW then x = oR
	elseif oL - w >= 0 then x = oL - w
	else x = screenW - w end -- no room either side: over the map's right edge, in front of it
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / fs, oT / fs)
	frame:SetFrameStrata("DIALOG")
	frame:Raise()
	DM.docked = true
end
-- the leg you're on, fitted to the view: its page, zoomed so the whole way from the last stop to the next fills it
function DM.ShowLeg(id)
	if not (frame and frame:IsShown() and shownID == id) or DM.PaperOn(id) then return false end
	local sel, all = DM.Route(id)
	local k = DM.NextStop(id)
	local b = all[sel[k]]
	if not (b and b[2] and b[2] > 0 and b[1][2]) then return false end -- not on the picture (Forever's own dungeons)
	local a, akey
	if k == 1 then
		local dn = DM.RouteDoor(id)
		local door, dp = DM.Door(id, dn)
		a, akey = door and { door, dp }, DM.StartKey(dn)
	else a, akey = all[sel[k - 1]], sel[k - 1] end
	local page = (b[2] and b[2] > 0) and b[2] or shownPage
	DM.Show(id, page)
	local m = DM.Pages(DM.MAPS[id])[page]
	if not m then return true end
	local pts = DM.Leg(id, akey, sel[k]) or {}
	local u0, v0, u1, v1 = 2, 2, -1, -1
	local function add(x, y)
		local u, v = DM.ToImage(m, x, y)
		if u >= 0 and u <= 1 and v >= 0 and v <= 1 then
			u0, v0, u1, v1 = math.min(u0, u), math.min(v0, v), math.max(u1, u), math.max(v1, v)
		end
	end
	for _, p in ipairs(pts) do
		if not (m.floor and p[3]) or (p[3] >= m.floor[1] - 0.5 and p[3] <= m.floor[2] + 0.5) then add(p[1], p[2]) end
	end
	add(b[1][2], b[1][3])
	if a and a[2] == page and a[1][2] then add(a[1][2], a[1][3]) end
	if u1 < u0 then return true end
	local span = math.max(u1 - u0, v1 - v0) + 0.12 -- room around it for the names
	local z = math.max(1, math.min(4, 1 / span))
	zoom = z
	panX = (u0 + u1) / 2 * VIEW * z - VIEW / 2
	panY = (v0 + v1) / 2 * VIEW * z - viewH / 2
	U.Guard("drawing the boss route", DM.DrawRoute, id, page)
	DM.Layout()
	return true
end

function DM.Layout()
	if not canvas then return end
	local size = VIEW * zoom
	panX = math.max(0, math.min(size - VIEW, panX))
	local lo, hi = bandTop * size, (1 - bandTop) * size - viewH
	if hi < lo then panY = (lo + hi) / 2 else panY = math.max(lo, math.min(hi, panY)) end -- shorter than the view: centred
	canvas:SetSize(size, size)
	canvas:ClearAllPoints()
	canvas:SetPoint("TOPLEFT", view, "TOPLEFT", -panX, panY)
	for _, b in ipairs(spotPool) do
		if b:IsShown() and b.u then
			b:ClearAllPoints()
			b:SetPoint("CENTER", canvas, "TOPLEFT", b.u * size, -b.v * size)
		end
	end
	for _, t in ipairs(paperTiles) do
		if t:IsShown() and t.box then
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", t.box[1] * size, -t.box[2] * size)
			t:SetSize(t.box[3] * size, t.box[4] * size)
		end
	end
	local blk = {}
	for _, b in ipairs(spotPool) do if b:IsShown() and b.u then blk[#blk + 1] = { b.u * size, b.v * size, 9, 9 } end end
	for _, a in ipairs(DM.areaLabels) do
		if a:IsShown() and a.u then
			a:ClearAllPoints()
			a:SetPoint("CENTER", canvas, "TOPLEFT", a.u * size, -a.v * size)
		end
	end
	DM.Declutter(DM.areaLabels, size, blk)
	for _, t in ipairs(DM.roomFill) do
		if t:IsShown() and t.box then
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", canvas, "TOPLEFT", t.box[1] * size, -t.box[2] * size)
			t:SetSize(math.max(1, t.box[3] * size), math.max(1, t.box[4] * size))
		end
	end
	for _, l in ipairs(DM.roomLines) do
		if l:IsShown() and l.u1 then
			l:SetStartPoint("TOPLEFT", canvas, l.u1 * size, -l.v1 * size)
			l:SetEndPoint("TOPLEFT", canvas, l.u2 * size, -l.v2 * size)
		end
	end
	for _, d in ipairs(DM.routeDots or {}) do
		if d:IsShown() and d.u then
			d:ClearAllPoints()
			d:SetPoint("CENTER", canvas, "TOPLEFT", d.u * size, -d.v * size)
		end
	end
	for _, b in ipairs(DM.routeMarks or {}) do
		if b:IsShown() and b.u then
			b:ClearAllPoints()
			b:SetPoint("CENTER", canvas, "TOPLEFT", b.u * size, -b.v * size)
		end
	end
	for _, l in ipairs(DM.routeLines or {}) do
		if l:IsShown() and l.u1 then
			l:SetStartPoint("TOPLEFT", canvas, l.u1 * size, -l.v1 * size)
			l:SetEndPoint("TOPLEFT", canvas, l.u2 * size, -l.v2 * size)
		end
	end
	if arrowU and arrow:IsShown() then
		arrow:ClearAllPoints()
		arrow:SetPoint("CENTER", canvas, "TOPLEFT", arrowU * size, -arrowV * size)
	end
	if frame and frame.engineOn and shownID then
		DM.PlaceEngineDot(DM.Image(shownID, shownPage), size)
	end
end

---------------------------------------------------------------------------
-- "You are here": inside a dungeon the game hides your position from addons, but it still names the room you're in
-- (the minimap's subzone text). DM.ROOMSHAPES (DungeonRooms.lua) has each named room's floor shape, so that whole
-- room lights up on the map, and the map turns to its floor.
---------------------------------------------------------------------------
local function Norm(s)
	if type(s) ~= "string" then return "" end
	return (s:gsub("^%s+", ""):gsub("%s+$", ""):lower())
end
DM.NormName = Norm
function DM.RoomName()
	local s = GetSubZoneText and GetSubZoneText() or ""
	if s == "" and GetMinimapZoneText then s = GetMinimapZoneText() or "" end
	return s
end
local shapeCache = {}
local function Shape(r)
	local c = shapeCache[r]
	if c then return c end
	c = { fill = {}, loops = {} }
	for i, j, w, h in r[4]:gmatch("(%-?%d+),(%-?%d+),(%d+),(%d+)") do
		c.fill[#c.fill + 1] = { tonumber(i) * 3, tonumber(j) * 3, (tonumber(i) + tonumber(h)) * 3, (tonumber(j) + tonumber(w)) * 3 }
	end
	for loop in r[5]:gmatch("[^|]+") do
		local pts = {}
		for i, j, z in loop:gmatch("(%-?%d+),(%-?%d+),?(%-?%d*)") do pts[#pts + 1] = { tonumber(i) * 1.5, tonumber(j) * 1.5, tonumber(z) } end
		pts.off3d = loop:sub(1, 1) == "~" -- that part has no floor in the 3D picture (another level)
		if #pts >= 3 then c.loops[#c.loops + 1] = pts end
	end
	shapeCache[r] = c
	return c
end
DM.RoomShape = Shape
-- the parts (one per floor piece) of a named room in a dungeon; nil if we don't know it
function DM.RoomParts(id, name)
	local n = Norm(name)
	if n == "" then return nil end
	local out
	for _, r in ipairs(DM.ROOMSHAPES and DM.ROOMSHAPES[id] or {}) do
		if Norm(r[1]) == n then out = out or {}; out[#out + 1] = r end
	end
	return out
end
-- the room you're standing in, if you're inside this dungeon and the game names a room we know
function DM.HereRoom(id)
	if not id or DM.InstanceID() ~= id then return nil end
	local name = DM.RoomName()
	local parts = DM.RoomParts(id, name)
	return parts and name or nil, parts
end
-- the page of a room: the page most of its floor is on
function DM.RoomPage(parts)
	local best, n = nil, {}
	for _, r in ipairs(parts or {}) do
		local a = #Shape(r).fill
		n[r[2]] = (n[r[2]] or 0) + a
		if not best or n[r[2]] > n[best] then best = r[2] end
	end
	return best
end
DM.roomFill, DM.roomLines = {}, {}
-- you walked into another room (or floor): turn the page if needed, else just move the highlight
function DM.RoomChanged()
	if not (frame and frame:IsShown()) or shownID ~= DM.InstanceID() then return end
	local p = DM.PaperOn(shownID) and DM.PickSheet(shownID) or DM.PickPage(shownID)
	if p ~= shownPage then U.Guard("turning the dungeon map page", DM.Show, shownID, p)
	elseif DM.RoomName() ~= DM.lastRoom then
		U.Guard("showing the room you're in", function()
			DM.RoomHere(shownID, shownPage, not DM.PaperOn(shownID) and DM.Image(shownID, shownPage) or nil)
			DM.Layout()
			if DM.Floors and DM.Floors.On(shownID) and DM.Floors.Draw then DM.Floors.Draw() end
		end)
	end
	DM.lastRoom = DM.RoomName()
end
-- room names that would overlap a boss mark or an earlier name fade out (the room you're in always wins);
-- labels: font strings with .u/.v (0..1 times k = canvas px), blk: { x, y, half width, half height }
function DM.Declutter(labels, k, blk)
	local order = {}
	for _, fs in ipairs(labels) do if fs:IsShown() and fs.u then order[#order + 1] = fs end end
	local function here(fs) return DM.hereName and Norm(fs:GetText() or "") == Norm(DM.hereName) end
	table.sort(order, function(a, b) local ha, hb = here(a), here(b) if ha ~= hb then return ha end return a.v < b.v end)
	local placed = {}
	for _, r in ipairs(blk or {}) do placed[#placed + 1] = r end
	for _, fs in ipairs(order) do
		local w = tonumber(fs.GetStringWidth and fs:GetStringWidth()) or #(fs:GetText() or "") * 6
		local x, y, hw, hh = fs.u * k, fs.v * k, w / 2 + 2, 7
		local hit = false
		for _, r in ipairs(placed) do
			if math.abs(r[1] - x) < r[3] + hw and math.abs(r[2] - y) < r[4] + hh then hit = true break end
		end
		fs:SetAlpha(hit and 0 or 1)
		if not hit then placed[#placed + 1] = { x, y, hw, hh } end
	end
end
-- light up the room you're in and brighten its name; the 3D view follows
function DM.RoomHere(id, page, m)
	DM.DrawRoomHere(id, page, m)
	for _, fs in ipairs(DM.areaLabels) do
		if fs:IsShown() then
			if DM.hereName and Norm(fs:GetText()) == Norm(DM.hereName) then fs:SetTextColor(1, 1, 1, 1) else fs:SetTextColor(0.85, 0.75, 0.5, 0.8) end
		end
	end
end
local HERE_R, HERE_G, HERE_B = 1, 0.82, 0.3
function DM.DrawRoomHere(id, page, m)
	local nf, nl = 0, 0
	local name, parts = DM.HereRoom(id)
	DM.hereName = name
	if parts and m and not DM.PaperOn(id) then
		local k = 1 / m.ypp / m.px
		for _, r in ipairs(parts) do
			if r[2] == page then
				local sh = Shape(r)
				for _, b in ipairs(sh.fill) do
					nf = nf + 1
					local t = DM.roomFill[nf]
					if not t then
						t = canvas:CreateTexture(nil, "ARTWORK", nil, 6)
						t:SetTexture("Interface\\Buttons\\WHITE8X8")
						t:SetVertexColor(HERE_R, HERE_G, HERE_B, 0.22)
						DM.roomFill[nf] = t
					end
					-- world x runs down the picture, world y runs right to left
					t.box = { (m.left - b[4]) * k, (m.top - b[3]) * k, (b[4] - b[2]) * k, (b[3] - b[1]) * k }
					t:Show()
				end
				if DM.LinesOK and DM.LinesOK() then
					for _, loop in ipairs(sh.loops) do
						for i = 1, #loop do
							local a, b = loop[i], loop[i % #loop + 1]
							nl = nl + 1
							local l = DM.roomLines[nl]
							if not l then
								l = canvas:CreateLine(nil, "OVERLAY", nil, -4)
								l:SetTexture("Interface\\Buttons\\WHITE8X8")
								l:SetVertexColor(HERE_R, HERE_G, HERE_B, 0.95)
								l:SetThickness(2)
								DM.roomLines[nl] = l
							end
							l.u1, l.v1 = (m.left - a[2]) * k, (m.top - a[1]) * k
							l.u2, l.v2 = (m.left - b[2]) * k, (m.top - b[1]) * k
							l:Show()
						end
					end
				end
			end
		end
	end
	for i = nf + 1, #DM.roomFill do DM.roomFill[i]:Hide() end
	for i = nl + 1, #DM.roomLines do DM.roomLines[i]:Hide() end
end

DM.areaLabels = {}
-- the boss route: dots along the way between the bosses you picked (walking paths where we have them, else a grey guess)
DM.routeDots = {}
local function RouteDot(i)
	local d = DM.routeDots[i]
	if not d then
		d = canvas:CreateTexture(nil, "OVERLAY", nil, -1)
		d:SetTexture("Interface\\Buttons\\WHITE8X8")
		if d.SetSnapToPixelGrid then d:SetSnapToPixelGrid(false); d:SetTexelSnappingBias(0) end
		DM.routeDots[i] = d
	end
	return d
end
-- the route as solid lines where the game has Line objects (smooth at any angle); dots otherwise
DM.routeLines = {}
local function RouteLine(i)
	local l = DM.routeLines[i]
	if not l then
		l = canvas:CreateLine(nil, "OVERLAY", nil, -2)
		l:SetTexture("Interface\\Buttons\\WHITE8X8")
		DM.routeLines[i] = l
	end
	return l
end
local linesOK
local function LinesOK()
	if DM.NO_LINES or not canvas then return false end
	if linesOK == nil then
		linesOK = false
		if type(canvas.CreateLine) == "function" then
			local ok, l = pcall(canvas.CreateLine, canvas, nil, "OVERLAY", nil, -2)
			if ok and type(l) == "table" and type(l.SetThickness) == "function" and type(l.SetStartPoint) == "function" then
				l:Hide(); DM.routeLines[1] = l; l:SetTexture("Interface\\Buttons\\WHITE8X8"); linesOK = true
			end
		end
	end
	return linesOK
end
DM.LinesOK = LinesOK
local function OnPage(m, z)
	if not (m.floor and z) then return true end
	return z >= m.floor[1] - 0.5 and z <= m.floor[2] + 0.5
end
-- the way from one stop to the next: { {x, y, z}, ... } and whether it is a real walking path
local decoded = {}
local function Decode(str)
	if decoded[str] then return decoded[str] end
	local pts = {}
	for x, y, z in str:gmatch("([^,;]+),([^,;]+),([^,;]+)") do pts[#pts + 1] = { tonumber(x), tonumber(y), tonumber(z) } end
	decoded[str] = pts
	return pts
end
function DM.Leg(id, a, b)
	local P = DM.PATHS and DM.PATHS[id]
	if not P then return nil, false end
	local fwd = P[a .. ">" .. b]
	local p = fwd or P[b .. ">" .. a]
	if not p then return nil, false end
	if type(p) == "string" then p = Decode(p) end
	if fwd then return p, true end
	local r = {}
	for i = #p, 1, -1 do r[#r + 1] = p[i] end
	return r, true
end
function DM.Entrance(id)
	local mm = DM.MAPS[id]
	local pages = DM.Pages(mm)
	local p = mm.start or 1
	for _, s in ipairs(pages[p].spots or {}) do if s[4] == "door" then return s, p end end
	for q, pg in ipairs(pages) do for _, s in ipairs(pg.spots or {}) do if s[4] == "door" then return s, q end end end
end
-- the walkthrough: what to do at each stop of the route. Your quest targets go to the stop they're nearest
-- (one or two spots: a boss, a chest, a statue); ones spread over many mobs are "along the way".
-- Plus the map's own notes (MAPS[id].notes = { { at = stop name, text, quest = id (only while it's in your log) } }).
function DM.StopTasks(id)
	local sel, all = DM.Route(id)
	local tasks, along = {}, {}
	for k = 1, #sel do tasks[k] = {} end
	local seen = {}
	local function add(list, t) if not seen[t] then seen[t] = true; list[#list + 1] = t end end
	local targets = DM.QuestTargets(id)
	local spots = {}
	for _, t in ipairs(targets) do for _, l in ipairs(t.lines) do spots[l] = (spots[l] or 0) + 1 end end
	for _, t in ipairs(targets) do
		local best, bd
		for k, i in ipairs(sel) do
			local s = all[i][1]
			if s[2] then
				local d = (s[2] - t[1]) ^ 2 + (s[3] - t[2]) ^ 2 + ((s.z or t[3]) - t[3]) ^ 2
				if not bd or d < bd then best, bd = k, d end
			end
		end
		for _, l in ipairs(t.lines) do
			if best and spots[l] <= 2 then add(tasks[best], l) else add(along, l) end
		end
	end
	for _, nt in ipairs(DM.MAPS[id] and DM.MAPS[id].notes or {}) do
		local st = nt.quest and DM.QuestState(nt.quest)
		if not nt.quest or (st and not st.complete) then
			for k, i in ipairs(sel) do
				if NameIs(all[i][1][1], nt.at) then add(tasks[k], nt[1] .. (nt.quest and (" |cffbbbbbb(" .. (nt.qn or "quest") .. ")|r") or "")) end
			end
		end
	end
	return tasks, along
end
function DM.UpdateLegBar()
	local leg = frame and frame.leg
	if not leg then return end
	local id = shownID
	local sel, all = {}, {}
	if id and DM.LayerOn("route") then sel, all = DM.Route(id) end
	if #sel == 0 then leg:Hide() return end
	local k = DM.NextStop(id)
	local b = all[sel[k]]
	leg.text:SetText(("Next: |cffffd100%d. %s|r  |cff9d9d9d(%d of %d)|r"):format(k, b and b[1][1] or "?", k, #sel))
	leg.prev:SetEnabled(k > 1); leg.next:SetEnabled(k < #sel)
	local tasks = {}
	local _, floors = DM.CurrentLeg(id)
	local steps = DM.FloorSteps(id, floors)
	if steps then tasks[1] = "|cff66ddff" .. steps .. "|r" end
	local legPts = DM.CurrentLeg(id)
	local _, dh = DM.LegDrop(legPts)
	if dh then tasks[#tasks + 1] = "|cff66ddff" .. DM.DropText(dh) .. "|r" end
	if b and b[1].tip then tasks[#tasks + 1] = b[1].tip end
	for _, t in ipairs(DM.StopTasks(id)[k] or {}) do tasks[#tasks + 1] = t end
	if #tasks > 0 then
		leg.sub:SetText(tasks[1] .. (#tasks > 1 and ("  |cff9d9d9d(+%d more: hover)|r"):format(#tasks - 1) or ""))
		leg.sub:Show()
		leg:SetHeight(28 + math.min(3, math.ceil((leg.sub:GetStringHeight() or 12) / 12)) * 12)
	else
		leg.sub:SetText(""); leg.sub:Hide(); leg:SetHeight(24)
	end
	leg:Show()
end
-- hover the bar: everything to do at this stop, and on the way
function DM.LegTip(owner)
	local id = shownID
	if not id then return end
	local sel, all = DM.Route(id)
	local k = DM.NextStop(id)
	local b = all[sel[k]]
	if not b then return end
	local tasks, along = DM.StopTasks(id)
	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
	GameTooltip:SetText(("%d. %s"):format(k, b[1][1]), 1, 0.82, 0)
	local _, floors = DM.CurrentLeg(id)
	local steps = DM.FloorSteps(id, floors)
	if steps then GameTooltip:AddLine(steps .. ".", 0.4, 0.87, 1, true) end
	if b[1].tip then GameTooltip:AddLine(b[1].tip, 1, 1, 1, true) end
	for _, l in ipairs(tasks[k] or {}) do GameTooltip:AddLine(l, 1, 1, 0.3, true) end
	if #along > 0 then
		GameTooltip:AddLine("Along the way:", 0.8, 0.8, 0.8)
		for _, l in ipairs(along) do GameTooltip:AddLine("  " .. l, 0.9, 0.9, 0.9, true) end
	end
	GameTooltip:AddLine(DM.AutoStepSeen() and "Arrows: step through the route. It also moves on when a boss dies." or "Arrows: step through the route.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end
-- the one floor a quest target is drawn on: the floor its height is in; within 2 yd of a cut (uneven floors),
-- the floor of the nearest boss within 40 yd, so it shows once and with the room it's in
function DM.SpotPage(id, x, y, z)
	local pages = DM.Pages(DM.MAPS[id])
	if #pages < 2 or not z then return nil end
	local f = DM.FloorOf(id, z)
	local near = false
	for _, pg in ipairs(pages) do
		if pg.floor and (math.abs(z - pg.floor[1]) < 2 or math.abs(z - pg.floor[2]) < 2) then near = true end
	end
	if near then
		local best, bd
		for i, pg in ipairs(pages) do
			if pg.floor and z >= pg.floor[1] - 2 and z <= pg.floor[2] + 2 then
				for _, sp in ipairs(pg.spots or {}) do
					if DM.Kind(sp) == "boss" and sp[2] then
						local d = math.sqrt((sp[2] - x) ^ 2 + (sp[3] - y) ^ 2)
						if d < 40 and (not bd or d < bd) then best, bd = i, d end
					end
				end
			end
		end
		if best then return best end
	end
	return f
end
-- which floor page a height belongs to (maps split into floors only)
function DM.FloorOf(id, z)
	if not z then return nil end
	for i, pg in ipairs(DM.Pages(DM.MAPS[id])) do
		if pg.floor and z >= pg.floor[1] and z < pg.floor[2] then return i end
	end
end
-- the walk to the next stop: its points, and the floors it passes through after the one it starts on
function DM.CurrentLeg(id)
	local sel, all = DM.Route(id)
	local k = DM.NextStop(id)
	if not sel[k] then return nil end
	local akey = k == 1 and DM.StartKey(DM.RouteDoor(id)) or sel[k - 1]
	local pts = DM.Leg(id, akey, sel[k])
	if not pts then return nil end
	local floors, cur, stay = {}, nil, 0
	-- a floor counts once the walk stays on it for a few steps (a stair landing doesn't)
	local cand
	for _, p in ipairs(pts) do
		local f = DM.FloorOf(id, p[3])
		if f then
			if f == cand then stay = stay + 1 else cand, stay = f, 1 end
			if stay >= 3 and f ~= cur then
				if cur then floors[#floors + 1] = { from = cur, to = f } end
				cur = f
			end
		end
	end
	return pts, floors
end
-- a one-way shortcut on the leg: a drop off a ledge (paths_drop.py only takes ones you can survive:
-- 9 yd or less onto floor, any height into deep water). Returns the point at the top and the height.
function DM.LegDrop(pts)
	for i = 2, #(pts or {}) do
		local a, b = pts[i - 1], pts[i]
		local h = (a[3] or 0) - (b[3] or 0)
		if h > 9 and math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) < 12 then return a, h end
	end
end
function DM.DropText(h) return h > 9 and "Jump off the ledge into the water below" or "Drop down off the ledge" end
-- "Stairs down to the Lower floor, then up to the Middle floor"
function DM.FloorSteps(id, floors)
	if not floors or #floors == 0 then return nil end
	local pages, parts = DM.Pages(DM.MAPS[id]), {}
	for i, f in ipairs(floors) do
		local up = (pages[f.to].floor[1] or 0) > (pages[f.from].floor[1] or 0)
		parts[#parts + 1] = (i == 1 and "Stairs " or "") .. (up and "up" or "down") .. " to the " .. (pages[f.to].name or "next floor")
	end
	return table.concat(parts, ", then ")
end
-- markers where the route leaves or reaches the shown floor: arrow up/down, click to turn to that floor
DM.routeMarks = {}
local function RouteMark(i)
	local b = DM.routeMarks[i]
	if not b then
		b = CreateFrame("Button", nil, canvas)
		b:SetSize(24, 24)
		b:SetFrameLevel(canvas:GetFrameLevel() + 30)
		b.icon = b:CreateTexture(nil, "OVERLAY")
		b.icon:SetAllPoints()
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		b.label:SetPoint("LEFT", b, "RIGHT", 2, 0)
		b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
		b:SetScript("OnClick", function(self) if self.to and shownID then U.Guard("turning the dungeon map page", DM.Show, shownID, self.to) end end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tip or "", 1, 1, 1)
			if self.to then GameTooltip:AddLine("Click to see that floor.", 0.6, 0.8, 1) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		DM.routeMarks[i] = b
	end
	return b
end
function DM.DrawRoute(id, page)
	local n = 0
	local nm = 0
	local pagesAll = DM.Pages(DM.MAPS[id])
	local function mark(u, v, to, up, arriving)
		if not (to and pagesAll[to]) or to == page then return end
		nm = nm + 1
		local b = RouteMark(nm)
		b.u, b.v, b.to = u, v, to
		b.icon:SetTexture(up and RAMP_UP or RAMP_DOWN)
		local fname = pagesAll[to].name or "another floor"
		b.label:SetText(arriving and "" or ((up and "Up" or "Down") .. " to " .. fname))
		b.tip = arriving and ("You come in from the " .. fname .. ".") or ("Take the stairs " .. (up and "up" or "down") .. " to the " .. fname .. ".")
		b:Show()
	end
	local mm = DM.MAPS[id]
	local m = DM.Pages(mm)[page] or mm
	if DM.LayerOn("route") and not DM.PaperOn(id) then -- paper: stops are numbered, but its corridors are an artist's, so no lines
		local sel, all = DM.Route(id)
		local stops = {}
		local dn = DM.RouteDoor(id)
		local door, dp = DM.Door(id, dn)
		if door then stops[1] = { key = DM.StartKey(dn), x = door[2], y = door[3], page = dp } end
		for _, i in ipairs(sel) do stops[#stops + 1] = { key = i, x = all[i][1][2], y = all[i][1][3], page = all[i][2] } end
		local STEP = 6 / (VIEW * zoom) -- one dot every 6 px on screen, at any zoom
		local SZ = math.min(7, 4 + (zoom - 1))
		local near, CELL = {}, 8 / (VIEW * zoom) -- where the bright leg runs: faint dots keep clear of it
		local function dot(u, v, real)
			if u < 0 or u > 1 or v < 0 or v > 1 then return end
			local cu, cv = math.floor(u / CELL), math.floor(v / CELL)
			if real then near[cu * 100000 + cv] = true
			else
				for a = -1, 1 do for b = -1, 1 do if near[(cu + a) * 100000 + cv + b] then return end end end
			end
			n = n + 1
			local d = RouteDot(n)
			d.u, d.v = u, v
			d:SetTexture("Interface\\Buttons\\WHITE8X8")
			d:SetDrawLayer("OVERLAY", -1)
			d:SetSize(real and SZ or 3, real and SZ or 3)
			if real then d:SetVertexColor(0.25, 0.9, 1, 1) else d:SetVertexColor(0.6, 0.85, 0.95, 0.45) end
			d:Show()
		end
		-- round off the walk's grid corners (two Chaikin passes) so the line reads as one smooth way
		local function smooth(pts)
			for _ = 1, 2 do
				if #pts < 3 then break end
				local o = { pts[1] }
				for k = 1, #pts - 1 do
					local a, b = pts[k], pts[k + 1]
					o[#o + 1] = { a[1] * 0.75 + b[1] * 0.25, a[2] * 0.75 + b[2] * 0.25, a[3] * 0.75 + b[3] * 0.25 }
					o[#o + 1] = { a[1] * 0.25 + b[1] * 0.75, a[2] * 0.25 + b[2] * 0.75, a[3] * 0.25 + b[3] * 0.75 }
				end
				o[#o + 1] = pts[#pts]
				pts = o
			end
			return pts
		end
		local useLines = LinesOK()
		local nl = 0
		local PX = 1 / (VIEW * zoom) -- one screen pixel in map units
		-- solid line: a dark edge under a bright core; round joints from dots of the same width
		local function seg(u1, v1, u2, v2, w, r, g, b, a, sub)
			nl = nl + 1
			local l = RouteLine(nl)
			l.u1, l.v1, l.u2, l.v2 = u1, v1, u2, v2
			l:SetThickness(w)
			l:SetVertexColor(r, g, b, a)
			l:SetDrawLayer("OVERLAY", sub)
			l:Show()
		end
		local function joint(u, v, w, r, g, b, a, sub)
			n = n + 1
			local d = RouteDot(n)
			d.u, d.v = u, v
			d:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
			d:SetSize(w, w)
			d:SetVertexColor(r, g, b, a)
			d:SetDrawLayer("OVERLAY", sub)
			d:Show()
		end
		local function run(uv, real)
			if #uv < 2 then return end
			if real then
				for k = 2, #uv do seg(uv[k - 1][1], uv[k - 1][2], uv[k][1], uv[k][2], 7, 0, 0.1, 0.15, 0.7, -3) end
				for k = 1, #uv do joint(uv[k][1], uv[k][2], 7, 0, 0.1, 0.15, 0.7, -3) end
				for k = 2, #uv do seg(uv[k - 1][1], uv[k - 1][2], uv[k][1], uv[k][2], 3.5, 0.3, 0.92, 1, 1, -1) end
				for k = 1, #uv do joint(uv[k][1], uv[k][2], 3.5, 0.3, 0.92, 1, 1, -1) end
			else
				for k = 2, #uv do seg(uv[k - 1][1], uv[k - 1][2], uv[k][1], uv[k][2], 2, 0.6, 0.85, 0.95, 0.4, -4) end
			end
		end
		-- arrows where the leg you're on leaves this floor or comes onto it
		local function floorMarks(pts)
			if not m.floor then return end
			pts = smooth(pts)
			local wasOn, lastU, lastV = nil, nil, nil
			-- where the walk goes off this floor: the floor it heads for (its farthest point before coming back)
			local function offFloor(k)
				local best, bz
				for j = k, #pts do
					if OnPage(m, pts[j][3]) then break end
					local d = math.abs((pts[j][3] or 0) - (m.floor and (pts[j][3] > m.floor[2] and m.floor[2] or m.floor[1]) or 0))
					if not bz or d > bz then best, bz = j, d end
				end
				return best and DM.FloorOf(id, pts[best][3]), best and m.floor and pts[best][3] > m.floor[2]
			end
			local function fromFloor(k)
				for j = k - 1, 1, -1 do
					if OnPage(m, pts[j][3]) then break end
					local f = DM.FloorOf(id, pts[j][3])
					if f and (j == 1 or OnPage(m, pts[j - 1][3]) == false) then return f, m.floor and pts[j][3] > m.floor[2] end
				end
				local f = DM.FloorOf(id, pts[k - 1] and pts[k - 1][3])
				return f, f and m.floor and pts[k - 1][3] > m.floor[2]
			end
			for k = 1, #pts do
				local p = pts[k]
				local on = OnPage(m, p[3])
				do
					if wasOn and not on and lastU then
						local to, above = offFloor(k)
						mark(lastU, lastV, to, above)
					elseif wasOn == false and on then
						local u, v = DM.ToImage(m, p[1], p[2])
						local from, above = fromFloor(k)
						mark(u, v, from, not above, true)
					end
				end
				wasOn = on
				if on then lastU, lastV = DM.ToImage(m, p[1], p[2]) end
			end
		end
		local function lineSolid(pts, real)
			pts = smooth(pts)
			local uv = {}
			for k = 1, #pts do
				local p = pts[k]
				local prev = pts[k - 1]
				local h = prev and math.sqrt((p[1] - prev[1]) ^ 2 + (p[2] - prev[2]) ^ 2) or 0
				local steep = prev and math.abs((p[3] or 0) - (prev[3] or 0)) > 0.6 * h + 0.3
				local on = OnPage(m, p[3])
				if steep or not on then run(uv, real); uv = {}
				else
					local u, v = DM.ToImage(m, p[1], p[2])
					local last = uv[#uv]
					-- skip points closer than 3 px on screen: fewer pieces, same shape
					if not last or k == #pts or math.abs(u - last[1]) + math.abs(v - last[2]) > 3 * PX then uv[#uv + 1] = { u, v } end
				end
			end
			run(uv, real)
		end
		local function line(pts, real)
			if useLines then return lineSolid(pts, real) end
			local carry = 0
			pts = smooth(pts)
			for k = 2, #pts do
				local p1, p2 = pts[k - 1], pts[k]
				local h = math.sqrt((p2[1] - p1[1]) ^ 2 + (p2[2] - p1[2]) ^ 2)
				local steep = math.abs((p2[3] or 0) - (p1[3] or 0)) > 0.6 * h + 0.3 -- a stairwell: its floor arrow shows the way, dots would pile up in circles
				if not steep and OnPage(m, p1[3]) and OnPage(m, p2[3]) then
					local u1, v1 = DM.ToImage(m, p1[1], p1[2])
					local u2, v2 = DM.ToImage(m, p2[1], p2[2])
					local len = math.sqrt((u2 - u1) ^ 2 + (v2 - v1) ^ 2)
					local t = carry
					while t < len do
						local f = t / len
						dot(u1 + (u2 - u1) * f, v1 + (v2 - v1) * f, real)
						t = t + (real and STEP or STEP * 2)
					end
					carry = t - len
				else carry = 0 end
			end
		end
		-- only real walking paths (a straight line between stops cuts through walls and helps nobody).
		-- The leg you're on is bright, drawn first; the others are faint so overlapping ways don't tangle.
		local cur = DM.NextStop(id) + 1 -- stops[1] is the way in
		local order = { cur }
		for k = 2, #stops do if k ~= cur then order[#order + 1] = k end end
		for _, k in ipairs(order) do
			local a, b = stops[k - 1], stops[k]
			local pts = a and b and DM.Leg(id, a.key, b.key)
			if pts then
				line(pts, k == cur)
				if k == cur then
					floorMarks(pts)
					-- the ledge to jump from
					local top, h = DM.LegDrop(pts)
					if top and OnPage(m, top[3]) then
						local u, v = DM.ToImage(m, top[1], top[2])
						nm = nm + 1
						local b = RouteMark(nm)
						b.u, b.v, b.to = u, v, nil
						b.icon:SetTexture(RAMP_DOWN)
						b.label:SetText("Jump")
						b.tip = DM.DropText(h)
						b:Show()
					end
				end
			end
		end
		DM._nl = nl
	else
		DM._nl = 0
	end
	for i = nm + 1, #DM.routeMarks do DM.routeMarks[i]:Hide() end
	for i = n + 1, #DM.routeDots do DM.routeDots[i]:Hide() end
	for i = (DM._nl or 0) + 1, #DM.routeLines do DM.routeLines[i]:Hide() end
end

function DM.ShowKey(m)
	-- 1.41.1: no colour key any more (a player: explaining the drawing is odd; the map should read by itself)
	if frame.key then frame.key:Hide() end
	do return end
	local key = frame.key
	local rows = m.key or {}
	for i, r in ipairs(rows) do
		local row = key.rows[i]
		if not row then
			row = CreateFrame("Frame", nil, key)
			row:SetSize(150, 14)
			row:SetPoint("TOPLEFT", key, "TOPLEFT", 8, -6 - (i - 1) * 14)
			row.sw = row:CreateTexture(nil, "ARTWORK")
			row.sw:SetSize(12, 10)
			row.sw:SetPoint("LEFT")
			row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			row.text:SetPoint("LEFT", row.sw, "RIGHT", 5, 0)
			key.rows[i] = row
		end
		row.sw:SetShown(not r.text)
		if r.text then
			row.text:SetText(r.text)
		elseif r.icon then
			row.sw:SetTexture(r.icon); row.sw:SetSize(12, 12)
			row.text:SetText(r[1])
		elseif r.hatch then
			row.sw:SetColorTexture(0.45, 0.32, 0.2, 1)
			row.text:SetText(r[1])
		else
			row.sw:SetSize(12, 10)
			row.sw:SetColorTexture(r[1] / 255, r[2] / 255, r[3] / 255, 1)
			row.text:SetText(r[4])
		end
		row:Show()
	end
	for i = #rows + 1, #key.rows do key.rows[i]:Hide() end
	key:SetSize(170, 12 + #rows * 14)
	key:SetShown(#rows > 0)
end

function DM.Toggle(id)
	id = id or DM.InstanceID()
	if frame and frame:IsShown() and (not id or id == shownID) then frame:Hide() return end
	if not DM.MAPS[id or 0] then
		-- outside a dungeon: the last map you looked at, with the list open to pick another
		id = DM.MAPS[S().dungeonMapLast or 0] and S().dungeonMapLast or 230
		DM.Show(id)
		DM.ShowPicker()
		return
	end
	DM.Show(id)
end

local function MakePicker()
	local f = CreateFrame("Frame", "MapPalDungeonPicker", frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0, 0, 0, 0.95)
	end
	local COLW, ROWH, y = 210, 18, -10
	f.rows = {}
	for _, g in ipairs(DM.Groups()) do
		if #g[2] > 0 then
			local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			h:SetPoint("TOPLEFT", 12, y); h:SetText(g[1])
			y = y - 20
			local half = math.ceil(#g[2] / 2)
			for i, id in ipairs(g[2]) do
				local col, row = (i > half) and 1 or 0, (i > half) and (i - half - 1) or (i - 1)
				local b = CreateFrame("Button", nil, f)
				b:SetSize(COLW - 8, ROWH)
				b:SetPoint("TOPLEFT", 12 + col * COLW, y - row * ROWH)
				b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
				b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				b.text:SetPoint("LEFT", 4, 0); b.text:SetJustifyH("LEFT")
				b.lvl = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
				b.lvl:SetPoint("RIGHT", -4, 0)
				b.text:SetText(DM.MAPS[id].name); b.lvl:SetText(DM.LEVELS[id] or "")
				b.id = id
				b:SetScript("OnClick", function(self) f:Hide(); U.Guard("showing a dungeon map", DM.Show, self.id) end)
				f.rows[#f.rows + 1] = b
			end
			y = y - half * ROWH - 8
		end
	end
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetSize(24, 24); close:SetPoint("TOPRIGHT", 0, 0)
	close:SetScript("OnClick", function() f:Hide() end)
	f:SetSize(COLW * 2 + 20, -y + 6)
	f:Hide()
	return f
end
function DM.ShowPicker()
	if not frame then return end
	picker = picker or MakePicker()
	for _, b in ipairs(picker.rows) do
		if b.id == shownID then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(1, 1, 1) end
	end
	picker:ClearAllPoints(); picker:SetPoint("TOPLEFT", DM.navBar or frame.crumbs, "BOTTOMLEFT", 0, -2)
	if DM.siblings then DM.siblings:Hide() end
	if frame.layers then frame.layers:Hide() end
	picker:Show()
end
local function GroupOf(id)
	for _, g in ipairs(DM.Groups()) do
		for _, x in ipairs(g[2]) do if x == id then return g end end
	end
end
local function NavCrumbs(id, top)
	local nav = DM.navBar
	if nav.home then
		if nav.home.text and nav.home.text.SetText then nav.home.text:SetText(top) elseif nav.home.SetText then nav.home:SetText(top) end
	end
	NavBar_Reset(nav)
	NavBar_AddButton(nav, {
		name = DM.MAPS[id] and DM.MAPS[id].name or "",
		OnClick = function() end,
		listFunc = function()
			local list = {}
			local g = GroupOf(shownID)
			for i, x in ipairs(g and g[2] or {}) do
				list[i] = { text = DM.MAPS[x].name, id = x, func = function(_, pick) U.Guard("showing a dungeon map", DM.Show, pick or x) end }
			end
			return list
		end,
	})
end
function DM.Crumbs(id)
	local bar = frame and frame.crumbs
	if not bar then return end
	local g = GroupOf(id)
	local top = g and g[1] or "Maps"
	if top == "Forever's own dungeons" then top = "Forever" end
	if DM.navBar then
		if pcall(NavCrumbs, id, top) then return end
		-- the game's bar didn't take it: fall back to ours for good
		DM.navBar:Hide(); DM.navBar = nil; bar:Show()
	end
	bar.top.text:SetText(top)
	bar.map.text:SetText(DM.MAPS[id] and DM.MAPS[id].name or "")
	for _, b in ipairs({ bar.top, bar.map }) do
		local w = b.text:GetStringWidth(); w = type(w) == "number" and w or 60
		b:SetWidth(w + (b.arrow and 26 or 12))
	end
end
-- the maps beside this one (same group), as a short list under the map's name
function DM.ToggleSiblings(anchor)
	local f = DM.siblings
	if f and f:IsShown() then f:Hide() return end
	if not f then
		f = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:EnableMouse(true)
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			f:SetBackdropColor(0, 0, 0, 0.95)
		end
		f.rows = {}
		DM.siblings = f
	end
	local g = GroupOf(shownID)
	local ids = g and g[2] or {}
	for i, id in ipairs(ids) do
		local b = f.rows[i]
		if not b then
			b = CreateFrame("Button", nil, f)
			b:SetSize(200, 18)
			b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 18)
			b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			b.text:SetPoint("LEFT", 4, 0); b.text:SetJustifyH("LEFT")
			b.lvl = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			b.lvl:SetPoint("RIGHT", -4, 0)
			b:SetScript("OnClick", function(self) f:Hide(); U.Guard("showing a dungeon map", DM.Show, self.id) end)
			f.rows[i] = b
		end
		b.id = id
		b.text:SetText(DM.MAPS[id].name); b.lvl:SetText(DM.LEVELS[id] or "")
		if id == shownID then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(1, 1, 1) end
		b:Show()
	end
	for i = #ids + 1, #f.rows do f.rows[i]:Hide() end
	f:SetSize(216, 16 + #ids * 18)
	f:ClearAllPoints(); f:SetPoint("TOPLEFT", anchor or frame.crumbs, "BOTTOMLEFT", 0, -2)
	if picker then picker:Hide() end
	if frame.layers then frame.layers:Hide() end
	f:Show()
end
function DM.TogglePicker()
	if picker and picker:IsShown() then picker:Hide() return end
	DM.ShowPicker()
end

function DM.UpdateArrow()
	if not (frame and frame:IsShown()) then return end
	local mm = DM.MAPS[shownID]
	local m = DM.Image(shownID, shownPage)
	local here = DM.InstanceID() == shownID
	local wx, wy
	if here then wx, wy = DM.PlayerWorld() end
	if here and not wx then wx, wy = DM.MapPlayerWorld() end
	frame.engineOn = false
	if wx then
		if engine then engine:Hide() end
		arrowU, arrowV = DM.ToImage(m, wx, wy)
		arrow:ClearAllPoints()
		arrow:SetPoint("CENTER", canvas, "TOPLEFT", arrowU * VIEW * zoom, -arrowV * VIEW * zoom)
		local ok, f = pcall(GetPlayerFacing)
		if ok and type(f) == "number" and arrow.SetRotation then pcall(arrow.SetRotation, arrow, f) end
		arrow:Show()
		frame.note:SetText("")
	else
		arrow:Hide()
		-- the game draws its own arrow for us, if it will
		frame.engineOn = here and DM.PlaceEngineDot(m, VIEW * zoom) or false
		if not here and engine then engine:Hide() end
		frame.note:SetText(frame.engineOn and "" or here and "The game doesn't tell addons where you are in here." or "You're not in " .. mm.name .. ".")
	end
end

-- entering a dungeon: note what the game shares, open its map if we have one
---------------------------------------------------------------------------
-- Reminders: a quest boss you just killed still has something your quests need ("Loot it"),
-- and a quest object under your mouse gets a line + a nudge ("Click it"). Setting dungeonQuestTips.
-- Names of enemies can be hidden from addons inside dungeons (secret values): every read is guarded.
---------------------------------------------------------------------------
local said = {}
local function Readable(v)
	if v == nil then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	local ok, plain = pcall(function() return v .. "" end)
	return ok and plain or nil
end
local function Nudge(key, text)
	local t = GetTime and GetTime() or 0
	if said[key] and t - said[key] < 90 then return false end
	said[key] = t
	if ns.Pins and ns.Pins.Splash then pcall(ns.Pins.Splash, text, QUEST) end
	U.Print(text)
	return true
end
-- the target died: a boss on your route? then the next leg starts from it
function DM.CheckRouteKill()
	local okd, dead = pcall(UnitIsDead, "target")
	if not (okd and dead) then return end
	local okn, raw = pcall(UnitName, "target")
	local name = okn and Readable(raw)
	if name then return DM.BossDown(name) end
end
-- the target died: anything to loot from it for your quests?
function DM.CheckDeadTarget()
	if S().dungeonQuestTips == false then return end
	local id = DM.InstanceID()
	if not (id and DM.QUESTS and DM.QUESTS[id]) then return end
	local okd, dead = pcall(UnitIsDead, "target")
	if not (okd and dead) then return end
	local okn, raw = pcall(UnitName, "target")
	local name = okn and Readable(raw)
	if not name then return end
	local need = DM.NeedsFrom(id, name)
	if #need == 0 then return end
	local parts, seen = {}, {}
	for _, n in ipairs(need) do
		local what = n.o.item and (n.o.t or ItemName(n.o.item)) or n.o.who
		if not seen[what] then seen[what] = true; parts[#parts + 1] = what .. " (" .. n.quest .. ")" end
	end
	return Nudge("loot:" .. name, ("Loot %s: %s"):format(name, table.concat(parts, ", ")))
end
-- a quest object under the mouse (tooltip line 1 is its name)
function DM.CheckTooltip(tip)
	if S().dungeonQuestTips == false then return end
	local id = DM.InstanceID()
	if not (id and DM.QUESTS and DM.QUESTS[id] and tip) then return end
	local line = rawget(_G, (tip.GetName and tip:GetName() or "GameTooltip") .. "TextLeft1")
	local name = line and line.GetText and Readable(line:GetText())
	if not name then return end
	local any = false
	for _, n in ipairs(DM.NeedsFrom(id, name)) do
		if n.o.k == "use" then
			local what = n.o.item and (n.o.t or ItemName(n.o.item))
			tip:AddLine((what and ("Quest: click to take %s (%s)"):format(what, n.quest)) or ("Quest: click it (%s)"):format(n.quest), 1, 0.82, 0)
			any = true
		end
	end
	if any then
		tip:Show()
		Nudge("use:" .. name, ("Click the %s for your quest."):format(name))
	end
	return any
end
function DM.InitQuestTips()
	if DM.questTipsReady then return end
	DM.questTipsReady = true
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_TARGET_CHANGED")
	pcall(f.RegisterUnitEvent or f.RegisterEvent, f, "UNIT_HEALTH", "target")
	pcall(f.RegisterEvent, f, "ENCOUNTER_END")
	f:SetScript("OnEvent", function(_, ev, a1, a2, _, _, a5)
		if ev == "ENCOUNTER_END" then
			if a5 == 1 and type(a2) == "string" then U.Guard("moving along the route", DM.BossDown, Readable(a2), "encounter") end
			return
		end
		U.Guard("checking a quest target", DM.CheckDeadTarget)
		U.Guard("moving along the route", DM.CheckRouteKill)
	end)
	if GameTooltip and GameTooltip.HookScript then
		GameTooltip:HookScript("OnShow", function(tip)
			if tip.GetUnit then local ok, u = pcall(tip.GetUnit, tip); if ok and u then return end end -- units: the game's own quest lines cover them
			U.Guard("reading a quest object", DM.CheckTooltip, tip)
		end)
	end
end
-- your quests here, for the chat line on entering
function DM.QuestSummary(id)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not list then return nil end
	local names = {}
	for _, e in ipairs(list) do
		local st = DM.QuestState(e.q)
		if st and not st.complete then names[#names + 1] = e.n end
	end
	if #names == 0 then return nil end
	local where = DM.MAPS[id] and DM.MAPS[id].bosses and "Hover the bosses in the dungeon map's boss list." or "They're marked on the dungeon map."
	return ("%d of your quests have targets here: %s. %s"):format(#names, table.concat(names, ", "), where)
end

function DM.OnEnterWorld()
	if not ns.db then return end
	DM.InitShare()
	DM.InitQuestTips()
	local id = DM.InstanceID()
	local inInstance = IsInInstance and IsInInstance()
	if inInstance and id then
		if C_Timer then C_Timer.After(3, function() U.Guard("checking the dungeon", Probe, id) end) else Probe(id) end
		if DM.MAPS[id] and S().dungeonMapAuto ~= false then DM.Show(id) end
		if DM.MAPS[id] then
			local say = DM.EnterSummary(id)
			if say then U.Print(say) end
			local qs = DM.QuestSummary(id)
			if qs then U.Print(qs) end
		end
	elseif frame and frame:IsShown() and shownID and DM.MAPS[shownID] and S().dungeonMapAuto ~= false then
		frame:Hide() -- left the dungeon
	end
end

-- 1.54.0: inside a dungeon or raid with a map, the world map key (M) opens ours instead.
-- An override binding owned by our own button, so nothing of Blizzard's changes; outside
-- dungeons M is the game's world map again. Bindings can't change in combat: wait for it to end.
do
	local keyBtn = CreateFrame("Button", "MapPalDungeonMapKey", UIParent)
	keyBtn:SetScript("OnClick", function() U.Guard("the dungeon map", DM.Toggle) end)
	local applied, waiting = {}, false
	function DM.ApplyMapKey()
		if not ns.db then return end
		if InCombatLockdown and InCombatLockdown() then waiting = true return end
		waiting = false
		local want = {}
		local id = DM.InstanceID and DM.InstanceID()
		if S().dungeonMapKey ~= false and IsInInstance and IsInInstance() and id and DM.MAPS[id] and GetBindingKey then
			for _, k in ipairs({ GetBindingKey("TOGGLEWORLDMAP") }) do
				if type(k) == "string" then want[#want + 1] = k end
			end
		end
		local same = #want == #applied
		for i = 1, #want do if want[i] ~= applied[i] then same = false end end
		if same then return end
		if ClearOverrideBindings then ClearOverrideBindings(keyBtn) end
		for _, k in ipairs(want) do SetOverrideBinding(keyBtn, false, k, "CLICK MapPalDungeonMapKey:LeftButton") end
		applied = want
	end
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_ENTERING_WORLD")
	f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
	f:RegisterEvent("UPDATE_BINDINGS")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:SetScript("OnEvent", function(_, e)
		if e == "PLAYER_REGEN_ENABLED" and not waiting then return end
		U.Guard("the map key", DM.ApplyMapKey)
	end)
end
