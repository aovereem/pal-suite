local function fire(e, ...) for _, f in ipairs(T.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
fire("ADDON_LOADED", "MapPal"); fire("PLAYER_LOGIN")
local w = io.write
MapPalDB.settings.useGround = true
local P = NS.Pins
debugprofilestop = function() return os.clock() * 1000 end
NS.U.Ms = debugprofilestop
local here = 1458
C_Map.GetBestMapForUnit = function() return here end
local starts = 0
local o = NS.Indoor.Start; NS.Indoor.Start = function(...) starts = starts + 1; return o(...) end
local function run(name, px, py, tx, ty, tmap, walkOff, h)
	here = h or 1458
	starts = 0
	local key = name
	local n, total, worst, found = 0, 0, 0
	local nav
	for i = 1, 3000 do
		T.t = T.t + 0.08
		local c = os.clock()
		nav = P.RouteTo(0, px, py, tx, ty, key, T.t, tmap)
		local d = (os.clock() - c) * 1000
		n = n + 1; total = total + d; if d > worst then worst = d end
		if not found and nav and not nav.searching then
			found = i
			w(("%s: found after %d ticks (%.1f s), avg %.2f ms worst %.2f ms, %s pts\n"):format(name, i, i * 0.08, total / n, worst, nav.line and #nav.line / 2 or "?"))
			n, total, worst = 0, 0, 0
			starts = 0
		end
		if found and i > found + 100 then
			-- walk along it at 7 yd/s
			local l = nav.line
			if l and #l >= 4 then
				local nx, ny = l[3], l[4]
				local dx, dy = nx - px, ny - py
				local dd = math.sqrt(dx * dx + dy * dy)
				if dd < 0.6 then if #l < 6 then break end else px, py = px + dx / dd * 0.56 + (walkOff or 0), py + dy / dd * 0.56 end
			end
		end
	end
	w(("%s: after found (stand 8 s, then walk) %d ticks avg %.3f ms worst %.2f ms, re-searches %d\n"):format(name, n, total / n, worst, starts))
end
run("UC lift ring->Royal Quarter", 1572.6, 272.7, 1282.4, 284.6, 1458)
run("Brill->UC lift ring", 2250, 250, 1572.6, 272.7, 1458, nil, 1420)
run("UC lift ring->Brill", 1572.6, 272.7, 2250, 250, 1420, nil, 1458)
-- target set, then you go the other way (off the route the whole time)
run("UC: walking away from it", 1572.6, 272.7, 1282.4, 284.6, 1458, 0.9)
