-- DropPal creature data: what a creature casts, what it's immune to, what it drops, its journal facts, and what
-- you've looted from it. The journal window (Journal.lua) shows it.
-- Data: Enemies.lua (built by tools/build_enemies.py), plus spells you've
-- seen it cast yourself (learned live from UNIT_SPELLCAST_* on your target and nameplates, saved per creature in DropPalDB.seen).
-- The game gives addons no spell list or loot table for a creature, so everything here comes from that data.
local _, ns = ...
local E = {}
ns.Enemy = E

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end
local function Bit(mask, n) return math.floor((mask or 0) / 2 ^ n) % 2 == 1 end

---------------------------------------------------------------------------
-- Which creature is this unit?
---------------------------------------------------------------------------

-- "Creature-0-5250-1-37-7118-0000123456" -> 7118. Nil for players, pets, or when the game hides the GUID.
function E.NpcId(unit)
	local ok, guid = Call(UnitGUID, unit)
	if not ok or type(guid) ~= "string" or Secret(guid) then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end

local byName
local function IdFromName(name)
	if type(name) ~= "string" or Secret(name) or not ns.enemies then return nil end
	if not byName then
		byName = {}
		for id, raw in pairs(ns.enemies) do
			local n = raw:match("^([^|]*)")
			-- several creatures share a name: keep the one with the most data
			if n ~= "" and (not byName[n] or #raw > #ns.enemies[byName[n]]) then byName[n] = id end
		end
	end
	return byName[name]
end

function E.IdByName(name) return IdFromName(name) end
-- id, how it was found ("guid" / "name"), or nil + reason
function E.Identify(unit)
	local id = E.NpcId(unit)
	if id then return id, "guid" end
	local name = UnitName(unit)
	if Secret(name) then return nil, "hidden" end
	id = IdFromName(name)
	if id then return id, "name" end
	return nil, "unknown"
end

---------------------------------------------------------------------------
-- Reading the data line
---------------------------------------------------------------------------

local SCHOOLS = { [0] = "Physical", "Holy", "Fire", "Nature", "Frost", "Shadow", "Arcane" }
-- bit n-1 of the mechanic mask = mechanic n; only the ones a player can act on
local MECHANICS = { [1] = "Charm", [2] = "Disorient", [3] = "Disarm", [5] = "Fear", [7] = "Root", [9] = "Silence",
	[10] = "Sleep", [11] = "Snare", [12] = "Stun", [13] = "Freeze", [14] = "Incapacitate", [15] = "Bleed",
	[17] = "Polymorph", [18] = "Banish", [23] = "Horror", [25] = "Interrupt", [26] = "Daze", [29] = "Sap" }
local RESISTS = { "Fire", "Nature", "Frost", "Shadow", "Arcane", "Holy" }

local cache = {}
function E.ClearCache() cache = {} end
function E.Get(id)
	if cache[id] ~= nil then return cache[id] or nil end
	local raw = ns.enemies and ns.enemies[id]
	if not raw then cache[id] = false; return nil end
	local f = {}
	for part in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = part end
	local name, sp, dr, w, school, mech, res, coin = f[1], f[2], f[3], f[4], f[5], f[6], f[7], f[8]
	local d = { id = id, name = name, spells = {}, drops = {}, world = w == "w", coin = tonumber(coin) or 0,
		level = f[9] ~= "" and f[9] or nil, rank = tonumber(f[10]), ctype = tonumber(f[11]), zone = f[12] ~= "" and f[12] or nil,
		health = f[13] ~= "" and f[13] or nil, armor = tonumber(f[14]), hit = f[15] ~= "" and f[15] or nil, speed = tonumber(f[16]) }
	for s in (sp or ""):gmatch("[^,]+") do
		local sid, f = s:match("^(%d+)(f?)$")
		if sid then d.spells[#d.spells + 1] = { id = tonumber(sid), forever = f == "f" } end
	end
	for s in (dr or ""):gmatch("[^,]+") do
		local it, pct, rest = s:match("^(%d+):([%d%.e%-]+)(.*)$")
		if it then
			d.drops[#d.drops + 1] = { id = tonumber(it), pct = tonumber(pct), quest = rest:find(":q", 1, true) ~= nil,
				kills = tonumber(rest:match(":n(%d+)")), count = tonumber(rest:match(":x([%d%.]+)")) or 1 }
		end
	end
	-- Forever's own dungeons: where only "seen dropping" is known, your guild's pooled kills give the chance
	local GL = ns.GuildLoot
	if GL and GL.Chance then
		local unknown, have = #d.drops == 0, {}
		for _, dr in ipairs(d.drops) do
			have[dr.id] = true
			if dr.pct < 0 then
				unknown = true
				local c, k = GL.Chance(id, dr.id)
				if c then dr.pct, dr.guild = c, k end
			end
		end
		local k, items = GL.Pooled(id)
		if unknown and k >= GL.MIN_KILLS and select(3, GL.Pooled(id)) > 0 then
			for it, c in pairs(items) do
				if not have[it] then d.drops[#d.drops + 1] = { id = it, pct = c / k * 100, guild = k, count = 1 } end
			end
		end
	end
	local immune = {}
	school = tonumber(school)
	if school then for b = 0, 6 do if Bit(school, b) then immune[#immune + 1] = SCHOOLS[b] end end end
	mech = tonumber(mech)
	if mech then for m = 1, 29 do if MECHANICS[m] and Bit(mech, m - 1) then immune[#immune + 1] = MECHANICS[m] end end end
	d.immune = immune
	d.resists = {}
	local i = 0
	for v in (res or ""):gmatch("[^,]+") do
		i = i + 1
		local n = tonumber(v)
		if n and n > 0 and RESISTS[i] then d.resists[#d.resists + 1] = RESISTS[i] .. " " .. n end
	end
	cache[id] = d
	return d
end

---------------------------------------------------------------------------
-- Learning what creatures cast (your target and nameplates)
---------------------------------------------------------------------------

local function Learn(unit, spellID)
	if type(unit) ~= "string" or not (unit == "target" or unit == "focus" or unit:find("^nameplate")) then return end
	if spellID == nil or Secret(spellID) or type(spellID) ~= "number" then return end
	local okP, isPlayer = Call(UnitPlayerControlled, unit)
	if not okP or Secret(isPlayer) or isPlayer then return end
	local id = E.NpcId(unit)
	if not id or not ns.db then return end
	ns.db.seen = ns.db.seen or {}
	local t = ns.db.seen[id] or {}
	ns.db.seen[id] = t
	if not t[spellID] then
		local n = 0
		for _ in pairs(t) do n = n + 1 end
		if n >= 24 then return end
		t[spellID] = true
		if E.onLearn then E.onLearn(id) end
	end
end

local learner = CreateFrame("Frame")
for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START" }) do
	pcall(learner.RegisterEvent, learner, ev)
end
learner:SetScript("OnEvent", function(_, _, unit, _, spellID)
	local ok, err = pcall(Learn, unit, spellID)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end)

-- the data's spells, then ones you saw that the data doesn't have
function E.Spells(d, id)
	local list, have = {}, {}
	for _, s in ipairs(d and d.spells or {}) do list[#list + 1] = s; have[s.id] = true end
	local seen = ns.db and ns.db.seen and ns.db.seen[id]
	if seen then
		local extra = {}
		for sid in pairs(seen) do
			if have[sid] then
				for _, s in ipairs(list) do if s.id == sid then s.you = true end end
			else
				extra[#extra + 1] = { id = sid, you = true }
			end
		end
		table.sort(extra, function(a, b) return a.id < b.id end)
		for _, s in ipairs(extra) do list[#list + 1] = s end
	end
	return list
end

---------------------------------------------------------------------------
-- Game lookups
---------------------------------------------------------------------------

local function SpellInfo(id)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, id)
		if ok and type(info) == "table" then return info.name, info.iconID end
	end
	if GetSpellInfo then
		local ok, name, _, icon = pcall(GetSpellInfo, id)
		if ok then return name, icon end
	end
end

local function ItemInfo(id)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name, link, quality, _, _, _, _, _, _, icon = Call(fn, id)
	if not ok or not name then
		PalTip.Ask(id)
		local okI, ic = Call((C_Item and C_Item.GetItemIconByID) or GetItemIcon, id)
		return nil, nil, nil, okI and ic or 134400
	end
	return name, link, quality, icon
end

local function QualityHex(q)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c and c.hex then return c.hex end
	return "|cffffffff"
end

function E.Pct(p)
	if p < 0 then return "unknown" end -- seen dropping, chance not known yet
	if p >= 99.95 then return "100%" end
	if p >= 10 then return ("%d%%"):format(math.floor(p + 0.5)) end
	if p >= 1 then return ("%.1f%%"):format(p) end
	return ("%.2f%%"):format(p)
end

---------------------------------------------------------------------------
-- Gold per kill and per hour
---------------------------------------------------------------------------

local AH_CUT = 0.95   -- the auction house keeps 5% of a sale

-- what one of an item is worth to you, and where that number comes from
function E.ItemValue(id)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name, _, _, _, _, _, _, _, _, _, sell, _, _, bind = Call(fn, id)
	if not ok or not name then return nil end
	sell = (type(sell) == "number" and sell > 0) and sell or 0
	local ah
	if bind ~= 1 and CashPalAPI and CashPalAPI.AuctionPrice then
		local okA, v = pcall(CashPalAPI.AuctionPrice, id)
		if okA and type(v) == "number" and v > 0 then ah = math.floor(v * AH_CUT) end
	end
	if ah and ah > sell then return ah, "auction" end
	return sell, sell > 0 and "vendor" or "none"
end

-- expected copper per kill: coin + every listed drop's chance x average stack x value.
-- Quest items and random world drops aren't counted. Returns total, coin, { {id, value} ... }, items still loading
function E.Value(d)
	if not d then return 0, 0, {}, 0 end
	local parts, loading, total = {}, 0, d.coin or 0
	for _, it in ipairs(d.drops) do
		if not it.quest and it.pct >= 0 then
			local v = E.ItemValue(it.id)
			if v == nil then
				loading = loading + 1
			elseif v > 0 then
				local ev = it.pct / 100 * (it.count or 1) * v
				total = total + ev
				parts[#parts + 1] = { id = it.id, value = ev }
			end
		end
	end
	table.sort(parts, function(a, b) return a.value > b.value end)
	return total, d.coin or 0, parts, loading
end

-- your kill pace, from the corpses you loot (the game's combat log is closed to addons on Forever)
local kills = {}   -- times of looted kills, last 30 minutes
local counted = {} -- corpse GUIDs already counted
local WINDOW = 30 * 60

local function Looted()
	local now = GetTime()
	local n, guids = 0, {}
	local slots = (GetNumLootItems and GetNumLootItems()) or 0
	local store = ns.db and ns.db
	if store then store.looted = store.looted or {} end
	local function Npc(g) local kind, _, _, _, _, nid = strsplit("-", g); return (kind == "Creature" or kind == "Vehicle") and tonumber(nid) or nil end
	for slot = 1, slots do
		local info = { pcall(GetLootSourceInfo, slot) }
		local okL, link = pcall(GetLootSlotLink, slot)
		local item = okL and type(link) == "string" and not Secret(link) and tonumber(link:match("item:(%d+)"))
		for i = 2, #info, 2 do
			local g = info[i]
			if type(g) == "string" and not Secret(g) and (g:find("^Creature") or g:find("^Vehicle")) then
				local nid = Npc(g)
				local rec = store and nid and store.looted[nid]
				if store and nid and not rec then rec = { k = 0, i = {} }; store.looted[nid] = rec end
				if not counted[g] then
					counted[g] = true; guids[#guids + 1] = g
					if rec then rec.k = rec.k + 1 end
				end
				if rec and item and not counted[g .. "/" .. item] then
					counted[g .. "/" .. item] = true
					local q = tonumber(info[i + 1]) or 1
					if Secret(info[i + 1]) then q = 1 end
					rec.i[item] = (rec.i[item] or 0) + q
				end
			end
		end
	end
	n = #guids
	local hidden = false
	if slots > 0 and n == 0 then
		-- the game hid who the loot came from: count the window unless it's a chest, node or fish
		local okS, src = pcall(GetLootSourceInfo, 1)
		if not okS or src == nil or Secret(src) then n = 1; hidden = true end
	end
	-- inside a dungeon the game hides the corpse: the first such loot window after a boss fight is that boss's
	local b = E.boss
	if hidden and store and b and not b.used and now - b.t < 120 then
		b.used = true
		local rec = store.looted[b.id] or { k = 0, i = {} }
		store.looted[b.id] = rec
		rec.k = rec.k + 1
		for slot = 1, slots do
			local okL, link = pcall(GetLootSlotLink, slot)
			local item = okL and type(link) == "string" and not Secret(link) and tonumber(link:match("item:(%d+)"))
			if item then
				local okQ, _, _, q = pcall(GetLootSlotInfo, slot)
				q = (okQ and type(q) == "number" and not Secret(q) and q > 0) and q or 1
				rec.i[item] = (rec.i[item] or 0) + q
			end
		end
		cache[b.id] = nil
	end
	if (#guids > 0 or hidden) and ns.GuildLoot then ns.GuildLoot.Publish() end
	for _ = 1, n do kills[#kills + 1] = now end
	while kills[1] and now - kills[1] > WINDOW do table.remove(kills, 1) end
	if n > 0 and E.onKill then E.onKill() end
end

local looter = CreateFrame("Frame")
pcall(looter.RegisterEvent, looter, "LOOT_OPENED")
looter:SetScript("OnEvent", function()
	local ok, err = pcall(Looted)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end)

-- kills per hour and how many kills that's from; nil until there are 3 in the last 30 minutes
function E.Pace()
	local now = GetTime()
	while kills[1] and now - kills[1] > WINDOW do table.remove(kills, 1) end
	if #kills < 3 then return nil, #kills end
	local span = math.max(now - kills[1], 60)
	return #kills * 3600 / span, #kills, span
end

local function Money(c)
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(c or 0, true) end
	c = math.floor((c or 0) + 0.5)
	local g, s, cc = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
	local out = {}
	if g > 0 then out[#out + 1] = ("|cffffd100%dg|r"):format(g) end
	if s > 0 then out[#out + 1] = ("|cffc7c7cf%ds|r"):format(s) end
	if (cc > 0 and g == 0) or #out == 0 then out[#out + 1] = ("|cffeda55f%dc|r"):format(cc) end
	return table.concat(out, " ")
end
E.Money = Money

---------------------------------------------------------------------------
-- Journal facts in words
---------------------------------------------------------------------------

E.TYPES = { "Beast", "Dragonkin", "Demon", "Elemental", "Giant", "Undead", "Humanoid", "Critter", "Mechanical", nil, "Totem" }
E.RANKS = { [0] = nil, "Elite", "Rare Elite", "Boss", "Rare" }

-- zone text: an index into ns.enemyZones, or "m<uiMap>" for a Forever-only place the game can name
function E.ZoneName(z)
	if not z then return nil end
	local map = z:match("^m(%d+)$")
	if map then
		local ok, info = Call(C_Map and C_Map.GetMapInfo, tonumber(map))
		return ok and type(info) == "table" and info.name or nil
	end
	return ns.enemyZones and ns.enemyZones[tonumber(z)]
end

E.SpellInfo = SpellInfo
E.ItemInfo = ItemInfo
E.QualityHex = QualityHex

-- every creature that drops an item, best chance first: { { id, pct, quest, kills }, ... } (built once, on first use)
local dropIndex
function E.DroppedBy(item)
	if not dropIndex then
		dropIndex = {}
		for id, raw in pairs(ns.enemies or {}) do
			local dr = raw:match("^[^|]*|[^|]*|([^|]*)")
			for it, pct, rest in (dr or ""):gmatch("(%d+):([%d%.e%-]+)([^,]*)") do
				it = tonumber(it)
				local t = dropIndex[it] or {}
				dropIndex[it] = t
				t[#t + 1] = { id = id, pct = tonumber(pct), quest = rest:find(":q", 1, true) ~= nil, kills = tonumber(rest:match(":n(%d+)")) }
			end
		end
		for _, t in pairs(dropIndex) do table.sort(t, function(a, b) return a.pct > b.pct end) end
	end
	return dropIndex[item] or {}
end

-- a boss fight in your dungeon just ended in a kill: its loot window is coming
function E.SetBoss(id) E.boss = id and { id = id, t = GetTime() } or nil end

-- what you've looted from this kind of creature: kills, { [itemID] = count }
function E.Looted(id)
	local l = ns.db and ns.db.looted and ns.db.looted[id]
	if not l then return 0, {} end
	return l.k or 0, l.i or {}
end
