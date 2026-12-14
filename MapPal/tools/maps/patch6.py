# patch6: checked kill orders for every classic dungeon, parts-of-dungeon presets (SM wings, DM wings, LBRS/UBRS, Maraudon),
# rare-flag fixes, more doors/events, "Rare spawns" + "Chests" layers (DungeonExtras.lua)
import sys
p = sys.argv[1]; s = open(p).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a[:70], s.count(a)); s = s.replace(a, b)
# rank 2 in the game data is "rare elite" art, not a chance spawn: these are always there
for nm in ["Edwin VanCleef", "Lord Roccor", "Pyromancer Loregrain", "Warder Stilgiss", "Verek", "Quartermaster Zigris"]:
    i = s.index('{ "%s",' % nm); j = s.index('\n', i)
    line = s[i:j]; assert ', rare = true' in line, nm
    s = s[:i] + line.replace(', rare = true', '') + s[j:]
rep('''{ "Lady Falther'ess", 2583.2, 695.9, loot = "23177:50,23178:50" },''', '''{ "Lady Falther'ess", 2583.2, 695.9, loot = "23177:50,23178:50", rare = true }, -- Scourge Invasion only''')
rep('local GATE = 130944', 'local CHEST = 308481 -- the world map treasure chest (Interface\\\\WorldMap\\\\TreasureChest_64)\nlocal GATE = 130944')
# doors and events with a sourced opener
rep('''	[33] = { -- Shadowfang Keep''', '''	[33] = { -- Shadowfang Keep
		{ -129.0, 2166.2, 129.2, "Sorcerer's Gate", "Fenrus the Devourer guards the way to Arugal's chambers: it opens once he's dead." },
		{ -118.1, 2161.9, 155.7, "Arugal's Lair", "Wolf Master Nandos guards the door to Arugal's room: kill him and it opens." },''')
rep('''	[209] = { -- Zul'Farrak''', '''	[48] = { -- Blackfathom Deeps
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
	[209] = { -- Zul'Farrak''')
# checked orders (warcrafttavern / icy-veins classic guides)
rep('''	[429] = { "Pusillin",''', '''	[389] = { "Oggleflint", "Taragaman the Hungerer", "Jergosh the Invoker", "Bazzalan" },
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
	[429] = { "Pusillin",''')
rep('''local PRESETS = {
	[329] = {''', '''local PRESETS = {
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
	[329] = {''')
# default preset: the part whose pages you're looking at
rep('''function DM.RouteDoor(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	if r and r.sel then return r.door or 1 end
	return PRESETS[id] and PRESETS[id][1].door or 1
end''', '''function DM.DefaultPreset(id)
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
end''')
rep('''		sel = DM.Suggested(id, PRESETS[id] and 1 or nil)''', '''		sel = DM.Suggested(id, DM.DefaultPreset(id))''')
rep('''	if r and r.sel then return r.preset end
	return PRESETS[id] and 1 or nil''', '''	if r and r.sel then return r.preset end
	return DM.DefaultPreset(id)''')
# panel: up to 4 part buttons, two to a row
rep('''	f.status:ClearAllPoints(); f.status:SetPoint("BOTTOMLEFT", 14, prs and 66 or 40)
	local pk = DM.RoutePreset(id)
	f:SetHeight(math.max(140, 34 + #all * 18 + 66 + gh + (prs and 26 or 0)))''', '''	local rows = prs and math.ceil(math.min(#prs, 4) / 2) or 0
	for k, b in ipairs(f.presetBtns) do
		b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12 + ((k - 1) % 2) * 98, 38 + (rows - 1 - math.floor((k - 1) / 2)) * 26)
	end
	f.status:ClearAllPoints(); f.status:SetPoint("BOTTOMLEFT", 14, 40 + rows * 26)
	local pk = DM.RoutePreset(id)
	f:SetHeight(math.max(140, 34 + #all * 18 + 66 + gh + rows * 26))''')
rep('''		for k = 1, 2 do''', '''		for k = 1, 4 do''')
# layers: rare spawns (on) and chests (off: only a few people want them)
rep('''{ "boss", "Bosses" }, { "quest", "Your quest targets" },''', '''{ "boss", "Bosses" }, { "rare", "Rare spawns" }, { "chest", "Chests" }, { "quest", "Your quest targets" },''')
rep('''DM.LAYER_OFF = { stairs = true }''', '''DM.LAYER_OFF = { stairs = true, chest = true }''')
rep('''		if big and u >= 0 and u <= 1 and v >= 0 and v <= 1 and DM.LayerOn(kind) then''', '''		if big and u >= 0 and u <= 1 and v >= 0 and v <= 1 and DM.LayerOn(kind == "boss" and s.rare and "rare" or kind) then''')
rep('''	local function Extra(x, y, z, name, icon, size, note, qlines, label, quests)''', '''	local function Extra(x, y, z, name, icon, size, note, qlines, label, quests, grey)''')
rep('''		b.icon:SetTexture(icon); b.icon:SetDesaturated(false)''', '''		b.icon:SetTexture(icon); b.icon:SetDesaturated(grey and true or false)''')
rep('''	if DM.LayerOn("gate") then
		for _, g in ipairs(DM.GATES[id] or {}) do Extra(g[1], g[2], g[3], g[4], GATE, 14, g[5]) end
	end''', '''	if DM.LayerOn("gate") then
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
	end''')
open(p, 'w', newline='\n').write(s)
print('ok')
