-- Fixed facts GroupPal uses: dungeons and their levels, which classes wear and wield what,
-- the group buffs worth checking, and class reagents.
local _, ns = ...
local D = {}
ns.Data = D

-- Dungeons come from the game's own tables (Places.lua, built by tools/build_places.py): every dungeon
-- the game's dungeon finder lists, including Forever's own, with the level the game tunes it for.
-- Looked up by any of its names (zone, instance, dungeon finder), lowercased without a leading "the ",
-- or by instance map id (GetInstanceInfo's 8th value).
local function Key(name) return (tostring(name or ""):lower():gsub("^the ", "")) end
D.Key = Key
local byKey, byMap
local function Index()
	if byKey then return end
	byKey, byMap, D.DUNGEONS = {}, {}, {}
	for _, row in ipairs(ns.Places and ns.Places.dungeons or {}) do
		local d = { row[1], name = row[1], level = row[2], map = row[3], faction = row[4], names = {} }
		D.DUNGEONS[#D.DUNGEONS + 1] = d
		byMap[row[3]] = d
		for i = 1, #row do
			if type(row[i]) == "string" then byKey[Key(row[i])] = d; d.names[#d.names + 1] = row[i] end
		end
	end
end
function D.Dungeon(name) Index(); return name and byKey[Key(name)] end
function D.DungeonByMap(id) Index(); return id and byMap[id] end
function D.Dungeons() Index(); return D.DUNGEONS end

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
	{ label = "Fortitude", class = "PRIEST", ids = { 1243, 21562 }, names = { "Power Word: Fortitude", "Prayer of Fortitude" } },
	{ label = "Mark of the Wild", class = "DRUID", ids = { 1126, 21849 }, names = { "Mark of the Wild", "Gift of the Wild" } },
	{ label = "Intellect", class = "MAGE", ids = { 1459, 23028 }, names = { "Arcane Intellect", "Arcane Brilliance" }, manaOnly = true },
}
D.MANA = { PRIEST = 1, MAGE = 1, WARLOCK = 1, DRUID = 1, SHAMAN = 1, PALADIN = 1, HUNTER = 1 }
D.SOULSTONE_BUFF = "Soulstone Resurrection"
D.SOULSTONE_ID = 20707

-- Buff names as the game spells them (from the spell ids, so they follow the client's language and any
-- rename); the typed names are only the fallback when the game won't say.
local function GameName(id)
	local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
	if type(get) ~= "function" then return nil end
	local ok, n = pcall(get, id)
	if ok and type(n) == "string" and n ~= "" and not (issecretvalue and issecretvalue(n)) then return n end
end
function D.BuffNames(b)
	if not b.resolved then
		local out = {}
		for i, id in ipairs(b.ids or {}) do out[#out + 1] = GameName(id) or b.names[i] end
		for _, n in ipairs(b.names) do out[#out + 1] = n end
		b.resolved = out
	end
	return b.resolved
end
function D.SoulstoneName()
	D.soulstoneName = D.soulstoneName or GameName(D.SOULSTONE_ID) or D.SOULSTONE_BUFF
	return D.soulstoneName
end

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
