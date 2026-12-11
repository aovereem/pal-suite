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
	{ I .. "INV_Misc_Herb_07", "Herb" }, { I .. "INV_Ore_Copper_01", "Ore" }, { I .. "INV_Box_02", "Chest" },
	{ I .. "Trade_Fishing", "Fishing" }, { I .. "INV_Misc_Note_01", "Note" }, { I .. "INV_Misc_Head_Dragon_01", "Rare" },
	{ I .. "Spell_Holy_PrayerOfHealing", "Help" }, { I .. "INV_Misc_Coin_02", "Gold" },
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
-- t = { mapID, x, y, name, tex, pin = pin table or nil }
function P.SetTarget(mapID, x, y, name, tex, pin)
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
	if not quiet then Changed() end
end

---------------------------------------------------------------------------
-- Nav: the route from you to the target, refreshed by the minimap ticker.
-- P.nav = { inst, line = {world x,y,...}, len, direct, byRoad, far = "text" }
---------------------------------------------------------------------------
local last = { x = nil, y = nil, t = 0, ver = -1, key = nil }

-- distance from point to segment
local function SegDist(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local l2 = dx * dx + dy * dy
	local t = l2 > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / l2)) or 0
	return U.Dist(px, py, ax + t * dx, ay + t * dy)
end

-- Ground route (walkable map): searched a slice per tick; follows you as you go.
local function GroundNav(inst, px, py, tx, ty, key, direct)
	local Nav = ns.Nav
	local nav = P.nav
	local fresh = nav and nav.ground and nav.key == key
	if fresh and nav.line and #nav.line >= 6 then
		local line = nav.line
		-- walked past the next bend? drop it
		while #line >= 6 and U.Dist(px, py, line[3], line[4]) < 12 do table.remove(line, 3); table.remove(line, 3) end
		line[1], line[2] = px, py
		-- wandered off the way: look again
		if #line >= 6 and SegDist(px, py, line[3], line[4], line[5], line[6]) > 70 and U.Dist(px, py, line[3], line[4]) > 70 then
			fresh = false
		end
	elseif fresh and nav.line then
		nav.line[1], nav.line[2] = px, py
	end
	if not fresh and not Nav.Busy() then
		Nav.SetDanger(S().avoidDanger ~= false, UnitLevel and UnitLevel("player"), UnitFactionGroup and UnitFactionGroup("player"))
		Nav.Start(inst, px, py, tx, ty)
		P.searchKey = key
		if not (nav and nav.key == key) then
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, searching = true, key = key, ground = true }
		else
			nav.searching = true
		end
	end
	if Nav.Busy() and P.searchKey == key then
		local st, line, len = Nav.Step(3000)
		if st == "done" then
			nav = { inst = inst, line = line, len = len, ground = true, key = key, via = Nav.via }
		elseif st == "part" then
			nav = { inst = inst, line = line, len = len, ground = true, key = key, partial = true, via = Nav.via }
		elseif st == "fail" then
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, ground = true, key = key, noWay = true }
		end
	elseif Nav.Busy() then
		Nav.Cancel()
	end
	if nav then nav.direct = direct; nav.inst = inst end
	return nav
end

-- The travel plan, looked at again every few seconds. A different plan only
-- takes over when it's clearly quicker, so the route doesn't flicker.
local planned = { key = nil, t = -99, plan = nil }
local function Sig(l) return l and (l.kind .. ":" .. math.floor(l.to.x) .. ":" .. math.floor(l.to.y)) or "" end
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
		if plan.secs > left * 0.85 then plan = old end
	end
	if plan ~= old or planned.key ~= key or planned.inst ~= inst then planned.t0 = now end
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
	local step
	if leg and leg.kind == "hearth" then
		P.nav = { far = "Use your hearthstone" .. (leg.name and (" (" .. leg.name .. ")") or ""), plan = plan }
		return P.nav
	elseif leg and leg.kind == "fly" then
		step = ns.Travel.Say(leg)
		tx, ty = leg.from.x, leg.from.y -- stay by the flight master
	elseif leg and leg.kind == "ship" then
		step = ns.Travel.Say(leg)
		tx, ty = leg.from.x, leg.from.y
	elseif leg and leg.kind == "walk" and plan and #plan.legs > 1 then
		tx, ty = leg.to.x, leg.to.y
		step = ns.Travel.Say(plan.legs[2])
	elseif ti ~= inst then
		P.nav = { far = "On another continent." } return P.nav
	end
	if step then
		-- heading for a flight master / dock first
		local nav = P.RouteTo(inst, px, py, tx, ty, ("leg:%d:%d"):format(math.floor(tx), math.floor(ty)), now)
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
	return P.RouteTo(inst, px, py, tx, ty, t.mapID .. ":" .. t.x .. ":" .. t.y, now)
end

-- The way from here to (tx, ty) on this continent: walkable map, learned roads, or straight.
function P.RouteTo(inst, px, py, tx, ty, key, now)
	local direct = U.Dist(px, py, tx, ty)
	local mode = S().routeMode or "auto"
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
			nav = { inst = inst, line = { px, py, tx, ty }, len = direct, direct = direct, byRoad = false }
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
