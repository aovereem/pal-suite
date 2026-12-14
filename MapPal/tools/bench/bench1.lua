local function fire(e, ...) for _, f in ipairs(T.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
fire("ADDON_LOADED", "MapPal"); fire("PLAYER_LOGIN")
local Nav = NS.Nav
NS.db = NS.db or MapPalDB
local clock = os.clock
local function bench(name, ax, ay, bx, by, budget)
	Nav.SetDanger(false)
	local t0 = clock()
	Nav.Start(0, ax, ay, bx, by)
	local tStart = clock() - t0
	local worst, total, n, st, line, len = 0, 0, 0
	repeat
		local t = clock()
		st, line, len = Nav.Step(budget)
		local d = clock() - t
		total = total + d; n = n + 1; if d > worst then worst = d end
	until st ~= "busy"
	io.write(("%-28s %-5s %5d yd  calls %4d  start %.1f ms  per call avg %.1f ms worst %.1f ms  total %.0f ms"):format(name, st, math.floor(len or 0), n, tStart*1000, total/n*1000, worst*1000, total*1000) .. "\n")
end
for _, b in ipairs({ 3000, 500 }) do
	io.write("budget " .. b)
	bench("Burning Steppes->Flame Crest", -7679, -2990, -7456, -2202, b)
	bench("Wetlands->Arathi", -3240, -2440, -1800, -2440, b)
	bench("EPL->Stonard", 2280, -5300, -10450, -3260, b)
end
