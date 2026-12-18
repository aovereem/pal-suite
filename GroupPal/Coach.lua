-- The run coach: one plan for the dungeon you're in (or about to run), put together from the Pals you have.
--   MapPal   -> the boss route in order, quest marks for the whole party on its dungeon map
--   DropPal  -> what each boss drops and what the creatures there cast (pull warnings)
--   QuestPal/MapPal quest data -> which quests have something to do at which boss
--   party members' GroupPal (Share.lua) -> their quests and the drops that are upgrades for them
-- Every link is optional; with none of them it still lists the party's shared quests and upgrades.
local _, ns = ...
local C = {}
ns.Coach = C
local D = ns.Data

local GREY, GOLD, GREEN, BLUE = "|cff9d9d9d", "|cffffd100", "|cff55ff55", "|cff80ccff"
local function S() return ns.db.settings end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if not r[1] or Secret(r[2]) then return nil end
	return select(2, unpack(r))
end
local function Global(name) local t = rawget(_G, name); return type(t) == "table" and t or nil end
local function Api(g, fn) local t = Global(g); return t and type(t[fn]) == "function" and t or nil end
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

---------------------------------------------------------------------------
-- What creatures cast, sorted into the few things a group should plan for. Order = how much it matters.
---------------------------------------------------------------------------
C.DANGER = {
	{ key = "cc", label = "Takes control of players", short = "mind control",
		words = { "polymorph", "hex", "sleep", "charm", "domination", "dominate", "mind control", "seduction", "banish" },
		advice = "Dispel it, or kill the caster first. A controlled player attacks the group." },
	{ key = "fear", label = "Fears", short = "fear",
		words = { "fear", "terrify", "howl", "scream", "panic", "horrify", "intimidating shout" },
		advice = "Fight with your backs to a wall, away from other packs, so nobody runs into more enemies." },
	{ key = "heal", label = "Heals its friends", short = "heals",
		words = { "heal", "renew", "mend", "holy light", "rejuvenation", "regrowth", "healing wave" },
		advice = "Interrupt the heals or kill this one first." },
	{ key = "adds", label = "Calls more enemies", short = "adds",
		words = { "summon", "raise", "animate", "call of", "call for help", "reinforcement" },
		advice = "Kill it quickly, or be ready to pick up the extra enemies." },
	{ key = "aoe", label = "Hits everyone near it", short = "area damage",
		words = { "volley", "nova", "explosion", "blast wave", "flamestrike", "chain lightning", "thunderclap", "war stomp",
			"whirlwind", "cleave", "consecration", "blizzard", "rain of fire", "hellfire", "earthquake", "shockwave", "fire nova", "arcane explosion" },
		advice = "Spread out or keep out of melee range if you're not the tank." },
	{ key = "silence", label = "Silences casters", short = "silence",
		words = { "silence", "counterspell", "spell lock", "pummel", "shield bash", "kick" },
		advice = "Casters and healers: stay out of its reach, or expect a few seconds without spells." },
	{ key = "knock", label = "Knocks players back", short = "knockback",
		words = { "knock away", "knockback", "knock back", "wing buffet", "smite slam" },
		advice = "Tank with a wall behind you so you don't get thrown into another pack." },
	{ key = "mana", label = "Burns mana", short = "mana burn",
		words = { "mana burn", "drain mana", "mana drain", "mana tap" },
		advice = "Healer: stand back and watch your mana. Kill it early." },
	{ key = "dispel", label = "Poison, disease or curse", short = "debuffs",
		words = { "poison", "venom", "sting", "plague", "disease", "fever", "rot", "curse", "corruption", "infected" },
		advice = "Bring cures: Cure Poison, Cure/Abolish Disease, Remove Curse, or potions." },
	{ key = "enrage", label = "Goes into a rage", short = "enrage",
		words = { "frenzy", "enrage", "berserk", "bloodlust" },
		advice = "Save your strong moves and heals for when it rages. Hunters can Tranquilizing Shot it." },
}
local BY_KEY = {}
for i, d in ipairs(C.DANGER) do d.rank = i; BY_KEY[d.key] = d end

-- spell name -> danger entry or nil
function C.Danger(spellName)
	if type(spellName) ~= "string" or Secret(spellName) then return nil end
	local l = spellName:lower()
	for _, d in ipairs(C.DANGER) do
		for _, w in ipairs(d.words) do
			if l:find(w, 1, true) then return d end
		end
	end
end

-- a creature's dangers: { key -> { danger, spells = { names } } }
local function Dangers(cr)
	local out = {}
	for _, s in ipairs(cr.spells or {}) do
		local d = C.Danger(s.name)
		if d then
			out[d.key] = out[d.key] or { danger = d, spells = {}, ids = {} }
			table.insert(out[d.key].spells, s.name)
			if s.id then table.insert(out[d.key].ids, s.id) end
		end
	end
	return out
end

local function NameIs(stop, name)
	return stop == name or (stop and name and stop:find(name, 1, true)) and true or false
end

---------------------------------------------------------------------------
-- Which dungeon we coach: the one you're in, else the one you picked in the Run tab
---------------------------------------------------------------------------
function C.Here()
	local inside, kind = Safe(IsInInstance)
	if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
	local name, _, _, _, _, _, _, map = Safe(GetInstanceInfo)
	return tonumber(map), name
end

-- map id, name, inside
function C.Target()
	local map, name = C.Here()
	if map then
		local d = D.DungeonByMap(map)
		return map, d and d.name or name, true
	end
	local pick = ns.db.coachMap
	if pick then
		local d = D.DungeonByMap(pick)
		return pick, d and d.name or ns.db.coachName or ("dungeon " .. pick), false
	end
end

function C.Pick(map, name)
	ns.db.coachMap, ns.db.coachName = map, name
	C.Changed()
	ns.Share.Ask(map)
end

---------------------------------------------------------------------------
-- Your own quests and upgrades for a dungeon (what Share sends to the party)
---------------------------------------------------------------------------
local function QL() return rawget(_G, "C_QuestLog") end

local function IsComplete(id)
	local q = QL()
	return q and type(q.IsComplete) == "function" and Safe(q.IsComplete, id) and true or false
end

-- { [questID] = complete } quests in your log that belong to this dungeon: under its header in your log, or known
-- to MapPal's dungeon quest data
function C.MyQuests(map)
	local out = {}
	local q = QL()
	if not (map and q and q.GetNumQuestLogEntries and q.GetInfo) then return out end
	local mp = Api("MapPalAPI", "DungeonQuestIDs")
	local known = mp and Safe(mp.DungeonQuestIDs, map) or {}
	local under = false
	local n = Safe(q.GetNumQuestLogEntries) or 0
	for i = 1, n do
		local info = Safe(q.GetInfo, i)
		if type(info) == "table" then
			if info.isHeader then
				local d = D.Dungeon(info.title)
				under = d ~= nil and d.map == map
			elseif info.questID and (under or known[info.questID]) then
				out[info.questID] = IsComplete(info.questID)
			end
		end
	end
	return out
end

-- the dungeon's creatures from DropPal, tried under each of its names
local function Creatures(map, names)
	local dp = Api("DropPalAPI", "Dungeon")
	if not dp then return nil end
	for _, n in ipairs(names) do
		if n then
			local list = Safe(dp.Dungeon, n)
			if list and #list > 0 then return list end
		end
	end
end

local function ItemLevel(id)
	local _, _, _, ilvl = Safe(GetInfo, id)
	return ilvl
end

-- is this item an upgrade for you? "bis" (on your best-in-slot list and better than what you wear), "up", or nil
function C.UpgradeFor(id)
	local wl = Api("WarlockPalAPI", "BisFor")
	if wl then
		local b = Safe(wl.BisFor, id)
		if type(b) == "table" and not b.worn and (b.gain or 0) > 0 then return "bis" end
	end
	local name, _, quality, ilvl, req, _, _, _, equipLoc, _, _, classID, sub = Safe(GetInfo, id)
	if not name then ns.U.Ask(id); return nil end
	if (quality or 0) < 2 or not equipLoc or equipLoc == "" or not D.SLOTS[equipLoc] then return nil end
	local _, class = Safe(UnitClass, "player")
	local level = Safe(UnitLevel, "player") or 60
	if req and req > level + 2 then return nil end
	local _, fits = ns.Loot.Fits(class, level, equipLoc, classID, sub)
	if not fits then return nil end
	local have = ns.Loot.Equipped(equipLoc)
	if have and ilvl and ilvl > have then return "up" end
end

-- how much an item is worth to you, for ranking: kind, score, short text ("best-in-slot", "+8 item level")
function C.UpgradeSize(id)
	local wl = Api("WarlockPalAPI", "BisFor")
	if wl then
		local b = Safe(wl.BisFor, id)
		if type(b) == "table" and not b.worn and (b.gain or 0) > 0 then
			local pct = tonumber(b.pct)
			return "bis", 1000 + (pct or b.gain or 0), pct and ("best-in-slot, +%d%%"):format(math.floor(pct + 0.5)) or "best-in-slot", "BiS"
		end
	end
	if C.UpgradeFor(id) ~= "up" then return nil end
	local _, _, _, ilvl, _, _, _, _, equipLoc = Safe(GetInfo, id)
	local have = ns.Loot.Equipped(equipLoc) or 0
	local d = (ilvl or 0) - have
	if have == 0 then return "up", 500, "empty slot", "new" end
	return "up", d, ("+%d item level"):format(d), "+" .. d
end

---------------------------------------------------------------------------
-- The plan
---------------------------------------------------------------------------
local cache, stamp = nil, 0
function C.Changed()
	stamp = stamp + 1
	C.PushMap()
	if ns.Window and ns.Window.RefreshSoon then ns.Window.RefreshSoon() end
end

-- the dungeon's creatures, from DropPal, under any of the dungeon's names
function C.Creatures(map, name)
	local here = C.Here() == map and select(2, C.Here()) or nil
	local names = {}
	for _, n in pairs({ name, here, ns.db.coachName }) do names[#names + 1] = n end
	local dd = D.DungeonByMap(map)
	for _, n in ipairs(dd and dd.names or {}) do names[#names + 1] = n; names[#names + 1] = (n:gsub("^The ", "")) end
	return Creatures(map, names)
end

-- the route's stops (MapPal) or, without MapPal, DropPal's named creatures that drop loot
local function Stops(map, creatures)
	local mp = Api("MapPalAPI", "DungeonRun")
	local run = mp and Safe(mp.DungeonRun, map)
	if run and #run.stops > 0 then return run.stops, run.name, true end
	local out = {}
	for _, cr in ipairs(creatures or {}) do
		if cr.named and (cr.rank == 1 or cr.rank == 3) and #(cr.drops or {}) > 0 then
			out[#out + 1] = { name = cr.name, quests = {} }
		end
	end
	return out, nil, false
end

-- for one item and one party member without GroupPal: does it fit their class? (armor of their best type, weapons)
local function FitsClass(id, class, level)
	local _, _, _, equipLoc, _, classID, sub = Safe(GetInstant, id)
	if not equipLoc or equipLoc == "" or D.ANYONE[equipLoc] then return false end
	local _, fits = ns.Loot.Fits(class, level, equipLoc, classID, sub)
	return fits
end

-- the party as the coach sees it: { { name, class, level, unit, me, shared = Share entry or nil } }
function C.Party(map)
	local shared = ns.Share.For(map)
	local out = {}
	for _, unit in ipairs(ns.Party.Units()) do
		local name = Safe(UnitName, unit)
		if name then
			local _, class = Safe(UnitClass, unit)
			out[#out + 1] = { name = name, class = class, level = Safe(UnitLevel, unit) or 60, unit = unit, me = unit == "player", shared = shared[name] }
		end
	end
	return out
end

local function QuestTitle(id)
	local q = QL()
	local t = q and q.GetTitleForQuestID and Safe(q.GetTitleForQuestID, id)
	return t or ("quest " .. id)
end

-- { map, name, inside, stops = { { name, quests, loot = { {id, who = {{name, class, kind}}} }, dangers = {key->...} } },
--   trash = { { danger, mobs = { names } } }, party, quests = { {name, class, list = {qid -> complete}} },
--   haveMap, haveDrops }
function C.Plan()
	local map, name, inside = C.Target()
	if not map then return nil end
	if cache and cache.stamp == stamp and cache.map == map and (GetTime and GetTime() or 0) - cache.t < 5 then return cache.plan end
	local creatures = C.Creatures(map, name)
	local stops, runName, haveMap = Stops(map, creatures)
	local plan = { map = map, name = runName or name, inside = inside, stops = {}, trash = {}, haveMap = haveMap, haveDrops = creatures ~= nil, creatures = creatures or {} }
	plan.party = C.Party(map)
	local mine = C.MyQuests(map)
	plan.quests = {}
	for _, p in ipairs(plan.party) do
		local list = p.me and mine or (p.shared and p.shared.quests) or nil
		plan.quests[#plan.quests + 1] = { name = p.name, class = p.class, list = list, me = p.me }
	end
	local isStop = {}
	for i, st in ipairs(stops) do
		local s = { name = st.name, n = i, quests = st.quests or {}, note = st.note, event = st.event, rare = st.rare, loot = {}, dangers = {} }
		for _, cr in ipairs(creatures or {}) do
			if NameIs(st.name, cr.name) then
				isStop[cr.id] = true
				for k, v in pairs(Dangers(cr)) do s.dangers[k] = v end
				for _, dr in ipairs(cr.drops or {}) do
					if (dr.pct or 0) >= 1 or (dr.pct or 0) < 0 then -- below 0: seen dropping, chance unknown
						local who = {}
						for _, p in ipairs(plan.party) do
							local kind
							if p.me then kind = C.UpgradeFor(dr.id)
							elseif p.shared then kind = p.shared.ups[dr.id]
							elseif FitsClass(dr.id, p.class, p.level) then kind = "fits" end
							if kind then who[#who + 1] = { name = p.name, class = p.class, kind = kind, me = p.me } end
						end
						local anyUp = false
						for _, w in ipairs(who) do if w.kind == "bis" or w.kind == "up" then anyUp = true end end
						if #who > 0 then s.loot[#s.loot + 1] = { id = dr.id, pct = dr.pct, who = who, anyUp = anyUp } end
					end
				end
			end
		end
		plan.stops[i] = s
	end
	-- trash: everything that isn't on the route, grouped by danger
	local byKey = {}
	for _, cr in ipairs(creatures or {}) do
		if not isStop[cr.id] and not (cr.named and #(cr.drops or {}) > 0 and (cr.rank == 1 or cr.rank == 3)) then
			for k, v in pairs(Dangers(cr)) do
				local t = byKey[k]
				if not t then t = { danger = BY_KEY[k], mobs = {}, seen = {}, ids = {} }; byKey[k] = t; plan.trash[#plan.trash + 1] = t end
				if #t.ids == 0 and v.ids[1] then t.ids[1] = v.ids[1] end
				if not t.seen[cr.name] then t.seen[cr.name] = true; t.mobs[#t.mobs + 1] = cr.name end
			end
		end
	end
	table.sort(plan.trash, function(a, b) return a.danger.rank < b.danger.rank end)
	for _, t in ipairs(plan.trash) do table.sort(t.mobs) end
	cache = { stamp = stamp, map = map, t = GetTime and GetTime() or 0, plan = plan }
	return plan
end

-- the drops of the route's bosses: { [itemID] = true }
function C.BossDrops(map)
	local creatures = C.Creatures(map)
	local stops = Stops(map, creatures)
	local out = {}
	for _, st in ipairs(stops) do
		for _, cr in ipairs(creatures or {}) do
			if NameIs(st.name, cr.name) then
				for _, dr in ipairs(cr.drops or {}) do if (dr.pct or 0) >= 1 or (dr.pct or 0) < 0 then out[dr.id] = true end end
			end
		end
	end
	return out
end

-- { [itemID] = "bis" | "up" } boss drops that are upgrades for you
function C.MyUpgrades(map)
	local out = {}
	for id in pairs(C.BossDrops(map)) do
		local k = C.UpgradeFor(id)
		if k then out[id] = k end
	end
	return out
end

-- MapPal's dungeon map shows the party's quests too
function C.PushMap()
	local mp = Api("MapPalAPI", "SetGroupQuests")
	local map = C.Target()
	if not (mp and map) then return end
	local list = {}
	for name, m in pairs(ns.Share.For(map)) do
		for q, done in pairs(m.quests or {}) do
			local e = list[q]
			if not e then e = { who = name, complete = done }; list[q] = e
			else e.who = e.who .. ", " .. name; e.complete = e.complete and done end
		end
	end
	pcall(mp.SetGroupQuests, map, list)
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
local KIND_TEXT = { bis = GREEN .. "best-in-slot|r", up = GREEN .. "upgrade|r", fits = GREY .. "fits|r" }
local function ItemLabel(id)
	local name, _, quality, _, _, _, _, _, _, icon = Safe(GetInfo, id)
	if not name then ns.U.Ask(id) end
	return ns.Kit.ItemText(id, name or ns.U.ItemName(id), quality, icon), quality
end

local function Who(list, kinds)
	local out = {}
	for _, w in ipairs(list) do
		if not kinds or kinds[w.kind] then out[#out + 1] = D.ClassText(w.me and "You" or w.name, w.class) end
	end
	return out
end

-- a small picture for each thing a boss does: the icon of its own spell, most important first
local DANGER_ICON = { cc = "Interface\\Icons\\Spell_Shadow_Charm", fear = "Interface\\Icons\\Spell_Shadow_Possession",
	heal = "Interface\\Icons\\Spell_Holy_Heal", adds = "Interface\\Icons\\Spell_Shadow_RaiseDead",
	aoe = "Interface\\Icons\\Spell_Fire_SelfDestruct", mana = "Interface\\Icons\\Spell_Shadow_ManaBurn",
	dispel = "Interface\\Icons\\Spell_Holy_DispelMagic" }
local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then local t = Safe(C_Spell.GetSpellTexture, id); if t then return t end end
	if GetSpellTexture then return Safe(GetSpellTexture, id) end
end
local function DangerIcons(dangers, max)
	local list = {}
	for _, v in pairs(dangers) do list[#list + 1] = v end
	table.sort(list, function(a, b) return a.danger.rank < b.danger.rank end)
	local out = {}
	for i, v in ipairs(list) do
		if i > max then break end
		local tex = (v.ids[1] and SpellIcon(v.ids[1])) or DANGER_ICON[v.danger.key] or "Interface\\Icons\\INV_Misc_QuestionMark"
		out[#out + 1] = ns.Kit.Tex(tex, 14)
	end
	return table.concat(out, " ")
end
-- icons of the drops someone here wants: yours first, then best-in-slot, then upgrades
local function LootIcons(s, max)
	local list = {}
	for _, l in ipairs(s.loot) do
		local mine, best = false, false
		for _, w in ipairs(l.who) do
			if w.kind == "bis" or w.kind == "up" then
				if w.me then mine = true end
				if w.kind == "bis" then best = true end
			end
		end
		if mine or best or l.anyUp then list[#list + 1] = { id = l.id, mine = mine, best = best } end
	end
	table.sort(list, function(a, b)
		if a.mine ~= b.mine then return a.mine end
		return a.best and not b.best
	end)
	local out = {}
	for i, it in ipairs(list) do
		if i > max then out[#out + 1] = GREY .. "+" .. (#list - max) .. "|r"; break end
		local _, _, _, _, _, _, _, _, _, icon = Safe(GetInfo, it.id)
		if not icon then ns.U.Ask(it.id) end
		out[#out + 1] = ns.Kit.Tex(icon or 134400, 14)
	end
	return table.concat(out, " "), #list
end

local function DangerShort(dangers)
	local list = {}
	for _, v in pairs(dangers) do list[#list + 1] = v.danger end
	table.sort(list, function(a, b) return a.rank < b.rank end)
	local out = {}
	for i, d in ipairs(list) do if i <= 2 then out[#out + 1] = d.short end end
	return table.concat(out, ", ")
end

-- the tooltip of one stop
function C.StopTip(s)
	local t = {}
	for _, q in ipairs(s.quests) do t[#t + 1] = GOLD .. "Quest:|r " .. q end
	if s.note then t[#t + 1] = GREY .. s.note .. "|r" end
	local shown = 0
	for _, l in ipairs(s.loot) do
		local label, quality = ItemLabel(l.id)
		if (quality or 2) >= 2 then
			local parts = {}
			for _, w in ipairs(l.who) do parts[#parts + 1] = D.ClassText(w.me and "You" or w.name, w.class) .. " " .. KIND_TEXT[w.kind] end
			if shown < 10 then t[#t + 1] = label .. GREY .. (" %s|r  "):format(l.pct < 0 and "chance unknown" or l.pct < 10 and (("%.1f"):format(l.pct):gsub("%.0$", "") .. "%") or (math.floor(l.pct + 0.5) .. "%")) .. table.concat(parts, ", ") end
			shown = shown + 1
		end
	end
	if shown > 10 then t[#t + 1] = GREY .. ("%d more drops someone can use"):format(shown - 10) .. "|r" end
	local ds = {}
	for _, v in pairs(s.dangers) do ds[#ds + 1] = v end
	table.sort(ds, function(a, b) return a.danger.rank < b.danger.rank end)
	for _, v in ipairs(ds) do
		t[#t + 1] = GOLD .. v.danger.label .. "|r " .. GREY .. "(" .. table.concat(v.spells, ", ") .. ")|r: " .. v.danger.advice
	end
	if #t == 0 then t[#t + 1] = GREY .. "Nothing on it for your group.|r" end
	if Api("DropPalAPI", "ShowEnemy") then t[#t + 1] = BLUE .. "Click: its page in DropPal (abilities, all loot).|r" end
	return table.concat(t, "\n")
end

local function Count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end

-- where a quest's objective is in the dungeon, in plain words: "Edwin VanCleef (boss 18)", "Defias Pirates"
local function Where(plan, name)
	if not name or name == "" then return nil end
	local stopOf = {}
	for _, st in ipairs(plan.stops) do stopOf[st.name] = st.n end
	local function Label(cname)
		for sname, n in pairs(stopOf) do if NameIs(sname, cname) then return ("%s (boss %d)"):format(cname, n) end end
		return cname
	end
	local low = name:lower()
	local found, seen = {}, {}
	for _, cr in ipairs(plan.creatures) do
		local hit = cr.name and (cr.name:lower() == low or low:find(cr.name:lower(), 1, true) ~= nil)
		if not hit then
			for _, dr in ipairs(cr.questDrops or {}) do
				local iname = Safe(GetInfo, dr.id)
				if iname and iname:lower() == low then hit = true end
			end
		end
		if hit and not seen[cr.name] then seen[cr.name] = true; found[#found + 1] = cr end
	end
	if #found == 0 then return nil end
	-- bosses first
	table.sort(found, function(x, y)
		local bx, by = Label(x.name) ~= x.name, Label(y.name) ~= y.name
		if bx ~= by then return bx end
		return x.name < y.name
	end)
	local out = {}
	for i, cr in ipairs(found) do if i <= 2 then out[#out + 1] = Label(cr.name) end end
	return table.concat(out, ", ") .. (#found > 2 and (" and %d more"):format(#found - 2) or "")
end

-- the objectives of one of your quests: { { text = "Head of VanCleef", done, where } }
local function Objectives(plan, qid)
	local q = QL()
	local list = q and q.GetQuestObjectives and Safe(q.GetQuestObjectives, qid)
	local out = {}
	for _, o in ipairs(type(list) == "table" and list or {}) do
		local text = type(o.text) == "string" and o.text or ""
		local name = text:match("^(.-):%s*%d+%s*/%s*%d+") or text:match("^%d+%s*/%s*%d+%s+(.+)$") or text
		name = name:gsub("%s+slain$", ""):gsub("%s+killed$", "")
		out[#out + 1] = { text = text, done = o.finished, where = Where(plan, name), name = name }
	end
	return out
end

-- the Run tab: what to go for. Loot ranked by how big an upgrade it is, then your quests and where to do them.
-- Lines in the window's format { left, right, onClick, tip, tipTitle }
function C.Lines()
	local lines = {}
	local plan = C.Plan()
	if not plan or ns.db.coachPicking then return C.PickLines() end
	-- who's sharing
	local shared, missing = {}, {}
	for _, p in ipairs(plan.party) do
		if not p.me then
			if p.shared then shared[#shared + 1] = D.ClassText(p.name, p.class) else missing[#missing + 1] = D.ClassText(p.name, p.class) end
		end
	end

	-- 1. loot for you, biggest upgrade first
	local loot, seen, others = {}, {}, {}
	for _, st in ipairs(plan.stops) do
		for _, l in ipairs(st.loot) do
			for _, w in ipairs(l.who) do
				if w.me and seen[l.id] then
					-- the same item from another boss: keep the better chance
					local e = seen[l.id]
					if (l.pct or -1) > (e.pct or -1) then e.pct, e.boss, e.n, e.who = l.pct, st.name, st.n, l.who end
				elseif w.me then
					local kind, score, text, short = C.UpgradeSize(l.id)
					if kind then
						local e = { id = l.id, pct = l.pct, boss = st.name, n = st.n, score = score, text = text, short = short, kind = kind, who = l.who }
						seen[l.id] = e; loot[#loot + 1] = e
					end
				elseif not w.me and (w.kind == "bis" or w.kind == "up") then
					others[w.name] = others[w.name] or { class = w.class, items = {} }
					table.insert(others[w.name].items, { id = l.id, boss = st.name })
				end
			end
		end
	end
	table.sort(loot, function(a, b) if a.score ~= b.score then return a.score > b.score end return (a.pct or 0) > (b.pct or 0) end)
	lines[#lines + 1] = { GOLD .. "Loot to go for|r", GREY .. "gain   chance|r" }
	if #loot == 0 then
		lines[#lines + 1] = { GREY .. (plan.haveDrops and "Nothing here is an upgrade for you." or "Add DropPal to see the loot.") .. "|r" }
	end
	for i, it in ipairs(loot) do
		local label = ItemLabel(it.id)
		local pct = it.pct and (it.pct < 0 and "?" or (it.pct < 10 and ("%.1f%%"):format(it.pct) or ("%d%%"):format(math.floor(it.pct + 0.5)))) or ""
		local also = {}
		for _, w in ipairs(it.who) do if not w.me and (w.kind == "bis" or w.kind == "up") then also[#also + 1] = D.ClassText(w.name, w.class) end end
		local tip = GREEN .. it.text .. "|r\n" .. "From " .. it.boss .. (plan.haveMap and (" (boss %d)"):format(it.n) or "")
			.. "\n" .. (it.pct and it.pct >= 0 and ("Drops %s of the time"):format(pct) or "Chance not known yet")
			.. (#also > 0 and ("\n" .. GREY .. "Also an upgrade for |r" .. table.concat(also, ", ")) or "")
		local id = it.id
		lines[#lines + 1] = { GREY .. ("%d|r "):format(i) .. label .. GREY .. "  " .. it.boss .. "|r", GREEN .. it.short .. "|r   " .. GREY .. pct .. "|r", function()
			local dp = Api("DropPalAPI", "ShowItem")
			if dp then pcall(dp.ShowItem, id) end
		end, tip, nil }
	end
	for name, o in pairs(others) do
		local icons = {}
		for k, it in ipairs(o.items) do
			if k > 6 then icons[#icons + 1] = GREY .. "+" .. (#o.items - 6) .. "|r"; break end
			local _, _, _, _, _, _, _, _, _, icon = Safe(GetInfo, it.id)
			icons[#icons + 1] = ns.Kit.Tex(icon or 134400, 14)
		end
		local tipL = {}
		for _, it in ipairs(o.items) do tipL[#tipL + 1] = ItemLabel(it.id) .. GREY .. "  " .. it.boss .. "|r" end
		lines[#lines + 1] = { D.ClassText(name, o.class) .. "  " .. table.concat(icons, " "), nil, nil, table.concat(tipL, "\n"), name .. "'s upgrades" }
	end

	-- 2. quests: yours with where to look, the others' as a count
	lines[#lines + 1] = { "" }
	lines[#lines + 1] = { GOLD .. "Quests|r" }
	local any = false
	for _, q in ipairs(plan.quests) do
		if q.me and q.list then
			local ids = {}
			for id in pairs(q.list) do ids[#ids + 1] = id end
			table.sort(ids)
			for _, id in ipairs(ids) do
				any = true
				local done = q.list[id]
				lines[#lines + 1] = { ns.Kit.Tex(done and 132048 or 132049, 12) .. " " .. QuestTitle(id) .. (done and (GREEN .. "  ready to hand in|r") or "") }
				if not done then
					for _, o in ipairs(Objectives(plan, id)) do
						if not o.done then
							lines[#lines + 1] = { "     " .. o.name .. GREY .. ":  " .. (o.where or "somewhere in the dungeon") .. "|r", nil, nil, o.text, o.name }
						end
					end
				end
			end
		end
	end
	for _, q in ipairs(plan.quests) do
		if not q.me and q.list and Count(q.list) > 0 then
			any = true
			local tipL = {}
			for id, done in pairs(q.list) do tipL[#tipL + 1] = QuestTitle(id) .. (done and (GREEN .. " (ready)|r") or "") end
			table.sort(tipL)
			lines[#lines + 1] = { D.ClassText(q.name, q.class) .. GREY .. (": %d quest%s here|r"):format(Count(q.list), Count(q.list) == 1 and "" or "s"), nil, nil, table.concat(tipL, "\n"), q.name .. "'s quests" }
		end
	end
	if not any then lines[#lines + 1] = { GREY .. "No quests here.|r" } end

	-- actions
	lines[#lines + 1] = { "" }
	local mp = Api("MapPalAPI", "ShowDungeon")
	if mp and plan.haveMap then
		local map = plan.map
		lines[#lines + 1] = { BLUE .. "Open the dungeon map|r", nil, function() pcall(mp.ShowDungeon, map) end,
			"MapPal's map of this dungeon: the route, the bosses and quest marks for you and everyone who shared.", "Dungeon map" }
	elseif not mp then
		lines[#lines + 1] = { GREY .. "Add MapPal for the route and boss numbers.|r" }
	end
	if Safe(IsInGroup) then
		local map = plan.map
		lines[#lines + 1] = { BLUE .. "Ask the group to share again|r", nil, function() ns.Share.Ask(map) end,
			"Party members with GroupPal send their quests and upgrades for this dungeon. It also happens by itself when you enter.", "Share" }
	end
	if not plan.inside then
		lines[#lines + 1] = { BLUE .. "Plan another dungeon|r", nil, function() ns.db.coachPicking = true end, nil, nil }
	end
	local who = ""
	if Safe(IsInGroup) then
		if #shared > 0 then who = "Shared by " .. table.concat(shared, ", ") .. (#missing > 0 and (GREY .. "; no GroupPal: |r" .. table.concat(missing, ", ")) or "")
		else who = GREY .. "No one else has shared yet|r" end
	end
	local summary = (plan.inside and "" or "Planning: ") .. GOLD .. plan.name .. "|r  " .. who
	return lines, summary
end

-- picking a dungeon to plan (outside dungeons): near your level first
function C.PickLines()
	local lines = {}
	local level = Safe(UnitLevel, "player") or 60
	local faction = ({ Horde = 0, Alliance = 1 })[Safe(UnitFactionGroup, "player") or ""]
	local list = {}
	for _, d in ipairs(D.Dungeons() or {}) do
		if not d.faction or d.faction == -1 or d.faction == faction then list[#list + 1] = d end
	end
	table.sort(list, function(a, b)
		local da, db = math.abs(a.level - level), math.abs(b.level - level)
		if da ~= db then return da < db end
		return a.name < b.name
	end)
	for _, d in ipairs(list) do
		if #lines >= 18 then break end
		local dd = d
		lines[#lines + 1] = { dd.name, GREY .. "level " .. dd.level .. "|r", function()
			ns.db.coachPicking = nil
			C.Pick(dd.map, dd.name)
		end, "Plan a run here: bosses, loot for your group, quests and what to watch out for.", dd.name }
	end
	if ns.db.coachMap then
		lines[#lines + 1] = { BLUE .. "Back|r", nil, function() ns.db.coachPicking = nil end }
	end
	return lines, "Pick a dungeon to plan. Inside a dungeon this tab shows that one by itself."
end

---------------------------------------------------------------------------
-- On entering a dungeon: ask the party, then a short note
---------------------------------------------------------------------------
function C.NoteLines(plan)
	-- pictures, not sentences: quests, the drops you want, what to watch out for. Details live in the Run tab.
	local first, second = {}, {}
	local myQ = 0
	for _, q in ipairs(plan.quests) do if q.me then myQ = Count(q.list) end end
	if myQ > 0 then first[#first + 1] = ns.Kit.Tex(132049, 16) .. " " .. myQ end
	local mine, seen, others = {}, {}, {}
	for _, st in ipairs(plan.stops) do
		for _, l in ipairs(st.loot) do
			for _, w in ipairs(l.who) do
				if w.kind == "bis" or w.kind == "up" then
					if w.me then
						if not seen[l.id] then seen[l.id] = true; mine[#mine + 1] = l.id end
					else
						others[w.name] = others[w.name] or { class = w.class, n = 0 }
						others[w.name].n = others[w.name].n + 1
					end
				end
			end
		end
	end
	if #mine > 0 then
		local icons = {}
		for i, id in ipairs(mine) do
			if i > 5 then icons[#icons + 1] = GREY .. "+" .. (#mine - 5) .. "|r"; break end
			local _, _, _, _, _, _, _, _, _, icon = Safe(GetInfo, id)
			if not icon then ns.U.Ask(id) end
			icons[#icons + 1] = ns.Kit.Tex(icon or 134400, 16)
		end
		first[#first + 1] = table.concat(icons, " ")
	end
	for name, o in pairs(others) do first[#first + 1] = D.ClassText(name, o.class) .. " " .. ns.Kit.Tex(133784, 12) .. o.n end
	local dangers = {}
	for _, t in ipairs(plan.trash) do dangers[t.danger.key] = dangers[t.danger.key] or { danger = t.danger, ids = t.ids or {}, spells = {} } end
	for _, st in ipairs(plan.stops) do
		for k, v in pairs(st.dangers) do dangers[k] = dangers[k] or v end
	end
	local di = DangerIcons(dangers, 5)
	if di ~= "" then second[#second + 1] = GOLD .. "Watch:|r " .. di end
	local out = {}
	if #first > 0 then out[#out + 1] = table.concat(first, "    ") end
	if #second > 0 then out[#out + 1] = table.concat(second, "    ") end
	if #out == 0 then out[1] = GREY .. ("%d bosses, nothing for you here"):format(#plan.stops) .. "|r" end
	return out
end

function C.OnEnter()
	local map = C.Here()
	if not map or not ns.Share.On() then return end
	ns.db.coachPicking = nil
	ns.Share.Ask(map)
	C.Changed()
	-- give the party a moment to answer, then the note (after GroupPal's own prep note)
	C_Timer.After(6, function()
		if C.Here() ~= map then return end
		local plan = C.Plan()
		if not plan then return end
		local lines = C.NoteLines(plan)
		if #lines == 0 then return end
		ns.Auto.ShowNote(plan.name, lines, nil, { hint = "Click for the run.", tab = "run" })
	end)
end

function C.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "QUEST_LOG_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	local pending
	ev:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_ENTERING_WORLD" then
			C_Timer.After(4, function() ns.U.Guard("the run coach", C.OnEnter) end)
			return
		end
		if event == "GROUP_ROSTER_UPDATE" then
			local map = C.Target()
			if map and C.Here() then ns.Share.Announce(map, true) end
		end
		if pending then return end
		pending = true
		C_Timer.After(3, function()
			pending = false
			ns.U.Guard("the run coach", function()
				C.Changed()
				local map = C.Here()
				if map then ns.Share.Announce(map) end -- only sends when your quests or upgrades changed
			end)
		end)
	end)
end
