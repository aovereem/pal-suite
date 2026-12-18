-- The dungeon prep check: your repairs, bag space, food, potions, class reagents, the level range of the
-- dungeon you're in, and the quests in your log for each dungeon. Each check is
-- { state = "ok" | "warn" | "info", text, tip }.
local _, ns = ...
local R = {}
ns.Prep = R
local D = ns.Data

local function S() return ns.db.settings end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Ret(ok, ...)
	if not ok or Secret((...)) then return nil end
	return ...
end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Ret(pcall(fn, ...))
end
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local ItemInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- What's in your bags: counts by item id, food/potion totals and free normal slots.
function R.Bags()
	local counts, free, food, potions = {}, 0, 0, 0
	local grays, grayValue, graySlots = 0, 0, {}
	local CC = C_Container or {}
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		local f, family = Safe(CC.GetContainerNumFreeSlots, bag)
		if f and (family == nil or family == 0) then free = free + f end
		for slot = 1, (Safe(CC.GetContainerNumSlots, bag) or 0) do
			local info = Safe(CC.GetContainerItemInfo, bag, slot)
			local id = type(info) == "table" and info.itemID
			if id then
				local n = info.stackCount or 1
				counts[id] = (counts[id] or 0) + n
				if info.quality == 0 and not info.hasNoValue then
					local sell = select(11, Safe(GetInfo, id))
					if sell and sell > 0 then
						grays = grays + 1
						grayValue = grayValue + sell * n
						graySlots[#graySlots + 1] = { bag, slot }
					end
				end
				local ok, _, _, _, _, _, classID, sub = pcall(ItemInstant or function() end, id)
				if ok and classID == 0 then
					if sub == 5 then food = food + n elseif sub == 1 then potions = potions + n end
				end
			end
		end
	end
	return { counts = counts, free = free, food = food, potions = potions, grays = grays, grayValue = grayValue, graySlots = graySlots }
end

-- Lowest durability over your worn gear, as a percent (nil if nothing has durability).
function R.LowestDurability()
	local low, slotName
	for slot = 1, 18 do
		local cur, max = Safe(GetInventoryItemDurability, slot)
		if cur and max and max > 0 then
			local pct = math.floor(cur / max * 100 + 0.5)
			if not low or pct < low then low, slotName = pct, D.SLOT_NAMES[slot] end
		end
	end
	return low, slotName
end

-- { [dungeon name] = { total, done } } from the quest log, plus quests under the current instance's name.
function R.DungeonQuests(extra)
	local out, header = {}, nil
	local function Add(title, isHeader, complete)
		if isHeader then
			local d = D.Dungeon(title)
			header = d and d[1] or ((extra and D.Key(title) == D.Key(extra)) and extra) or nil
		elseif header and title then
			local e = out[header] or { total = 0, done = 0 }
			e.total = e.total + 1
			if complete then e.done = e.done + 1 end
			out[header] = e
		end
	end
	local QL = C_QuestLog
	if QL and QL.GetNumQuestLogEntries and QL.GetInfo then
		local n = Safe(QL.GetNumQuestLogEntries) or 0
		for i = 1, n do
			local info = Safe(QL.GetInfo, i)
			if type(info) == "table" then
				local complete = info.questID and Safe(QL.IsComplete, info.questID)
				Add(info.title, info.isHeader, complete)
			end
		end
	elseif GetNumQuestLogEntries and GetQuestLogTitle then
		local n = Safe(GetNumQuestLogEntries) or 0
		for i = 1, n do
			local ok, title, _, _, isHeader, _, isComplete = pcall(GetQuestLogTitle, i)
			if ok then Add(title, isHeader, isComplete == 1 or isComplete == true) end
		end
	end
	return out
end

function R.CurrentDungeon()
	local inside, kind = Safe(IsInInstance)
	if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
	local name, _, _, _, _, _, _, mapID = Safe(GetInstanceInfo)
	R.currentMap = type(mapID) == "number" and mapID or nil
	return name
end

-- the checks read every bag slot and the whole quest log: keep them a few seconds, so a busy group
-- (auras, bag updates) doesn't run them over and over ("script ran too long")
local checked, checkedAt = nil, -100
function R.Dirty() checked = nil end
function R.Checks()
	local now = (GetTime and GetTime()) or 0
	if checked and now - checkedAt < 3 then return checked end
	checked, checkedAt = R.ChecksNow(), now
	return checked
end

function R.ChecksNow()
	local list = {}
	local function Add(state, text, tip, key) list[#list + 1] = { state = state, text = text, tip = tip, key = key } end
	local _, class = Safe(UnitClass, "player")
	local level = Safe(UnitLevel, "player") or 60
	local here = R.CurrentDungeon()

	if here then
		local d = D.DungeonByMap(R.currentMap) or D.Dungeon(here)
		if d then
			-- the game gives one level per dungeon (the one it's tuned for); 10+ over it is mostly grey
			local low, high = level < d.level, level >= d.level + 10
			local text = ("%s is tuned for level %d (you're %d)"):format(d.name, d.level, level)
			if low then text = text .. ": expect a hard run"
			elseif high then text = text .. ": little XP left here" end
			Add(low and "warn" or "ok", text, "The level the game itself sets for this dungeon.")
		else
			Add("info", "You're in " .. here)
		end
	end

	local low, where = R.LowestDurability()
	if low then
		local warnAt = S().repairAt or 50
		if low < warnAt then Add("warn", ("Repair: %s is at %d%%"):format(where or "a piece", low), "Your most worn piece. Below " .. warnAt .. "% counts as needing repair.", "repair")
		else Add("ok", ("Gear is in good repair (lowest %d%%)"):format(low)) end
	end

	local bags = R.Bags()
	local want = S().bagsAt or 8
	if bags.free < want then Add("warn", ("Only %d bag slots free"):format(bags.free), "Dungeon loot needs room. Below " .. want .. " free slots counts as short.", "bags")
	else Add("ok", ("%d bag slots free"):format(bags.free)) end

	if bags.food > 0 then Add("ok", ("Food and drink: %d"):format(bags.food))
	else Add("warn", "No food or drink in your bags", nil, "food") end
	if bags.potions > 0 then Add("ok", ("Potions: %d"):format(bags.potions))
	else Add("info", "No potions in your bags") end

	for _, r in ipairs(D.REAGENTS[class or ""] or {}) do
		if level >= r[4] then
			local n = 0
			for _, id in ipairs(r[1]) do n = n + (bags.counts[id] or 0) end
			Add(n >= r[2] and "ok" or "warn", ("%s: %d"):format(r[3], n), "Bring at least " .. r[2] .. ".")
		end
	end
	if class == "WARLOCK" then
		local hs = false
		for _, id in ipairs(D.HEALTHSTONES) do if (bags.counts[id] or 0) > 0 then hs = true end end
		Add(hs and "ok" or "warn", hs and "Healthstone in your bags" or "No Healthstone: make one before you pull")
	end
	if class == "HUNTER" then
		local ammo = Safe(GetInventoryItemCount, "player", 0) or 0
		Add(ammo >= 600 and "ok" or "warn", ("Ammo: %d"):format(ammo), "Bring at least 600 (3 stacks).")
	end

	local quests = R.DungeonQuests(here)
	local names = {}
	for name in pairs(quests) do names[#names + 1] = name end
	table.sort(names, function(a, b)
		if a == here then return true elseif b == here then return false end
		return a < b
	end)
	for _, name in ipairs(names) do
		local q = quests[name]
		local done = q.done > 0 and (" (%d done)"):format(q.done) or ""
		Add("info", ("Quests for %s: %d%s"):format(name, q.total, done), "Counted from your quest log. Quests under a collapsed header aren't counted.")
	end
	if #names == 0 then Add("info", "No dungeon quests in your log") end
	return list
end

-- One chat line when you zone into a dungeon, only if something needs doing.
function R.Announce()
	if S().prepChat == false then return end
	local warns = {}
	for _, c in ipairs(R.Checks()) do if c.state == "warn" then warns[#warns + 1] = c.text end end
	if #warns > 0 then ns.U.Print("before you pull: " .. table.concat(warns, "; ") .. ".") end
	return warns
end
