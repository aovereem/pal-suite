-- Leveling for every class: what to train at each level and the big class quests.
--   NotePal's Tips tab shows it (ClassPal owns your class's tips there), and on each
--   level-up the training and any class quest go on your NotePal list. When you've
--   learned every spell of a level, its task ticks itself.
-- Works alone: without NotePal the window's Training tab still shows it all.
--
-- Trainer spells come from Forever's trainer lists (Trainer.lua, spell IDs only);
-- the game names them at run time. Spells you know are left out. Later ranks of
-- talent spells show only once you have the talent; book-only ranks are listed apart.
local _, ns = ...
local U = ns.U
local L = {}
ns.Leveling = L

local CLASS_NAME = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
L.CLASS_NAME = CLASS_NAME

function L.Known(id)
	for _, fn in ipairs({ rawget(_G, "IsPlayerSpell"), rawget(_G, "IsSpellKnown") }) do
		if type(fn) == "function" then
			local ok, v = pcall(fn, id)
			if ok and v == true then return true end
		end
	end
	return false
end

local names = {}
function L.SpellName(id)
	if names[id] then return names[id] end
	local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
	if type(get) == "function" then
		local ok, n = pcall(get, id)
		if ok and type(n) == "string" and n ~= "" and not U.Secret(n) then names[id] = n; return n end
	end
	return nil
end

-- What the game says you know under a name: the spell id of your best rank, true, or nil.
-- (The game answers only for your own spells.)
local function KnownByName(name)
	if not name then return nil end
	local get = (C_Spell and C_Spell.GetSpellInfo) or GetSpellInfo
	if type(get) ~= "function" then return nil end
	local ok, a, _, _, _, _, _, id = pcall(get, name)
	if not ok or a == nil or U.Secret(a) then return nil end
	if type(a) == "table" then return a.spellID or true end
	return id or true
end
local function KnownName(name) return KnownByName(name) ~= nil end

local function RaceOK(mask)
	if not mask then return true end
	if type(UnitRace) ~= "function" then return false end
	local ok, _, _, raceID = pcall(UnitRace, "player")
	if not ok or type(raceID) ~= "number" or U.Secret(raceID) or raceID < 1 then return false end
	return math.floor(mask / 2 ^ (raceID - 1)) % 2 == 1
end

-- per class: names a trainer starts you on (rank 1, no rank, passives), and every rank of each name
local starts, ranks = {}, {}
local function Build(class)
	if starts[class] then return end
	local s, r = {}, {}
	for _, list in pairs(ns.TRAINER and ns.TRAINER[class] or {}) do
		for _, row in ipairs(list) do
			local n = L.SpellName(row[1])
			if n then
				if (row[2] == nil or row[2] == 1 or type(row[2]) == "string") and not row[5] then s[n] = true end
				r[n] = r[n] or {}
				r[n][row[1]] = type(row[2]) == "number" and row[2] or 1
			end
		end
	end
	starts[class], ranks[class] = s, r
end
local function Starts(class) Build(class); return starts[class] end

-- Your best rank of a spell (0 = none). The game calls only your newest rank "known",
-- so older ranks count as known because a newer one is.
function L.KnownRank(class, name)
	Build(class)
	local list = ranks[class] and ranks[class][name]
	local best = 0
	for id, rk in pairs(list or {}) do
		if rk > best and L.Known(id) then best = rk end
	end
	local byName = KnownByName(name)
	if byName ~= nil then
		local rk = list and type(byName) == "number" and list[byName]
		best = math.max(best, rk or 1)
	end
	return best
end

-- Spells from your talent trees, by name (read from the game's talent frames).
local talentNames
function L.TalentNames()
	if talentNames then return talentNames end
	local t = {}
	if type(GetTalentInfo) == "function" and type(GetNumTalents) == "function" then
		local tabs = (type(GetNumTalentTabs) == "function" and U.Number(GetNumTalentTabs)) or 3
		for tab = 1, tabs do
			for i = 1, U.Number(GetNumTalents, tab) or 0 do
				local ok, name = pcall(GetTalentInfo, tab, i)
				if ok and type(name) == "string" and not U.Secret(name) then t[name] = true end
			end
		end
	end
	talentNames = t
	return t
end
ns.On("CHARACTER_POINTS_CHANGED", function() talentNames = nil end)

-- forget cached names (the game's language or data changed)
function L.Reset() wipe(names); wipe(starts); wipe(ranks); talentNames = nil end

local function Label(row)
	local name = L.SpellName(row[1]) or ("spell " .. row[1])
	if type(row[2]) == "number" and row[2] > 1 then return ("%s (Rank %d)"):format(name, row[2]) end
	return name
end
L.Label = Label

-- does this row apply to you (talent and race rules), ignoring "already known"
local function Fits(class, row)
	if not RaceOK(row[4]) then return false end
	local name = L.SpellName(row[1])
	-- a talent, or a spell a talent gives: only once you have it
	if row[5] or (name and L.TalentNames()[name]) then return KnownName(name) end
	if type(row[2]) == "number" and row[2] > 1 and name and not Starts(class)[name] then
		return KnownName(name) -- a talent's later rank
	end
	return true
end

-- already have it: this id, or this rank or better under the same name
function L.Has(class, row)
	if L.Known(row[1]) then return true end
	local name = L.SpellName(row[1])
	if not name then return false end
	return L.KnownRank(class, name) >= (type(row[2]) == "number" and row[2] or 1)
end

-- what to train at a level: { labels }, { book-only labels }, { spell ids to train },
-- { { id, name, rank, book, level } }
function L.At(level, class)
	class = class or U.Class()
	local train, books, ids, rows = {}, {}, {}, {}
	for _, row in ipairs(ns.TRAINER and class and ns.TRAINER[class] and ns.TRAINER[class][level] or {}) do
		if Fits(class, row) and not L.Has(class, row) then
			if row[3] then books[#books + 1] = Label(row) else train[#train + 1] = Label(row); ids[#ids + 1] = row[1] end
			rows[#rows + 1] = { id = row[1], name = L.SpellName(row[1]) or ("spell " .. row[1]),
				rank = type(row[2]) == "number" and row[2] or nil, book = row[3] and true or nil, level = level }
		end
	end
	return train, books, ids, rows
end

-- Class quests. Light: the ones every player of the class wants. faction = "Horde"/"Alliance"/nil.
L.QUESTS = {
	WARRIOR = {
		{ level = 10, text = "Defensive Stance: class quest from your warrior trainer." },
		{ level = 30, text = "Berserker Stance: class quest from a capital-city warrior trainer." },
	},
	PALADIN = {
		{ level = 12, text = "Redemption: class quest from your paladin trainer." },
		{ level = 40, text = "Summon Warhorse: your class mount. Ask your paladin trainer about the quest." },
		{ level = 60, text = "Summon Charger: epic class mount quest chain." },
	},
	HUNTER = {
		{ level = 10, text = "Tame a pet: class quest chain from your hunter trainer (you learn Tame Beast)." },
	},
	ROGUE = {
		{ level = 16, text = "Lockpicking: rogue class quest from your trainer (opens lockboxes)." },
		{ level = 20, text = "Poisons: class quest from your rogue trainer to learn Poisons." },
	},
	PRIEST = {
		{ level = 10, text = "Priest class quest: ask your priest trainer (racial spell)." },
	},
	SHAMAN = {
		{ level = 4, text = "Earth Totem: class quest from your shaman trainer." },
		{ level = 10, text = "Fire Totem: class quest from your shaman trainer." },
		{ level = 20, text = "Water Totem: class quest from your shaman trainer." },
		{ level = 30, text = "Air Totem: class quest from your shaman trainer." },
	},
	MAGE = {},
	WARLOCK = {
		{ level = 1, text = "Summon Imp: class quest from your starting-area warlock trainer." },
		{ level = 10, faction = "Horde", text = "Voidwalker quest: the Undercity version is the easy one (the Orgrimmar one sends you into Skull Rock)." },
		{ level = 10, faction = "Alliance", text = "Voidwalker quest: from the Stormwind or Ironforge warlock trainer." },
		{ level = 20, text = "Succubus (or Incubus) quest: ask a capital-city warlock trainer." },
		{ level = 30, text = "Felhunter quest: ask a capital-city warlock trainer." },
		{ level = 40, text = "Felsteed: your class mount. Ask your warlock trainer about the quest." },
		{ level = 50, text = "Inferno quest chain: ask your warlock trainer." },
		{ level = 60, text = "Dreadsteed epic mount quest chain." },
	},
	DRUID = {
		{ level = 10, text = "Bear Form: class quest from your druid trainer (to Moonglade and back)." },
		{ level = 16, text = "Aquatic Form: class quest from your druid trainer." },
	},
}

local function FactionFits(q) return not q.faction or q.faction == U.Faction() end
function L.Quests(class)
	local out = {}
	for i, q in ipairs(L.QUESTS[class or U.Class()] or {}) do
		if FactionFits(q) then out[#out + 1] = { level = q.level, text = q.text, key = "quest:" .. i } end
	end
	return out
end

local function TrainTask(level, spells)
	return ("When at a trainer, Train level %d spells: %s"):format(level, table.concat(spells, ", "))
end
L.TrainTask = TrainTask

-- Lines for NotePal's Tips tab: { text, add = task text, head = true }
function L.Tips(level)
	local class = U.Class()
	local cname = CLASS_NAME[class] or "Class"
	local out = {}
	local function Head(t) out[#out + 1] = { text = t, head = true } end
	local function Item(t, add) out[#out + 1] = { text = t, add = add } end
	Head(cname .. " training |cff888888(ClassPal)|r")
	local now = {}
	for lv = 1, level do
		for _, n in ipairs((L.At(lv, class))) do now[#now + 1] = n end
	end
	if #now > 0 then Item("Train now: " .. table.concat(now, ", "), TrainTask(level, now)) end
	for lv = level + 1, math.min(U.MaxLevel(), level + 2) do
		local t = L.At(lv, class)
		if #t > 0 then Item(("At %d: %s"):format(lv, table.concat(t, ", "))) break end
	end
	local books = {}
	for lv = math.max(1, level - 4), level do
		for _, n in ipairs(select(2, L.At(lv, class))) do books[#books + 1] = n end
	end
	if #books > 0 then Item("Spell books you can use: " .. table.concat(books, ", ")) end
	local any
	for _, q in ipairs(L.Quests(class)) do
		if q.level <= level + 4 and q.level >= level - 6 then
			if not any then Head(cname .. " quests |cff888888(ClassPal)|r"); any = true end
			local tag = q.level <= level and "|cff40ff40Ready|r " or ("|cffaaaaaaAt %d|r "):format(q.level)
			Item(tag .. q.text, q.text)
		end
	end
	return out
end

local function API()
	local np = rawget(_G, "NotePalAPI")
	if type(np) == "table" and type(np.Set) == "function" then return np end
end

-- On level-up: the training (reminds you at the trainer) and class quests go on the list.
function L.OnLevel(level)
	local api = API()
	if not api or (ns.db and ns.db.trainTasks == false) then return end
	local spells = L.At(level)
	if #spells > 0 then
		api.Set("ClassPal", "train:" .. level, { text = TrainTask(level, spells), note = "New spells at your class trainer." })
	end
	for _, q in ipairs(L.Quests()) do
		if q.level == level then api.Set("ClassPal", q.key, { text = q.text, note = "Class quest." }) end
	end
end

-- Ticks "Train level N" tasks once every spell of that level is learned.
function L.TickTrained()
	local api = API()
	if not (api and type(api.Get) == "function") then return end
	for lv = 1, U.Level() do
		local t = api.Get("ClassPal", "train:" .. lv)
		if t and not t.done and #(L.At(lv)) == 0 then api.Set("ClassPal", "train:" .. lv, { done = true }) end
	end
end

function L.Init()
	local api = API()
	local class = U.Class()
	if api and type(api.RegisterTips) == "function" and class then
		api.RegisterTips("ClassPal", L.Tips, { class = class })
	end
end

ns.On("PLAYER_LEVEL_UP", function(level)
	L.OnLevel(tonumber(level) or U.Level())
end)
local pending
ns.On("SPELLS_CHANGED", function()
	if pending then return end
	pending = true
	local function run() pending = false; U.Guard("training tasks", L.TickTrained) end
	if C_Timer and C_Timer.After then C_Timer.After(2, run) else run() end
end)
