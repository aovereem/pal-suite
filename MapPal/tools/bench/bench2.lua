local function fire(e, ...) for _, f in ipairs(T.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
fire("ADDON_LOADED", "MapPal"); fire("PLAYER_LOGIN")
local w = io.write
MapPalDB.settings.useGround = true
local G, P = NS.Geo, NS.Pins
local px, py = -7679, -2990
local TX, TY = -7456, -2202
G.Player = function() return 0, px, py end
G.World = function() return 0, TX, TY end
C_Map.GetBestMapForUnit = function() return 1428 end
UnitOnTaxi = function() return false end
debugprofilestop = function() return os.clock() * 1000 end
NS.U.Ms = debugprofilestop
P.SetTarget(1428, 0.661, 0.219, "Yuka")
local layer = MapPalMinimapLayer
local function tick(sec) T.t = T.t + sec; local t = os.clock(); layer.scripts.OnUpdate(nil, sec); return (os.clock() - t) * 1000 end
-- phase 1: standing still until the route is found
local n, worst, total, found = 0, 0, 0
for i = 1, 400 do
	local d = tick(0.08); n = n + 1; total = total + d; if d > worst then worst = d end
	local nav = P.nav
	if nav and nav.line and not nav.searching then found = i break end
end
w(("searching: found after %s ticks (%.1f s game time), per tick avg %.2f ms worst %.2f ms\n"):format(tostring(found), (found or n) * 0.08, total / n, worst))
local nav = P.nav
w(("route: %s yd, %d pts, ground=%s noWay=%s\n"):format(tostring(nav.len and math.floor(nav.len)), #nav.line / 2, tostring(nav.ground), tostring(nav.noWay)))
-- phase 2: standing still on a found route
n, worst, total = 0, 0, 0
local searches = 0
local oldStart = NS.Nav.Start
NS.Nav.Start = function(...) searches = searches + 1; return oldStart(...) end
for i = 1, 250 do local d = tick(0.08); n = n + 1; total = total + d; if d > worst then worst = d end end
w(("standing on a found route (20 s): per tick avg %.3f ms worst %.2f ms, searches %d\n"):format(total / n, worst, searches))
-- phase 3: walking along the route at 7 yd/s
n, worst, total, searches = 0, 0, 0, 0
local line = { unpack(P.nav.line) }
local k = 1
local function walk(off)
	for i = 1, 1500 do
		local nx, ny = line[k + 2], line[k + 3]
		if not nx then break end
		local dx, dy = nx - px, ny - py
		local d = math.sqrt(dx * dx + dy * dy)
		local stepd = 7 * 0.08
		if d <= stepd then px, py = nx, ny; k = k + 2 else px, py = px + dx / d * stepd + (off or 0), py + dy / d * stepd end
		local c = tick(0.08); n = n + 1; total = total + c; if c > worst then worst = c end
	end
end
walk()
w(("walking the route: %d ticks, per tick avg %.3f ms worst %.2f ms, searches %d\n"):format(n, total / n, worst, searches))
