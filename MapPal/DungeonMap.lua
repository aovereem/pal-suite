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
	[43] = { "Kresh", "Lord Cobrahn", "Lord Pythas", "Skum", "Lord Serpentis", "Verdan the Everliving", "Disciple of Naralex" },
	[36] = { "Rhahk'Zor", "Sneed's Shredder", "Gilnid", "Mr. Smite", "Captain Greenskin", "Edwin VanCleef", "Cookie" },
	[33] = { "Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal" },
	[48] = { "Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Twilight Lord Kelris", "Old Serra'kis", "Aku'mai" },
	[34] = { "Targorr the Dread", "Kam Deepfury", "Hamhock", "Bazil Thredd", "Dextren Ward" },
	[90] = { "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg" },
	[47] = { "Roogug", "Aggem Thorncurse", "Death Speaker Jargba", "Overlord Ramtusk", "Agathelos the Raging", "Charlga Razorflank" },
	[129] = { "Mordresh Fire Eye", "Glutton", "Amnennar the Coldbringer" },
	[70] = { "Baelog, Eric and Olaf", "Revelosh", "Obsidian Sentinel", "Ancient Stone Keeper", "Galgann Firehammer", "Grimlok", "Archaedas" },
	[209] = { "Theka the Martyr", "Antu'sul", "Witch Doctor Zum'rah", "Sergeant Bly", "Nekrum and Sezz'ziz", "Chief Ukorz Sandscalp", "Hydromancer Velratha", "Gahz'rilla" },
	[109] = { "Spawn of Hakkar", "Jammal'an the Prophet", "Ogom the Wretched", "Morphaz", "Hazzas", "Shade of Eranikus" },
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
			bosses = { "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Quartermaster Zigris", "Halycon", "Overlord Wyrmthalak" } },
		{ name = "Upper Spire", door = 1, pages = { 1 }, tip = "Upper Blackrock Spire, 10 players. One of you needs the Seal of Ascension for the door.",
			bosses = { "Pyroguard Emberseer", "Goraluk Anvilcrack", "The Beast", "General Drakkisath" } },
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
			{ "Earthborer", -45.0, -27.8 },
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
		},
	},
	[48] = {
		name = "Blackfathom Deeps", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackfathomDeeps", px = 1024,
		top = -23.218, left = 429.132, ypp = 0.896484,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { 46, 92, 128, "Deep water: swim" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Stairs", -500.0, -13.9, "stairs", up = "east", climb = 5 },
			{ "Entrance", -150.2, 106.6, "door" },
			{ "Ghamoo-ra", -442.4, 211.8, loot = "6908:60,6907:40" },
			{ "Lady Sarevess", -299.9, 413.8, loot = "5952:80:q,888:40,11121:40,3078:20" },
			{ "Gelihast", -412.7, 40.9, loot = "6905:50,6906:50" },
			{ "Lorgus Jett", -455.8, -40.3 },
			{ "Twilight Lord Kelris", -818.8, -155.6, loot = "5881:100:q,1155:60,6903:40" },
			{ "Old Serra'kis", -746.7, -169.4, loot = "6901:40,6902:30,6904:30" },
			{ "Aku'mai", -848.4, -453.9, loot = "6910:40,6911:40,6909:20" },
		},
	},
	[36] = {
		name = "The Deadmines", tex = "Interface\\AddOns\\MapPal\\Maps\\Deadmines", px = 1024,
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
		},
	},
	[47] = {
		name = "Razorfen Kraul", tex = "Interface\\AddOns\\MapPal\\Maps\\RazorfenKraul", px = 1024,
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
			{ "Willix the Importer", 2194.4, 1791.7 },
		},
	},
	[129] = {
		name = "Razorfen Downs", tex = "Interface\\AddOns\\MapPal\\Maps\\RazorfenDowns", px = 1024,
		top = 2714.792, left = 1125.11, ypp = 0.487061,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
			{ "Entrance", 2593.7, 1111.2, "door" },
			{ "Mordresh Fire Eye", 2466.6, 671.4, loot = "10769:33.3,10770:33.3,10771:33.3" },
			{ "Glutton", 2468.7, 1006.8, loot = "10772:50,10774:50" },
			{ "Ragglesnout", 2364.8, 904.5, loot = "10767:40,10768:40,10758:20", rare = true },
			{ "Amnennar the Coldbringer", 2403.4, 960.9, loot = "10420:100:q,10761:20,10762:20,10763:20,10764:20,10765:20" },
			{ "Lady Falther'ess", 2583.2, 695.9, loot = "23177:50,23178:50", rare = true }, -- Scourge Invasion only
		},
	},
	[70] = {
		name = "Uldaman", tex = "Interface\\AddOns\\MapPal\\Maps\\Uldaman", px = 1024,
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
		},
	},
	[349] = {
		name = "Maraudon", tex = "Interface\\AddOns\\MapPal\\Maps\\Maraudon", px = 1024,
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
				},
			},
		},
	},
	[109] = {
		name = "Sunken Temple", start = 3,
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
				},
			},
		},
	},
	[90] = {
		name = "Gnomeregan", start = 1,
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\Gnomeregan_Upper", px = 1024,
				top = -164.722, left = 760.99, ypp = 0.88623, floor = { -187, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
					{ "Stairs down to the middle floor", -527.3, 219.9, "ramp", to = 2 },
					{ "Entrance", -329.1, -3.2, "door" },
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
					{ "Spirestone Butcher", -37.0, -387.1, loot = "21982:40:q,12608:50,13286:50", rare = true },
					{ "Ghok Bashguud", -50.3, -298.1, loot = "22138:80:q,13198:33.3,13203:33.3,13204:33.3", rare = true },
					{ "Crystal Fang", -138.3, -469.0, loot = "13184:33.3,13185:33.3,13218:33.3", rare = true },
					{ "Spirestone Battle Lord", -52.4, -306.9, loot = "21982:40:q,13285:60,13284:40", rare = true },
					{ "Spirestone Lord Magus", -58.9, -320.8, loot = "21982:40:q,13261:33.3,13282:33.3,13283:33.3", rare = true },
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
		top = -12526.667, left = 3540.0, ypp = 1.549479,
		spots = {
		},
	},
	[2974] = {
		name = "Blackmaw Hold", tex = "Interface\\AddOns\\MapPal\\Maps\\BlackmawHold", px = 1024,
		top = 4415.0, left = 4281.667, ypp = 1.852214,
		spots = {
		},
	},
	[2994] = {
		name = "Alcaz Prison", start = 2,
		pages = {
			{
				name = "Upper floor", tex = "Interface\\AddOns\\MapPal\\Maps\\AlcazPrison_Upper", px = 1024,
				top = -8710.304, left = 3014.928, ypp = 0.220703, floor = { 15.8, 9999 },
				key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { icon = 293773, "Way to another floor: click" }, { text = "Dashed edge: a path runs underneath" } },
				spots = {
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
		top = -2293.333, left = -533.333, ypp = 3.645833,
		spots = {
		},
	},
	[2999] = {
		name = "Ruins of Lordaeron", tex = "Interface\\AddOns\\MapPal\\Maps\\RuinsOfLordaeron", px = 1024,
		top = 1993.333, left = 620.0, ypp = 0.716146,
		spots = {
		},
	},
	[3001] = {
		name = "Shaper's Terrace", tex = "Interface\\AddOns\\MapPal\\Maps\\ShapersTerrace", px = 1024,
		top = -4640.0, left = 0.0, ypp = 2.083333,
		spots = {
		},
	},
	[3039] = {
		name = "Krol'dok Stronghold", tex = "Interface\\AddOns\\MapPal\\Maps\\KroldokStronghold", px = 1024,
		top = -6133.333, left = -3200.0, ypp = 2.083333,
		spots = {
		},
	},
	[3065] = {
		name = "Hall of Thanes", tex = "Interface\\AddOns\\MapPal\\Maps\\HallOfThanes", px = 1024,
		top = 398.188, left = 239.704, ypp = 0.501953,
		key = { { 226, 196, 140, "Lighter: higher up" }, { 120, 84, 48, "Darker: lower down" }, { text = "Dashed edge: a path runs underneath" } },
		spots = {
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
	[2959] = {
		name = "City of Dalaran", tex = "Interface\\AddOns\\MapPal\\Maps\\CityOfDalaran", px = 1024,
		top = 606.667, left = 713.333, ypp = 0.768229,
		spots = {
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
function DM.Kind(spot)
	local k = spot[4]
	if k == "door" then return "door" elseif k == "ramp" then return "link" elseif k == "stairs" then return "stairs" end
	return "boss"
end
-- which groups of markers are shown (all on unless switched off in the Layers menu)
DM.LAYERS = { { "boss", "Bosses" }, { "rare", "Rare spawns" }, { "chest", "Chests" }, { "quest", "Your quest targets" }, { "gate", "Doors and gates" }, { "door", "Entrances" }, { "link", "Ways to other floors" }, { "stairs", "Stairs on the same floor" }, { "route", "Boss route" } }
DM.LAYER_OFF = { stairs = true, chest = true } -- off until switched on: busy, and they don't change floor
function DM.LayerOn(key)
	local l = S().dungeonLayers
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
	for _, p in ipairs(order) do
		for _, s in ipairs(pages[p].spots or {}) do
			if DM.Kind(s) == "boss" then out[#out + 1] = { s, p } end
		end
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
	if DM.Redraw then DM.Redraw(id) end
	if DM.UpdateLegBar then DM.UpdateLegBar() end
end
-- a boss died: if it's on your route, the next leg starts from it
function DM.BossDown(name)
	local id = DM.InstanceID()
	if not (id and DM.MAPS[id] and name) then return end
	local sel, all = DM.Route(id)
	for k, i in ipairs(sel) do
		if NameIs(all[i][1][1], name) and k >= DM.NextStop(id) then
			if k < #sel then DM.SetNextStop(id, k + 1) end
			return k
		end
	end
end

-- a dungeon's pages: its wings, or just itself
function DM.Pages(m) return m.pages or { m } end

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
local function Pct(p) return p >= 10 and ("%d%%"):format(math.floor(p + 0.5)) or ("%.1f%%"):format(p) end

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
	for _, pg in ipairs(DM.Pages(m)) do for _, sp in ipairs(pg.spots) do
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
	return m.name .. ": worth it for you: " .. table.concat(parts, "; ") .. ". Hover the bosses on the dungeon map."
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
local picker -- the map list (Maps button / click the title)

-- redraw what's open (optionally only if it's this dungeon); used by the layer and route setters above
function DM.Redraw(id)
	if frame and frame:IsShown() and shownID and (not id or shownID == id) then DM.Show(shownID, shownPage) end
end
local VIEW, zoom, panX, panY = 512, 1, 0, 0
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
DM.RAIDS = { 309, 409, 249, 509, 469, 531, 533 } -- roughly the order people go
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

local function Make()
	if frame then return end
	frame = CreateFrame("Frame", "MapPalDungeonMap", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(532, 556)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetMovable(true); frame:EnableMouse(true); frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetLeft(), self:GetTop()
		if x and y then S().dungeonMapPos = { x, y } end
	end)
	if frame.SetBackdrop then
		frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOP", 0, -12)
	frame.title = title
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	close:SetScript("OnClick", function() frame:Hide() end)
	if UISpecialFrames then table.insert(UISpecialFrames, "MapPalDungeonMap") end -- Esc closes it
	-- arrows beside the title: other wings, or (outside) the other maps
	local function Nav(dir, x)
		local b = CreateFrame("Button", nil, frame)
		b:SetSize(24, 24)
		b:SetPoint("TOP", title, "TOP", 0, 5)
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
	frame.prev, frame.next = Nav(-1, -6), Nav(1, 6)
	-- top-left: Layers (which markers show) and Route (which bosses, in what order, shared with the group)
	local function Small(text, x, onClick)
		local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
		b:SetSize(58, 20)
		b:SetPoint("TOPLEFT", x, -8)
		b:SetText(text)
		if b:GetFontString() then b:GetFontString():SetFontObject("GameFontNormalSmall") end
		b:SetScript("OnClick", onClick)
		return b
	end
	local layers = CreateFrame("Frame", nil, frame, BackdropTemplateMixin and "BackdropTemplate" or nil)
	layers:SetFrameStrata("DIALOG")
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
	frame.layersBtn = Small("Layers", 12, function(self)
		if layers:IsShown() then layers:Hide() return end
		for i, l in ipairs(DM.LAYERS) do layers.boxes[i]:SetChecked(DM.LayerOn(l[1])) end
		layers:ClearAllPoints(); layers:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
		layers:Show()
	end)
	frame.routeBtn = Small("Route", 72, function() U.Guard("opening the boss route", DM.ToggleRoutePanel) end)
	frame.mapsBtn = Small("Maps", 132, function() U.Guard("opening the map list", DM.TogglePicker) end)
	-- the title is a button too: click it to pick another map
	local tb = CreateFrame("Button", nil, frame)
	tb:SetPoint("TOPLEFT", title, "TOPLEFT", -4, 4); tb:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 4, -4)
	tb:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	tb:SetScript("OnClick", function() U.Guard("opening the map list", DM.TogglePicker) end)
	tb:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Click: pick another dungeon or raid", 1, 1, 1); GameTooltip:Show() end)
	tb:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame:RegisterEvent("ZONE_CHANGED_INDOORS")
	frame:RegisterEvent("ZONE_CHANGED")
	frame:SetScript("OnEvent", function(self)
		if not self:IsShown() or shownID ~= DM.InstanceID() then return end
		local p = DM.PickPage(shownID)
		if p ~= shownPage then U.Guard("turning the dungeon map page", DM.Show, shownID, p) end
	end)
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
			local s = math.max(0.6, math.min(1.6, (S().dungeonMapScale or 1) + d * 0.1))
			S().dungeonMapScale = s
			frame:SetScale(s)
			return
		end
		local cx, cy = VIEW / 2, VIEW / 2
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
	leg:SetSize(280, 24)
	leg:SetFrameLevel(view:GetFrameLevel() + 20)
	if leg.SetBackdrop then
		leg:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		leg:SetBackdropColor(0, 0, 0, 0.8)
	end
	leg.text = leg:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	leg.text:SetPoint("CENTER"); leg.text:SetWidth(220); leg.text:SetWordWrap(false)
	local function LegBtn(dir)
		local b = CreateFrame("Button", nil, leg)
		b:SetSize(20, 20)
		b:SetPoint(dir < 0 and "LEFT" or "RIGHT", dir < 0 and 3 or -3, 0)
		local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
		b:SetNormalTexture(base .. "Up"); b:SetPushedTexture(base .. "Down"); b:SetDisabledTexture(base .. "Disabled")
		b:SetScript("OnClick", function() U.Guard("moving along the route", DM.SetNextStop, shownID, DM.NextStop(shownID) + dir) end)
		b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(dir < 0 and "Back one stop" or "Skip to the next stop", 1, 1, 1); GameTooltip:AddLine("It also moves on by itself when a boss on your route dies.", 0.7, 0.7, 0.7, true); GameTooltip:Show() end)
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
	note:SetPoint("TOPLEFT", view, "TOPLEFT", 6, -6)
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
		local drop = DropPalAPI and DropPalAPI.ShowEnemy and "Click: abilities and loot. " or ""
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
		if DropPalAPI and DropPalAPI.ShowEnemy then pcall(DropPalAPI.ShowEnemy, self.spot[1]) end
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
	b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
	b.badge:SetSize(14, 14)
	b.badge:SetPoint("BOTTOMLEFT", b, "TOPRIGHT", -6, -6)
	b:EnableMouse(true)
	b:SetScript("OnEnter", function(self)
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
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnMouseUp", function(self)
		U.Guard("clicking the dungeon map", DM.ClickSpot, self)
	end)
	spotPool[i] = b
	return b
end

-- the route panel beside the map: tick the bosses you're doing; the leader can share the pick
local routePanel
local function GroupChannel()
	if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
	if IsInRaid and IsInRaid() then return "RAID" end
	if IsInGroup and IsInGroup() then return "PARTY" end
end
function DM.ShareRoute(id)
	local ch = GroupChannel()
	if not ch then U.Print("Join a group first: the route goes to your party.") return false end
	local sel = DM.Route(id)
	local door = DM.RouteDoor(id)
	local msg = ("R1:%d:%d:%s"):format(id, #DM.Bosses(id), table.concat(sel, ",")) .. (door > 1 and (":d" .. door) or "")
	if C_ChatInfo and C_ChatInfo.SendAddonMessage then pcall(C_ChatInfo.SendAddonMessage, ROUTE_PREFIX, msg, ch) end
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
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, ROUTE_PREFIX) end
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
	f:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
		if prefix ~= ROUTE_PREFIX or not (channel == "PARTY" or channel == "RAID" or channel == "INSTANCE_CHAT") then return end
		local who = sender and sender:match("^([^%-]+)") or sender
		local me = UnitName and UnitName("player")
		if who == me then return end
		U.Guard("reading a shared boss route", DM.ReceiveRoute, text, who or "Someone")
	end)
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
			f.rows[r] = row
		end
		row.idx = bi
		row:SetChecked(on[bi] and true or false)
		row.up:SetShown(on[bi] and order[bi] > 1 or false)
		row.down:SetShown(on[bi] and order[bi] < #sel or false)
		local page = multi and DM.Pages(DM.MAPS[id])[b[2]].name or nil
		local label = (on[bi] and (order[bi] .. ". ") or "") .. b[1][1]
		if page then label = label .. " |cff999999(" .. page .. ")|r" end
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
	f.status:SetText(from and ("Shared by " .. from) or (pk and prs and prs[pk]) and ("Suggested: " .. prs[pk].name .. ", rares left out") or (S().dungeonRoute and S().dungeonRoute[id]) and "Your pick" or
		(ORDER[id] and "Suggested: a checked order for a full run, rares left out" or (DM.PATHS and DM.PATHS[id]) and "Suggested: nearest boss next, rares left out" or "Suggested: every boss except rares, in map order"))
	f.share:SetEnabled(GroupChannel() and #sel > 0 and true or false)
end
function DM.ToggleRoutePanel()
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
	if routePanel:IsShown() then routePanel:Hide() return end
	routePanel:Show()
	if not DM.LayerOn("route") then DM.SetLayer("route", true) end
	DM.RefreshRoutePanel()
end

-- the arrows turn the shown map's floors and wings; the Maps button picks another map
local function Browse()
	local id = shownID or DM.InstanceID()
	local all = {}
	if id and DM.MAPS[id] then for p = 1, #DM.Pages(DM.MAPS[id]) do all[p] = { id, p } end end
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
function DM.Show(id, page)
	local mm = DM.MAPS[id]
	if not mm or not ns.db then return false end
	Make()
	local pages = DM.Pages(mm)
	page = (page and pages[page]) and page or DM.PickPage(id)
	local m = pages[page]
	shownID, shownPage = id, page
	S().dungeonMapLast = id
	if picker then picker:Hide() end
	S().dungeonMapPage = S().dungeonMapPage or {}
	S().dungeonMapPage[id] = page
	frame:SetScale(S().dungeonMapScale or 1)
	local p = S().dungeonMapPos
	if p then frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2]) end
	frame.title:SetText(#pages > 1 and (mm.name .. ": " .. m.name) or mm.name)
	local all, at = Browse(), 0
	for i, e in ipairs(all) do if e[1] == id and e[2] == page then at = i end end
	local function Tip(e) local x = DM.MAPS[e[1]]; local pg = DM.Pages(x)[e[2]]; return #DM.Pages(x) > 1 and (x.name .. ": " .. pg.name) or x.name end
	for _, b in ipairs({ frame.prev, frame.next }) do
		local e = #all > 1 and all[(at - 1 + (b == frame.prev and -1 or 1)) % #all + 1]
		b:SetShown(#all > 1)
		b:SetEnabled(e and true or false)
		b.tip = e and Tip(e) or nil
	end
	tex:SetTexture(m.tex)
	local n = 0
	local sel, all = DM.Route(id)
	local num = {}
	if DM.LayerOn("route") then for k, i in ipairs(sel) do num[all[i][1]] = k end end
	local targets = DM.LayerOn("quest") and DM.QuestTargets(id) or {}
	local onBoss = {}
	for _, s in ipairs(m.spots) do if DM.Kind(s) == "boss" then onBoss[s[1]] = s end end
	local bossLines = {}
	for _, t in ipairs(targets) do
		local bs = onBoss[t[4]]
		if bs and (bs[2] - t[1]) ^ 2 + (bs[3] - t[2]) ^ 2 < 900 then
			t.onBoss = true
			bossLines[bs] = bossLines[bs] or {}
			for _, l in ipairs(t.lines) do bossLines[bs][#bossLines[bs] + 1] = l end
		end
	end
	for _, s in ipairs(m.spots) do
		local u, v = DM.ToImage(m, s[2], s[3])
		local kind = DM.Kind(s)
		local big = kind ~= "stairs" or DM.BigStairs(m)[s]
		if big and u >= 0 and u <= 1 and v >= 0 and v <= 1 and DM.LayerOn(kind == "boss" and s.rare and "rare" or kind) then
			n = n + 1
			local b = Spot(n)
			b.name, b.spot, b.note, b.qlines, b.quests = s[1], s, nil, bossLines[s], nil
			b.icon:SetTexture(kind == "door" and DOOR or kind == "link" and (s.up and RAMP_UP or RAMP_DOWN) or kind == "stairs" and STAIRS or SKULL)
			local size = (kind == "link" or kind == "stairs") and 14 or 18
			b:SetSize(size, size)
			b.icon:SetDesaturated(s.rare and true or false)
			local notes = s.loot and DM.Notes(s)
			if notes and (notes.bis or notes.star) then b.badge:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"); b.badge:Show()
			elseif (notes and notes.quest) or bossLines[s] then b.badge:SetTexture(QUEST); b.badge:Show()
			else b.badge:Hide() end
			local short, long = DM.Height(m, s)
			b.height = long
			local text = (kind == "link" or kind == "stairs") and "" or short and (s[1] .. " (" .. short .. ")") or s[1]
			if num[s] then text = num[s] .. ". " .. text end
			b.label:SetText(text)
			b.u, b.v = u, v
			b:Show()
		end
	end
	local function Extra(x, y, z, name, icon, size, note, qlines, label, quests, grey)
		if not OnPageZ(m, z) then return end
		local u, v = DM.ToImage(m, x, y)
		if u < 0 or u > 1 or v < 0 or v > 1 then return end
		n = n + 1
		local b = Spot(n)
		b.name, b.spot, b.note, b.qlines, b.height, b.quests = name, nil, note, qlines, nil, quests
		b.icon:SetTexture(icon); b.icon:SetDesaturated(grey and true or false)
		b:SetSize(size, size)
		b.badge:Hide()
		b.label:SetText(label or "")
		b.u, b.v = u, v
		b:Show()
	end
	if DM.LayerOn("gate") then
		for _, g in ipairs(DM.GATES[id] or {}) do Extra(g[1], g[2], g[3], g[4], GATE, 14, g[5]) end
	end
	if DM.LayerOn("rare") then
		for _, r in ipairs(DM.RARES and DM.RARES[id] or {}) do
			Extra(r[2], r[3], r[4], r[1], SKULL, 16, ("Rare spawn, level %d. It isn't always up."):format(r[5] or 0), nil, nil, nil, true)
		end
	end
	if DM.LayerOn("chest") then
		for _, c in ipairs(DM.CHESTS and DM.CHESTS[id] or {}) do
			Extra(c[2], c[3], c[4], c[1], CHEST, 14, "A chest can spawn here. Not every spot has one each run.")
		end
	end
	for _, t in ipairs(targets) do
		if not t.onBoss then Extra(t[1], t[2], t[3], t[4], QUEST, 16, nil, t.lines, nil, t.quests) end
	end
	for i = n + 1, #spotPool do spotPool[i]:Hide() end
	DM.DrawRoute(id, page)
	DM.UpdateLegBar()
	DM.RefreshRoutePanel()
	DM.ShowKey(m)
	zoom, panX, panY = 1, 0, 0
	DM.Layout()
	frame:Show()
	DM.UpdateArrow()
	return true
end

-- zoom 1-4x, keeping the map point under (cx, cy) in the view where it was
function DM.Zoom(z, cx, cy)
	z = math.max(1, math.min(4, z))
	cx, cy = cx or VIEW / 2, cy or VIEW / 2
	local mx, my = (panX + cx) / zoom, (panY + cy) / zoom -- map point at zoom 1
	local was = zoom
	zoom = z
	panX, panY = mx * zoom - cx, my * zoom - cy
	-- route dots stay evenly spaced on screen at any zoom (otherwise they spread out into loose specks)
	if was ~= zoom and shownID and frame and frame:IsShown() then U.Guard("drawing the boss route", DM.DrawRoute, shownID, shownPage) end
	DM.Layout()
end
function DM.ZoomLevel() return zoom, panX, panY end

function DM.Layout()
	if not canvas then return end
	local size = VIEW * zoom
	panX = math.max(0, math.min(size - VIEW, panX))
	panY = math.max(0, math.min(size - VIEW, panY))
	canvas:SetSize(size, size)
	canvas:ClearAllPoints()
	canvas:SetPoint("TOPLEFT", view, "TOPLEFT", -panX, panY)
	for _, b in ipairs(spotPool) do
		if b:IsShown() and b.u then
			b:ClearAllPoints()
			b:SetPoint("CENTER", canvas, "TOPLEFT", b.u * size, -b.v * size)
		end
	end
	for _, d in ipairs(DM.routeDots or {}) do
		if d:IsShown() and d.u then
			d:ClearAllPoints()
			d:SetPoint("CENTER", canvas, "TOPLEFT", d.u * size, -d.v * size)
		end
	end
	if arrowU and arrow:IsShown() then
		arrow:ClearAllPoints()
		arrow:SetPoint("CENTER", canvas, "TOPLEFT", arrowU * size, -arrowV * size)
	end
	if frame and frame.engineOn and shownID then
		local mm = DM.MAPS[shownID]
		DM.PlaceEngineDot(DM.Pages(mm)[shownPage] or mm, size)
	end
end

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
local function OnPage(m, z)
	if not (m.floor and z) then return true end
	return z >= m.floor[1] - 2 and z <= m.floor[2] + 2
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
	leg:Show()
end
function DM.DrawRoute(id, page)
	local n = 0
	local mm = DM.MAPS[id]
	local m = DM.Pages(mm)[page] or mm
	if DM.LayerOn("route") then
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
		local function line(pts, real)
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
			if pts then line(pts, k == cur) end
		end
	end
	for i = n + 1, #DM.routeDots do DM.routeDots[i]:Hide() end
end

function DM.ShowKey(m)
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
	f:SetFrameStrata("DIALOG")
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
	picker:ClearAllPoints(); picker:SetPoint("TOPLEFT", frame.layersBtn, "BOTTOMLEFT", 0, -2)
	if frame.layers then frame.layers:Hide() end
	picker:Show()
end
function DM.TogglePicker()
	if picker and picker:IsShown() then picker:Hide() return end
	DM.ShowPicker()
end

function DM.UpdateArrow()
	if not (frame and frame:IsShown()) then return end
	local mm = DM.MAPS[shownID]
	local m = DM.Pages(mm)[shownPage] or mm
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
			if a5 == 1 and type(a2) == "string" then U.Guard("moving along the route", DM.BossDown, Readable(a2)) end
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
	return ("%d of your quests have targets here: %s. They're marked on the dungeon map."):format(#names, table.concat(names, ", "))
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
