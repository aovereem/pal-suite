-- Fixed facts GroupPal uses: dungeons and their levels, which classes wear and wield what,
-- the group buffs worth checking, and class reagents.
local _, ns = ...
local D = {}
ns.Data = D

-- Classic dungeon level ranges. keys = the name as the quest log and the instance call it, lowercased,
-- without a leading "the ".
D.DUNGEONS = {
	{ "Ragefire Chasm", 13, 18 }, { "Wailing Caverns", 17, 24 }, { "The Deadmines", 17, 26, "deadmines" },
	{ "Shadowfang Keep", 22, 30 }, { "Blackfathom Deeps", 24, 32 }, { "The Stockade", 24, 32, "stormwind stockade" },
	{ "Gnomeregan", 29, 38 }, { "Razorfen Kraul", 29, 38 }, { "Scarlet Monastery", 34, 45 },
	{ "Razorfen Downs", 37, 46 }, { "Uldaman", 41, 51 }, { "Zul'Farrak", 42, 46 }, { "Maraudon", 46, 55 },
	{ "The Temple of Atal'Hakkar", 50, 56, "sunken temple" }, { "Blackrock Depths", 52, 60 },
	{ "Blackrock Spire", 55, 60, "lower blackrock spire", "upper blackrock spire" }, { "Dire Maul", 55, 60 },
	{ "Scholomance", 58, 60 }, { "Stratholme", 58, 60 },
}
local function Key(name) return (tostring(name or ""):lower():gsub("^the ", "")) end
D.Key = Key
D.BY_KEY = {}
for _, d in ipairs(D.DUNGEONS) do
	D.BY_KEY[Key(d[1])] = d
	for i = 4, #d do D.BY_KEY[Key(d[i])] = d end
end
function D.Dungeon(name) return name and D.BY_KEY[Key(name)] end

-- Best armor a class should roll Need on (1 cloth, 2 leather, 3 mail, 4 plate). Mail/plate from level 40.
function D.BestArmor(class, level)
	level = level or 60
	if class == "WARRIOR" or class == "PALADIN" then return level >= 40 and 4 or 3 end
	if class == "HUNTER" or class == "SHAMAN" then return level >= 40 and 3 or 2 end
	if class == "ROGUE" or class == "DRUID" then return 2 end
	return 1
end
D.ARMOR_NAMES = { [1] = "cloth", [2] = "leather", [3] = "mail", [4] = "plate", [6] = "shield" }
-- shields, librams, idols, totems
D.ARMOR_SPECIAL = { [6] = { WARRIOR = 1, PALADIN = 1, SHAMAN = 1 }, [7] = { PALADIN = 1 }, [8] = { DRUID = 1 }, [9] = { SHAMAN = 1 } }

-- Weapon subclasses each class can use (classic rules).
local W = {}
local function Set(list) local s = {}; for _, v in ipairs(list) do s[v] = true end; return s end
W.WARRIOR = Set { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }
W.PALADIN = Set { 0, 1, 4, 5, 6, 7, 8 }
W.HUNTER = Set { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }
W.ROGUE = Set { 2, 3, 4, 7, 13, 15, 16, 18 }
W.PRIEST = Set { 4, 10, 15, 19 }
W.SHAMAN = Set { 0, 1, 4, 5, 10, 13, 15 }
W.MAGE = Set { 7, 10, 15, 19 }
W.WARLOCK = Set { 7, 10, 15, 19 }
W.DRUID = Set { 4, 5, 10, 13, 15 }
D.WEAPONS = W

-- Where an item goes: the slots to compare against (lowest equipped one counts).
D.SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
	INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
	INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
	INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
	INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
	INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
D.SLOT_NAMES = { "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrist", "Hands",
	"Ring", "Ring", "Trinket", "Trinket", "Back", "Main hand", "Off hand", "Ranged" }
-- slots anyone can use whatever the armor type says
D.ANYONE = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_CLOAK = true, INVTYPE_HOLDABLE = true }

-- Group buffs: shown as missing on a member only when someone in the group can cast them.
D.BUFFS = {
	{ label = "Fortitude", class = "PRIEST", names = { "Power Word: Fortitude", "Prayer of Fortitude" } },
	{ label = "Mark of the Wild", class = "DRUID", names = { "Mark of the Wild", "Gift of the Wild" } },
	{ label = "Intellect", class = "MAGE", names = { "Arcane Intellect", "Arcane Brilliance" }, manaOnly = true },
}
D.MANA = { PRIEST = 1, MAGE = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1, PALADIN = 1, HUNTER = 1 }
D.SOULSTONE_BUFF = "Soulstone Resurrection"

-- Class reagents to carry into a dungeon: { item ids, want, label, from level }
D.REAGENTS = {
	WARLOCK = { { { 6265 }, 5, "Soul Shards", 1 } },
	ROGUE = { { { 5140 }, 3, "Flash Powder (Vanish)", 22 } },
	SHAMAN = { { { 17030 }, 1, "Ankh (Reincarnation)", 30 } },
	PRIEST = { { { 17028, 17029 }, 5, "Holy or Sacred Candles", 48 } },
	MAGE = { { { 17020 }, 5, "Arcane Powder", 56 } },
}
D.HEALTHSTONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }

D.CLASS_COLOR = {
	WARRIOR = "ffc79c6e", PALADIN = "fff58cba", HUNTER = "ffabd473", ROGUE = "fffff569", PRIEST = "ffffffff",
	SHAMAN = "ff0070de", MAGE = "ff69ccf0", WARLOCK = "ff9482c9", DRUID = "ffff7d0a",
}
function D.ClassText(name, class)
	local c = (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""])
	local hex = (type(c) == "table" and type(c.colorStr) == "string" and c.colorStr) or D.CLASS_COLOR[class or ""] or "ffffffff"
	return "|c" .. hex .. tostring(name) .. "|r"
end
