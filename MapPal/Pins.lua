-- Your own pins, and the one you're heading to (the target). The target can
-- also be any NPC from the map layers, or the game's own map pin (Ctrl-click on
-- the map, or QuestPal's "Show on map"). Nav works out the route to it.
local _, ns = ...
local U, Geo = ns.U, ns.Geo
local P = {}
ns.Pins = P

local RT = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local I = "Interface\\Icons\\"
P.ICONS = {
	{ RT .. 1, "Star" }, { RT .. 2, "Circle" }, { RT .. 3, "Diamond" }, { RT .. 4, "Triangle" },
	{ RT .. 5, "Moon" }, { RT .. 6, "Square" }, { RT .. 7, "Cross" }, { RT .. 8, "Skull" },
	-- the game's own map, cursor and gossip art (file numbers, all checked in Forever's files)
	{ 131018, "Herb" }, { 131025, "Ore" }, { 308481, "Chest" }, { 303902, "Fishing" },
	{ 132053, "Note" }, { 311238, "Rare" }, { 132054, "Help" }, { 131014, "Gold" },
}
function P.Tex(icon)
	local e = P.ICONS[icon or 1] or P.ICONS[1]
	return e[1]
end

local function S() return ns.db.settings end
local function DB() return ns.db end

P.changed = 0
local function Changed() P.changed = P.changed + 1; if ns.Redraw then ns.Redraw() end end
P.Changed = Changed

function P.All() return DB().pins end

function P.Add(mapID, x, y, icon, name)
	local pin = { mapID = mapID, x = x, y = y, icon = icon or S().lastIcon or 1, name = name or "" }
	table.insert(DB().pins, pin)
	Changed()
	return pin
end

function P.Remove(pin)
	for i, p in ipairs(DB().pins) do
		if p == pin then table.remove(DB().pins, i) break end
	end
	if P.IsTarget(pin) then P.ClearTarget(true) end
	Changed()
end

function P.Label(pin)
	if pin.name and pin.name ~= "" then return pin.name end
	return (P.ICONS[pin.icon] or P.ICONS[1])[2] .. " pin"
end

---------------------------------------------------------------------------
-- Target
---------------------------------------------------------------------------
-- A short splash near the top of the screen when a new route starts, so a
-- click (Alt+click an item, a NotePal task, a map icon) visibly did something.
local splash
function P.Splash(text, tex)
	if not (UIParent and CreateFrame) then return end
	if not splash then
		splash = CreateFrame("Frame", "MapPalSplash", UIParent)
		splash:SetSize(640, 30)
		splash:SetPoint("TOP", UIParent, "TOP", 0, -190)
		splash:SetFrameStrata("HIGH")
		splash:EnableMouse(false)
		splash.text = splash:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		splash.text:SetPoint("CENTER")
		splash.text:SetWidth(620)
		splash:SetScript("OnUpdate", function(self, elapsed)
			self.t = (self.t or 0) + elapsed
			if self.t > 3.5 then self:Hide()
			elseif self.t > 2.5 then self:SetAlpha(1 - (self.t - 2.5)) end
		end)
	end
	local pic = tex and ("|T" .. tostring(tex) .. ":20:20:0:0:64:64:5:59:5:59|t ") or ""
	splash.text:SetText(pic .. text)
	splash.t = 0
	splash:SetAlpha(1)
	splash:Show()
	if PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING) end
end

-- t = { mapID, x, y, name, tex, pin = pin table or nil }
function P.SetTarget(mapID, x, y, name, tex, pin)
	local old = DB().target
	if not (old and old.mapID == mapID and old.name == name and math.abs(old.x - x) < 1e-4 and math.abs(old.y - y) < 1e-4) then
		local zone = ns.Geo and ns.Geo.ZoneOf and ns.Geo.MapName(ns.Geo.ZoneOf(mapID))
		U.Guard("showing the route splash", P.Splash, "Heading to |cffffffff" .. (name or "your target") .. (zone and (", " .. zone) or "") .. "|r", tex)
	end
	DB().target = { mapID = mapID, x = x, y = y, name = name, tex = tex }
	P.targetPin = pin
	P.nav = nil
	Changed()
end

function P.Target() return DB().target end

function P.IsTarget(pin)
	local t = DB().target
	return t and pin and t.mapID == pin.mapID and math.abs(t.x - pin.x) < 1e-4 and math.abs(t.y - pin.y) < 1e-4
end

function P.TargetPin(pin)
	if P.IsTarget(pin) then P.ClearTarget() return end
	P.SetTarget(pin.mapID, pin.x, pin.y, P.Label(pin), P.Tex(pin.icon), pin)
end

function P.ClearTarget(quiet)
	DB().target = nil
	P.nav = nil
	if ns.Nav and ns.Nav.Busy() then ns.Nav.Cancel() end
	if ns.Indoor and ns.Indoor.Cancel then ns.Indoor.Cancel() end
	if not quiet then Changed() end
end

---------------------------------------------------------------------------
-- Nav: the route from you to the target, refreshed by the minimap ticker.
-- P.nav = { inst, line = {world x,y,...}, len, direct, byRoad, far = "text" }
---------------------------------------------------------------------------
local last = { x = nil, y = nil, t = 0, ver = -1, key = nil }

-- Is the stretch line[i..i+3] a straight-line guess rather than a known way?
-- (straight routes, no way found, the bit off the mapped ground at either end)
function P.IsGuess(nav, i, last)
	if not nav then return false end
	if nav.guessAll then return true end
	if i == 1 and (nav.guessFirst or nav.drawLine) then return true end
	if i == last and nav.guessLast then return true end
	return false
end
local OFF_MAP = 30 -- yards from the mapped ground before the first/last stretch counts as a guess
local function MarkEnds(nav)
	local l = nav.line
	if not l or #l < 4 then return nav end
	nav.guessFirst = U.Dist(l[1], l[2], l[3], l[4]) > OFF_MAP
	nav.guessLast = nav.partial or U.Dist(l[#l - 3], l[#l - 2], l[#l - 1], l[#l]) > OFF_MAP
	return nav
end

-- distance from point to segment
local function SegDist(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / l2)) or 0
	return U.Dist(px, py, ax + t * dx, ay + t * dy)
end

-- Off the way: draw a short grey line from you back onto it (the nearest point of the
-- stretch you should be on) instead of stretching the route out to where you stand.
local JOIN = 8 -- yards off before the grey "back to the path" line shows
local function JoinLine(nav, px, py, ax, ay, off, min)
	local line = nav.line
	if off <= (min or JOIN) or not ax or #line < 4 then nav.drawLine = nil return end
	local bx, by = line[3], line[4]
	local dx, dy = bx - ax, by - ay
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / l2)) or 0
	local d = nav.drawLine or {}
	for i = #d, 1, -1 do d[i] = nil end
	d[1], d[2], d[3], d[4] = px, py, ax + t * dx, ay + t * dy
	for i = 3, #line do d[#d + 1] = line[i] end
	nav.drawLine = d
end
-- the line to draw: the way, or you -> back to the way -> the way
function P.DrawLine(nav) return nav and (nav.drawLine or nav.line) end

-- Ground route (walkable map): searched a slice per tick; follows you as you go.
local function GroundNav(inst, px, py, tx, ty, key, direct)
	local Nav = ns.Nav
	local nav = P.nav
	local fresh = nav and nav.ground and nav.key == key
	-- a search that never got going (or was dropped): start it, but not every frame
	if fresh and nav.searching and not Nav.Busy() and (GetTime and GetTime() or 0) - (nav.lookedAt or -99) > 5 then fresh = false end
	if fresh and nav.line and #nav.line >= 6 then
		local line = nav.line
		-- walked past the next bend? drop it
		-- the bend you last passed: line[1] is always you, so it can't say where the way runs
		if not nav.bx then nav.bx, nav.by = line[1], line[2] end
		while #line >= 6 and U.Dist(px, py, line[3], line[4]) < 12 do
			nav.bx, nav.by = line[3], line[4]
			table.remove(line, 3); table.remove(line, 3); nav.guessFirst = false
		end
		-- how far you are from the way: the stretch you're on, or one of the next few
		local best, bestD = nil, SegDist(px, py, nav.bx, nav.by, line[3], line[4])
		for k = 3, math.min(#line - 3, 15), 2 do
			local d = SegDist(px, py, line[k], line[k + 1], line[k + 2], line[k + 3])
			if d < bestD then best, bestD = k, d end
		end
		if best then
			-- you're on a later stretch (cut a corner, or walked past a bend more than 12 yd
			-- to its side): the bend at its start is behind you, so drop it and everything before
			-- it, or the line runs back to it and trails behind you
			nav.bx, nav.by = line[best], line[best + 1]
			for _ = 3, best + 1 do table.remove(line, 3) end
			nav.guessFirst = false
		end
		line[1], line[2] = px, py
		nav.offBy = bestD
		JoinLine(nav, px, py, nav.bx, nav.by, bestD)
		-- wandered well off the way: look again, but rarely (each search costs CPU),
		-- and only once you've actually moved since the last look
		local t = GetTime and GetTime() or 0
		if bestD > 35 and bestD > (nav.startOff or 0) + 20 and t - (nav.lookedAt or 0) > 10
			and U.Dist(px, py, nav.lookX or px, nav.lookY or py) > 30 then
			fresh = false
		end
	elseif fresh and nav.line then
		nav.line[1], nav.line[2] = px, py
		nav.drawLine = nil
	end
	if not fresh and not Nav.Busy() then
		Nav.SetDanger(S().avoidDanger ~= false, UnitLevel and UnitLevel("player"), UnitFactionGroup and UnitFactionGroup("player"))
		Nav.Start(inst, px, py, tx, ty)
		P.searchKey = key
		if not (nav and nav.key == key) then
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, searching = true, key = key, ground = true, guessAll = true }
		else
			-- looking again with a route already on screen: keep showing it as it is
			nav.searching = true
			nav.recheck = true
		end
		nav.lookedAt = GetTime and GetTime() or 0
		nav.lookX, nav.lookY = px, py
	end
	if Nav.Busy() and P.searchKey == key then
		local st, line, len = Nav.Step(20000)
		local looked = nav and nav.lookedAt
		local lx, ly = nav and nav.lookX, nav and nav.lookY
		-- a "way" that swims the open sea isn't one: say so, and draw the straight guess
		if (st == "done" or st == "part") and Nav.LongestSwim(inst, line) > Nav.SEA then
			st = "sea"
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, ground = true, key = key, noWalk = true, guessAll = true, lookedAt = looked, lookX = lx, lookY = ly }
		end
		if st ~= "busy" then Nav.Trim(inst) end
		if st == "done" then
			nav = MarkEnds({ inst = inst, line = line, len = len, ground = true, key = key, via = Nav.via, lookedAt = looked, lookX = lx, lookY = ly })
		elseif st == "part" then
			nav = MarkEnds({ inst = inst, line = line, len = len, ground = true, key = key, partial = true, via = Nav.via, lookedAt = looked, lookX = lx, lookY = ly })
		elseif st == "fail" then
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, ground = true, key = key, noWay = true, guessAll = true }
		end
	elseif Nav.Busy() then
		-- a search for something else (an old target) is still running: drop it, look next time
		Nav.Cancel()
		if not (nav and nav.key == key) then
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, searching = true, key = key, ground = true, guessAll = true }
		end
	end
	-- a search for this target is still running but the route was cleared meanwhile
	-- (target set again, a loop back to the same stop): show the straight guess till it's done
	if not (nav and nav.ground and nav.key == key) then
		nav = { inst = inst, line = { px, py, tx, ty }, len = direct, searching = true, key = key, ground = true, guessAll = true,
			lookedAt = GetTime and GetTime() or 0, lookX = px, lookY = py }
	end
	if nav then
		nav.direct = direct; nav.inst = inst
		-- how far you stood from the way when it was found (off the mapped ground at the start)
		if not nav.searching and not nav.startOff and nav.line and #nav.line >= 4 then
			nav.startOff = U.Dist(px, py, nav.line[3], nav.line[4])
			if #nav.line >= 6 then nav.startOff = SegDist(px, py, nav.line[3], nav.line[4], nav.line[5], nav.line[6]) end
		end
	end
	return nav
end

-- The travel plan, looked at again every few seconds. A different plan only
-- takes over when it's clearly quicker, so the route doesn't flicker.
local planned = { key = nil, t = -99, plan = nil }
local function Sig(l) return l and (l.kind .. ":" .. math.floor(l.to.x) .. ":" .. math.floor(l.to.y)) or "" end
-- where a plan's first step takes you now: the flight master or dock you board at, or the end of a walk
local function LegSpot(l)
	if not l then return nil end
	local p = (l.kind == "fly" or l.kind == "ship") and l.from or l.to
	if p and p.x then return p.x, p.y end
end
function P.FirstLeg(inst, px, py, ti, tx, ty, now)
	if not ns.Travel then return nil end
	local key = ti .. ":" .. math.floor(tx) .. ":" .. math.floor(ty)
	if planned.key == key and planned.inst == inst and now - planned.t < 5 and planned.plan then
		return planned.plan.legs[1], planned.plan
	end
	local plan = ns.Travel.Plan({ inst = inst, x = px, y = py }, { inst = ti, x = tx, y = ty })
	local old = planned.plan
	if old and planned.key == key and planned.inst == inst and plan and Sig(plan.legs[1]) ~= Sig(old.legs[1]) then
		local left = old.secs - (now - planned.t0)
		-- keep the old plan only while it still fits: time left on it, and you're not moving away
		-- from where its first step goes (after a flight or a portal the old first step is far behind)
		local fx, fy = LegSpot(old.legs[1])
		local away = fx and planned.d0 and U.Dist(px, py, fx, fy) > planned.d0 + 150
		if left > 0 and not away and plan.secs > left * 0.85 then plan = old end
	end
	if plan ~= old or planned.key ~= key or planned.inst ~= inst then
		planned.t0 = now
		local fx, fy = LegSpot(plan and plan.legs[1])
		planned.d0 = fx and U.Dist(px, py, fx, fy) or nil
	end
	planned.key, planned.inst, planned.t, planned.plan = key, inst, now, plan
	return plan and plan.legs[1], plan
end

function P.UpdateNav(now)
	local t = DB().target
	if not t then P.nav = nil if ns.Nav then ns.Nav.Cancel() end return nil end
	if UnitOnTaxi and UnitOnTaxi("player") then P.nav = { far = "Flying." } return P.nav end
	local inst, px, py = Geo.Player()
	if not inst then P.nav = { far = "Your position is hidden here." } return P.nav end
	local ti, tx, ty = Geo.World(t.mapID, t.x, t.y)
	if not ti then P.nav = { far = "Can't place the target." } return P.nav end
	-- the quickest way may start with a flight, the hearthstone or a zeppelin
	local leg, plan = P.FirstLeg(inst, px, py, ti, tx, ty, now or 0)
	local step, lmap
	if leg and leg.kind == "hearth" then
		P.nav = { far = "Use your hearthstone" .. (leg.name and (" (" .. leg.name .. ")") or ""), plan = plan }
		return P.nav
	elseif leg and leg.kind == "fly" then
		step = ns.Travel.Say(leg)
		tx, ty, lmap = leg.from.x, leg.from.y, leg.from.mapID -- stay by the flight master
	elseif leg and leg.kind == "ship" then
		step = ns.Travel.Say(leg)
		tx, ty = leg.from.x, leg.from.y
	elseif leg and leg.kind == "walk" and plan and #plan.legs > 1 then
		tx, ty, lmap = leg.to.x, leg.to.y, leg.to.mapID
		step = ns.Travel.Say(plan.legs[2])
	elseif ti ~= inst then
		P.nav = { far = "On another continent." } return P.nav
	end
	if step then
		-- heading for a flight master / dock first
		local nav = P.RouteTo(inst, px, py, tx, ty, ("leg:%d:%d"):format(math.floor(tx), math.floor(ty)), now, lmap)
		nav.step, nav.plan = step, plan
		return nav
	end
	local direct = U.Dist(px, py, tx, ty)
	if direct < (S().arriveYards or 10) then
		local name = t.name or "the target"
		if ns.Trip and ns.Trip.Arrived(t) then
			if PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING) end
			return P.nav
		end
		if S().clearOnArrive then
			P.ClearTarget()
			U.Print(("You've arrived at %s."):format(name))
			if PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING) end
			return nil
		end
	end
	return P.RouteTo(inst, px, py, tx, ty, t.mapID .. ":" .. t.x .. ":" .. t.y, now, t.mapID)
end

-- The way from here to (tx, ty) on this continent: walkable map, learned roads, or straight.
-- Cities that are one big building: the walkable map (open ground) doesn't cover them.
P.INDOOR_MAPS = { [1458] = "Undercity", [1455] = "Ironforge" }

-- Inside a city building with a floor map (Undercity): route over its floors,
-- stairs and lifts; outside it but going in: walk to the way in first.
local function IndoorNav(inst, px, py, tx, ty, key, direct, here, tmap)
	local IN = ns.Indoor
	local nav = P.nav
	local fresh = nav and nav.indoorKey == key and nav.line and not nav.redo
	if fresh then
		local line = nav.line
		-- passed a stair or lift? drop its note
		while nav.marks and nav.marks[1] and U.Dist(px, py, nav.marks[1].x, nav.marks[1].y) < 4 do -- at it: on to the next
			table.remove(nav.marks, 1)
			nav.redraw = true
		end
		if not nav.bx then nav.bx, nav.by = line[1], line[2] end
		while #line >= 6 and U.Dist(px, py, line[3], line[4]) < 6 do
			nav.bx, nav.by = line[3], line[4]
			table.remove(line, 3); table.remove(line, 3); nav.guessFirst = false
		end
		line[1], line[2] = px, py
		-- off the way (not on the stretch you're walking, nor the next one): look again,
		-- at most every 8 s and only after moving since the last look
		local off = SegDist(px, py, nav.bx, nav.by, line[3], line[4])
		if #line >= 6 then off = math.min(off, SegDist(px, py, line[3], line[4], line[5], line[6])) end
		nav.offBy = off
		JoinLine(nav, px, py, nav.bx, nav.by, off, 5)
		local t = GetTime and GetTime() or 0
		if off > 20 and t - (nav.lookedAt or 0) > 8 and U.Dist(px, py, nav.lookX or px, nav.lookY or py) > 20 then
			fresh = false
		end
	end
	if not fresh and nav and nav.indoorKey == key and IN.Busy() and P.indoorSearch == key then fresh = true end -- already looking
	if not fresh then
		local a, plan = IN.Plan(inst, px, py, here, tx, ty, tmap)
		if not plan then return nil end
		if plan.kind == "toDoor" then
			local n = GroundNav(inst, px, py, plan.x, plan.y, key .. ":door", U.Dist(px, py, plan.x, plan.y))
			n.step = "into " .. plan.name
			return n
		end
		if ns.Nav then ns.Nav.Cancel() end
		IN.Start(a, plan.s, plan.g)
		P.indoorSearch = key
		local old = nav and nav.indoorKey == key and nav.line and not nav.guessAll and nav
		if old then
			-- keep showing the old way while the new one is worked out
			old.searching, old.recheck, old.lookedAt = true, true, GetTime and GetTime() or 0
			nav = old
		else
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, searching = true, indoor = plan.name, indoorKey = key,
				guessAll = true, out = plan.out, lookedAt = GetTime and GetTime() or 0 }
		end
		nav.lookX, nav.lookY = px, py
	end
	if IN.Busy() and P.indoorSearch == key then
		local st, pts, marks = IN.Step(20000)
		if st == "done" then
			local line = IN.Line(pts, marks)
			table.insert(line, 1, py); table.insert(line, 1, px) -- you, then the nearest floor
			if nav.out then line[#line + 1] = tx; line[#line + 1] = ty end
			nav = MarkEnds({ inst = inst, line = line, indoor = nav.indoor, indoorKey = key, marks = marks, out = nav.out, lookedAt = nav.lookedAt, lookX = nav.lookX, lookY = nav.lookY })
			if nav.out then nav.guessLast = true; nav.step = "out of " .. nav.indoor end
			local vias
			for _, mk in ipairs(marks) do if mk.kind == "lift" then vias = vias or {}; vias[#vias + 1] = mk.name end end
			nav.via = vias
			nav.redraw = true
		elseif st == "fail" then
			nav = { inst = inst, line = { px, py, tx, ty }, indoor = nav.indoor, indoorKey = key, noWay = true, guessAll = true, lookedAt = nav.lookedAt, lookX = nav.lookX, lookY = nav.lookY }
		end
	end
	nav.direct, nav.inst, nav.len = direct, inst, nil
	if nav.redraw then
		nav.redraw = nil
		P.nav = nav -- the map draws the stair and lift notes from P.nav
		if ns.Redraw then ns.Redraw() end
	end
	return nav
end

function P.RouteTo(inst, px, py, tx, ty, key, now, tmap)
	local direct = U.Dist(px, py, tx, ty)
	local mode = S().routeMode or "auto"
	local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	if mode ~= "direct" and S().useGround ~= false and ns.Indoor then
		local nav = IndoorNav(inst, px, py, tx, ty, key, direct, here, tmap)
		if nav then
			nav.px, nav.py, nav.tx, nav.ty = px, py, tx, ty
			P.nav = nav
			return nav
		end
	end
	if here and P.INDOOR_MAPS[here] and not (ns.Indoor and ns.Indoor.Has(here)) then
		if ns.Nav then ns.Nav.Cancel() end
		P.nav = { inst = inst, line = { px, py, tx, ty }, len = direct, direct = direct, guessAll = true, indoors = true,
			px = px, py = py, tx = tx, ty = ty }
		return P.nav
	end
	if mode ~= "direct" and ns.Nav and ns.Nav.Has(inst) and S().useGround ~= false then
		local nav = GroundNav(inst, px, py, tx, ty, key, direct)
		nav.px, nav.py, nav.tx, nav.ty = px, py, tx, ty
		P.nav = nav
		return nav
	end
	local nav = P.nav
	if nav and nav.ground then nav = nil end
	local stale = not nav or not nav.line or last.key ~= key or last.ver ~= ns.Roads.version
		or U.Dist(px, py, last.x or 0, last.y or 0) > 20 or (now or 0) - last.t > 3
	if stale then
		local road, line
		if mode ~= "direct" then road, line = ns.Roads.Route(inst, px, py, tx, ty) end
		local useRoad = road and (mode == "road" or road <= direct * (S().detour or 1.5))
		if useRoad then
			nav = { inst = inst, line = line, len = road, direct = direct, byRoad = true }
		else
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, direct = direct, byRoad = false, guessAll = true }
		end
		last.x, last.y, last.t, last.ver, last.key = px, py, now or 0, ns.Roads.version, key
	else
		-- keep the trail, but start it from where you are now
		nav.line[1], nav.line[2] = px, py
		if not nav.byRoad then nav.line[3], nav.line[4] = tx, ty; nav.len = direct end
		nav.direct = direct
	end
	nav.px, nav.py, nav.tx, nav.ty = px, py, tx, ty
	P.nav = nav
	return nav
end

-- Yards left along the route from where you stand.
function P.Remaining(nav)
	local line = nav.line
	local d = 0
	for i = 1, #line - 3, 2 do d = d + U.Dist(line[i], line[i + 1], line[i + 2], line[i + 3]) end
	return d
end

-- Follow the game's own map pin (Ctrl-click on the map, QuestPal's "Show on map").
function P.FromUserWaypoint()
	if not S().followWaypoint then return end
	if not (C_Map and C_Map.GetUserWaypoint) then return end
	local ok, wp = pcall(C_Map.GetUserWaypoint)
	if not ok or not wp or not wp.uiMapID or not wp.position then return end
	local x, y
	if type(wp.position.GetXY) == "function" then x, y = wp.position:GetXY() else x, y = wp.position.x, wp.position.y end
	if not x then return end
	P.SetTarget(wp.uiMapID, x, y, "Map pin", "Interface\\Icons\\INV_Misc_Map_01")
end

---------------------------------------------------------------------------
-- MapPalAPI: lets other Pals (NotePal, QuestPal...) start a route.
--   MapPalAPI.version                         3
--   MapPalAPI.RouteTo(mapID, x, y, name, tex) x, y as 0-1 (or 0-100) on that map; true if routed
--   MapPalAPI.RouteToQuest(questID, name)     to the quest's spot on the map, as the game shows it
--   (2) MapPalAPI.SoldBy(itemID)              number of vendors of your faction who sell it (0 = none known)
--   (2) MapPalAPI.NearestVendor(itemID)       { name, title, zone, mapID, x, y (0-1), far = "320 yd" } or nil
--   (2) MapPalAPI.RouteToVendor(itemID)       head to the nearest seller (says so in chat); true if routed
--   (2) MapPalAPI.VendorItem(name)            itemID, proper name of an item vendors sell, by name (any case)
--   (2) MapPalAPI.VendorSearch(text, max)     { {id, name}, ... } items vendors sell whose name has those words
--   (3) MapPalAPI.CanFarm(itemID)             true if mobs in the open world drop it (needs DropPal)
--   (3) MapPalAPI.FarmItem(itemID, need, have) loop round the best spot to farm it (says so in chat); true if started
--   (3) MapPalAPI.CanFarmName(text)           "mob" / "item" / nil: what a typed name ("boars", "small egg") is
--   (3) MapPalAPI.FarmName(text, need, have)  the same for a typed name: a mob to kill or an item to farm
--   (3) MapPalAPI.FarmHint(itemID or text, need) { name, zone, far, mins } the best spot, for tooltips
--   (3) MapPalAPI.GatherLoop(kind)            "herb" / "ore": start the herb or ore loop round you (ResellPal's Farm tab); true if started
---------------------------------------------------------------------------
local function QuestSpot(questID)
	if not (C_QuestLog and questID) then return nil end
	if C_QuestLog.GetNextWaypoint then
		local ok, m, x, y = pcall(C_QuestLog.GetNextWaypoint, questID)
		if ok and m and x then return m, x, y end
	end
	if not C_QuestLog.GetQuestsOnMap then return nil end
	-- the map you're on, then wider maps around it
	local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	for _ = 1, 4 do
		if not m then break end
		local ok, list = pcall(C_QuestLog.GetQuestsOnMap, m)
		if ok and type(list) == "table" then
			for _, q in ipairs(list) do
				if q.questID == questID and q.x then return m, q.x, q.y end
			end
		end
		local info = C_Map.GetMapInfo and C_Map.GetMapInfo(m)
		m = info and info.parentMapID ~= 0 and info.parentMapID or nil
	end
end

local function Shop() return ns.db and ns.Shop end
local function Farm() return ns.db and ns.Farm end
MapPalAPI = {
	version = 3,
	GatherLoop = function(kind)
		if not (ns.db and ns.GatherRun and (kind == "herb" or kind == "ore")) then return false end
		return ns.GatherRun.Start(kind) and true or false
	end,
	CanFarm = function(itemID)
		return Farm() and ns.Farm.CanItem(tonumber(itemID)) or false
	end,
	FarmItem = function(itemID, need, have)
		if not Farm() then return false end
		return ns.Farm.GoItem(tonumber(itemID), tonumber(need), tonumber(have)) and true or false
	end,
	CanFarmName = function(text)
		if not (Farm() and type(text) == "string") then return nil end
		return (ns.Farm.Find(text))
	end,
	FarmName = function(text, need, have)
		if not (Farm() and type(text) == "string") then return false end
		return ns.Farm.GoName(text, tonumber(need), tonumber(have)) and true or false
	end,
	FarmHint = function(what, need)
		if not Farm() then return nil end
		local F = ns.Farm
		local src = {}
		if tonumber(what) then
			src = F.Droppers(tonumber(what))
		elseif type(what) == "string" then
			local kind, id = F.Find(what)
			if kind == "mob" then for _, n in ipairs(F.MobsNamed(what)) do src[#src + 1] = { npc = n, w = 1 } end
			elseif kind == "item" then src = F.Droppers(id) end
		end
		return F.Hint(tostring(what) .. ":" .. tostring(need), src, need)
	end,
	SoldBy = function(itemID)
		if not Shop() then return 0 end
		local seen, n = {}, 0
		for _, s in ipairs(ns.Shop.Sellers(itemID)) do if not seen[s.npc] then seen[s.npc] = true; n = n + 1 end end
		return n
	end,
	NearestVendor = function(itemID)
		if not Shop() then return nil end
		local r = ns.Shop.Nearest(tonumber(itemID) or 0)
		if not r then return nil end
		return { name = r.name, title = r.title, zone = r.zone, mapID = r.mapID, x = r.x, y = r.y, far = ns.Shop.HowFar(r) }
	end,
	RouteToVendor = function(itemID)
		if not Shop() then return false end
		return ns.Shop.Go(tonumber(itemID)) ~= nil
	end,
	VendorItem = function(name)
		if not Shop() then return nil end
		return ns.Shop.FindItem(name)
	end,
	VendorSearch = function(text, max)
		if not Shop() then return {} end
		local out = {}
		for _, e in ipairs(ns.Shop.Search(text, max or 10)) do out[#out + 1] = { id = e.id, name = e.name } end
		return out
	end,
	RouteTo = function(mapID, x, y, name, tex)
		if not (ns.db and tonumber(mapID) and tonumber(x) and tonumber(y)) then return false end
		x, y = tonumber(x), tonumber(y)
		if x > 1 or y > 1 then x, y = x / 100, y / 100 end
		P.SetTarget(tonumber(mapID), x, y, name or "Target", tex or "Interface\\Icons\\INV_Misc_Map_01")
		return true
	end,
	RouteToQuest = function(questID, name)
		if not ns.db then return false end
		local m, x, y = QuestSpot(tonumber(questID))
		if not m then return false end
		local inLog = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
		P.SetTarget(m, x, y, name or (C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)) or "Quest", inLog and 132048 or 132049)
		return true
	end,
}
