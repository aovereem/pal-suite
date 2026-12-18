-- The Tonight tab: turns the activities into a plan: rank by what you want per hour (gold, XP,
-- gear, or a mix), fill the time you have, put quick things first.
local _, ns = ...
local S = ns.PlanSources
local P = {}
ns.Plan = P

P.GOALS = {
	{ "mix", "Best mix" }, { "gold", "Gold" }, { "xp", "XP" }, { "gear", "Gear" },
}
P.TIMES = { 30, 60, 120, 180 }

-- where in the evening each kind goes: quick things in town first, the long thing last
local ORDER = { cooldown = 1, flips = 2, turnins = 3, gear = 4, quests = 5, dungeon = 6, raid = 7, farm = 8 }

local function PerHour(a, v) return (a[v] or 0) / math.max(1, a.minutes) * 60 end
P.PerHour = PerHour

-- a score for one activity: its rate for the goal; the mix adds each rate as a share of the best one
function P.Score(a, goal, best)
	if goal == "gold" or goal == "xp" or goal == "gear" then return PerHour(a, goal) end
	local s = 0
	for _, k in ipairs({ "gold", "xp", "gear" }) do
		if (best[k] or 0) > 0 then s = s + PerHour(a, k) / best[k] end
	end
	return s
end

-- a flexible activity cut to fit: rate stays, totals shrink with the time
local function Cut(a, minutes)
	local b = {}
	for k, v in pairs(a) do b[k] = v end
	local f = minutes / a.minutes
	b.minutes = minutes
	b.xp, b.gold, b.gear = (a.xp or 0) * f, (a.gold or 0) * f, (a.gear or 0) * f
	if a.kind == "quests" and a.unit then
		local n = math.max(1, math.floor(a.unit * f + 0.5))
		b.tasks = {}
		for i = 1, math.min(n, #a.tasks) do b.tasks[i] = a.tasks[i] end
		b.title = a.title:gsub(": %d+ quests?$", (": %d quest%s"):format(n, n == 1 and "" or "s"))
	end
	b.cut = minutes < a.minutes
	b.stretched = minutes > a.minutes
	return b
end

-- goal: mix/gold/xp/gear, minutes: time you have. Returns
-- { steps, minutes, gold, xp, gear, also = { more ideas }, locked = { can't tonight }, ctx, links, empty = why }
function P.Make(goal, minutes, all, ctx, links)
	if not all then all, ctx, links = S.All() end
	local plan = { steps = {}, also = {}, locked = {}, minutes = 0, gold = 0, xp = 0, gear = 0, ctx = ctx, links = links or {}, goal = goal }
	local best, open = { gold = 0, xp = 0, gear = 0 }, {}
	for _, a in ipairs(all) do
		if a.locked then plan.locked[#plan.locked + 1] = a
		else
			open[#open + 1] = a
			for k in pairs(best) do best[k] = math.max(best[k], PerHour(a, k)) end
		end
	end
	for _, a in ipairs(open) do a.score = P.Score(a, goal, best) end
	table.sort(open, function(x, y)
		if x.score ~= y.score then return x.score > y.score end
		return x.key < y.key
	end)
	local left = minutes
	local function Take(a)
		plan.steps[#plan.steps + 1] = a
		left = left - a.minutes
		a.taken = true
	end
	-- ready cooldowns take two minutes: always worth it
	for _, a in ipairs(open) do if a.quick and a.minutes <= left then Take(a) end end
	for _, a in ipairs(open) do
		if not a.taken and a.score > 0 then
			if a.minutes <= left then Take(a)
			elseif a.flexible and left >= 20 then Take(Cut(a, left)); a.taken = true end
		end
	end
	-- time left over: a farm (gold an hour) stretches to use it
	if left >= 10 then
		for i, a in ipairs(plan.steps) do
			if a.rate then plan.steps[i] = Cut(a, a.minutes + left); left = 0; break end
		end
	end
	for _, a in ipairs(open) do
		if not a.taken and a.score > 0 and #plan.also < 5 then plan.also[#plan.also + 1] = a end
	end
	table.sort(plan.steps, function(x, y)
		local ox, oy = ORDER[x.kind] or 9, ORDER[y.kind] or 9
		if ox ~= oy then return ox < oy end
		return (x.score or 0) > (y.score or 0)
	end)
	for _, a in ipairs(plan.steps) do
		plan.minutes = plan.minutes + a.minutes
		plan.gold, plan.xp, plan.gear = plan.gold + (a.gold or 0), plan.xp + (a.xp or 0), plan.gear + (a.gear or 0)
	end
	if #plan.steps == 0 then
		if goal == "xp" and S.AtMax() then plan.empty = "You're at the top level, so there's no XP to earn. Try Gold or Gear."
		elseif goal == "gear" and not plan.links.WarlockPal then plan.empty = "NotePal learns your gear upgrades from WarlockPal. Try Gold or XP, or add WarlockPal."
		elseif goal == "gold" and not (plan.links.ResellPal or plan.links.CashPal) then plan.empty = "NotePal learns about gold from ResellPal and CashPal. Try XP, or add one of them."
		elseif #plan.locked > 0 and #open == 0 then plan.empty = "Everything that fits is locked until the reset."
		else plan.empty = "Nothing fits that goal and time. Pick more time or another goal." end
	end
	return plan
end

-- "1h 45m", "40m"
function P.Duration(min)
	min = math.floor((min or 0) + 0.5)
	if min < 60 then return min .. "m" end
	local h, m = math.floor(min / 60), min % 60
	return m == 0 and (h .. "h") or (("%dh %02dm"):format(h, m))
end

local function Thousands(n)
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
P.Thousands = Thousands

-- the main number for a row, for this goal (mix shows whatever the activity is best at)
function P.Value(a, goal)
	local K = ns.Kit
	local function xp() return K.Color("white", "+" .. Thousands(a.xp) .. " XP") end
	local function gold() return ns.PlanU.Money(math.floor(a.gold)) end
	local function gear() return K.Color("good", ("+%d%% gear"):format(math.floor(a.gear + 0.5))) end
	if goal == "xp" and (a.xp or 0) > 0 then return xp() end
	if goal == "gold" and (a.gold or 0) > 0 then return gold() end
	if goal == "gear" and (a.gear or 0) > 0 then return gear() end
	if (a.gear or 0) >= 1 then return gear() end
	if (a.xp or 0) > 0 then return xp() end
	if (a.gold or 0) > 0 then return gold() end
	return K.Color("grey", "-")
end

---------------------------------------------------------------------------
-- NotePal: the plan as a list, each step's tasks under one heading
---------------------------------------------------------------------------
P.GROUP = "Tonight's plan"

function P.TasksFor(a)
	local out = {}
	for i, t in ipairs(a.tasks or {}) do
		out[#out + 1] = { key = a.key .. ":" .. i, text = t.text, map = t.map or (i == 1 and a.map) or nil, questID = t.questID,
			place = t.place, note = t.note }
	end
	if #out == 0 then out[1] = { key = a.key .. ":1", text = a.title, map = a.map } end
	return out
end

function P.ToNotePal(plan)
	local np = S.G("NotePalAPI")
	if not (np and type(np.Set) == "function") then return false end
	if type(np.Clear) == "function" then pcall(np.Clear, "Plan") end
	local n = 0
	for i, a in ipairs(plan.steps) do
		for j, t in ipairs(P.TasksFor(a)) do
			local ok = pcall(np.Set, "Plan", t.key, { text = t.text, group = P.GROUP, order = i * 100 + j, map = t.map,
				questID = t.questID, place = t.place, note = t.note })
			if ok then n = n + 1 end
		end
	end
	return n
end

function P.StepToNotePal(a)
	local np = S.G("NotePalAPI")
	if not (np and type(np.Set) == "function") then return false end
	for j, t in ipairs(P.TasksFor(a)) do
		pcall(np.Set, "Plan", t.key, { text = t.text, group = P.GROUP, order = 9000 + j, map = t.map, questID = t.questID, place = t.place, note = t.note })
	end
	return true
end

-- show the way: MapPal's route, else the game's map pin
function P.RouteTo(a)
	local rp = S.G("ResellPalAPI")
	if a.entry and rp and type(rp.GoFarm) == "function" then
		local ok, r = pcall(rp.GoFarm, a.entry)
		if ok and r ~= false then return true end
	end
	local mp = S.G("MapPalAPI")
	local m = a.map or (a.tasks and a.tasks[1] and a.tasks[1].map)
	if not m then
		local q = a.tasks and a.tasks[1] and a.tasks[1].questID
		if q and mp and type(mp.RouteToQuest) == "function" then return (pcall(mp.RouteToQuest, q)) end
		return false
	end
	if mp and type(mp.RouteTo) == "function" then
		local ok, r = pcall(mp.RouteTo, m.mapID, m.x, m.y, m.name)
		if ok and r then return true end
	end
	if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
		pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(m.mapID, m.x, m.y))
		if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
		return true
	end
	return false
end

---------------------------------------------------------------------------
-- Turn-in lines on the list stay current: after you turn in a quest or enter a
-- new zone, the plan's turn-in stops are worked out again from where you are
-- (finished stops drop off). Only touches the list if those lines are on it.
---------------------------------------------------------------------------
function P.RefreshTurnIns()
	if not (ns.db and type(ns.db.items) == "table") then return false end
	local np = S.G("NotePalAPI")
	if not (np and type(np.Set) == "function" and type(np.Remove) == "function") then return false end
	local old, base, group = {}, nil, P.GROUP
	for _, it in ipairs(ns.db.items) do
		if it.source == "Plan" and type(it.key) == "string" and it.key:find("^turnins:") then
			old[#old + 1] = it.key
			local b = math.floor((tonumber(it.order) or 0) / 100) * 100
			base = base and math.min(base, b) or b
			group = it.group or group
		end
	end
	if #old == 0 then return false end
	local ok, a = pcall(S.TurnIns, S.Context())
	if not ok then return false end
	for _, k in ipairs(old) do pcall(np.Remove, "Plan", k) end
	if type(a) ~= "table" then return true end
	for j, t in ipairs(P.TasksFor(a)) do
		pcall(np.Set, "Plan", t.key, { text = t.text, group = group, order = (base or 300) + j, map = t.map,
			questID = t.questID, place = t.place, note = t.note })
	end
	return true
end

do
	local ev = CreateFrame and CreateFrame("Frame")
	if ev then
		for _, e in ipairs({ "QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
		local pending = false
		ev:SetScript("OnEvent", function()
			if pending then return end
			pending = true
			-- give the quest log a moment to drop the quest you just turned in
			ns.PlanU.After(2, function() pending = false; ns.PlanU.Guard("the turn-in list", P.RefreshTurnIns) end)
		end)
	end
end
