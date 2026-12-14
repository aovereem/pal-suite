p='/mnt/project-files/AddOns/MapPal/DungeonMap.lua'; s=open(p).read()
old='''		{ 412.2, -202.4, -65.0, "Prison cells", "The Prison Cell Key from High Interrogator Gerstahn opens the cells (Commander Gor'shak, Kharan Mighthammer)." },
	},
}'''
new='''		{ 412.2, -202.4, -65.0, "Prison cells", "The Prison Cell Key from High Interrogator Gerstahn opens the cells (Commander Gor'shak, Kharan Mighthammer)." },
		{ 560.5, -51.8, -60.1, "East Garrison Door", "Locked. The Shadowforge Key or a rogue's lockpick opens it." },
	},
	[329] = { -- Stratholme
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
	[209] = { -- Zul'Farrak
		{ 1854.5, 1142.9, 16.1, "End door", "Free Sergeant Bly's group, survive the fight on the stairs, and Weegli Blastfuse blows this door open." },
	},
	[33] = { -- Shadowfang Keep
		{ -251.2, 2116.4, 81.2, "Prison cells", "Kill Rethilgore and the prisoners are let out. Deathstalker Adamant (Horde) or Sorcerer Ashcrombe (Alliance) then opens the courtyard door." },
		{ -242.6, 2159.1, 90.6, "Courtyard Door", "Opened by the prisoner you freed (Deathstalker Adamant for the Horde), or a rogue's lockpick." },
	},
}'''
assert old in s; s=s.replace(old,new,1)
old='''		"Ambassador Flamelash", "Doom'rel", "Magmus", "Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" },
}'''
new='''		"Ambassador Flamelash", "Doom'rel", "Magmus", "Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" },
	[289] = { "Blood Steward of Kirtonos", "Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper",
		"Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling" },
	[329] = { "Skul", "Hearthsinger Forresten", "The Unforgiven", "Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar",
		"Magistrate Barthilas", "Stonespine", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Ramstein the Gorger", "Baron Rivendare" },
	[429] = { "Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper", "Old Ironbark",
		"Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin", "Tsu'zee",
		"Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "King Gordok" },
}'''
assert old in s; s=s.replace(old,new,1)
open(p,'w').write(s); print('ok')
