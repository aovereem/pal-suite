# patch7.py: raids into DungeonMap.lua (maps, kill orders, Naxxramas wings, doors/events)
import sys
P = sys.argv[1]; s = open(P, encoding='utf-8').read()
maps = open('/tmp/raid/maps_raids.lua', encoding='utf-8').read()
a = '\t[2959] = {'; assert s.count(a) == 1; s = s.replace(a, maps + a)
ORDER = '''	-- raids: the usual full-clear order (optional bosses where people usually take them)
	[409] = { "Lucifron", "Magmadar", "Gehennas", "Garr", "Shazzrah", "Baron Geddon", "Golemagg the Incinerator", "Sulfuron Harbinger", "Majordomo Executus", "Ragnaros" },
	[469] = { "Razorgore the Untamed", "Vaelastrasz the Corrupt", "Broodlord Lashlayer", "Firemaw", "Ebonroc", "Flamegor", "Chromaggus", "Nefarian" },
	[309] = { "High Priestess Jeklik", "High Priest Venoxis", "High Priestess Mar'li", "Bloodlord Mandokir", "Edge of Madness", "Gahz'ranka", "High Priest Thekal", "High Priestess Arlokk", "Jin'do the Hexxer", "Hakkar" },
	[509] = { "Kurinnaxx", "General Rajaxx", "Moam", "Buru the Gorger", "Ayamiss the Hunter", "Ossirian the Unscarred" },
	[531] = { "The Prophet Skeram", "Bug Trio", "Battleguard Sartura", "Fankriss the Unyielding", "Viscidus", "Princess Huhuran", "Twin Emperors", "Ouro", "C'Thun" },
	[533] = { "Anub'Rekhan", "Grand Widow Faerlina", "Maexxna", "Noth the Plaguebringer", "Heigan the Unclean", "Loatheb", "Patchwerk", "Grobbulus", "Gluth", "Thaddius",
		"Instructor Razuvious", "Gothik the Harvester", "The Four Horsemen", "Sapphiron", "Kel'Thuzad" },
'''
a = '} -- boss routes shared with your group'; assert s.count(a) == 1; s = s.replace(a, ORDER + a)
PRE = '''	[533] = { -- Naxxramas: each wing is its own night for many raids; Sapphiron and Kel'Thuzad come with the full run
		{ name = "Spider", door = 1, tip = "Arachnid Quarter: Anub'Rekhan, Grand Widow Faerlina, Maexxna.", bosses = { "Anub'Rekhan", "Grand Widow Faerlina", "Maexxna" } },
		{ name = "Plague", door = 1, tip = "Plague Quarter: Noth, Heigan, Loatheb.", bosses = { "Noth the Plaguebringer", "Heigan the Unclean", "Loatheb" } },
		{ name = "Construct", door = 1, tip = "Construct Quarter: Patchwerk, Grobbulus, Gluth, Thaddius.", bosses = { "Patchwerk", "Grobbulus", "Gluth", "Thaddius" } },
		{ name = "Military", door = 1, tip = "Military Quarter: Razuvious, Gothik, then the Four Horsemen.", bosses = { "Instructor Razuvious", "Gothik the Harvester", "The Four Horsemen" } },
	},
'''
a = '}\nDM.PRESETS = PRESETS'; assert s.count(a) == 1; s = s.replace(a, PRE + a)
GATES = '''	-- raids: doors and events that decide the order (from the game's own door objects and the usual guides)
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
'''
a = 'DM.GATES = {\n'; assert s.count(a) == 1; s = s.replace(a, a + GATES)
open(P, 'w', encoding='utf-8').write(s)
print('ok')
