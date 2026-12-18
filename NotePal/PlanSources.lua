-- The Tonight tab: everything it could suggest, as "activities":
--   { key, kind, title, where, minutes, xp, gold (copper), gear (% upgrade you can expect),
--     why = { lines }, guess = { what is guessed }, map = { mapID, x, y (0-1), name },
--     tasks = { { text, map, questID, place, note } }, flexible = true when it can be cut short,
--     locked = "text" when you can't do it tonight }
-- The game alone gives your quest log, lockouts, rested XP and profession cooldowns.
-- Other Pals add more, each only if it's loaded: QuestPal (turn-in route, dungeon quests),
-- WarlockPal (gear upgrades and where they drop), DropPal (drop chances), ResellPal (flips),
-- CashPal (prices), CraftPal (cooldowns it saw); ResellPal also its best farms.
local _, ns = ...
local U = ns.PlanU
local S = {}
ns.PlanSources = S

local function G(name) local t = rawget(_G, name); return type(t) == "table" and t or nil end
local function Call(api, fn, ...)
	if api and type(api[fn]) == "function" then
		local ok, a, b = pcall(api[fn], ...)
		if ok then return a, b end
	end
end
S.G, S.Call = G, Call

local function Num(v) v = tonumber(v); if v and v == v then return v end end

-- guesses (labelled as such in every tooltip)
S.MIN_PER_QUEST = 9      -- a normal quest, there and back
S.MIN_DUNGEON = 75       -- a full dungeon run with a group, forming the group included
S.MIN_RAID = 150
S.MIN_TRAVEL = 10        -- getting to another zone
S.DUNGEON_KILL_XP = 0.35 -- share of a level you get from a dungeon's kills at its level
S.BOSS_DROP = 0.15       -- chance a boss drops a given item when DropPal can't say

function S.Level() return Num(UnitLevel and UnitLevel("player")) or 1 end
function S.MaxLevel() return Num(GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60 end
function S.AtMax() return S.Level() >= S.MaxLevel() end

function S.Zone()
	return (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
end

function S.MapID()
	return C_Map and C_Map.GetBestMapForUnit and Num(C_Map.GetBestMapForUnit("player"))
end

function S.Rested()
	return Num(GetXPExhaustion and GetXPExhaustion()) or 0
end

function S.LevelXP()
	return Num(UnitXPMax and UnitXPMax("player")) or 0
end

local function Price(id)
	local p = Call(G("CashPalAPI"), "AuctionPrice", id)
	return Num(p)
end
S.Price = Price

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------

-- Some clients answer GetQuestLogRewardXP for the selected quest only, whatever id you
-- pass: if three or more quests all get the same number, NotePal doesn't trust it.
S.trustXP = true
function S.CheckRewards(quests)
	if not GetQuestLogRewardXP or #quests < 3 then S.trustXP = true return end
	local first, same, n = nil, true, 0
	for _, q in ipairs(quests) do
		local ok, v = pcall(GetQuestLogRewardXP, q.id)
		v = ok and Num(v) or 0
		n = n + 1
		if first == nil then first = v elseif v ~= first then same = false end
	end
	S.trustXP = not (same and n >= 3)
end

-- XP for a quest: the game's number when it gives one, else a guess from the quest's level.
function S.QuestXP(id, qlevel)
	if S.AtMax() then return 0, false end
	if GetQuestLogRewardXP and S.trustXP then
		local ok, v = pcall(GetQuestLogRewardXP, id)
		v = ok and Num(v)
		if v and v > 0 then return v, false end
	end
	local me = S.Level()
	local L = Num(qlevel) or me
	if L <= 0 then L = me end
	local xp = L < 20 and L * 80 or L * 100
	local d = me - L
	if d >= 10 then xp = xp * 0.1 elseif d >= 6 then xp = xp * (1 - (d - 5) * 0.2) end
	return math.floor(xp), true
end

function S.QuestMoney(id)
	if GetQuestLogRewardMoney and S.trustXP then
		local ok, v = pcall(GetQuestLogRewardMoney, id)
		v = ok and Num(v)
		if v and v > 0 then return v end
	end
	return 0
end

-- { { id, title, level, zone (log heading), complete, group (suggested group size) } }
function S.QuestLog()
	local out = {}
	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return out end
	local n = Num(C_QuestLog.GetNumQuestLogEntries()) or 0
	local header
	for i = 1, n do
		local ok, info = pcall(C_QuestLog.GetInfo, i)
		if ok and type(info) == "table" then
			if info.isHeader then
				header = info.title
			elseif Num(info.questID) and info.questID > 0 and not info.isHidden then
				local okC, complete = pcall(C_QuestLog.IsComplete, info.questID)
				out[#out + 1] = { id = info.questID, title = info.title or ("Quest " .. info.questID), level = Num(info.level),
					zone = header, complete = okC and complete and true or false, group = Num(info.suggestedGroup) or 0,
					failed = info.isFailed and true or false }
			end
		end
	end
	return out
end

local function DungeonNamed(name)
	if not name then return nil end
	for _, d in ipairs(ns.PlanPlaces.dungeons) do
		if d[1] == name then return d end
		for i = 5, #d do if d[i] == name then return d end end
	end
end
S.DungeonNamed = DungeonNamed

function S.TurnIns(ctx)
	local done = {}
	for _, q in ipairs(ctx.quests) do if q.complete then done[#done + 1] = q end end
	if #done == 0 then return nil end
	local a = { key = "turnins", kind = "turnins", xp = 0, gold = 0, gear = 0, why = {}, guess = {}, tasks = {} }
	local guessed = false
	for _, q in ipairs(done) do
		local xp, g = S.QuestXP(q.id, q.level)
		a.xp = a.xp + xp
		a.gold = a.gold + S.QuestMoney(q.id)
		guessed = guessed or g
	end
	a.title = ("Hand in %d finished quest%s"):format(#done, #done == 1 and "" or "s")
	a.minutes = 4 + 3 * #done
	local route = Call(G("QuestPalAPI"), "TurnInRoute")
	if type(route) == "table" and type(route.stops) == "table" and #route.stops > 0 then
		local secs = Num(route.seconds)
		if secs and secs > 0 then a.minutes = math.max(3, secs / 60 + #done * 0.5) end
		local pick = 0
		for i, st in ipairs(route.stops) do
			pick = pick + (Num(st.pickUp) or 0)
			local spot = Num(st.mapID) and Num(st.x) and { mapID = st.mapID, x = st.x / 100, y = st.y / 100, name = st.name } or nil
			if i == 1 then a.map = spot; a.where = st.zone end
			-- quest names when QuestPal gives them (1.18.1+), else counts
			local function Names(list, n)
				if type(list) ~= "table" or #list == 0 then return n and n > 0 and tostring(n) or nil end
				local shown = {}
				for k = 1, math.min(2, #list) do shown[k] = tostring(list[k]) end
				return table.concat(shown, ", ") .. (#list > 2 and (" +%d more"):format(#list - 2) or "")
			end
			local parts = {}
			local tin = (Num(st.turnIn) or 0) > 0 and Names(st.turnInNames, Num(st.turnIn))
			local pup = (Num(st.pickUp) or 0) > 0 and Names(st.pickUpNames, Num(st.pickUp))
			if tin then parts[#parts + 1] = "turn in " .. tin end
			if pup then parts[#parts + 1] = "accept " .. pup end
			a.tasks[#a.tasks + 1] = { text = ("%s%s: %s"):format(st.name or "Quest giver", st.zone and (" (" .. st.zone .. ")") or "", table.concat(parts, "; ")),
				map = spot, note = st.leg } -- no questID: that would list every objective under the line
		end
		a.why[#a.why + 1] = ("QuestPal's turn-in route: %d stop%s."):format(#route.stops, #route.stops == 1 and "" or "s")
		if pick > 0 then a.why[#a.why + 1] = ("Picks up %d new quest%s on the way."):format(pick, pick == 1 and "" or "s") end
	else
		for _, q in ipairs(done) do a.tasks[#a.tasks + 1] = { text = "Hand in " .. q.title, questID = q.id } end
		a.guess[#a.guess + 1] = "Time: 3 minutes a quest (QuestPal plans the real route)."
	end
	for i, q in ipairs(done) do
		if i > 6 then a.why[#a.why + 1] = ("and %d more"):format(#done - 6) break end
		a.why[#a.why + 1] = "  " .. q.title
	end
	if guessed then a.guess[#a.guess + 1] = "XP: worked out from the quest's level (the game didn't say)." end
	return a
end

-- Quests still to do, one activity per zone (dungeon and group quests go with their dungeon).
function S.ZoneQuests(ctx)
	local me, here, by, out = S.Level(), ctx.zone, {}, {}
	for _, q in ipairs(ctx.quests) do
		local dungeon = DungeonNamed(q.zone)
		if not q.complete and not q.failed and not dungeon and q.group <= 1 then
			local tooHigh = q.level and q.level >= me + 4
			local z = q.zone or "Other"
			local e = by[z]
			if not e then e = { zone = z, list = {}, high = 0 }; by[z] = e; out[#out + 1] = e end
			if tooHigh then e.high = e.high + 1 else e.list[#e.list + 1] = q end
		end
	end
	local acts = {}
	for _, e in ipairs(out) do
		if #e.list > 0 then
			local a = { key = "zone:" .. e.zone, kind = "quests", where = e.zone, xp = 0, gold = 0, gear = 0,
				why = {}, guess = {}, tasks = {}, flexible = true, unit = #e.list }
			local guessed = false
			for _, q in ipairs(e.list) do
				local xp, g = S.QuestXP(q.id, q.level)
				a.xp = a.xp + xp
				a.gold = a.gold + S.QuestMoney(q.id)
				guessed = guessed or g
				a.tasks[#a.tasks + 1] = { text = q.title, questID = q.id }
				a.why[#a.why + 1] = ("  %s%s"):format(q.title, q.level and (" (" .. q.level .. ")") or "")
			end
			local travel = (e.zone ~= here) and S.MIN_TRAVEL or 0
			a.minutes = S.MIN_PER_QUEST * #e.list + travel
			a.travel = travel
			a.title = ("Quest in %s: %d quest%s"):format(e.zone, #e.list, #e.list == 1 and "" or "s")
			if e.high > 0 then a.why[#a.why + 1] = ("Left out %d quest%s 4+ levels above you."):format(e.high, e.high == 1 and "" or "s") end
			a.guess[#a.guess + 1] = ("Time: about %d minutes a quest%s."):format(S.MIN_PER_QUEST, travel > 0 and (", plus " .. travel .. " to get there") or "")
			if guessed then a.guess[#a.guess + 1] = "XP: worked out from each quest's level." end
			acts[#acts + 1] = a
		end
	end
	return acts
end

---------------------------------------------------------------------------
-- Lockouts, dungeons, raids, gear
---------------------------------------------------------------------------

-- { [instance name] = seconds until reset }
function S.Lockouts()
	local out = {}
	local n = Num(GetNumSavedInstances and GetNumSavedInstances()) or 0
	for i = 1, n do
		local ok, name, _, reset, _, locked = pcall(GetSavedInstanceInfo, i)
		if ok and type(name) == "string" and locked then out[name] = Num(reset) or 0 end
	end
	return out
end

local function LockFor(locks, name, alts)
	for lname, reset in pairs(locks) do
		if lname == name or lname:find(name, 1, true) or name:find(lname, 1, true) then return lname, reset end
		for _, alt in ipairs(alts or {}) do if lname == alt then return lname, reset end end
	end
end

local function Hours(sec)
	sec = Num(sec) or 0
	if sec >= 86400 then return ("%dd %dh"):format(math.floor(sec / 86400), math.floor(sec % 86400 / 3600)) end
	if sec >= 3600 then return ("%dh"):format(math.floor(sec / 3600)) end
	return ("%dm"):format(math.max(1, math.floor(sec / 60)))
end
S.Hours = Hours

-- best chance (0-1) that one run drops this item, from DropPal; nil when unknown
local function DropChance(id)
	local list = Call(G("DropPalAPI"), "DroppedBy", id)
	if type(list) ~= "table" or #list == 0 then return nil end
	local best = 0
	for _, e in ipairs(list) do local p = Num(e.pct) or 0; if p > best then best = p end end
	return best > 0 and math.min(1, best / 100) or nil
end

-- expected gear % from a list of WarlockPal upgrades (each { id, name, pct, source, quest })
local function GearValue(items, a)
	local total, guessed = 0, false
	for _, it in ipairs(items) do
		local chance = it.quest and 1 or DropChance(it.id)
		if not chance then chance = S.BOSS_DROP; guessed = true end
		total = total + (Num(it.pct) or 0) * chance
		local boss = it.source and it.source:match("^(.-), ") or it.source
		a.why[#a.why + 1] = ("  %s (%s): +%d%%%s"):format(it.name or "?", it.slot or "?", math.floor((Num(it.pct) or 0) + 0.5),
			boss and (", " .. boss) or "")
	end
	if guessed then a.guess[#a.guess + 1] = ("Gear: drop chances DropPal didn't have count as %d%%."):format(S.BOSS_DROP * 100) end
	return total
end

local function Entrance(name)
	for _, e in ipairs(ns.PlanPlaces.entrances) do
		if e[1] == name then return { mapID = e[2], x = e[3] / 100, y = e[4] / 100, name = name .. " entrance" } end
	end
end

local function IsRaid(name)
	for _, r in ipairs(ns.PlanPlaces.raids) do if r == name then return true end end
end

-- WarlockPal's upgrades, grouped by place: { [place] = { gain, items } }
function S.GearPlaces()
	local out = {}
	local places = Call(G("WarlockPalAPI"), "Places")
	for _, p in ipairs(type(places) == "table" and places or {}) do
		if type(p.place) == "string" then out[p.place] = { gain = Num(p.gain) or 0, items = p.items or {} } end
	end
	return out
end

local function MyFaction()
	local f = UnitFactionGroup and UnitFactionGroup("player")
	return f == "Horde" and 0 or f == "Alliance" and 1 or -1
end

function S.Dungeons(ctx)
	local me, acts, faction = S.Level(), {}, MyFaction()
	local qp = G("QuestPalAPI")
	for _, d in ipairs(ns.PlanPlaces.dungeons) do
		local name, dl, side = d[1], d[2], d[4]
		if side == -1 or faction == -1 or side == faction then
			local alts = {}
			for i = 5, #d do alts[#alts + 1] = d[i] end
			local gearP = ctx.gear[name]
			for _, alt in ipairs(alts) do gearP = gearP or ctx.gear[alt] end
			local fits = me >= dl - 3 and me <= dl + 8
			-- quests for it: QuestPal knows givers too; alone, the log's heading
			local inLog, ready = {}, {}
			local q = Call(qp, "DungeonQuests", name)
			if type(q) == "table" then
				inLog, ready = q.inLog or {}, q.ready or {}
			else
				for _, lq in ipairs(ctx.quests) do
					if DungeonNamed(lq.zone) == d and not lq.complete then inLog[#inLog + 1] = { id = lq.id, name = lq.title, level = lq.level } end
				end
			end
			if (fits and (#inLog + #ready > 0 or not S.AtMax())) or (gearP and gearP.gain > 0) then
				local a = { key = "dungeon:" .. name, kind = "dungeon", title = "Run " .. name, where = name,
					xp = 0, gold = 0, gear = 0, why = {}, guess = {}, tasks = {}, map = Entrance(name) }
				local travel = (a.map and ctx.mapID and a.map.mapID ~= ctx.mapID) and S.MIN_TRAVEL or 0
				a.minutes = S.MIN_DUNGEON + travel
				a.guess[#a.guess + 1] = ("Time: %d minutes for a run%s."):format(S.MIN_DUNGEON, travel > 0 and (", plus " .. travel .. " to get there") or "")
				a.why[#a.why + 1] = ("Tuned for level %d (you're %d)."):format(dl, me)
				if fits and not S.AtMax() then
					-- above its level the mobs give less: 15% less a level past 3 over
					local over = math.max(0, me - dl - 3)
					local kill = math.floor(S.LevelXP() * S.DUNGEON_KILL_XP * math.max(0.2, 1 - over * 0.15))
					local rested = math.min(kill, ctx.rested)
					a.xp = kill + rested
					a.guess[#a.guess + 1] = ("XP: kills are about %d%% of a level%s."):format(S.DUNGEON_KILL_XP * 100, rested > 0 and ", doubled while rested" or "")
				end
				for _, lq in ipairs(inLog) do
					local xp = S.QuestXP(lq.id, lq.level or dl)
					a.xp = a.xp + xp
					a.why[#a.why + 1] = "  Quest: " .. (lq.name or "?")
				end
				if #ready > 0 then
					a.why[#a.why + 1] = ("%d more quest%s to pick up first%s."):format(#ready, #ready == 1 and "" or "s",
						ready[1].giver and (" (" .. ready[1].giver .. (ready[1].zone and (", " .. ready[1].zone) or "") .. ")") or "")
					for _, rq in ipairs(ready) do a.xp = a.xp + S.QuestXP(rq.id, dl) end
					a.minutes = a.minutes + 5
				end
				if gearP then a.gear = GearValue(gearP.items, a); a.upgrades = #gearP.items end
				local lname, reset = LockFor(ctx.locks, name, alts)
				if lname then a.locked = ("Saved to %s: resets in %s"):format(lname, Hours(reset)) end
				-- the NotePal task
				local parts = {}
				for i, it in ipairs(gearP and gearP.items or {}) do
					if i > 3 then parts[#parts + 1] = ("%d more"):format(#gearP.items - 3) break end
					parts[#parts + 1] = it.name
				end
				local text = "Run " .. name
				if #parts > 0 then text = text .. ": " .. table.concat(parts, ", ") end
				if #inLog > 0 then text = text .. ("; %d quest%s"):format(#inLog, #inLog == 1 and "" or "s") end
				a.tasks[1] = { text = text, map = a.map }
				acts[#acts + 1] = a
			end
		end
	end
	return acts
end

-- upgrades that come from raids or from somewhere in the world (a zone boss, a quest)
function S.OtherGear(ctx)
	local acts = {}
	for place, p in pairs(ctx.gear) do
		if not DungeonNamed(place) and p.gain > 0 then
			local raid = IsRaid(place)
			local a = { key = (raid and "raid:" or "gear:") .. place, kind = raid and "raid" or "gear", where = place,
				xp = 0, gold = 0, why = {}, guess = {}, tasks = {} }
			a.title = (raid and "Raid " or "Gear from ") .. place
			a.minutes = raid and S.MIN_RAID or 25
			a.guess[#a.guess + 1] = ("Time: %d minutes."):format(a.minutes)
			a.gear = GearValue(p.items, a)
			a.upgrades = #p.items
			local lname, reset = LockFor(ctx.locks, place)
			if lname then a.locked = ("Saved to %s: resets in %s"):format(lname, Hours(reset)) end
			local first = p.items[1] or {}
			a.tasks[1] = { text = raid and ("Raid " .. place .. ": " .. (first.name or "")) or ("Get " .. (first.name or "the upgrade") .. " (" .. (first.source or place) .. ")") }
			acts[#acts + 1] = a
		end
	end
	return acts
end

---------------------------------------------------------------------------
-- Gold: profession cooldowns, auction flips, farming
---------------------------------------------------------------------------

-- spell, what it makes, its materials ({ itemID, count })
S.COOLDOWNS = {
	{ 17187, 12360, 1, { { 12363, 1 }, { 12359, 1 } } }, -- Transmute: Arcanite
	{ 11480, 6037, 1, { { 3860, 1 } } },                 -- Transmute: Mithril to Truesilver
	{ 11479, 3577, 1, { { 3575, 1 } } },                 -- Transmute: Iron to Gold
	{ 18560, 14342, 1, { { 14256, 2 } } },               -- Mooncloth
}

local function Known(spell)
	if IsPlayerSpell then local ok, v = pcall(IsPlayerSpell, spell); if ok and v then return true end end
	if IsSpellKnown then local ok, v = pcall(IsSpellKnown, spell); if ok and v then return true end end
	return false
end

local function CooldownLeft(spell)
	local start, duration
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, info = pcall(C_Spell.GetSpellCooldown, spell)
		if ok and type(info) == "table" then start, duration = info.startTime, info.duration end
	elseif GetSpellCooldown then
		local ok, s, d = pcall(GetSpellCooldown, spell)
		if ok then start, duration = s, d end
	end
	start, duration = Num(start), Num(duration)
	if not (start and duration) then return nil end
	if start == 0 or duration <= 1.5 then return 0 end
	return start + duration - (GetTime and GetTime() or 0)
end

local function SpellName(spell)
	if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, spell); if ok and n then return n end end
	if GetSpellInfo then local ok, n = pcall(GetSpellInfo, spell); if ok and n then return n end end
	return "Spell " .. spell
end

-- spells CraftPal saw ready (or now ready) for this character
local function CraftPalReady()
	local out = {}
	local db = rawget(_G, "CraftPalDB")
	if type(db) ~= "table" or type(db.mine) ~= "table" then return out end
	local me = UnitName and UnitName("player")
	local now = (GetServerTime and GetServerTime()) or time()
	for who, m in pairs(db.mine) do
		if type(who) == "string" and me and who:match("^([^-]+)") == me and type(m) == "table" and type(m.cd) == "table" then
			for spell, ready in pairs(m.cd) do
				if Num(ready) and ready <= now then out[tonumber(spell) or spell] = true end
			end
		end
	end
	return out
end

function S.Cooldowns()
	local acts, seen = {}, {}
	local fromCP = CraftPalReady()
	local function Add(spell, make, n, mats)
		if seen[spell] then return end
		seen[spell] = true
		local name = SpellName(spell)
		local a = { key = "cd:" .. spell, kind = "cooldown", title = name .. " (ready)", minutes = 2, xp = 0, gear = 0, gold = 0,
			why = { "A crafting cooldown you can use right now." }, guess = {}, tasks = {}, quick = true }
		if make then
			local p = Price(make)
			if p then
				local cost = 0
				for _, m in ipairs(mats or {}) do cost = cost + (Price(m[1]) or 0) * m[2] end
				a.gold = math.max(0, p * n - cost)
				a.why[#a.why + 1] = "Worth " .. U.Money(p * n) .. (cost > 0 and (" less " .. U.Money(cost) .. " materials") or "") .. " (CashPal)."
			end
			local itemName = U.ItemName(make)
			a.tasks[1] = { text = "Craft " .. itemName }
		else
			a.tasks[1] = { text = "Use " .. name }
		end
		acts[#acts + 1] = a
	end
	for _, c in ipairs(S.COOLDOWNS) do
		if Known(c[1]) then
			local left = CooldownLeft(c[1])
			if left == 0 or (left == nil and fromCP[c[1]]) then Add(c[1], c[2], c[3], c[4]) end
		end
	end
	for spell in pairs(fromCP) do
		if type(spell) == "number" and not seen[spell] then
			local known = false
			for _, c in ipairs(S.COOLDOWNS) do if c[1] == spell then known = true end end
			if not known then Add(spell) end
		end
	end
	return acts
end

-- the Flips list takes a moment to build: ask once a minute at most
local flipCache, flipAt = nil, -1000
function S.Flips()
	local now = GetTime and GetTime() or 0
	local api = G("ResellPalAPI")
	if not api then flipCache = nil end
	if api and (not flipCache or now - flipAt > 60) then flipCache = Call(api, "Flips", 8) or {}; flipAt = now end
	local list = api and flipCache
	if type(list) ~= "table" or #list == 0 then return nil end
	local a = { key = "flips", kind = "flips", xp = 0, gear = 0, gold = 0, why = {}, guess = {}, tasks = {}, where = "Auction house" }
	local n, cost = 0, 0
	for _, f in ipairs(list) do
		local profit, conf = Num(f.profit) or 0, Num(f.conf) or 0.5
		if profit > 0 and n < 5 then
			n = n + 1
			a.gold = a.gold + profit * conf
			cost = cost + (Num(f.cost) or 0)
			a.why[#a.why + 1] = ("  %s: %s profit, %d%% sure"):format(U.ItemName(f.id), U.Money(profit), math.floor(conf * 100 + 0.5))
		end
	end
	if n == 0 then return nil end
	a.gold = math.floor(a.gold)
	a.minutes = 8 + 2 * n
	a.title = ("Buy %d flip%s at the auction house"):format(n, n == 1 and "" or "s")
	table.insert(a.why, 1, ("Costs %s now; the profit comes as they sell (about 2 days)."):format(U.Money(cost)))
	a.guess[#a.guess + 1] = "Gold: each flip's profit times how sure ResellPal is it sells."
	a.tasks[1] = { text = ("Buy %d flips from ResellPal's list"):format(n), place = "ah" }
	return a
end

-- ResellPal's Farm tab: best farms (gold per hour); a farm stretches or shrinks to fit the time left
function S.Farms()
	local acts = {}
	local rp = G("ResellPalAPI")
	local list = rp and rp.farmVersion and Call(rp, "Farms", 3)
	if type(list) ~= "table" then list = {} end
	for i, f in ipairs(list) do
		local gph = Num(f.goldPerHour) or 0
		if gph > 0 then
			local what = f.itemName or f.name or "?"
			local a = { key = "farm:" .. (f.item or f.name or i), kind = "farm", title = "Farm " .. what .. (f.where and (" in " .. f.where) or ""),
				where = f.where, minutes = 45, xp = 0, gear = 0, gold = gph * 0.75, why = {}, guess = {}, tasks = {}, flexible = true, rate = true }
			if Num(f.mapID) and Num(f.x) then a.map = { mapID = f.mapID, x = f.x, y = f.y, name = f.name or what } end
			a.entry = f
			a.why[#a.why + 1] = ("ResellPal: about %s an hour%s."):format(U.Money(gph), f.name and f.name ~= what and (" from " .. f.name) or "")
			if f.guess then a.guess[#a.guess + 1] = "Gold: ResellPal's model, not your own runs yet." end
			a.tasks[1] = { text = "Farm " .. what, map = a.map }
			acts[#acts + 1] = a
		end
	end
	return acts
end

---------------------------------------------------------------------------

-- What's around you right now, read once per plan.
function S.Context()
	local quests = S.QuestLog()
	S.CheckRewards(quests)
	return { quests = quests, locks = S.Lockouts(), gear = S.GearPlaces(), zone = S.Zone(), mapID = S.MapID(),
		rested = S.AtMax() and 0 or S.Rested() }
end

-- every activity, with which Pals fed it: list, links = { QuestPal = true, ... }
function S.All()
	local ctx = S.Context()
	local all = {}
	local function add(a) if a then all[#all + 1] = a end end
	local function addAll(t) for _, a in ipairs(t or {}) do add(a) end end
	local function Try(where, fn, many)
		local ok, r = pcall(fn, ctx)
		if not ok then U.Guard(where, error, r) return end
		if many then addAll(r) else add(r) end
	end
	Try("reading finished quests", S.TurnIns)
	Try("reading your quests", S.ZoneQuests, true)
	Try("reading dungeons", S.Dungeons, true)
	Try("reading gear upgrades", S.OtherGear, true)
	Try("reading cooldowns", S.Cooldowns, true)
	Try("reading flips", S.Flips)
	Try("reading farms", S.Farms, true)
	local links = {}
	for _, n in ipairs({ "QuestPalAPI", "WarlockPalAPI", "DropPalAPI", "ResellPalAPI", "CashPalAPI", "MapPalAPI" }) do
		if G(n) then links[n:gsub("API$", "")] = true end
	end
	if type(rawget(_G, "CraftPalDB")) == "table" then links.CraftPal = true end
	return all, ctx, links
end
