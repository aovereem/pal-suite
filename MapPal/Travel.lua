-- Getting there the quickest way: on foot or mount, by flight path (only the
-- ones you've learned), with the hearthstone when it's ready, and by zeppelin
-- or boat between continents. Mage portals and summons don't count.
-- T.Plan(...) gives legs; the route on the map always heads for the first one.
local _, ns = ...
local U = ns.U
local T = {}
ns.Travel = T

local FLIGHT_SPEED = 28    -- yards a second on a flight path, roughly
local FLIGHT_EXTRA = 25    -- talking to the flight master, take-off, landing
local DETOUR = 1.25        -- ground travel is never a straight line
local HEARTH_CAST = 12
local HEARTHSTONE = 6948
local HEARTH_SPELL = 8690

-- Zeppelins and boats. Ends are where you board (the zeppelin master, the
-- wharfmaster), from the world database. secs = average wait + the ride.
-- side: who can use it ("H", "A" or both).
T.LINKS = {
	{ name = "Zeppelin to Undercity", back = "Zeppelin to Orgrimmar", side = "H", secs = 320,
		a = { inst = 1, x = 1331.11, y = -4649.45, name = "Orgrimmar zeppelin tower" },
		b = { inst = 0, x = 2064.01, y = 288.57, name = "Tirisfal zeppelin tower" } },
	{ name = "Zeppelin to Grom'gol", back = "Zeppelin to Orgrimmar", side = "H", secs = 275,
		a = { inst = 1, x = 1354.03, y = -4642.61, name = "Orgrimmar zeppelin tower" },
		b = { inst = 0, x = -12441.3, y = 215.02, name = "Grom'gol zeppelin tower" } },
	{ name = "Zeppelin to Grom'gol", back = "Zeppelin to Undercity", side = "H", secs = 300,
		a = { inst = 0, x = 2054.57, y = 241.68, name = "Tirisfal zeppelin tower" },
		b = { inst = 0, x = -12417.8, y = 208.33, name = "Grom'gol zeppelin tower" } },
	{ name = "Boat to Booty Bay", back = "Boat to Ratchet", side = "AH", secs = 315,
		a = { inst = 1, x = -985.6, y = -3796.71, name = "Ratchet dock" },
		b = { inst = 0, x = -14298.2, y = 539.64, name = "Booty Bay dock" } },
}

local function DB()
	local db = ns.db
	db.travel = db.travel or {}
	local key = (UnitName and UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")
	db.travel[key] = db.travel[key] or { taxi = {} }
	return db.travel[key]
end
local function S() return ns.db.settings end

local function Side()
	local f = UnitFactionGroup and UnitFactionGroup("player")
	return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
local function Dist(a, b) return U.Dist(a.x, a.y, b.x, b.y) end

---------------------------------------------------------------------------
-- What you know: flight paths, where your hearthstone goes, mount speed
---------------------------------------------------------------------------
local flights
-- Flight masters of your side, in world yards: { inst, x, y, name, id }
function T.Flights()
	if flights then return flights end
	local list = {}
	for _, s in ipairs(ns.Layers.Spots("flight")) do
		local inst, x, y = ns.Geo.World(s[1], s[2], s[3])
		if inst then
			local id = ("%d:%d"):format(math.floor(x / 10), math.floor(y / 10))
			list[#list + 1] = { inst = inst, x = x, y = y, name = s[4], id = id, mapID = s[1] }
		end
	end
	if #list > 0 then flights = list end
	return list
end
function T.Known(fm) return DB().taxi[fm.id] == true end
function T.KnownCount()
	local n = 0
	for _ in pairs(DB().taxi) do n = n + 1 end
	return n
end

local function NearestFlights(p, n, knownOnly)
	local out = {}
	for _, f in ipairs(T.Flights()) do
		if f.inst == p.inst and (not knownOnly or T.Known(f)) then out[#out + 1] = { f = f, d = Dist(p, f) } end
	end
	table.sort(out, function(a, b) return a.d < b.d end)
	local r = {}
	for i = 1, math.min(n, #out) do r[i] = out[i].f end
	return r
end

-- Opening a flight map: every node shown there you can fly to is known.
local function OnTaxiMap()
	if not (NumTaxiNodes and TaxiNodeGetType and TaxiNodePosition) then return end
	local d = DB()
	local inst, px, py = ns.Geo.Player()
	if inst then
		local here = NearestFlights({ inst = inst, x = px, y = py }, 1)[1]
		if here and U.Dist(px, py, here.x, here.y) < 60 then d.taxi[here.id] = true end
	end
	local mapID = GetTaxiMapID and GetTaxiMapID()
	if not mapID then return end
	for i = 1, NumTaxiNodes() do
		local kind = TaxiNodeGetType(i)
		if kind == "REACHABLE" or kind == "CURRENT" then
			local x, y = TaxiNodePosition(i)
			local wi, wx, wy
			if x then wi, wx, wy = ns.Geo.World(mapID, x, y) end
			if wi then
				local fm = NearestFlights({ inst = wi, x = wx, y = wy }, 1)[1]
				if fm and U.Dist(wx, wy, fm.x, fm.y) < 400 then d.taxi[fm.id] = true end
			end
		end
	end
end

function T.Speed()
	local d = DB()
	if d.mount and IsMounted and IsMounted() then return d.mount end
	local lvl = UnitLevel and UnitLevel("player") or 1
	if d.mount and lvl >= 40 then return d.mount end -- you'll mount up for a long way
	if lvl >= 60 then return 14 elseif lvl >= 40 then return 11.2 end
	return 7
end
local function SampleSpeed()
	if InCombatLockdown and InCombatLockdown() then return end
	if UnitOnTaxi and UnitOnTaxi("player") then return end
	if not (IsMounted and IsMounted() and GetUnitSpeed) then return end
	local ok, speed = pcall(GetUnitSpeed, "player")
	if not ok or type(speed) ~= "number" or U.Secret(speed) then return end
	if speed > 7 and speed < 30 then
		local d = DB()
		if not d.mount or speed > d.mount then d.mount = speed end
	end
end

function T.HearthReady()
	if S().useHearth == false then return false end
	local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
	if not f then return false end
	local count = GetItemCount and GetItemCount(HEARTHSTONE) or 0
	if count == 0 then return false end
	local ok, start, dur = pcall(f, HEARTHSTONE)
	if not ok or U.Secret(start) or U.Secret(dur) then return false end
	return start == 0 or (start + (dur or 0)) <= (GetTime and GetTime() or 0)
end
function T.Bind()
	local b = DB().bind
	local name = GetBindLocation and GetBindLocation()
	if b and (not name or not b.name or b.name == name) then return b end
end
local function SaveBindHere()
	local inst, x, y = ns.Geo.Player()
	if inst then DB().bind = { inst = inst, x = x, y = y, name = GetBindLocation and GetBindLocation() } end
end

---------------------------------------------------------------------------
-- Planning. A leg: { kind = "walk"|"fly"|"hearth"|"ship", to = point, from = point, secs, name }
---------------------------------------------------------------------------
-- Same continent: on foot, or flying between two flight masters you know.
local function Ground(a, b)
	if a.inst ~= b.inst then return nil end
	local speed = T.Speed()
	local best = { secs = Dist(a, b) * DETOUR / speed, legs = { { kind = "walk", to = b, secs = Dist(a, b) * DETOUR / speed } } }
	if S().useFlights == false then return best end
	for _, fa in ipairs(NearestFlights(a, 2, true)) do
		for _, fb in ipairs(NearestFlights(b, 2, true)) do
			if fa ~= fb then
				local w1 = Dist(a, fa) * DETOUR / speed
				local fly = Dist(fa, fb) * 1.15 / FLIGHT_SPEED + FLIGHT_EXTRA
				local w2 = Dist(fb, b) * DETOUR / speed
				if w1 + fly + w2 < best.secs then
					best = { secs = w1 + fly + w2, legs = {
						{ kind = "walk", to = fa, secs = w1 },
						{ kind = "fly", from = fa, to = fb, secs = fly, name = fb.name },
						{ kind = "walk", to = b, secs = w2 } } }
				end
			end
		end
	end
	return best
end

local function Join(...)
	local out = { secs = 0, legs = {} }
	for i = 1, select("#", ...) do
		local p = select(i, ...)
		if not p then return nil end
		out.secs = out.secs + p.secs
		for _, l in ipairs(p.legs) do out.legs[#out.legs + 1] = l end
	end
	return out
end
local function Better(a, b) if not a then return b end if not b then return a end return b.secs < a.secs and b or a end

-- From where you are, without the hearthstone.
local function Plain(p, t)
	local best = Ground(p, t)
	local side = Side()
	for _, L in ipairs(T.LINKS) do
		if not side or L.side:find(side, 1, true) then
			for dir = 1, 2 do
				local a, b, name = L.a, L.b, L.name
				if dir == 2 then a, b, name = L.b, L.a, L.back end
				if a.inst == p.inst and b.inst == t.inst then
					local ship = { secs = L.secs, legs = { { kind = "ship", from = a, to = b, secs = L.secs, name = name } } }
					best = Better(best, Join(Ground(p, a), ship, Ground(b, t)))
				end
			end
		end
	end
	return best
end

-- p, t = { inst, x, y }. Returns { secs, legs } or nil.
function T.Plan(p, t)
	local best = Plain(p, t)
	if T.HearthReady() then
		local bind = T.Bind()
		if bind then
			local after = Plain(bind, t)
			if after then
				best = Better(best, Join({ secs = HEARTH_CAST, legs = { { kind = "hearth", to = bind, secs = HEARTH_CAST, name = bind.name } } }, after))
			end
		end
	end
	if best then
		-- drop empty walks (already there)
		local legs = {}
		for _, l in ipairs(best.legs) do
			if not (l.kind == "walk" and l.secs < 2 and #best.legs > 1) then legs[#legs + 1] = l end
		end
		best.legs = legs
	end
	return best
end

-- One line about the first leg that isn't walking to the end, for the minimap text.
function T.Say(leg)
	if not leg then return nil end
	if leg.kind == "fly" then return "fly to " .. (leg.name or "?") end
	if leg.kind == "hearth" then return "use your hearthstone" .. (leg.name and (" (" .. leg.name .. ")") or "") end
	if leg.kind == "ship" then
		local name = leg.name or "boat"
		local zep = name:find("^Zeppelin")
		local tex = zep and "|T237612:0|t " or "|T2150419:0:0:0:0:32:32:6:32:9:32|t "
		return tex .. (name:gsub("^%u", string.lower))
	end
end

function T.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "TAXIMAP_OPENED", "HEARTHSTONE_BOUND", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_ENTERING_WORLD" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	local hearthed
	ev:SetScript("OnEvent", function(_, e, unit, _, spell)
		if e == "TAXIMAP_OPENED" then U.Guard("learning flight paths", OnTaxiMap)
		elseif e == "HEARTHSTONE_BOUND" then U.Guard("remembering your inn", SaveBindHere)
		elseif e == "UNIT_SPELLCAST_SUCCEEDED" and unit == "player" and spell == HEARTH_SPELL then
			hearthed = true
			-- after the hearth you stand at your inn: that's where it goes
			if C_Timer then C_Timer.After(3, function() if hearthed then hearthed = false; U.Guard("remembering your inn", SaveBindHere) end end) end
		elseif e == "PLAYER_ENTERING_WORLD" then
			flights = nil
		end
	end)
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, function() U.Guard("measuring mount speed", SampleSpeed) end) end
end
