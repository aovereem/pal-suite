-- Turn-in route: the quests in your log that are ready to hand in, grouped by
-- the NPC who takes them, in the order that gets them all done quickest.
-- Each leg is walked/ridden, flown, or done with the hearthstone, whichever
-- costs least, counting flight fares as time by your chosen "gold vs time"
-- setting. Pickups at the same NPCs (or close to the way) come along.
local _, ns = ...
local U, C = ns.U, ns.Chain
local R = {}
ns.Route = R

local function S() return ns.db.settings end
local function DB()
	ns.db.route = ns.db.route or {}
	local d = ns.db.route
	d.taxiKnown = d.taxiKnown or {}   -- travel index -> true (flight masters you've used)
	d.taxiCost = d.taxiCost or {}     -- "from>to" -> copper
	return d
end

local FLIGHT_SPEED = 28      -- yards per second on a flight path, roughly
local FLIGHT_OVERHEAD = 25   -- talking to the flight master, take-off, landing
local DETOUR = 1.25          -- ground travel is never a straight line
local HEARTH_CAST = 12
local HEARTHSTONE = 6948
-- seconds one copper is worth, by setting
local COPPER_SECONDS = { cheap = 0.6, balanced = 0.1, fastest = 0 }

---------------------------------------------------------------------------
-- Positions in world yards
---------------------------------------------------------------------------
local function Vec(x, y)
	if CreateVector2D then return CreateVector2D(x, y) end
	return { x = x, y = y, GetXY = function(v) return v.x, v.y end }
end
local function XY(v)
	if type(v) ~= "table" then return nil end
	if type(v.GetXY) == "function" then return v:GetXY() end
	return v.x, v.y
end

local cache = {}
-- (uiMapID, x 0-100, y 0-100) -> { inst, x, y } or nil
function R.World(mapID, x, y)
	if not (mapID and x and y and C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
	local key = mapID .. ":" .. x .. ":" .. y
	local c = cache[key]
	if c ~= nil then return c or nil end
	local ok, inst, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, Vec(x / 100, y / 100))
	local wx, wy = XY(ok and pos)
	c = (ok and inst and wx) and { inst = inst, x = wx, y = wy } or false
	cache[key] = c
	return c or nil
end

function R.Player()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
	local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or not mapID then return nil end
	local ok2, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
	local mx, my = XY(ok2 and pos)
	if not mx or (issecretvalue and (issecretvalue(mx) or issecretvalue(my))) or (mx == 0 and my == 0) then return nil end
	local ok3, inst, wpos = pcall(C_Map.GetWorldPosFromMapPos, mapID, Vec(mx, my))
	local wx, wy = XY(ok3 and wpos)
	if not (ok3 and inst and wx) then return nil end
	return { inst = inst, x = wx, y = wy, mapID = mapID }
end

local function Dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

---------------------------------------------------------------------------
-- Flight masters and inns (from Data.lua), with world positions
---------------------------------------------------------------------------
local travel
local function Travel()
	if travel then return travel end
	travel = { flights = {}, inns = {} }
	for i, t in ipairs(ns.travel or {}) do
		local zone, mapID = C.ZoneInfo(t[3])
		local w = mapID and R.World(mapID, t[4], t[5])
		if w then
			local e = { index = i, name = t[2], zone = zone, mapID = mapID, mx = t[4], my = t[5], inst = w.inst, x = w.x, y = w.y }
			if t[1] == "f" then travel.flights[#travel.flights + 1] = e else travel.inns[#travel.inns + 1] = e end
		end
	end
	return travel
end
function R.ResetTravel() travel = nil end

local function Nearest(list, p, n, filter)
	local out = {}
	for _, e in ipairs(list) do
		if e.inst == p.inst and (not filter or filter(e)) then out[#out + 1] = { e = e, d = Dist(e, p) } end
	end
	table.sort(out, function(a, b) return a.d < b.d end)
	local r = {}
	for i = 1, math.min(n, #out) do r[i] = out[i].e end
	return r
end

local function KnownFlight(e)
	local known = DB().taxiKnown
	if not next(known) then return true end   -- never opened a flight map: assume you know them
	return known[e.index] == true
end

---------------------------------------------------------------------------
-- Speeds and the hearthstone
---------------------------------------------------------------------------
function R.GroundSpeed()
	local d = DB()
	if d.mountSpeed and d.mountSpeed > 7 then return d.mountSpeed end
	local lvl = C.PlayerLevel()
	if lvl >= 60 then return 14 elseif lvl >= 40 then return 11.2 end
	return 7
end

local function SampleSpeed()
	if InCombatLockdown and InCombatLockdown() then return end
	if UnitOnTaxi and UnitOnTaxi("player") then return end
	if not (IsMounted and IsMounted() and GetUnitSpeed) then return end
	local ok, speed = pcall(GetUnitSpeed, "player")
	if not ok or type(speed) ~= "number" or (issecretvalue and issecretvalue(speed)) then return end
	if speed > 7 and speed < 30 then
		local d = DB()
		if not d.mountSpeed or speed > d.mountSpeed then d.mountSpeed = speed end
	end
end

function R.HearthReady()
	local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
	if not f then return false end
	local count = GetItemCount and GetItemCount(HEARTHSTONE) or 0
	if count == 0 then return false end
	local ok, start, dur = pcall(f, HEARTHSTONE)
	return ok and (start == 0 or (start + (dur or 0)) <= (GetTime and GetTime() or 0)) or false
end

-- Where the hearthstone takes you: remembered when you set it, else the inn
-- in the zone named by the game's bind location.
function R.Bind()
	local d = DB()
	local name = GetBindLocation and GetBindLocation()
	if d.bind and (not name or d.bind.name == name) then return d.bind end
	if name then
		for _, e in ipairs(Travel().inns) do
			if e.zone == name then return { inst = e.inst, x = e.x, y = e.y, name = name } end
		end
	end
end

---------------------------------------------------------------------------
-- One leg: cheapest way from a to b. Returns { mode, seconds, copper, from, to, score }
---------------------------------------------------------------------------
local function Fare(fa, fb)
	return DB().taxiCost[fa.index .. ">" .. fb.index]
end

function R.Leg(a, b, allowHearth)
	local perCopper = COPPER_SECONDS[S().routeGold or "balanced"] or 0.1
	local speed = R.GroundSpeed()
	local best
	if a.inst == b.inst then
		local t = Dist(a, b) * DETOUR / speed
		best = { mode = "walk", seconds = t, copper = 0, score = t }
		local fas = Nearest(Travel().flights, a, 2, KnownFlight)
		local fbs = Nearest(Travel().flights, b, 2, KnownFlight)
		for _, fa in ipairs(fas) do
			for _, fb in ipairs(fbs) do
				if fa ~= fb then
					local secs = (Dist(a, fa) + Dist(fb, b)) * DETOUR / speed + Dist(fa, fb) * 1.15 / FLIGHT_SPEED + FLIGHT_OVERHEAD
					local fare = Fare(fa, fb)
					local guess = fare or math.floor(Dist(fa, fb) / 10)   -- unknown fare: about 1 copper per 10 yards
					local score = secs + guess * perCopper
					if score < best.score then
						best = { mode = "fly", seconds = secs, copper = guess, fareKnown = fare ~= nil, from = fa, to = fb, score = score }
					end
				end
			end
		end
	else
		-- another continent: boat or zeppelin, a rough flat cost
		best = { mode = "ship", seconds = 300, copper = 0, score = 300 }
	end
	if allowHearth then
		local bind = R.Bind()
		if bind and bind.inst == b.inst then
			local t = HEARTH_CAST + Dist(bind, b) * DETOUR / speed
			if t < best.score then best = { mode = "hearth", seconds = t, copper = 0, score = t, bindName = bind.name } end
		end
	end
	return best
end

---------------------------------------------------------------------------
-- Stops
---------------------------------------------------------------------------
function R.IsComplete(id)
	if C_QuestLog and C_QuestLog.IsComplete then
		local ok, done = pcall(C_QuestLog.IsComplete, id)
		if ok and done ~= nil then return done and true or false end
	end
	if GetQuestLogTitle and GetNumQuestLogEntries then
		for i = 1, GetNumQuestLogEntries() do
			local _, _, _, isHeader, _, isComplete, _, qid = GetQuestLogTitle(i)
			if not isHeader and qid == id then return isComplete == 1 or isComplete == true end
		end
	end
	return false
end

local function Finisher(id)
	local q = C.Get(id)
	if not q then return nil end
	local e, kind
	if (q.finNpc or 0) > 0 and ns.npcs[q.finNpc] then e, kind = ns.npcs[q.finNpc], "npc"
	elseif (q.finObj or 0) > 0 and ns.objects[q.finObj] then e, kind = ns.objects[q.finObj], "object" end
	if not e or not e[3] then return nil end
	local zone, mapID = C.ZoneInfo(e[2])
	return { name = e[1], zone = zone, mapID = mapID, mx = e[3], my = e[4], kind = kind }
end

-- Quests ready to hand in: { {id, name} } plus ones whose hand-in place isn't known
function R.ReadyToHandIn()
	local out, unknown = {}, {}
	for _, e in ipairs(C.ScanLog()) do
		if R.IsComplete(e.id) then
			local f = Finisher(e.id)
			if f and f.mapID then out[#out + 1] = { id = e.id, at = f } else unknown[#unknown + 1] = e.id end
		end
	end
	return out, unknown
end

local function StopKey(at) return at.name .. "@" .. tostring(at.mapID) .. ":" .. at.mx .. ":" .. at.my end

-- Build stops: turn-ins grouped by NPC, plus pickups at the same NPCs (and,
-- if the setting is on, ready quests within a short ride of a stop).
function R.Stops()
	local hand, unknown = R.ReadyToHandIn()
	local stops, byKey = {}, {}
	local function stopFor(at)
		local k = StopKey(at)
		local s = byKey[k]
		if not s then
			local w = R.World(at.mapID, at.mx, at.my)
			if not w then return nil end
			s = { name = at.name, zone = at.zone, mapID = at.mapID, mx = at.mx, my = at.my, inst = w.inst, x = w.x, y = w.y, turnIn = {}, pickUp = {} }
			byKey[k] = s
			stops[#stops + 1] = s
		end
		return s
	end
	for _, h in ipairs(hand) do
		local s = stopFor(h.at)
		if s then s.turnIn[#s.turnIn + 1] = h.id else unknown[#unknown + 1] = h.id end
	end
	if S().routePickups and #stops > 0 then
		local scan = ns.Guide.Scan()
		for _, z in pairs(scan.zones) do
			for _, id in ipairs(z.ready) do
				local w = C.Where(id)
				if w and w.kind == "npc" and w.mapID and w.x then
					local at = { name = w.name, zone = w.zone, mapID = w.mapID, mx = w.x, my = w.y }
					-- the same NPC as a turn-in, or one standing right beside it (about 10 yards)
					local s = byKey[StopKey(at)]
					local from
					if not s then
						local p = R.World(w.mapID, w.x, w.y)
						if p then
							for _, o in ipairs(stops) do
								if o.inst == p.inst and Dist(o, p) < 10 then s, from = o, w.name break end
							end
						end
					end
					if s then s.pickUp[#s.pickUp + 1] = id; if from then s.pickFrom = s.pickFrom or {}; s.pickFrom[id] = from end end
				end
			end
		end
	end
	return stops, unknown
end

---------------------------------------------------------------------------
-- Order: greedy, then 2-opt. The hearthstone goes on the one leg where it saves most.
---------------------------------------------------------------------------
local function Evaluate(start, order, stops, hearth)
	local legs, total, bestSave, bestAt = {}, 0, 0, nil
	local cur = start
	for i, si in ipairs(order) do
		local s = stops[si]
		local leg = R.Leg(cur, s, false)
		legs[i] = leg
		total = total + leg.score
		if hearth then
			local h = R.Leg(cur, s, true)
			if h.mode == "hearth" and leg.score - h.score > bestSave then bestSave, bestAt = leg.score - h.score, i; legs["h" .. i] = h end
		end
		cur = s
	end
	if bestAt then legs[bestAt] = legs["h" .. bestAt] end
	for k in pairs(legs) do if type(k) == "string" then legs[k] = nil end end
	return total - bestSave, legs
end

function R.Plan()
	local stops, unknown = R.Stops()
	local start = R.Player()
	local res = { stops = {}, legs = {}, unknown = unknown, start = start }
	if #stops == 0 then return res end
	if not start then
		-- no position (in a dungeon?): keep the list unordered
		res.stops = stops
		res.noPosition = true
		return res
	end
	local hearth = S().routeHearth and R.HearthReady()
	-- same continent first, the rest after a boat or zeppelin
	local here, away = {}, {}
	for i, s in ipairs(stops) do if s.inst == start.inst then here[#here + 1] = i else away[#away + 1] = i end end
	local function greedy(list, from)
		local order, left, cur = {}, {}, from
		for _, i in ipairs(list) do left[i] = true end
		for _ = 1, #list do
			local best, bestScore
			for i in pairs(left) do
				local sc = R.Leg(cur, stops[i], false).score
				if not bestScore or sc < bestScore then best, bestScore = i, sc end
			end
			order[#order + 1] = best
			left[best] = nil
			cur = stops[best]
		end
		return order
	end
	local order = greedy(here, start)
	local tail = greedy(away, (#order > 0 and stops[order[#order]]) or start)
	for _, i in ipairs(tail) do order[#order + 1] = i end
	-- 2-opt
	local best = Evaluate(start, order, stops, hearth)
	local improved, rounds = true, 0
	while improved and rounds < 20 and #order > 2 do
		improved, rounds = false, rounds + 1
		for i = 1, #order - 1 do
			for j = i + 1, #order do
				local cand = {}
				for k = 1, i - 1 do cand[#cand + 1] = order[k] end
				for k = j, i, -1 do cand[#cand + 1] = order[k] end
				for k = j + 1, #order do cand[#cand + 1] = order[k] end
				local sc = Evaluate(start, cand, stops, hearth)
				if sc < best - 0.5 then order, best, improved = cand, sc, true end
			end
		end
	end
	local _, legs = Evaluate(start, order, stops, hearth)
	for i, si in ipairs(order) do res.stops[i] = stops[si] end
	res.legs = legs
	local secs, copper = 0, 0
	for _, l in ipairs(legs) do secs = secs + l.seconds; copper = copper + (l.copper or 0) end
	res.seconds, res.copper = secs, copper
	return res
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
function R.Time(s)
	s = math.floor((s or 0) + 0.5)
	if s < 60 then return s .. "s" end
	return ("%dm %02ds"):format(math.floor(s / 60), s % 60)
end
function R.Money(c)
	c = math.floor(c or 0)
	if c >= 10000 then return ("%dg %ds"):format(math.floor(c / 10000), math.floor(c / 100) % 100) end
	if c >= 100 then return ("%ds %dc"):format(math.floor(c / 100), c % 100) end
	return c .. "c"
end

function R.LegText(leg, stop)
	if not leg then return "" end
	if leg.mode == "fly" then
		return ("Fly %s to %s (%s, %s%s)"):format(leg.from.name, leg.to.name, R.Time(leg.seconds),
			leg.fareKnown and "" or "about ", R.Money(leg.copper))
	elseif leg.mode == "hearth" then
		return ("Hearth to %s, then ride (%s)"):format(leg.bindName or "your inn", R.Time(leg.seconds))
	elseif leg.mode == "ship" then
		return ("Take the zeppelin or boat to %s"):format(stop and stop.zone or "the other continent")
	end
	return ("Ride to %s (%s)"):format(stop and stop.zone or "the next stop", R.Time(leg.seconds))
end

function R.StopText(s)
	return ("%s, %s %d, %d"):format(s.name, s.zone or "?", math.floor(s.mx + 0.5), math.floor(s.my + 0.5))
end

---------------------------------------------------------------------------
-- NotePal
---------------------------------------------------------------------------
local GROUP = "Turn-in route"
function R.NotePalReady()
	return type(NotePalAPI) == "table" and type(NotePalAPI.Set) == "function"
end

function R.SendToNotePal(plan, quiet)
	if not R.NotePalReady() then
		if not quiet then U.Print("NotePal isn't installed or doesn't take tasks from other addons yet.") end
		return false
	end
	plan = plan or R.Plan()
	local api = NotePalAPI
	if type(api.Clear) == "function" then pcall(api.Clear, "QuestPal", GROUP) end
	-- short and few: the next stops only, one line each; details in the tooltip
	local max = S().routeNoteStops or 3
	local sent = 0
	for i, s in ipairs(plan.stops) do
		if sent >= max then break end
		if #s.turnIn > 0 then
			sent = sent + 1
			local first = C.Get(s.turnIn[1]).name
			local text = ("%s, %s: %s%s"):format(s.name, s.zone or "?", first, #s.turnIn > 1 and " and others" or "")
			local lines = {}
			local leg = plan.legs[i]
			if leg then lines[#lines + 1] = R.LegText(leg, s) end
			lines[#lines + 1] = ("At %s"):format(R.StopText(s))
			for _, id in ipairs(s.turnIn) do lines[#lines + 1] = "Hand in: " .. C.Get(id).name end
			for k, id in ipairs(s.pickUp) do
				if k > 3 then lines[#lines + 1] = ("...and %d more available (see the Turn-ins tab)"):format(#s.pickUp - 3) break end
				lines[#lines + 1] = "Accept: " .. C.Get(id).name
			end
			-- where the NPC stands: Alt+click the line in NotePal to map the path (with MapPal)
			local map = s.mapID and s.mx and { mapID = s.mapID, x = s.mx / 100, y = s.my / 100, name = s.name } or nil
			pcall(api.Set, "QuestPal", "route" .. sent, { text = text, group = GROUP, order = sent, note = table.concat(lines, "\n"), map = map })
		end
	end
	local total = 0
	for _, s in ipairs(plan.stops) do if #s.turnIn > 0 then total = total + 1 end end
	if not quiet then
		U.Print(("Sent the next %d of %d stop%s to NotePal."):format(sent, total, total == 1 and "" or "s"))
	end
	return true
end

-- Take QuestPal's route lines off the NotePal list.
function R.ClearNotePal()
	if R.NotePalReady() and type(NotePalAPI.Clear) == "function" then pcall(NotePalAPI.Clear, "QuestPal", GROUP) end
end

-- Keep NotePal's copy current when the set of finished quests changes.
local lastKey
function R.SyncIfChanged()
	if not (S().routeNotePal and R.NotePalReady()) then return end
	local hand = R.ReadyToHandIn()
	local ids = {}
	for _, h in ipairs(hand) do ids[#ids + 1] = h.id end
	table.sort(ids)
	local key = table.concat(ids, ",")
	if key == lastKey then return end
	lastKey = key
	R.SendToNotePal(nil, true)
end

---------------------------------------------------------------------------
-- Learning flight masters and fares, the bind point and mount speed
---------------------------------------------------------------------------
local function OnTaxiMap()
	if not (NumTaxiNodes and TaxiNodeGetType and TaxiNodePosition) then return end
	local here = R.Player()
	local cur = here and Nearest(Travel().flights, here, 1)[1]
	if cur and Dist(cur, here) > 60 then cur = nil end
	local d = DB()
	if cur then d.taxiKnown[cur.index] = true end
	local mapID = GetTaxiMapID and GetTaxiMapID()
	if not mapID then return end
	for i = 1, NumTaxiNodes() do
		local kind = TaxiNodeGetType(i)
		if kind == "REACHABLE" or kind == "CURRENT" then
			local x, y = TaxiNodePosition(i)
			local w = x and R.World(mapID, x * 100, y * 100)
			local fm = w and Nearest(Travel().flights, w, 1)[1]
			if fm and Dist(fm, w) < 400 then
				d.taxiKnown[fm.index] = true
				if cur and kind == "REACHABLE" and TaxiNodeCost then
					local ok, cost = pcall(TaxiNodeCost, i)
					if ok and type(cost) == "number" then d.taxiCost[cur.index .. ">" .. fm.index] = cost end
				end
			end
		end
	end
end

function R.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "TAXIMAP_OPENED", "HEARTHSTONE_BOUND" }) do pcall(ev.RegisterEvent, ev, e) end
	-- how fast your mount is: sampled every few seconds while riding
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, function() U.Guard("mount speed", SampleSpeed) end) end
	-- after logging in: replace whatever route lines NotePal still holds (older
	-- versions sent every stop), or remove them if the setting is off
	if C_Timer then
		C_Timer.After(8, function()
			if S().routeNotePal then lastKey = nil; U.Guard("the NotePal route", R.SyncIfChanged)
			else U.Guard("the NotePal route", R.ClearNotePal) end
		end)
	end
	ev:SetScript("OnEvent", function(_, e)
		if e == "TAXIMAP_OPENED" then U.Guard("learning flight paths", OnTaxiMap)
		elseif e == "HEARTHSTONE_BOUND" then
			local p = R.Player()
			if p then DB().bind = { inst = p.inst, x = p.x, y = p.y, name = GetBindLocation and GetBindLocation() } end
		end
	end)
end
