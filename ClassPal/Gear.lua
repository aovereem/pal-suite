-- The gear brain: item stats (live from the game when it has the item, else the saved list),
-- scores with your spec's weights, which items your class can use at a level, and the
-- best-in-slot picks per slot. Class-neutral: every class uses the same code, only the
-- weights (Weights.lua) and the usable armor/weapons differ.
local _, ns = ...
local U = ns.U
local unpack = unpack or table.unpack
local G = {}
ns.Gear = G

---------------------------------------------------------------------------
-- Saved item list (Items.lua): "<slot><type>=id;req;qTag;stats;source|..." per line,
-- ids/req in base 36. Parsed once, on first use.
---------------------------------------------------------------------------

-- stat letter -> our stat key
local CODE = { S = "str", A = "agi", T = "sta", I = "int", P = "spi", a = "ap", r = "rap", f = "fap", s = "sp",
	h = "heal", d = "spd", F = "fire", R = "frost", H = "shadow", C = "arcane", N = "nature", O = "holy", c = "crit",
	i = "hit", t = "haste", e = "exp", m = "mp5", l = "hp5", D = "def", o = "dodge", p = "parry", b = "block",
	v = "blockv", n = "pen", X = "armor", w = "dps" }
G.CODE = CODE

-- slot letter -> { list key, inventory type words }
local SLOTS = { h = "head", n = "neck", s = "shoulder", c = "chest", w = "waist", l = "legs", f = "feet", r = "wrist",
	g = "hands", ["1"] = "finger", ["2"] = "trinket", b = "back", o = "1h", m = "mh", x = "oh", y = "shield",
	z = "held", t = "2h", u = "ranged", q = "relic" }
G.SLOTS = SLOTS

local function Stats(text)
	local out = {}
	for code, v in tostring(text or ""):gmatch("(%a)(%-?%d+)") do
		local k = CODE[code]
		if k then out[k] = (k == "dps") and tonumber(v) / 10 or tonumber(v) end
	end
	return out
end
G.ParseStats = Stats

-- source text -> { kind, npc, zone, quest, skill }
local function Source(text)
	text = tostring(text or "")
	local s = { raw = text }
	local body, extra = text:match("^([^!^#]*)(.*)$")
	s.cls = tonumber((extra or ""):match("!(%w+)") or "", 36)
	s.side = tonumber((extra or ""):match("%^(%d)") or "")
	s.set = tonumber((extra or ""):match("#(%w+)") or "", 36)
	local kind = body:sub(1, 1)
	local rest = body:sub(2)
	local what, zone = rest:match("^(.-)@(%d+)$")
	if not what then what = rest end
	s.zone = tonumber(zone)
	if kind == "d" then s.kind, s.npc = "drop", what ~= "" and what or nil
	elseif kind == "z" then s.kind = "drop"
	elseif kind == "q" then s.kind, s.quest = "quest", tonumber(what)
	elseif kind == "v" then s.kind = "vendor"
	elseif kind == "c" then s.kind, s.skill = "crafted", tonumber(what)
	elseif kind == "p" then s.kind = "pvp"
	elseif kind ~= "" then s.kind = "other" end
	return s
end
G.ParseSource = Source

local items, byId
function G.Items()
	if items then return items end
	items, byId = {}, {}
	for line in tostring(ns.ITEM_DATA or ""):gmatch("[^\n]+") do
		local key, list = line:match("^(%w+)=(.*)$")
		if key then
			local slot, kind = SLOTS[key:sub(1, 1)], key:sub(2)
			for e in list:gmatch("[^|]+") do
				local id, req, q, tag, st, src = e:match("^(%w+);(%w+);(%d)(%a);([^;]*);?(.*)$")
				id = tonumber(id or "", 36)
				if id and slot then
					local s = Source(src)
					local it = { id = id, slot = slot, type = kind, req = tonumber(req, 36) or 1, quality = tonumber(q),
						tag = tag, raw = st, src = s, cls = s.cls, side = s.side, set = s.set }
					items[#items + 1] = it
					byId[id] = it
				end
			end
		end
	end
	-- class sets: Wowhead lists the class on some pieces only; the set decides for all of them
	local fromSet = {}
	for _, it in ipairs(items) do
		if it.set and it.cls and it.cls > 0 then fromSet[it.set] = it.cls end
	end
	for _, it in ipairs(items) do
		if it.set and not (it.cls and it.cls > 0) then it.cls = G.SET_CLASS[it.set] or fromSet[it.set] end
	end
	-- the level you can really get it at: a quest reward needs the quest's level (Zandalar tokens: 60),
	-- a set with a level (Deathmist: level 60 quest line) needs that for every piece
	local qreq = ns.QUEST_REQ or {}
	for _, it in ipairs(items) do
		if qreq[it.id] and qreq[it.id] > it.req then it.req = qreq[it.id] end
	end
	for sid, set in pairs(ns.SETS or {}) do
		if set.level then
			for _, pid in ipairs(set.pieces or {}) do
				local it = byId[pid]
				if it and it.req < set.level then it.req = set.level end
			end
			for _, it in ipairs(items) do
				if it.set == sid and it.req < set.level then it.req = set.level end
			end
		end
	end
	return items
end
-- classic class sets (item set ids): dungeon sets 1 and 2, Naxxramas
-- warrior 1, paladin 2, hunter 4, rogue 8, priest 16, shaman 64, mage 128, warlock 256, druid 1024
G.SET_CLASS = { [181] = 128, [182] = 16, [183] = 256, [184] = 8, [185] = 1024, [186] = 4, [187] = 64, [188] = 2, [189] = 1,
	[511] = 1, [512] = 8, [513] = 1024, [514] = 16, [515] = 4, [516] = 2, [517] = 128, [518] = 256, [519] = 64,
	[521] = 1024, [523] = 1, [524] = 8, [525] = 16, [526] = 128, [527] = 64, [528] = 2, [529] = 256, [530] = 4 }
function G.ById(id) G.Items(); return byId[tonumber(id) or 0] end

---------------------------------------------------------------------------
-- Who can use what
---------------------------------------------------------------------------

local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local LETTER = { WARRIOR = "W", PALADIN = "P", HUNTER = "H", ROGUE = "R", PRIEST = "Q", SHAMAN = "S", MAGE = "M", WARLOCK = "L", DRUID = "D" }
-- weapon subclass -> classes that can learn it
local WEAPON = { [0] = "WPHS", [1] = "WPHS", [2] = "WHR", [3] = "WHR", [4] = "WPRSDQ", [5] = "WPSD", [6] = "WPH",
	[7] = "WPHRML", [8] = "WPH", [10] = "WHSMLQD", [13] = "WHRSD", [15] = "WHRSMLQD", [16] = "WHR", [18] = "WHR", [19] = "MLQ" }
-- dual wield from this level
local DUAL = { WARRIOR = 20, ROGUE = 10, HUNTER = 20 }
G.DUAL = DUAL

function G.Usable(it, class, level)
	if it.cls and it.cls > 0 and CLASS_BIT[class] and bit and bit.band then
		if bit.band(it.cls, CLASS_BIT[class]) == 0 then return false end
	elseif it.cls and it.cls > 0 and CLASS_BIT[class] then
		local b = CLASS_BIT[class]
		if math.floor(it.cls / b) % 2 == 0 then return false end
	end
	local l = LETTER[class]
	if not l then return false end
	local t, n = it.type:sub(1, 1), tonumber(it.type:sub(2))
	if t == "a" then
		if n == 0 or n == 1 then return true end
		if n == 2 then return ("WPHRSD"):find(l, 1, true) ~= nil end
		if n == 3 then return ("WP"):find(l, 1, true) ~= nil or (("HS"):find(l, 1, true) ~= nil and level >= 40) end
		if n == 4 then return ("WP"):find(l, 1, true) ~= nil and level >= 40 end
		if n == 6 then return ("WPS"):find(l, 1, true) ~= nil end
		if n == 7 then return l == "P" end
		if n == 8 then return l == "D" end
		if n == 9 then return l == "S" end
		return false
	elseif t == "w" then
		return (WEAPON[n] or ""):find(l, 1, true) ~= nil
	end
	return false
end

-- which list(s) an item can fill: mh, oh, 2h, ranged, or its own slot
function G.Groups(it, class, level)
	local s = it.slot
	local dual = DUAL[class] and level >= DUAL[class]
	if s == "1h" then return dual and { "mh", "oh" } or { "mh" } end
	if s == "mh" then return { "mh" } end
	if s == "2h" then return { "2h" } end
	if s == "oh" then return dual and { "oh" } or {} end
	if s == "shield" or s == "held" then return { "oh" } end
	if s == "relic" then return { "ranged" } end
	return { s }
end

---------------------------------------------------------------------------
-- Live stats from the game (never loads items itself: no load loops)
---------------------------------------------------------------------------

local MOD = {
	ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
	ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi",
	ITEM_MOD_ATTACK_POWER_SHORT = "ap", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap", ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "fap",
	ITEM_MOD_SPELL_POWER_SHORT = "sp", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "spd", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal",
	ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "shadow", ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "fire",
	ITEM_MOD_FROST_DAMAGE_DONE_SHORT = "frost", ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = "arcane",
	ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = "nature", ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = "holy",
	ITEM_MOD_EXPERTISE_RATING_SHORT = "exp", ITEM_MOD_MANA_REGENERATION_SHORT = "mp5", ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
	ITEM_MOD_HEALTH_REGEN_SHORT = "hp5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "hp5",
	ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "def", ITEM_MOD_DODGE_RATING_SHORT = "dodge", ITEM_MOD_PARRY_RATING_SHORT = "parry",
	ITEM_MOD_BLOCK_RATING_SHORT = "block", ITEM_MOD_BLOCK_VALUE_SHORT = "blockv", ITEM_MOD_SPELL_PENETRATION_SHORT = "pen",
	RESISTANCE0_NAME = "armor", ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
}
local RATING = { crit = 14, hit = 10, haste = 10 } -- rating per 1% at 60 on Forever (WarlockPal's numbers)
G.RATING = RATING
local function MapKey(key)
	local s = MOD[key]
	if s then return s end
	if key:find("TAKEN") then return nil end
	if key:find("CRIT") then return "crit" end
	if key:find("HASTE") then return "haste" end
	if key:find("HIT") then return "hit" end
	if key:find("EXPERTISE") then return "exp" end
	return nil
end

-- Our stats for an item link/id from the game: table, nil (game hasn't got it), or nil, "secret".
function G.LiveStats(item)
	local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
	if type(fn) ~= "function" then return nil end
	local link = type(item) == "number" and ("item:" .. item) or item
	local ok, raw = pcall(fn, link)
	if not ok or type(raw) ~= "table" then return nil end
	local out, any = {}, false
	for key, value in pairs(raw) do
		if U.Secret(key, value) then return nil, "secret" end
		if type(key) == "string" and type(value) == "number" then
			local s = MapKey(key)
			if s then
				-- Forever reports hit/crit/haste as rating points (Windserpent Scaled Cloak: 0.5% hit = 5,
				-- Arcanoweave Cloak: 1% = 10), never as percents: take them as they come
				out[s] = (out[s] or 0) + value
				any = true
			end
		end
	end
	return any and out or nil
end

local live = {} -- id -> stats or false (the game has none for it)
function G.Forget() wipe(live) end
local function Cached(id)
	local fn = C_Item and C_Item.IsItemDataCachedByID
	if type(fn) ~= "function" then return true end
	local ok, yes = pcall(fn, id)
	return ok and yes and true or false
end
-- stats for a saved-list item: the game's when it has the item, else the saved numbers
function G.StatsOf(it)
	local v = live[it.id]
	if v == nil and Cached(it.id) then
		local s, why = G.LiveStats(it.id)
		if why ~= "secret" then live[it.id] = s or false; v = live[it.id] end
	end
	if v then return v, true end
	it.stats = it.stats or Stats(it.raw)
	return it.stats, false
end

---------------------------------------------------------------------------
-- Scores
---------------------------------------------------------------------------

-- weights for a profile at a level (leveling adjustments below max level)
function G.Weights(class, profile, level)
	local W = ns.Weights.For(class, profile)
	if not W then return {} end
	local w = {}
	for k, v in pairs(W.w) do w[k] = v end
	local over = ns.db and ns.db.weights and ns.db.weights[class .. ":" .. W.key]
	if over then for k, v in pairs(over) do w[k] = v end end
	if level < U.MaxLevel() and (not ns.db or ns.db.levelingAdjust ~= false) then
		local adj = ns.Weights.LEVELING[ns.Weights.Role(class)] or {}
		for k, v in pairs(adj) do
			if k == "hitMul" then w.hit = (w.hit or 0) * v
			elseif not (over and over[k]) then w[k] = math.max(w[k] or 0, v) end
		end
	end
	if ns.Tuning then
		local ok, err = pcall(ns.Tuning.Apply, w, class, W, level)
		if not ok and geterrorhandler then geterrorhandler()("ClassPal (tuning): " .. tostring(err)) end
	end
	return w
end

-- score of a stat table; slot/type say how weapon damage counts
function G.Score(stats, w, slot, kind, offhand)
	local t = 0
	for k, v in pairs(stats or {}) do
		if k == "dps" then
			local per
			if slot == "ranged" then per = (kind == "w19") and (w.wand or 0) or (w.rdps or 0)
			else per = (w.dps or 0) * (offhand and 0.5 or 1) end
			t = t + v * per
		else
			t = t + v * (w[k] or 0)
		end
	end
	return t
end

function G.ItemScore(it, w, offhand)
	return G.Score((G.StatsOf(it)), w, it.slot, it.type, offhand)
end

---------------------------------------------------------------------------
-- Best in slot
---------------------------------------------------------------------------

-- rows of the list: { label, group, inventory slots }
G.ROWS = {
	{ "Head", "head", { 1 } }, { "Neck", "neck", { 2 } }, { "Shoulder", "shoulder", { 3 } }, { "Back", "back", { 15 } },
	{ "Chest", "chest", { 5 } }, { "Wrist", "wrist", { 9 } }, { "Hands", "hands", { 10 } }, { "Waist", "waist", { 6 } },
	{ "Legs", "legs", { 7 } }, { "Feet", "feet", { 8 } }, { "Finger", "finger", { 11, 12 }, 2 }, { "Trinket", "trinket", { 13, 14 }, 2 },
	{ "Main hand", "mh", { 16 } }, { "Off hand", "oh", { 17 } }, { "Ranged", "ranged", { 18 } },
}

local function TagOK(tag, raid)
	if tag == "P" then return ns.db and ns.db.pvp end
	if tag == "R" or tag == "E" then
		if raid ~= nil then return raid end
		return ns.db and ns.db.raid
	end
	return true
end

-- Gear stages at max level, easiest first (the ladder):
-- 1 quests, crafting, world drops, Blackrock Depths and leveling dungeons
-- 2 level 60 dungeons (Strat, Scholo, Dire Maul, Blackrock Spire, Forever's own) and dungeon epics
-- 3 dungeon set 2 quests, Molten Core, Onyxia, Zul'Gurub, AQ ruins
-- 4 Blackwing Lair, Ahn'Qiraj temple
-- 5 Naxxramas, Forever's raids, endgame vendor sets
G.STAGES = { "Quests, crafting and BRD", "Dungeons", "Dungeon set 2, MC, Onyxia, ZG", "Blackwing Lair and AQ", "Naxxramas and newer" }
G.STAGE_SHORT = { "Quests and BRD", "Dungeons", "Set 2, MC, ZG", "BWL and AQ", "Naxx and newer" }
local STAGE_ZONE = { [1584] = 1, [2717] = 3, [2159] = 3, [1977] = 3, [3429] = 3, [2677] = 4, [3428] = 4, [3456] = 5 }
function G.Stage(it)
	if it.stage then return it.stage end
	local s, src = 1, it.src or {}
	local z = src.zone
	if it.tag == "E" then s = 5
	elseif it.tag == "R" then
		if z and STAGE_ZONE[z] then s = math.max(3, STAGE_ZONE[z])
		elseif src.quest then
			s = (it.quality or 0) >= 5 and 5 or (src.quest >= 9000 and 5) or (src.quest >= 8500 and 4) or 3
		else s = 5 end
	elseif it.req >= 55 then
		local inside = z and ns.INSTANCES and ns.INSTANCES[z]
		if z and STAGE_ZONE[z] then s = STAGE_ZONE[z]
		elseif inside then s = 2
		-- crafted epics (Artisan's sets etc.) need raid-level materials
		elseif src.kind == "crafted" then s = (it.quality or 0) >= 4 and 3 or 1
		-- epic set pieces from quests or unknown sources: set 2 / Forever quest-line level
		elseif it.set and (it.quality or 0) >= 4 then s = 3
		elseif (it.quality or 0) >= 4 then s = 2 end
	end
	it.stage = s
	return s
end

local function SideOK(it, faction)
	if not it.side or it.side == 0 or not faction then return true end
	return (it.side == 1 and faction == "Alliance") or (it.side == 2 and faction == "Horde")
end

-- picks[group] = { { item, score }, ... } best first; also picks.twoHand = true when a two-hander wins
-- Items the game can't load (gone from or changed in this client): never offered. Saved per game build.
local function Missing()
	local db = ns.db
	if not db then return {} end
	local build = ""
	if type(GetBuildInfo) == "function" then
		local ok, v, b = pcall(GetBuildInfo)
		if ok then build = tostring(v) .. "." .. tostring(b) end
	end
	if type(db.missing) ~= "table" or db.missing.build ~= build then db.missing = { build = build, ids = {} } end
	return db.missing.ids
end
G.Missing = Missing
local missingTimer
ns.On("GET_ITEM_INFO_RECEIVED", function(id, ok)
	if ok ~= false or type(id) ~= "number" or U.Secret(id) then return end
	G.Items()
	if not byId[id] then return end
	Missing()[id] = true
	if missingTimer then return end
	missingTimer = true
	local function go() missingTimer = nil; ns.Changed() end
	if C_Timer and C_Timer.After then C_Timer.After(1, go) else go() end
end)

-- opts (optional): { stage = highest stage to count, raid = count raid/endgame tags (nil = setting) }
function G.Compute(level, class, profile, opts)
	opts = opts or {}
	local maxStage, raid = opts.stage, opts.raid
	class = class or U.Class()
	level = level or U.Level()
	local w = G.Weights(class, profile, level)
	local faction = U.Faction()
	local lists = {}
	local missing = Missing()
	for _, it in ipairs(G.Items()) do
		if not missing[it.id] and it.req <= level and TagOK(it.tag, raid) and SideOK(it, faction) and (not maxStage or G.Stage(it) <= maxStage)
			and G.Usable(it, class, level) then
			for _, g in ipairs(G.Groups(it, class, level)) do
				local sc = G.ItemScore(it, w, g == "oh" and it.slot == "1h")
				if sc > 0 then
					lists[g] = lists[g] or {}
					table.insert(lists[g], { item = it, score = sc })
				end
			end
		end
	end
	for _, l in pairs(lists) do table.sort(l, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.item.id < b.item.id end) end
	-- two-hander or main hand + off hand, whichever adds up to more
	local best2h = lists["2h"] and lists["2h"][1]
	local mh, oh = lists.mh and lists.mh[1], lists.oh and lists.oh[1]
	-- the same one-hander can't be both
	if mh and oh and mh.item.id == oh.item.id then oh = lists.oh[2] end
	local pair = (mh and mh.score or 0) + (oh and oh.score or 0)
	local picks = { finger = lists.finger, trinket = lists.trinket, ranged = lists.ranged, w = w, level = level, class = class,
		oneMh = lists.mh or {}, oneOh = lists.oh or {} }
	for _, r in ipairs(G.ROWS) do if r[2] ~= "mh" and r[2] ~= "oh" then picks[r[2]] = lists[r[2]] or {} end end
	if best2h and best2h.score > pair then
		picks.mh, picks.oh, picks.twoHand = lists["2h"], {}, true
		-- keep good one-handers further down the main-hand list for reference
	else
		picks.mh = lists.mh or {}
		local ohl = {}
		for _, p in ipairs(lists.oh or {}) do if not (mh and p.item.id == mh.item.id) then ohl[#ohl + 1] = p end end
		picks.oh = ohl
	end
	if ns.SETS then
		local okS, err = pcall(G.ApplySets, picks, level, class, function(it) return not missing[it.id] and TagOK(it.tag, raid) and SideOK(it, faction) and (not maxStage or G.Stage(it) <= maxStage) end)
		if not okS and geterrorhandler then geterrorhandler()("ClassPal (set bonuses): " .. tostring(err)) end
	end
	return picks
end

-- What you wear in an inventory slot: score, item id, stats
function G.Worn(slot, w)
	if type(GetInventoryItemLink) ~= "function" then return 0 end
	local ok, link = pcall(GetInventoryItemLink, "player", slot)
	if not ok or type(link) ~= "string" or U.Secret(link) then return 0 end
	local id = tonumber(link:match("item:(%d+)"))
	local stats = G.LiveStats(link)
	if not stats then
		local it = id and G.ById(id)
		stats = it and (G.StatsOf(it)) or {}
	end
	local it = id and G.ById(id)
	local slotKind = (slot == 18) and "ranged" or "other"
	local kind = it and it.type
	if not kind and slot == 18 and id then
		local _, _, _, _, _, classID, sub = U.Instant(id)
		if classID == 2 then kind = "w" .. tostring(sub) end
	end
	local score = G.Score(stats, w, slotKind, kind, slot == 17)
	if id and ns.SETS then
		local okS, shares = pcall(G.WornShares, w, U.Level())
		if okS and shares[id] then score = score + shares[id] end
	end
	return score, id, stats
end

---------------------------------------------------------------------------
-- Set bonuses (Sets.lua). A set's pieces go to the top of their slots when the
-- bonus they earn beats what they give up against the best single items there.
-- Worn set pieces get their share of the bonus you have on now.
---------------------------------------------------------------------------

local SET_GROUPS = { head = true, neck = true, shoulder = true, back = true, chest = true, wrist = true,
	hands = true, waist = true, legs = true, feet = true, finger = true, trinket = true }
local SP_PER_DMG_PCT = 9 -- spell power worth 1% more damage at level 60

-- score of a set's bonuses with n pieces on
function G.BonusScore(set, n, w, level)
	local st = {}
	for _, b in ipairs(set.bonus or {}) do
		if b.n <= n then
			for k, v in pairs(b.s or {}) do
				if k == "dmg" then st.sp = (st.sp or 0) + v * SP_PER_DMG_PCT * math.min(level or 60, 60) / 60
				else st[k] = (st[k] or 0) + v end
			end
		end
	end
	return G.Score(st, w, "other")
end

-- the pieces of a set we have stats for
local setPieces
function G.SetPieces(id)
	if not setPieces then
		setPieces = {}
		for sid, set in pairs(ns.SETS or {}) do
			local seen, list = {}, {}
			for _, pid in ipairs(set.pieces or {}) do
				local it = G.ById(pid)
				if it and not seen[pid] then seen[pid] = true; list[#list + 1] = it end
			end
			for _, it in ipairs(G.Items()) do
				if it.set == sid and not seen[it.id] then seen[it.id] = true; list[#list + 1] = it end
			end
			setPieces[sid] = list
		end
	end
	return setPieces[id] or {}
end

function G.ApplySets(picks, level, class, ok)
	local w = picks.w
	local used, chosen = {}, {}
	for _ = 1, 4 do
		local best
		for sid, set in pairs(ns.SETS or {}) do
			if not chosen[sid] then
				local bySlot = {}
				for _, it in ipairs(G.SetPieces(sid)) do
					local req = math.max(it.req, set.level or 0)
					local g = G.Groups(it, class, level)[1]
					if g and SET_GROUPS[g] and not used[g] and req <= level and ok(it) and G.Usable(it, class, level) then
						local ps = G.ItemScore(it, w)
						if not bySlot[g] or ps > bySlot[g].ps then bySlot[g] = { it = it, ps = ps } end
					end
				end
				local cand = {}
				for g, c in pairs(bySlot) do
					local list = picks[g] or {}
					local base = (g == "finger" or g == "trinket") and (list[2] or list[1]) or list[1]
					c.group, c.loss = g, (base and base.score or 0) - c.ps
					if base and base.item.id == c.it.id then c.loss = 0 end
					cand[#cand + 1] = c
				end
				table.sort(cand, function(a, b) return a.loss < b.loss end)
				local lost = 0
				for n = 1, #cand do
					lost = lost + cand[n].loss
					local bonus = n >= 2 and G.BonusScore(set, n, w, level) or 0
					local net = bonus - lost
					if bonus > 0 and net > 0.05 and (not best or net > best.net) then
						best = { sid = sid, set = set, n = n, bonus = bonus, net = net, cand = { unpack(cand, 1, n) } }
					end
				end
			end
		end
		if not best then break end
		chosen[best.sid] = true
		for _, c in ipairs(best.cand) do
			used[c.group] = true
			local list = picks[c.group] or {}
			for i = #list, 1, -1 do if list[i].item.id == c.it.id then table.remove(list, i) end end
			table.insert(list, 1, { item = c.it, score = c.ps + best.bonus / best.n, own = c.ps,
				set = best.set, setId = best.sid, setN = best.n, setBonus = best.bonus })
			picks[c.group] = list
		end
		picks.sets = picks.sets or {}
		table.insert(picks.sets, { set = best.set, id = best.sid, n = best.n, bonus = best.bonus })
	end
end

-- worn set pieces: id -> their share of the bonus you have on
function G.WornShares(w, level)
	local count, ids, out = {}, {}, {}
	if type(GetInventoryItemLink) ~= "function" then return out end
	for slot = 1, 19 do
		local okL, link = pcall(GetInventoryItemLink, "player", slot)
		local id = okL and type(link) == "string" and not U.Secret(link) and tonumber(link:match("item:(%d+)"))
		local it = id and G.ById(id)
		local sid = it and it.set
		if not sid then
			for s, set in pairs(ns.SETS or {}) do
				for _, pid in ipairs(set.pieces or {}) do if pid == id then sid = s end end
			end
		end
		if sid and ns.SETS and ns.SETS[sid] then
			ids[id] = sid
			count[sid] = (count[sid] or 0) + 1
		end
	end
	for id, sid in pairs(ids) do
		local n = count[sid]
		if n >= 2 then out[id] = G.BonusScore(ns.SETS[sid], n, w, level) / n end
	end
	return out
end
