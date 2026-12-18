function ViewTab(v) for _, t in ipairs(MapPalDungeonMap.viewTabs) do if t.view == v then return t end end end
local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function fire(e, ...) for _, f in ipairs(T.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end
local function tick(sec) T.t = T.t + sec; MapPalMinimapLayer.scripts.OnUpdate(nil, sec) end
local function strip(s) return (s:gsub("|T[^|]*|t ?", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

fire("ADDON_LOADED", "MapPal")
fire("PLAYER_LOGIN")
MapPalDB.settings.useGround = false -- the road tests below use the fake maps, not the real ground
ok(MapPalDB and MapPalDB.settings.routeMode == "auto", "defaults filled")
ok(MapPalMinimapButton ~= nil and MapPalMapButton ~= nil and MapPalAddPinButton ~= nil, "buttons made")
local G, R, P, L = NS.Geo, NS.Roads, NS.Pins, NS.Layers
NS.U.SEARCH_MS = 1e9 -- the tests count steps, not time (the in-game time slice is tested further down)

-- geometry: east/north worked out from the map
local b = G.Basis(1411)
local e, n = G.EastNorth(b, 0, -100) -- world y down = east
ok(math.abs(e - 100) < 1e-6 and math.abs(n) < 1e-6, "world -y is east")
e, n = G.EastNorth(b, 50, 0)
ok(math.abs(n - 50) < 1e-6, "world +x is north")
local i, wx, wy = G.World(1454, 0.5, 0.5)
local mx, my = G.MapPos(i, wx, wy, 1411)
local i2, wx2, wy2 = G.World(1411, mx, my)
ok(math.abs(wx - wx2) < 1e-6 and math.abs(wy - wy2) < 1e-6, "map <-> world round trip")

-- layers
local list = L.ForMap(1454)
local found = {}
for _, x in ipairs(list) do found[x.name] = x end
ok(found["Doras"] and found["Doras"].layer == "flight", "Orgrimmar flight master shown")
ok(found["Innkeeper Gryshka"], "Orgrimmar innkeeper shown")
local vend = 0; for _, x in ipairs(list) do if x.layer == "vendor" then vend = vend + 1 end end
ok(vend == 0, "vendors off by default")
L.Toggle("vendor")
list = L.ForMap(1454); vend = 0
for _, x in ipairs(list) do if x.layer == "vendor" then vend = vend + 1 end end
ok(vend > 5, "vendors after switching on: " .. vend)
local wrongClass = 0
for _, x in ipairs(list) do if x.layer == "ctrain" and not x.title:lower():find("warlock") then wrongClass = wrongClass + 1 end end
ok(wrongClass == 0, "class trainers: only warlock")
local alliance = 0
for id, nn in pairs(NS.npcs) do
	for k = 1, #nn[6], 3 do if nn[6][k] == 1453 and nn[4] == "A" then alliance = alliance + 1 end end
end
local sw = L.ForMap(1453); local swShown = 0
for _, x in ipairs(sw) do if x.npc and NS.npcs[x.npc][4] == "A" and x.layer ~= "rare" then swShown = swShown + 1 end end
ok(alliance > 10 and swShown == 0, "Alliance-only NPCs hidden for Horde")
ok(#NS.mail > 30, "mailboxes in data")
-- dungeon entrances: blue portal icons that open MapPal's dungeon map
do
	local rfc
	for _, x in ipairs(L.ForMap(1454)) do if x.layer == "dungeons" then rfc = x end end
	ok(rfc and rfc.name == "Ragefire Chasm" and rfc.dungeons[1].id == 389 and rfc.tex == 1488824, "Orgrimmar: Ragefire Chasm entrance icon")
	local n, brm = 0, nil
	for _, en in ipairs(L.ENTRANCES) do n = n + 1; if en[1] == 1427 then brm = en end end
	ok(n >= 35 and brm and #brm[4] == 4, "entrances for every map, Blackrock Mountain lists its 4: " .. n)
	for _, en in ipairs(L.ENTRANCES) do
		for _, d in ipairs(en[4]) do if not NS.DungeonMap.MAPS[d[1]] then ok(false, "entrance for a map MapPal doesn't have: " .. d[1]) end end
	end
end

-- quests via QuestPal
ok(not L.HasQuestPal(), "no QuestPal -> no quest layer")
local st = 1
QuestPalAPI = { stamp = function() return st end, ReadyGivers = function()
	return { { name = "Gornek", mapID = 1454, x = 40, y = 50, quests = { { id = 1, name = "Your Place In The World", level = 1 } } } } end }
list = L.ForMap(1454)
local q
for _, x in ipairs(list) do if x.quest then q = x end end
ok(q and q.name == "Gornek" and q.lines[1]:find("Your Place"), "quest giver from QuestPal")
QuestPalAPI.ReadyGivers = function() return {} end
st = 2
list = L.ForMap(1454); q = nil
for _, x in ipairs(list) do if x.quest then q = x end end
ok(q == nil, "done quest disappears when QuestPal says so")

-- roads: walk an L (east 400 yd, then south 400 yd) on Durotar
T.player = { map = 1411, x = 0.1, y = 0.1 }
for k = 0, 40 do T.player.x = 0.1 + k * 0.0025; tick(0.5) end      -- 4000*0.1 = 400 yd east
for k = 1, 40 do T.player.y = 0.1 + k * (400 / 3000) / 40; tick(0.5) end -- 400 yd south
local cnt = R.Count(1)
ok(cnt >= 25 and cnt <= 40, "trail points ~every 25 yd: " .. cnt)
-- walking back along the same trail adds nothing
for k = 39, 0, -1 do T.player.y = 0.1 + k * (400 / 3000) / 40; tick(0.5) end
ok(R.Count(1) <= cnt + 1, "walking an old trail joins it")
-- a teleport doesn't draw a line
local before = R.Count(1)
T.player.x, T.player.y = 0.9, 0.9; tick(0.5)
T.player.x = 0.9 + 0.0025 * 10; tick(0.5)
local nn = R.Points(1)
local long = false
for a = 1, #nn.x do for _, c in ipairs(nn.e[a]) do if NS.U.Dist(nn.x[a], nn.y[a], nn.x[c], nn.y[c]) > 60 then long = true end end end
ok(not long, "no trail across a teleport")

-- route: from the L's start to its end; straight is ~566, road is 800
T.player = { map = 1411, x = 0.1, y = 0.1 }
MapPalDB.settings.learnRoads = false
P.SetTarget(1411, 0.2, 0.1 + 400 / 3000, "Corner end")
NS.Pins.UpdateNav(T.t)
ok(P.nav and P.nav.byRoad, "quickest takes the road (41% longer, limit 50%)")
MapPalDB.settings.routeMode = "road"; P.nav = nil
P.UpdateNav(T.t + 10)
ok(P.nav.byRoad and math.abs(P.nav.len - 800) < 40, "roads first follows the L: " .. math.floor(P.nav.len))
MapPalDB.settings.routeMode = "auto"; MapPalDB.settings.detour = 1.25; P.nav = nil
P.UpdateNav(T.t + 20)
ok(not P.nav.byRoad, "detour 25%: straight")
MapPalDB.settings.detour = 1.5; P.nav = nil
P.UpdateNav(T.t + 30)
ok(P.nav.byRoad, "detour 50%: road (41% longer)")

-- minimap draws the route and the target at the edge
tick(0.1)
local hud = strip(MapPalMinimapText:GetText())
out("hud: " .. hud)
ok(hud:find("Corner end") and hud:find("yd") and hud:find("by road"), "distance line")
NS.MiniPins.Draw()
ok(true, "minimap draw ran")

-- world map: drop a pin with Alt+click
T.shownMap = 1411
T.alt = true
T.click(nil, "LeftButton")
T.alt = false
ok(#MapPalDB.pins == 1, "Alt+click drops a pin")
ok(P.IsTarget(MapPalDB.pins[1]), "new pin becomes the target")
ok(MapPalPinEditor and MapPalPinEditor.shown, "editor opens")
T.click(nil, "LeftButton")
ok(#MapPalDB.pins == 1, "plain click does nothing")
NS.WorldMap.Redraw()
ok(true, "world map redraw ran")

-- arrival clears the route
local pin = MapPalDB.pins[1]
T.player = { map = 1411, x = pin.x, y = pin.y + 0.001 }
P.UpdateNav(T.t + 40)
ok(P.Target() == nil, "arriving clears the route")
local arrived = false
for _, l in ipairs(T.printed) do if l:find("arrived") then arrived = true end end
ok(arrived, "arrival message")

-- delete
P.Remove(pin)
ok(#MapPalDB.pins == 0, "pin removed")

-- menus build and every row's value works
NS.Minimap.ToggleMenu(nil)
ok(MapPalMenu and MapPalMenu.shown, "settings menu opens")
NS.WorldMap.ToggleLayers(nil)
ok(MapPalLayerMenu and MapPalLayerMenu.shown, "layers menu opens")
for _, row in ipairs(MapPalMenu.rows) do ok(row.value:GetText() ~= "?", "menu row " .. row.item[1]) end
for _, row in ipairs(MapPalMenu.rows) do if row.item[1] == "Advanced..." then row.scripts.OnClick() end end
ok(MapPalMenuAdvanced and MapPalMenuAdvanced.shown, "advanced menu opens")
for _, row in ipairs(MapPalMenuAdvanced and MapPalMenuAdvanced.rows or {}) do ok(row.value:GetText() ~= "?", "advanced row " .. row.item[1]) end

out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
for _, l in ipairs(T.printed) do if l:find("went wrong") then out("ERROR PRINTED: " .. l) end end
-- nearest
T.player = { map = 1454, x = 0.5, y = 0.5 }
local e, d = NS.Layers.Nearest("flight")
ok(e and e.name == "Doras", "nearest flight master in Orgrimmar: " .. tostring(e and e.name))
NS.Layers.GoNearest("mail")
ok(NS.Pins.Target() and NS.Pins.Target().name == "Mailbox", "route to nearest mailbox")
e = NS.Layers.Nearest("ctrain")
ok(e and e.title:lower():find("warlock"), "nearest class trainer is a warlock trainer")
NS.WorldMap.RedrawDots()
do -- walked trails drawn as evenly spaced dots along each stretch
	local inst, wx, wy = NS.Geo.World(1454, 0.5, 0.5)
	NS.Roads.AddSegment(inst, wx, wy, wx + 60, wy + 40)
	NS.db.settings.showRoads = true
	local okd, err = pcall(NS.WorldMap.RedrawDots)
	ok(okd, "trail dots draw: " .. tostring(err))
	NS.db.settings.showRoads = false
end
out(fails == 0 and "ALL PASSED (2)" or (fails .. " FAILED"))
-- travel: flight paths, hearthstone, zeppelins and boats
do
	local Tr = NS.Travel
	local A = { inst = 1, x = 0, y = 0, name = "FM A", id = "a" }
	local B = { inst = 1, x = 6000, y = 0, name = "FM B", id = "b" }
	local realFlights = Tr.Flights
	Tr.Flights = function() return { A, B } end
	local plan = Tr.Plan({ inst = 1, x = 50, y = 0 }, { inst = 1, x = 5950, y = 0 })
	ok(plan and #plan.legs == 1 and plan.legs[1].kind == "walk", "no known flight paths: ride all the way")
	local key = next(MapPalDB.travel)
	MapPalDB.travel[key].taxi = { a = true, b = true }
	plan = Tr.Plan({ inst = 1, x = 50, y = 0 }, { inst = 1, x = 5950, y = 0 })
	ok(plan and plan.legs[2] and plan.legs[2].kind == "fly" and plan.legs[2].name == "FM B", "known flight paths: fly")
	plan = Tr.Plan({ inst = 1, x = 50, y = 0 }, { inst = 1, x = 300, y = 0 })
	ok(plan and #plan.legs == 1 and plan.legs[1].kind == "walk", "short way: ride, don't fly")
	-- the plan kept while it fits, dropped once you've moved off and left its first step behind
	do
		local realPlan = Tr.Plan
		local flyPlan = { secs = 600, legs = { { kind = "fly", from = A, to = B, secs = 600 } } }
		local walkPlan = { secs = 590, legs = { { kind = "walk", to = { x = 5950, y = 0 }, secs = 590 } } }
		Tr.Plan = function() return flyPlan end
		local l1 = P.FirstLeg(1, 50, 0, 1, 5950, 0, 1000)
		Tr.Plan = function() return walkPlan end
		local l2 = P.FirstLeg(1, 60, 0, 1, 5950, 0, 1010)
		ok(l1 == flyPlan.legs[1] and l2 == flyPlan.legs[1], "a barely different plan doesn't take over")
		local l3 = P.FirstLeg(1, 3000, 0, 1, 5950, 0, 1100)
		ok(l3 == walkPlan.legs[1], "moved far from the old plan's flight master: the new plan takes over")
		Tr.Plan = realPlan
	end
	-- hearthstone
	GetItemCount = function() return 1 end
	GetItemCooldown = function() return 0, 0 end
	MapPalDB.travel[key].bind = { inst = 1, x = 5900, y = 100, name = "Far Inn" }
	plan = Tr.Plan({ inst = 1, x = 3000, y = 3000 }, { inst = 1, x = 5950, y = 0 })
	ok(plan and plan.legs[1].kind == "hearth", "hearthstone ready and the inn is near: hearth first")
	GetItemCooldown = function() return GetTime(), 3600 end
	plan = Tr.Plan({ inst = 1, x = 3000, y = 3000 }, { inst = 1, x = 5950, y = 0 })
	ok(plan and plan.legs[1].kind ~= "hearth", "hearthstone on cooldown: no hearth")
	-- other continent
	MapPalDB.travel[key].taxi = {}
	plan = Tr.Plan({ inst = 1, x = 1300, y = -4500 }, { inst = 0, x = 1800, y = 300 })
	local ship
	for _, l in ipairs(plan and plan.legs or {}) do if l.kind == "ship" then ship = l end end
	ok(ship and ship.name == "Zeppelin to Undercity", "Orgrimmar to Tirisfal: zeppelin to Undercity (" .. tostring(ship and ship.name) .. ")")
	plan = Tr.Plan({ inst = 1, x = -900, y = -3700 }, { inst = 0, x = -14000, y = 400 })
	ship = nil
	for _, l in ipairs(plan and plan.legs or {}) do if l.kind == "ship" then ship = l end end
	ok(ship and ship.name == "Boat to Booty Bay", "Ratchet to Stranglethorn: the boat")
	ok(Tr.Say(ship):find("boat to Booty Bay$") and Tr.Say(ship):find("|T2150419"), "says boat to Booty Bay, with a boat picture")
	Tr.Flights = realFlights
end
-- danger costs
do
	local N = NS.Nav
	N.SetDanger(true, 10, "Horde")
	ok(N.DangerFactor(1, 2720, -390) >= 8, "Alliance town (Astranaar) is costly for Horde")
	ok(N.DangerFactor(1, -440, -2640) == 1, "Crossroads is safe for Horde")
	N.SetDanger(false)
	ok(N.DangerFactor(1, 2720, -390) == 1, "danger off: no cost")
end
-- quest run
do
	QuestPalAPI = { TurnInRoute = function() return { stops = {
		{ name = "Giver One", mapID = 1411, x = 40, y = 40, turnIn = 2, pickUp = 1 },
		{ name = "Giver Two", mapID = 1411, x = 60, y = 60, turnIn = 1, pickUp = 0 } } } end }
	NS.Trip.Start()
	local t = NS.Pins.Target()
	ok(t and t.name == "1/2 Giver One (hand in 2, pick up 1)", "quest run heads for stop 1: " .. tostring(t and t.name))
	T.player = { map = 1411, x = 0.4, y = 0.4001 }
	NS.Pins.UpdateNav(T.t + 50)
	t = NS.Pins.Target()
	ok(t and t.name == "2/2 Giver Two (hand in 1)", "arriving moves on to stop 2: " .. tostring(t and t.name))
	T.player = { map = 1411, x = 0.6, y = 0.6001 }
	NS.Pins.UpdateNav(T.t + 60)
	ok(NS.Pins.Target() == nil and not NS.Trip.Active(), "last stop ends the run")
	NS.WorldMap.Redraw()
	QuestPalAPI = nil
end
-- guild roads
do
	local R, Sh = NS.Roads, NS.Share
	R.Clear()
	while Sh.NextMessage() do end
	for k = 0, 10 do R.Record(1, 1000 + k * 30, 500) end
	local before = R.Count(1)
	local msgs = {}
	while true do local m = Sh.NextMessage(); if not m then break end; msgs[#msgs + 1] = m end
	ok(#msgs >= 1 and #msgs[1] <= 255, "new road stretches queued for the guild (" .. #msgs .. " messages)")
	R.Clear()
	local got = 0
	for _, m in ipairs(msgs) do got = got + Sh.Receive(m) end
	ok(got > 0 and R.Count(1) == before, ("guildmate's roads rebuilt: %d of %d points"):format(R.Count(1), before))
	ok(Sh.NextMessage() == nil, "roads from the guild aren't sent on again")
	ok(Sh.Receive("2;junk") == 0 and Sh.Receive("1;x,y") == 0, "bad messages ignored")
end
-- herb and ore loops
do
	local Gr = NS.GatherRun
	GetNumSkillLines = function() return 2 end
	GetSkillLineInfo = function(i) if i == 1 then return "Professions", true end return "Mining", false, nil, 80 end
	ok(Gr.Skill("ore") == 80 and Gr.Skill("herb") == nil, "reads Mining 80, no Herbalism")
	local list = Gr.Pick("ore", 80, 1, 300, -4700)
	local okKinds = #list > 0
	for _, e in ipairs(list) do if not (e.name == "Copper Vein" or e.name == "Tin Vein" or e.name == "Incendicite Mineral Vein" or e.name == "Silver Vein" or e.name == "Lesser Bloodstone Deposit") then okKinds = false end end
	ok(okKinds, ("Durotar ore loop: %d spots, all minable at 80"):format(#list))
	local order = Gr.Order(list, 300, -4700)
	local len, naive = 0, 0
	for i = 1, #order do local a, b = order[i], order[i % #order + 1]; len = len + NS.U.Dist(a.x, a.y, b.x, b.y) end
	for i = 1, #list do local a, b = list[i], list[i % #list + 1]; naive = naive + NS.U.Dist(a.x, a.y, b.x, b.y) end
	ok(#order == #list and len <= naive, ("loop is %d yd (unordered %d)"):format(math.floor(len), math.floor(naive)))
	Gr.Start("herb")
	ok(not NS.Trip.Active(), "no Herbalism: no herb loop")
end
-- straight-line guesses are marked
do
	local P = NS.Pins
	ok(P.IsGuess({ guessAll = true }, 5, 9) and P.IsGuess({ guessFirst = true }, 1, 9) and not P.IsGuess({ guessFirst = true }, 3, 9)
		and P.IsGuess({ guessLast = true }, 9, 9), "guess flags pick the right stretches")
	local r, g, b, a = NS.U.RouteStyle(true)
	ok(r == g and g == b, "guesses are grey")
	MapPalDB.settings.routeColor = "blue"
	r, g, b = NS.U.RouteStyle(false)
	ok(b > r, "route colour setting")
end
-- Undercity: floors, stairs, lifts, ways in and out (real building data)
do
	local IN = NS.Indoor
	local A = NS.indoor and NS.indoor[1458]
	ok(A and #A.lifts == 3 and #A.doors == 2, "Undercity floor map loads with 3 lifts and 2 ways out")
	local function run(px, py, here, tx, ty, tmap)
		local a, plan = IN.Plan(0, px, py, here, tx, ty, tmap)
		if not plan or plan.kind ~= "inside" then return plan end
		IN.Start(a, plan.s, plan.g)
		local st, pts, marks
		for _ = 1, 100 do st, pts, marks = IN.Step(6000); if st ~= "busy" then break end end
		local line = st == "done" and IN.Line(pts, marks)
		local len = 0
		for i = 1, line and #line - 3 or 0, 2 do len = len + NS.U.Dist(line[i], line[i + 1], line[i + 2], line[i + 3]) end
		local said = {}
		for _, mk in ipairs(marks or {}) do said[#said + 1] = IN.Say(mk) end
		return { st = st, len = len, marks = marks or {}, said = table.concat(said, "; "), plan = plan, n = line and #line / 2 }
	end
	local t0 = os.clock()
	local r = run(1572.6, 272.7, 1458, 1282.4, 284.6, 1458)
	ok(r and r.st == "done" and r.len > 280 and r.len < 700, ("lift ring to Royal Quarter walks %d yd (%s) in %.2fs"):format(math.floor(r and r.len or -1), r and r.said or "", os.clock() - t0))
	r = run(1800, 240, nil, 1572.6, 272.7, 1458)
	local lift = false
	for _, mk in ipairs(r and r.marks or {}) do if mk.kind == "lift" and not mk.up then lift = true end end
	ok(r and r.st == "done" and lift, "courtyard to the city takes an Undervator down: " .. tostring(r and r.said))
	r = run(2250, 250, nil, 1572.6, 272.7, 1458)
	ok(r and r.kind == "toDoor" and r.x > 1850, "from Brill: walk to the courtyard gate first " .. tostring(r and r.x))
	r = run(1572.6, 272.7, 1458, 2250, 250, 1426)
	local up = false
	for _, mk in ipairs(r and r.marks or {}) do if mk.kind == "lift" and mk.up then up = true end end
	ok(r and r.st == "done" and r.plan.out and up, "leaving for Brill: up a lift and out the gate: " .. tostring(r and r.said))
	-- whole thing through the route code: inside the city, the HUD names the next floor change
	T.player = { map = 1458, x = 0.5, y = 0.5 }
	NS.db.settings.useGround = true
	local nav
	for _ = 1, 100 do
		nav = NS.Pins.RouteTo(0, 1572.6, 272.7, 1282.4, 284.6, "uc-test", 0, 1458)
		if not nav.searching then break end
	end
	ok(nav and nav.indoor == "Undercity" and nav.line and #nav.line >= 6 and nav.marks and #nav.marks > 0 and not nav.guessAll,
		"route code uses the Undercity floors (" .. tostring(nav and nav.line and #nav.line / 2) .. " points, " .. tostring(nav and nav.marks and #nav.marks) .. " floor changes)")
	NS.Pins.nav = nav
	NS.db.target = { mapID = 1458, x = 0.3, y = 0.5, name = "Royal Quarter" }
	local hud = NS.MiniPins and NS.MiniPins.HudText and NS.MiniPins.HudText() or ""
	ok((hud:find("Next: Stairs") or hud:find("Next: Ramp")), "HUD: " .. hud)
	local okd, err = pcall(NS.WorldMap.Redraw)
	ok(okd, "map draws the stair notes: " .. tostring(err))
	NS.db.target = nil; NS.Pins.nav = nil; NS.db.settings.useGround = false
	T.player = { map = 1454, x = 0.5, y = 0.5 }
end
-- the game's quest icons: Alt+click one routes there
do
	local pin = { questID = 123, GetPosition = function() return 0.4, 0.6 end }
	local okq = NS.WorldMap.RouteToQuestPin(pin)
	local t = NS.Pins.Target()
	ok(okq and t and t.x == 0.4 and t.y == 0.6 and (t.tex == 132048 or t.tex == 132049), "Alt+click a quest icon routes to it: " .. tostring(t and t.name))
	pcall(NS.WorldMap.HookQuestPins)
	NS.Pins.ClearTarget()
	ok(type(NS.Pins.ICONS[9][1]) == "number", "pin icons use the game's map art")
end
do -- other Pals can start a route
	ok(MapPalAPI and MapPalAPI.RouteTo(1454, 45, 60, "Gornek") and NS.Pins.Target().x == 0.45 and NS.Pins.Target().name == "Gornek", "MapPalAPI.RouteTo (0-100 coords)")
	NS.Pins.ClearTarget()
end
do -- no strobing: a route that's already found isn't looked for again every tick
	NS.db.settings.useGround = true
	local starts, real = 0, NS.Nav.Start
	NS.Nav.Start = function(...) starts = starts + 1; return real(...) end
	NS.Pins.nav = nil
	local nav
	for i = 1, 60 do
		T.t = (T.t or 0) + 0.1
		nav = NS.Pins.RouteTo(1, 1480, -4420, 340, -4690, "strobe", T.t, nil)
	end
	local busyLabel = 0
	for i = 1, 30 do
		T.t = T.t + 0.1
		nav = NS.Pins.RouteTo(1, 1480 + 40, -4420, 340, -4690, "strobe", T.t, nil) -- standing 40 yd off the way
		if NS.MiniPins.HudText and nav.searching and not nav.recheck then busyLabel = busyLabel + 1 end
	end
	NS.Nav.Start = real
	ok(starts <= 3 and busyLabel == 0, ("route looked for %d times in 9 s, 'finding the way' shown %d times while a route was up"):format(starts, busyLabel))
	NS.Pins.nav = nil; NS.db.settings.useGround = false
end
do -- zeppelin towers and docks show on the map, with where they go
	local found
	T.maps[9901] = { 1, 1500, -4500, 400, 400 } -- around Orgrimmar's zeppelin towers
	for _, m in ipairs({ 9901 }) do
		for _, e in ipairs(NS.Layers.ForMap(m)) do if e.layer == "transport" then found = found or e end end
	end
	ok(found and (found.tex == 237612 or found.tex == 2150419) and #found.lines >= 1, "zeppelin/boat icon on the map: " .. tostring(found and (found.name .. " -> " .. table.concat(found.lines, ", "))))
end
do -- Orgrimmar wind rider tower: the nearest piece is a bit the map doesn't join up, start from the ones around too
	local Nav = NS.Nav
	Nav.SetDanger(true, 30, "Horde"); Nav.Start(1, 1686, -4329, 1920.1, -4124.9)
	local st, line, len
	for _ = 1, 400 do st, line, len = Nav.Step(20000); if st ~= "busy" then break end end
	ok(st == "done" and len < 700, ("Orgrimmar tower to Thrall: %s %d yd"):format(tostring(st), math.floor(len or 0)))
	Nav.SetDanger(false)
end
do -- Lord Banehollow stands in Shadow Hold, ~230 yd under Felwood (NavCaves.lua): route in through the Jaedenar cave
	local Nav = NS.Nav
	local spot = Nav.CaveSpot(1, 5430.7, -424.1)
	ok(spot and Nav.CaveMouth(1, spot), "Banehollow has a cave spot with a way in")
	Nav.Start(1, 5500, -700, 5430.7, -424.1)
	local st, line, len
	for _ = 1, 400 do st, line, len = Nav.Step(20000); if st ~= "busy" then break end end
	local viaMouth = false
	for i = 1, #(line or {}) - 1, 2 do if NS.U.Dist(line[i], line[i + 1], spot.pts[1], spot.pts[2]) < 30 then viaMouth = true end end
	ok(st == "done" and viaMouth, ("Bloodvenom Falls to Banehollow goes in at the Shadow Hold mouth: %s %d yd"):format(tostring(st), math.floor(len or 0)))
end
do
	local Nav = NS.Nav
	local a, da = Nav.Nearest(0, -2468.7, -2425.9); local b, db = Nav.Nearest(0, -2275.7, -2430.0)
	out(("bridge ends: %s %.1f / %s %.1f"):format(tostring(a and a.id), da or -1, tostring(b and b.id), db or -1))
	local L = Nav.LinksOf(0)
	out("bridge linked: " .. tostring(a and b and L[a.id] and L[a.id][b.id] and true))
	-- short test across the bridge
	Nav.SetDanger(false); Nav.Start(0, -2600, -2450, -2150, -2450)
	local st, line, len
	for _ = 1, 200 do st, line, len = Nav.Step(5000); if st ~= "busy" then break end end
	out(("Wetlands->Arathi: %s %d yd via %s"):format(st, math.floor(len or 0), table.concat(Nav.via or {}, ",")))
end
-- real ground data: Eastern Plaguelands to Stonard must not swim down the coast
local Nav = NS.Nav
local function route(inst, ax, ay, bx, by)
	NS.db.settings.useGround = true
	Nav.SetDanger(false)
	Nav.Start(inst, ax, ay, bx, by)
	local st, line, len
	for _ = 1, 400 do st, line, len = Nav.Step(5000); if st ~= "busy" then break end end
	local swim, run = 0, 0
	return st, line, len
end
local t0 = os.clock()
local st, line, len = route(0, 2280, -5300, -10450, -3260)
ok(Nav.TileCount(0) <= 24, "map tiles read for a long search are let go afterwards (" .. Nav.TileCount(0) .. " kept)")
ok(NS.Nav.LongestSwim(0, line) <= NS.Nav.SEA and st == "done", "EPL to Stonard on foot goes through the Dun Algaz tunnels, not down the coast by sea")
local maxy = 1e9
for i = 1, #(line or {}), 2 do if line[i + 1] < maxy then maxy = line[i + 1] end end
local sw = 0
for i = 1, #(line or {}) - 3, 2 do local n = Nav.Nearest(0, line[i], line[i + 1]); if n and n.swim then sw = sw + 1 end end
local swy = 0
for i = 1, #(line or {}) - 3, 2 do
	local d = NS.U.Dist(line[i], line[i + 1], line[i + 2], line[i + 3])
	for k = 0, d, 10 do local n = Nav.Nearest(0, line[i] + (line[i + 2] - line[i]) * k / d, line[i + 1] + (line[i + 3] - line[i + 1]) * k / d); if n and n.swim then swy = swy + 10 end end
end
out(("swim yards %d; walk ends at %.0f,%.0f via %s"):format(swy, line[#line - 3], line[#line - 2], table.concat(Nav.via or {}, ",")))
out(("EPL->Stonard: %s %d yd, %d pts, east-most y %.0f, %.1fs"):format(tostring(st), math.floor(len or 0), #(line or {}) / 2, maxy, os.clock() - t0))
-- standing inside the Timbermaw tunnel: start from the tunnel, not the hill overhead
do
	local realIndoors = IsIndoors
	IsIndoors = function() return true end
	local st2, line2, len2 = route(1, 7020, -2166, 7600, -2300)
	ok(st2 == "done" and len2 < 900, "inside Timbermaw Hold, Moonglade is through the tunnel (" .. math.floor(len2 or 0) .. " yd)")
	IsIndoors = function() return false end
	local _, _, len3 = route(1, 7020, -2166, 7600, -2300)
	ok(len3 and len3 >= len2, "outdoors at the same spot, the trip is no shorter (" .. math.floor(len3 or 0) .. " yd)")
	IsIndoors = realIndoors
end
do
	local P, W = NS.Pins, NS.WorldMap
	if W.stopButton then
		P.SetTarget(1420, 0.5, 0.5, "Stop test")
		W.RefreshStop()
		ok(W.stopButton:IsShown(), "Stop route button shows while a route runs")
		W.StopRoute()
		ok(not P.Target() and not W.stopButton:IsShown(), "Stop route button clears the route and hides")
	else
		ok(false, "Stop route button made with the map buttons")
	end
end

do
	-- Burning Steppes: to Yuka Screwspigot on the Flame Crest ledge (a player saw "no way found")
	local st, line, len = route(0, -7679, -2990, -7456, -2202)
	ok(st == "done" and len and len < 1300, "Burning Steppes to Flame Crest finds a walk (" .. tostring(st) .. " " .. tostring(len and math.floor(len)) .. " yd)")
	-- a search for an old target still running while the route was cleared must not break the new one
	local P = NS.Pins
	Nav.Start(0, -7679, -2990, -7456, -2202)
	P.searchKey = "old target"
	P.nav = nil
	local okc, nav = pcall(P.RouteTo, 0, -7679, -2990, -7600, -2800, "new target", 0)
	ok(okc and nav ~= nil, "new route while an old search runs works (" .. tostring(okc and "" or nav) .. ")")
	local found
	for _ = 1, 200 do nav = P.RouteTo(0, -7679, -2990, -7600, -2800, "new target", 0); if nav and not nav.searching then found = true; break end end
	ok(found and not nav.noWay, "and the new route gets searched")
end
do
	-- each search slice stops after its time budget, however many steps it was allowed
	NS.U.SEARCH_MS = 5
	Nav.Start(0, 2280, -5300, -10450, -3260)
	local c = os.clock()
	local st = Nav.Step(1e7)
	local ms = (os.clock() - c) * 1000
	ok(st == "busy" and ms < 60, ("a search slice keeps to its time budget (%.1f ms for a 5 ms budget, slow test Lua)"):format(ms))
	Nav.Cancel()
	NS.U.SEARCH_MS = 1e9
end
do
	-- Alt+click a quest item: route to where its quest is handed in
	local P = NS.Pins
	local items = { [4200] = { "Kobold Candle", 12 }, [4201] = { "A Torn Letter", 12 }, [4202] = { "Linen Cloth", 7 } }
	local oldGII, oldQL = GetItemInfo, C_QuestLog
	GetItemInfo = function(id) local it = items[id]; if not it then return nil end
		return it[1], nil, 1, 1, 1, "", "", 1, "", 0, 0, it[2] end
	C_QuestLog = {
		GetNumQuestLogEntries = function() return 2 end,
		GetInfo = function(i) return i == 1 and { isHeader = true, title = "Durotar" } or { questID = 777, title = "Candle Thief" } end,
		GetQuestObjectives = function(id) return { { text = "Kobold Candle: 3/8", type = "item", finished = false } } end,
		GetNextWaypoint = function(id) return 1411, 0.4, 0.6 end,
		GetTitleForQuestID = function(id) return id == 888 and "The Torn Letter" or "Candle Thief" end,
		GetLogIndexForQuestID = function(id) return 2 end,
	}
	local qp = QuestPalAPI
	QuestPalAPI = nil
	T.alt = true
	P.ClearTarget(true)
	HandleModifiedItemClick("|cffffffff|Hitem:4200::::::::|h[Kobold Candle]|h|r")
	local t = P.Target()
	ok(t and t.mapID == 1411 and math.abs(t.x - 0.4) < 1e-6, "alone: Alt+click a quest item routes to its quest on the game's map")
	QuestPalAPI = { Finisher = function(id) return id == 777 and { name = "Gornek", zone = "Durotar", mapID = 1411, x = 42.1, y = 68.3 } or id == 888 and { name = "Thrall", zone = "Orgrimmar", mapID = 1454, x = 31, y = 37 } end,
		StartedByItem = function(id) return id == 4201 and 888 or nil end }
	P.ClearTarget(true)
	HandleModifiedItemClick("|cffffffff|Hitem:4200::::::::|h[Kobold Candle]|h|r")
	t = P.Target()
	ok(t and t.name == "Gornek" and math.abs(t.x - 0.421) < 1e-6, "with QuestPal: routes to the NPC who takes the quest in")
	P.ClearTarget(true)
	HandleModifiedItemClick("|cffffffff|Hitem:4201::::::::|h[A Torn Letter]|h|r")
	t = P.Target()
	ok(t and t.name == "Thrall", "an item that starts a quest routes to where that quest is handed in")
	P.ClearTarget(true)
	HandleModifiedItemClick("|cffffffff|Hitem:4202::::::::|h[Linen Cloth]|h|r")
	ok(not P.Target(), "Alt+click on a normal item does nothing")
	T.alt = false
	HandleModifiedItemClick("|cffffffff|Hitem:4200::::::::|h[Kobold Candle]|h|r")
	ok(not P.Target(), "a plain click does nothing")
	QuestPalAPI, GetItemInfo, C_QuestLog = qp, oldGII, oldQL
end
do
	-- off the way: a grey line back to it, the route itself stays put
	local P = NS.Pins
	NS.db.settings.useGround = true
	P.nav = nil
	local key = "join test"
	local nav
	for _ = 1, 50 do T.t = T.t + 0.1; nav = P.RouteTo(0, -7679, -2990, -7456, -2202, key, T.t); if nav and not nav.searching then break end end
	nav = P.RouteTo(0, -7679, -2990, -7456, -2202, key, T.t)
	local n0 = #nav.line
	-- step 20 yd to the side of the first stretch
	local ax, ay, bx, by = nav.line[1], nav.line[2], nav.line[3], nav.line[4]
	local d = NS.U.Dist(ax, ay, bx, by)
	local mx, my = ax + (bx - ax) * 0.3 + (ay - by) / d * 20, ay + (by - ay) * 0.3 + (bx - ax) / d * 20
	nav = P.RouteTo(0, mx, my, -7456, -2202, key, T.t)
	local dl = nav and nav.drawLine
	ok(dl and #dl == #nav.line + 2 and P.IsGuess(nav, 1, #dl - 3) and not P.IsGuess(nav, 3, #dl - 3),
		"20 yd off: grey line back to the way, then the way as it was")
	ok(dl and math.abs(NS.U.Dist(dl[1], dl[2], dl[3], dl[4]) - nav.offBy) < 1 and nav.offBy > 8 and nav.offBy <= 20, "the grey line goes straight back (" .. (dl and math.floor(NS.U.Dist(dl[1], dl[2], dl[3], dl[4])) or "?") .. " yd)")
	nav = P.RouteTo(0, ax + (bx - ax) * 0.4, ay + (by - ay) * 0.4, -7456, -2202, key, T.t)
	ok(nav and not nav.drawLine, "back on the way: the grey line goes")
	P.ClearTarget(true)
end
do
	-- where to buy: vendors who sell an item, nearest first, your faction only
	local V, P = NS.Shop, NS.Pins
	ok(NS.sold and NS.sold[3372] and NS.vendors, "vendor data loaded")
	local allyOnly = 0
	for _, s in ipairs(V.Sellers(3372)) do if NS.vendors[s.npc][3] == "A" then allyOnly = allyOnly + 1 end end
	ok(#V.Sellers(3372) > 5 and allyOnly == 0, "Leaded Vial: Horde sellers only (" .. #V.Sellers(3372) .. " spots)")
	ok(V.FindItem("leaded vials") == 3372 and select(2, V.FindItem("ANKH")) == "Ankh", "items found by name, any case, plural")
	local res = V.Search("vial", 5)
	local names = {}
	for _, e in ipairs(res) do names[e.name] = true end
	ok(names["Leaded Vial"] and names["Empty Vial"] and names["Crystal Vial"], "search 'vial' finds the vials")
	res = V.Search("arcane pow")
	ok(res[1] and res[1].name == "Arcane Powder", "search by the start of a name: " .. tostring(res[1] and res[1].name))
	ok(#V.Search("zzqx") == 0 and #V.Search("a") == 0, "nothing for nonsense or one letter")
	-- nearest: you stand in Durotar (fake map 1411); Orgrimmar (1454) sellers are on the same grid
	local r = V.Nearest(17030)
	ok(r and (r.mapID == 1454 or r.mapID == 1411) and r.yards, "Ankh: nearest seller on this continent: " .. tostring(r and V.Label(r)) .. " " .. tostring(r and V.HowFar(r)))
	local list = V.Ranked(17030)
	local sorted = true
	for i = 2, #list do
		if list[i].secs and list[i - 1].secs and list[i].secs < list[i - 1].secs then sorted = false end
	end
	ok(sorted, "sellers sorted by time to get there")
	P.ClearTarget(true)
	local got = V.Go(17030)
	local t = P.Target()
	ok(got and t and t.name == V.Label(got) and t.mapID == got.mapID, "Go: routes to the nearest seller")
	ok(NS.db.shopRecent[1] == 17030, "remembered as a recent search")
	P.ClearTarget(true)
	-- Alt+click an item vendors sell (not a quest item)
	local oldGII = GetItemInfo
	GetItemInfo = function(id) if id == 3372 then return "Leaded Vial", "|cffffffff|Hitem:3372::::::::|h[Leaded Vial]|h|r", 1, 25, 0, "Trade Goods", "Trade Goods", 20, "", 0, 0, 7 end end
	T.alt = true
	HandleModifiedItemClick("|cffffffff|Hitem:3372::::::::|h[Leaded Vial]|h|r")
	T.alt = false
	t = P.Target()
	ok(t and t.name and NS.vendors[V.Nearest(3372).npc][1] == V.Nearest(3372).name and t.name == V.Label(V.Nearest(3372)), "Alt+click a vendor item: heads to the nearest seller")
	P.ClearTarget(true)
	-- tooltip line
	local tip = CreateFrame("GameTooltip")
	V.TipLines(tip, 3372)
	ok(tip.lines and tip.lines[1]:find("^Sold by ") and tip.lines[2]:find("Alt%+click"), "tooltip: nearest seller + Alt+click hint")
	NS.db.settings.shopTips = false
	local tip2 = CreateFrame("GameTooltip")
	V.TipLines(tip2, 3372)
	ok(not rawget(tip2, "lines"), "tooltip line can be switched off")
	NS.db.settings.shopTips = true
	tip2 = CreateFrame("GameTooltip")
	V.TipLines(tip2, 2589) -- Linen Cloth: nobody sells it
	ok(not rawget(tip2, "lines"), "no line for things vendors don't sell")
	-- the search window
	V.Toggle()
	ok(V.frame and V.frame:IsShown(), "search window opens")
	ok(V.frame.rows[1].id == 3372 and V.frame.rows[2].id == 17030, "empty search shows recent items, newest first")
	V.frame.box:SetText("leaded")
	V.frame.box.scripts.OnTextChanged(V.frame.box)
	ok(V.frame.rows[1].id == 3372 and strip(V.frame.rows[1].sub:GetText()):find(" yd"), "typing lists matches with the nearest seller: " .. tostring(V.frame.rows[1].sub:GetText()))
	V.frame.rows[1].scripts.OnClick(V.frame.rows[1], "LeftButton")
	ok(P.Target() and P.Target().name == V.Label(V.Nearest(3372)), "click a result: route there")
	P.ClearTarget(true)
	-- right-click: onto NotePal's list (when NotePal is there)
	local set
	NotePalAPI = { Set = function(src, key, f) set = { src, key, f.text } return true end }
	V.frame.rows[1].scripts.OnClick(V.frame.rows[1], "RightButton")
	ok(set and set[1] == "MapPal" and set[2] == "buy:3372" and set[3]:find("^Buy 20 .*Leaded Vial"), "right-click adds Buy 20 to NotePal: " .. tostring(set and set[3]))
	NotePalAPI = nil
	GetItemInfo = oldGII
	V.Toggle()
	-- the API other Pals use
	ok(MapPalAPI.version >= 2 and MapPalAPI.SoldBy(3372) > 3 and MapPalAPI.SoldBy(2589) == 0, "API: SoldBy")
	local n = MapPalAPI.NearestVendor(17030)
	ok(n and n.name and n.zone and n.far and n.mapID, "API: NearestVendor " .. tostring(n and n.far))
	ok(MapPalAPI.VendorItem("ankh") == 17030 and #MapPalAPI.VendorSearch("vial") >= 3, "API: VendorItem / VendorSearch")
	ok(MapPalAPI.RouteToVendor(17030) and P.Target(), "API: RouteToVendor")
	P.ClearTarget(true)
end
do
	-- dungeon maps (Stratholme from the game's minimap tiles)
	local DM = NS.DungeonMap
	-- 1.41: the boss route is a view, off until you press Route (an old saved "on" is forgotten once)
	NS.db.settings.dungeonLayers = { route = true }
	ok(not DM.LayerOn("route"), "route view starts off, even if it was saved on before 1.41")
	DM.Show(289)
	ok(not MapPalDungeonMap.leg:IsShown(), "no Next bar while the route view is off")
	DM.ToggleRouteView()
	ok(DM.LayerOn("route") and MapPalDungeonMap.leg:IsShown(), "Route button: the route view and its Next bar")
	MapPalDungeonMap:Hide()
	local m = DM.MAPS[329]
	local u, v = DM.ToImage(m, 4035.8, -3336.3)
	ok(math.abs(u * 1024 - 505) < 3 and math.abs(v * 1024 - 221) < 3, ("Baron Rivendare lands on his spot on the image (%.0f, %.0f)"):format(u * 1024, v * 1024))
	local inside = true
	for _, sp in ipairs(m.spots) do local a, b = DM.ToImage(m, sp[2], sp[3]); if a < 0 or a > 1 or b < 0 or b > 1 then inside = false end end
	ok(inside, "every Stratholme spot is on the image")
	local gii, iii, up = GetInstanceInfo, IsInInstance, UnitPosition
	GetInstanceInfo = function() return "Stratholme", "party", 1, "Normal", 5, 0, false, 329 end
	IsInInstance = function() return true, "party" end
	UnitPosition = function() return nil end
	local oldMap, oldCF = T.player.map, CreateFrame
	T.player.map = nil
	CreateFrame = function(kind, ...) if kind == "UnitPositionFrame" then return nil end return oldCF(kind, ...) end
	DM.OnEnterWorld()
	ok(MapPalDungeonMap and MapPalDungeonMap:IsShown(), "entering Stratholme opens its map")
	ok(MapPalDungeonMap.note:GetText():find("doesn't tell"), "no position from the game: says so")
	ok(NS.db.dungeonProbe and NS.db.dungeonProbe[329] and NS.db.dungeonProbe[329].unitPosition == false, "what the game shares is noted for later")
	-- the game's own dungeon map (uiMap) covering the picture: its position, if readable, places you
	T.maps[9001] = { 329, 4266.667, -2810.417, 1066.667, 1066.667 }
	T.player.map, T.player.x, T.player.y = 9001, 0.5, 0.25
	DM.UpdateArrow()
	ok(MapPalDungeonMap.note:GetText() == "" and not MapPalDungeonMap.engineOn, "uiMap position readable: our arrow shows")
	-- position hidden, but the engine will draw its own arrow over that uiMap
	local realPos = C_Map.GetPlayerMapPosition
	C_Map.GetPlayerMapPosition = function() return nil end
	CreateFrame = oldCF
	DM.UpdateArrow()
	ok(MapPalDungeonMap.engineOn and MapPalDungeonMap.note:GetText() == "", "position hidden: the game's own arrow is laid over its dungeon map")
	DM.Zoom(2, 256, 256)
	ok(MapPalDungeonMap.engineOn, "zooming keeps the game's arrow placed")
	DM.Zoom(1)
	C_Map.GetPlayerMapPosition = realPos
	T.player.map = oldMap
	UnitPosition = function() return 3600, -3500, 136, 329 end
	DM.UpdateArrow()
	ok(MapPalDungeonMap.note:GetText() == "", "position given: the arrow shows instead")
	NS.db.settings.dungeonMapAuto = false
	MapPalDungeonMap:Hide()
	DM.OnEnterWorld()
	ok(not MapPalDungeonMap:IsShown(), "setting off: doesn't open by itself")
	NS.db.settings.dungeonMapAuto = true
	do -- M opens our map inside a mapped dungeon, the game's map again outside
		local gbk, sob, cob, got = GetBindingKey, SetOverrideBinding, ClearOverrideBindings, {}
		GetBindingKey = function(a) if a == "TOGGLEWORLDMAP" then return "M" end end
		SetOverrideBinding = function(_, _, k, cmd) got[k] = cmd end
		ClearOverrideBindings = function() got = {} end
		DM.ApplyMapKey()
		ok(got.M == "CLICK MapPalDungeonMapKey:LeftButton", "in Stratholme, M opens the dungeon map")
		IsInInstance = function() return false end
		DM.ApplyMapKey()
		ok(got.M == nil, "outside: M is the world map again")
		GetBindingKey, SetOverrideBinding, ClearOverrideBindings = gbk, sob, cob
	end
	GetInstanceInfo, IsInInstance, UnitPosition = gii, iii, up
	DM.Toggle()
	ok(MapPalDungeonMap:IsShown(), "outside: the menu shows Stratholme as a sample")
	DM.Toggle()
	ok(not MapPalDungeonMap:IsShown(), "and closes again")
	-- Zul'Farrak, Scarlet Monastery (4 wings), Ragefire Chasm (drawn from the cave's floors)
	for _, id in ipairs({ 209, 189, 389 }) do
		for _, pg in ipairs(DM.Pages(DM.MAPS[id])) do
			local all = true
			for _, sp in ipairs(pg.spots) do local a, b = DM.ToImage(pg, sp[2], sp[3]); if a < 0.01 or a > 0.99 or b < 0.01 or b > 0.99 then all = false; print("off image", sp[1], a, b) end end
			ok(all, ("every spot is on the %s%s image"):format(DM.MAPS[id].name, pg.name and (" " .. pg.name) or ""))
		end
	end
	ok(#DM.Pages(DM.MAPS[189]) == 4 and #DM.Pages(DM.MAPS[329]) == 1, "Scarlet Monastery has 4 wing pages, Stratholme one")
	local gsz = GetSubZoneText
	GetInstanceInfo = function() return "Scarlet Monastery", "party", 1, "Normal", 5, 0, false, 189 end
	IsInInstance = function() return true, "party" end
	UnitPosition = function() return nil end
	GetSubZoneText = function() return "Huntsman's Cloister" end
	DM.OnEnterWorld()
	ok(MapPalDungeonMap:IsShown() and MapPalDungeonMap.title:GetText() == "Scarlet Monastery: Library", "subzone picks the wing: " .. MapPalDungeonMap.title:GetText())
	DM.Step(1)
	ok(MapPalDungeonMap.title:GetText() == "Scarlet Monastery: Armory", "arrow turns to the next wing")
	local pb = NS.DungeonMap.pageBtns
	ok(pb[3] and pb[3]:IsShown() and pb[4] and pb[4]:IsShown() and pb[4]:GetText() == "Cathedral", "a button per wing on the left: " .. tostring(pb[4] and pb[4]:GetText()))
	ok(MapPalDungeonMap.crumbs.map.text:GetText() == "Scarlet Monastery" and MapPalDungeonMap.crumbs.top.text:GetText() == "Dungeons", "breadcrumb: Dungeons > Scarlet Monastery")
	DM.Step(1); DM.Step(1)
	ok(MapPalDungeonMap.title:GetText() == "Scarlet Monastery: Graveyard", "inside: goes round this dungeon's wings only")
	GetSubZoneText = function() return "Chamber of Atonement" end
	for _, f in ipairs(T.events.ZONE_CHANGED_INDOORS or {}) do if f == MapPalDungeonMap then f.scripts.OnEvent(f, "ZONE_CHANGED_INDOORS") end end
	ok(MapPalDungeonMap.title:GetText() == "Scarlet Monastery: Graveyard", "walking into another wing turns the page")
	UnitPosition = function() return 1965, -431, 0, 189 end
	ok(DM.PickPage(189) == 3, "a known position picks the wing it's in (Herod: Armory)")
	MapPalDungeonMap:Hide()
	GetInstanceInfo, IsInInstance, UnitPosition, GetSubZoneText = gii, iii, up, gsz
	-- Ragefire: one map, height shading, key
	DM.Show(389)
	ok(MapPalDungeonMap.title:GetText() == "Ragefire Chasm", "Ragefire is one map")
	ok(not MapPalDungeonMap.key:IsShown(), "no colour key box")
	DM.Zoom(2, 0, 0)
	local z, px, py = DM.ZoomLevel()
	ok(z == 2 and px == 0 and py == 0, "zoom on the top-left corner keeps it there")
	DM.Zoom(4, 256, 256)
	z, px, py = DM.ZoomLevel()
	ok(z == 4 and math.abs(px - (128 * 4 - 256)) < 0.01, "zoom keeps the point under the pointer: " .. px)
	DM.Zoom(9)
	ok(DM.ZoomLevel() == 6, "zoom stops at 6x")
	DM.Show(329)
	ok(DM.ZoomLevel() == 1 and not MapPalDungeonMap.key:IsShown(), "another map starts unzoomed, no key")
	MapPalDungeonMap:Hide()
	DM.Toggle()
	ok(MapPalDungeonPicker and MapPalDungeonPicker:IsShown(), "outside: the map list opens with the map")
	local seen, raid = {}, false
	for _, b in ipairs(MapPalDungeonPicker and MapPalDungeonPicker.rows or {}) do if b.id then seen[b.id] = true end end
	ok(seen[389] and seen[209] and seen[329] and seen[533] and seen[2959], "the list has dungeons, raids and Forever's own")
	DM.Groups()
	ok(DM.Groups()[1][2][1] == 389 and DM.Groups()[2][1] == "Raids", "dungeons sorted by level, then raids")
	DM.Show(189, 1); DM.Step(1)
	ok(MapPalDungeonMap.title:GetText() == "Scarlet Monastery: " .. DM.Pages(DM.MAPS[189])[2].name, "arrows turn the shown map's wings")
	DM.Show(36); DM.ShowPicker(); DM.Show(230)
	ok(not MapPalDungeonPicker:IsShown(), "picking a map closes the list")
	MapPalDungeonMap:Hide()
	-- 1.32.1: RFC's trash worm and RFK's escort NPC aren't bosses; paths renumbered; bigger window with a grip
	do
		local names = {}
		for _, b in ipairs(DM.Bosses(389)) do names[#names + 1] = b[1][1] end
		ok(table.concat(names, ",") == "Oggleflint,Taragaman the Hungerer,Jergosh the Invoker,Bazzalan", "RFC: its four bosses only: " .. table.concat(names, ","))
		ok(DM.Leg(389, 0, 1) and DM.Leg(389, 3, 4) and DM.Leg(389, 0, 1)[1][1] == 1, "RFC: paths line up with the new numbering")
		local p = DM.Leg(389, 0, 1); local e = p[#p]
		ok(math.abs(e[1] - -147.5) < 3 and math.abs(e[2] - 38.7) < 3, "RFC: entrance path ends at Oggleflint")
		for _, b in ipairs(DM.Bosses(47)) do ok(b[1][1] ~= "Willix the Importer", "RFK: Willix isn't a boss") end
		DM.Show(389)
		ok(DM.MapScale() >= 1.3 and MapPalDungeonMap.grip ~= nil, "bigger map window by default, with a resize grip")
		MapPalDungeonMap:Hide()
	end
	-- 1.32.2: the Next arrows show the leg you're on, fitted to the view
	do
		DM.SetRoute(230, nil)
		DM.Show(230)
		DM.SetNextStop(230, 2)
		local z = DM.ZoomLevel()
		ok(z > 1, "Next: zoomed in on the leg to stop 2: " .. z)
		DM.SetRoute(230, nil)
		MapPalDungeonMap:Hide()
	end
	-- 1.32.4: the route says where it changes floor (Scholomance: entrance upstairs, Jandice a floor down)
	do
		local sel, all = DM.Route(289)
		local ji
		for i, b in ipairs(all) do if b[1][1] == "Jandice Barov" then ji = i end end
		DM.SetRoute(289, { ji })
		DM.Show(289, 1)
		local _, floors = DM.CurrentLeg(289)
		local steps = DM.FloorSteps(289, floors)
		ok(steps and steps:find("down to the Middle floor", 1, true) ~= nil, "Scholomance: the leg to Jandice says stairs down: " .. tostring(steps))
		ok(MapPalDungeonMap.leg.sub:GetText():find("Stairs down", 1, true) ~= nil, "the Next bar says it too")
		local marks = 0
		for _, mk in ipairs(DM.routeMarks) do if mk:IsShown() and mk.to == 2 then marks = marks + 1 end end
		ok(marks >= 1, "upper floor: a Down arrow where the route leaves it, click goes to the Middle floor: " .. marks)
		ok(DM.SpotPage(289, 106.7, 161.2, 109.6) == 2, "Plagued Hatchlings (109.6, just over the cut) show only on the Middle floor with Rattlegore")
		ok(DM.SpotPage(289, 249.7, 98.7, 95.9) == 2 and DM.SpotPage(230, 1, 1, 1) == nil, "a quest target belongs to one floor; one-floor maps unchanged")
		DM.SetRoute(289, nil)
		MapPalDungeonMap:Hide()
	end
	-- 1.32.0: opened from a world map entrance: that wing's part of the route
	do
		DM.SetRoute(429, nil)
		DM.OpenAt(429, 2)
		ok(DM.RoutePreset(429) == 2 and MapPalDungeonMap:IsShown(), "Dire Maul West entrance: West part of the route")
		DM.SetRoute(429, { 1, 2 })
		DM.OpenAt(429, 1)
		local sel = DM.Route(429)
		ok(#sel == 2, "a hand-picked route stays when opened from an entrance")
		DM.SetRoute(429, nil)
		MapPalDungeonMap:Hide()
	end
	-- 1.30.0: paper view: the game's parchment map for reference, numbered stops, no walking lines
	do
		local function shownNames()
			local r = {}
			for _, b in ipairs(DM.spotPool) do if b:IsShown() and b.name then r[b.name] = b.label:GetText() or "" end end
			return r
		end
		DM.SetRoute(230, nil)
		NS.db.settings.dungeonPaper = nil
		DM.Show(289)
		if DM.RoutePanel() and DM.RoutePanel():IsShown() then DM.ToggleRoutePanel() end
		ok(not ViewTab("game"):IsShown() and ViewTab("3d"):IsShown(), "Scholomance: Drawn and 3D tabs, no Game map tab")
		DM.Show(230)
		ok(ViewTab("game"):IsShown() and ViewTab("game"):GetText() == "Game map" and ViewTab("drawn"):IsShown(), "BRD offers the Game map tab")
		DM.SetPaper(true)
		ok(DM.PaperOn(230) and MapPalDungeonMap.title:GetText() == "Blackrock Depths: Detention Block", "paper: lower sheet first: " .. tostring(MapPalDungeonMap.title:GetText()))
		local tiles = 0
		for _, t in ipairs(DM.paperTiles) do if t:IsShown() then tiles = tiles + 1 end end
		ok(tiles == 12, "paper: the game's 12 map tiles: " .. tiles)
		local n = shownNames()
		ok(n["High Interrogator Gerstahn"] and n["Bael'Gar"] and not n["Emperor Dagran Thaurissan"] and not n["Magmus"], "lower sheet: Detention Block bosses, not the palace")
		ok(n["Lord Roccor"] == "2" and n["Bael'Gar"]:match("^%d+$") ~= nil, "paper: only the stop number shows, no names: " .. tostring(n["Lord Roccor"]))
		ok(not (DM.RoutePanel() and DM.RoutePanel():IsShown()), "paper: the route list stays closed until you press Route")
		DM.ToggleRoutePanel()
		local sel, all = DM.Route(230)
		local roc = all[sel[2]][1]
		DM.HiliteBoss(roc, true)
		local lit = {}
		for _, b in ipairs(DM.spotPool) do if b:IsShown() and b.glow:IsShown() then lit[#lit + 1] = b.name end end
		ok(#lit == 1 and lit[1] == "Lord Roccor", "hovering a row lights up that boss's mark only: " .. table.concat(lit, ","))
		DM.HiliteBoss(nil, false)
		DM.HiliteRow(roc, true)
		local rows = {}
		for _, r in ipairs(DM.RoutePanel().rows) do if r.lit == true then rows[#rows + 1] = all[r.idx][1][1] end end
		ok(#rows == 1 and rows[1] == "Lord Roccor", "hovering a mark lights up its row: " .. table.concat(rows, ","))
		DM.HiliteRow(roc, false)
		local dots = 0
		for _, d in ipairs(DM.routeDots) do if d:IsShown() then dots = dots + 1 end end
		ok(dots == 0, "paper: no walking lines")
		local labels = 0
		for _, a in ipairs(DM.areaLabels) do if a:IsShown() then labels = labels + 1 end end
		ok(labels == 0 and not MapPalDungeonMap.key:IsShown(), "paper: no area labels or colour key (the art has its own)")
		DM.Step(1)
		n = shownNames()
		ok(MapPalDungeonMap.title:GetText() == "Blackrock Depths: Shadowforge City" and n["Emperor Dagran Thaurissan"] and n["Magmus"] and not n["High Interrogator Gerstahn"], "arrows turn to the upper sheet: the palace bosses")
		ok(n["Plugger Spazzring"] ~= nil and n["Pyromancer Loregrain"] ~= nil, "upper sheet: Grim Guzzler and Shrine")
		ok(NS.db.settings.dungeonPaperSheet[230] == 2, "the sheet is remembered")
		local u, v = DM.ToImage(DM.Image(230, 2), 1380.2, -831.6)
		ok(u > 0.85 and u < 0.98 and v > 0.15 and v < 0.35, ("the Emperor sits at the Imperial Seat on the art: %.2f %.2f"):format(u, v))
		-- the other classic maps: the game's art and placement, marks sorted onto sheets offline
		local with = 0
		for id, m in pairs(DM.MAPS) do if m.paper then with = with + 1 end end
		ok(with >= 22, "paper sheets for most classic dungeons and raids: " .. with)
		DM.Show(34); n = shownNames()
		ok(n["Hamhock"] and n["Dextren Ward"] and n["Targorr the Dread"] and n["Bazil Thredd"], "Stockade: all its bosses on the one sheet")
		DM.Show(329, 2); n = shownNames()
		ok(MapPalDungeonMap.title:GetText() == "Stratholme: Dead side" and n["Baron Rivendare"] and not n["Archivist Galford"] and not n["Grand Crusader Dathrohan"], "Stratholme dead side: Baron, not the live side bosses")
		DM.Show(329, 1); n = shownNames()
		ok(n["Archivist Galford"] and not n["Baron Rivendare"], "Stratholme live side")
		DM.Show(533, 2); n = shownNames()
		ok(n["Maexxna"] and not n["Patchwerk"], "Naxxramas: the Arachnid Quarter sheet")
		DM.Show(533, 5); n = shownNames()
		ok(n["Maexxna"] and n["Patchwerk"] and n["Loatheb"], "Naxxramas: the sheet with all quarters")
		local sh = DM.MAPS[48].paper.sheets[1]
		local rows = DM.PaperMask(sh)
		ok(#rows == 54 and #rows[20] == 80, "drawn-area masks decode to 80 x 54: " .. #rows .. " x " .. #(rows[20] or {}))
		ok(DM.MAPS[229].paper and not DM.MAPS[289].paper, "BRS has a game map, Scholomance not yet")
		DM.Show(230)
		DM.SetPaper(false)
		ok(not DM.PaperOn(230) and DM.View(230) == "drawn" and not DM.paperTiles[1]:IsShown(), "back to the drawn map")
		MapPalDungeonMap:Hide()
	end
	-- 1.29.0: walkthrough: area names and what to do at each stop
	do
		ok(#DM.MAPS[230].areas >= 20, "BRD has the game's room names")
		DM.SetRoute(230, nil)
		local tasks, along = DM.StopTasks(230)
		local sel, all = DM.Route(230)
		local plug
		for k, i in ipairs(sel) do if all[i][1][1] == "Plugger Spazzring" then plug = k end end
		ok(plug and tasks[plug][1] and tasks[plug][1]:find("Rocknot", 1, true) ~= nil, "BRD walkthrough: Plugger's stop says to give Rocknot the ale")
		DM.Show(230)
		local shown = 0
		for _, a in ipairs(DM.areaLabels) do if a:IsShown() then shown = shown + 1 end end
		ok(shown >= 15, "BRD shows its area names: " .. shown)
		DM.SetNextStop(230, plug); DM.UpdateLegBar(); DM.LegTip(UIParent)
		ok(MapPalDungeonMap.leg.sub:GetText():find("Rocknot", 1, true) ~= nil, "the bar's second line shows the walkthrough step")
		DM.SetRoute(230, nil)
		MapPalDungeonMap:Hide()
	end
	-- 1.28.2: events are route stops: the Deadmines door is blown open between Gilnid and Mr. Smite
	do
		DM.SetRoute(36, nil)
		local sel, all = DM.Route(36)
		local names = {}
		for _, i in ipairs(sel) do names[#names + 1] = all[i][1][1] end
		local s = table.concat(names, ",")
		ok(s:find("Gilnid,Blow open the Iron Clad Door,Mr. Smite", 1, true) ~= nil, "Deadmines: the cannon is its own stop: " .. s)
		ok(DM.Leg(36, 4, 9) and DM.Leg(36, 9, 5) and true or false, "Deadmines: walking paths to the cannon and on to Mr. Smite")
	end
	-- 1.28.0: Forever's own dungeons: the game's boss list (no spots), loot, quests; the list opens beside the map
	do
		local giid = DM.InstanceID
		DM.InstanceID = function() return 2974 end
		local all = DM.Bosses(2974)
		ok(#all == 12 and all[1][1][1] == "Withermaw" and all[1][2] == 1 and all[2][2] == 1 and all[3][2] == 1 and all[8][2] == 0, "Blackmaw Hold lists its 12 bosses, placed ones on the map, Mopes list-only: " .. #all)
		local sel = DM.Route(2974)
		ok(#sel == 7, "the suggested run leaves the 5 rares out: " .. #sel)
		DM.Show(2974)
		ok(MapPalDungeonMap:IsShown() and MapPalDungeonMap.leg:IsShown(), "Blackmaw Hold opens with the next-boss bar")
		DM.BossTip(UIParent, 2974, 1)
		ok(true, "hovering a listed boss shows its tooltip without errors")
		NS.db.settings.routeAutoVia = nil
		ok(not DM.AutoStepSeen(), "no auto step promised before one has worked")
		do local t = {} for _, i in ipairs(sel) do t[#t + 1] = all[i][1][1] end local bd = DM.BossDown("Withermaw"); ok(bd == 3 and DM.NextStop(2974) == 4, "Withermaw down (3rd stop from the entrance): on to Bloodmane: " .. tostring(bd) .. " " .. tostring(DM.NextStop(2974)) .. " " .. table.concat(t, ", ")) end
		ok(DM.AutoStepSeen() and NS.db.settings.routeAutoVia == "target", "after it worked, tooltips may say so")
		ok(DM.QUESTS[2974] and #DM.QUESTS[2974] > 0, "Blackmaw Hold has quest targets")
		ok(type(DM.BossQuests(2974, "Withermaw")) == "table", "boss quest lines read without errors")
		local h = DM.Bosses(3065)
		ok(h[2] and h[2][1][1] == "Infurnus / Magmatus", "renamed bosses carry both names")
		for _, id in ipairs({ 2959, 2970, 2994, 2998, 2999, 3001, 3039, 3065 }) do DM.Show(id) end
		ok(true, "every Forever dungeon opens with its boss list")
		DM.Show(2981); DM.Show(3052)
		ok(#DM.Bosses(3052) == 5 and DM.MAPS[3052].bossOrder == false, "The Barrow Deeps: 5 bosses, no set order")
		local g = DM.Groups()
		local inRaids = false
		for _, i in ipairs(g[2][2]) do if i == 2981 then inRaids = true end end
		ok(inRaids, "Hyjal Summit is listed with the raids")
		DM.SetRoute(2974, nil)
		DM.InstanceID = giid
		MapPalDungeonMap:Hide()
	end
	-- 1.27.2: the leg you're on; boss kills move it along
	do
		local giid = DM.InstanceID
		DM.InstanceID = function() return 33 end
		local sel0, all0 = DM.Route(33)
		DM.SetRoute(33, sel0)
		ok(DM.NextStop(33) == 1, "a new route starts at stop 1")
		DM.Show(33)
		ok(MapPalDungeonMap.leg:IsShown() and MapPalDungeonMap.leg.text:GetText():find("1%. ") ~= nil, "the next-stop bar shows stop 1")
		local k = DM.BossDown(all0[sel0[1]][1][1])
		ok(k == 1 and DM.NextStop(33) == 2, "killing the first route boss moves on to stop 2")
		DM.BossDown("Somebody Else")
		ok(DM.NextStop(33) == 2, "a kill off the route changes nothing")
		DM.SetNextStop(33, 99)
		ok(DM.NextStop(33) == #sel0, "the arrows stop at the last stop")
		DM.SetRoute(33, sel0)
		ok(DM.NextStop(33) == 1, "a new route starts over")
		DM.Zoom(3, 100, 100); DM.Zoom(1)
		ok(true, "zooming redraws the route without errors")
		DM.SetRoute(33, nil)
		DM.InstanceID = giid
		MapPalDungeonMap:Hide()
	end
	-- 1.17.0: every classic dungeon has a map; every spot sits on its picture, ramps lead to a real page
	local want = { 33, 34, 36, 43, 47, 48, 70, 90, 109, 129, 189, 209, 229, 230, 289, 329, 349, 389, 429 }
	local bad, spots, doors = {}, 0, 0
	for _, id in ipairs(want) do
		local m = DM.MAPS[id]
		if not m then bad[#bad + 1] = "no map " .. id else
			local pages = DM.Pages(m)
			local hasDoor = false
			for pi, pg in ipairs(pages) do
				if not (pg.tex and pg.top and pg.left and pg.ypp) then bad[#bad + 1] = m.name .. " page " .. pi end
				for _, sp in ipairs(pg.spots) do
					spots = spots + 1
					local u, v = DM.ToImage(pg, sp[2], sp[3])
					if not (u >= 0 and u <= 1 and v >= 0 and v <= 1) then bad[#bad + 1] = m.name .. ": " .. sp[1] end
					if sp[4] == "ramp" and not (sp.to and pages[sp.to] and sp.to ~= pi) then bad[#bad + 1] = m.name .. " ramp " .. sp[1] end
					if sp[4] == "door" then hasDoor = true end
				end
			end
			if hasDoor then doors = doors + 1 else bad[#bad + 1] = m.name .. " has no entrance" end
			if m.start and not pages[m.start] then bad[#bad + 1] = m.name .. " start" end
		end
	end
	ok(#bad == 0 and spots > 250 and doors == #want, "all 19 dungeons mapped, spots on their pictures, ramps lead somewhere: " .. spots .. " spots, " .. doors .. " entrances " .. table.concat(bad, "; "))
	-- floor pages: the height picks the floor when the game shares it
	local oldUP, oldGI = UnitPosition, GetInstanceInfo
	GetInstanceInfo = function() return "Scholomance", "party", 1, "", 5, 0, false, 289 end
	UnitPosition = function() return 160, 100, 120, 289 end
	ok(DM.Pages(DM.MAPS[289])[DM.PickPage(289)].name == "Upper floor", "Scholomance: high up = upper floor")
	UnitPosition = function() return 160, 100, 72, 289 end
	ok(DM.Pages(DM.MAPS[289])[DM.PickPage(289)].name == "Lower floor", "Scholomance: low down = lower floor")
	UnitPosition = function() return 500, 300, -2, 429 end
	GetInstanceInfo = function() return "Dire Maul", "party", 1, "", 5, 0, false, 429 end
	ok(DM.Pages(DM.MAPS[429])[DM.PickPage(429)].name == "North", "Dire Maul: where you stand picks the wing")
	UnitPosition, GetInstanceInfo = oldUP, oldGI
	ok(DM.Show(429, 1) and not MapPalDungeonMap.key:IsShown(), "floor pages: no key box either")
	-- 1.18.0: Forever's own dungeons have maps too (no boss spots yet)
	local fm = 0
	for _, id in ipairs({ 2959, 2970, 2974, 2994, 2998, 2999, 3001, 3039, 3065 }) do
		local m = DM.MAPS[id]
		local pg = DM.Pages(m or {})[1]; if pg and pg.tex and pg.ypp and DM.Show(id) then fm = fm + 1 end
	end
	ok(fm == 9, "Forever's 9 new dungeons each open a map: " .. fm)
	MapPalDungeonMap:Hide()
end
do
	-- stairs markers, layers, boss route and sharing it with the group
	local DM = NS.DungeonMap
	local st, links = 0, 0
	for _, m in pairs(DM.MAPS) do for _, pg in ipairs(DM.Pages(m)) do for _, s in ipairs(pg.spots or {}) do
		if s[4] == "stairs" then st = st + 1; ok(s.climb and s.up, "stairs say how far and which way") end
		if s[4] == "ramp" then links = links + 1 end
	end end end
	ok(st > 40, "stairs markers on the indoor maps: " .. st)
	DM.Show(36)
	local bosses = DM.Bosses(36)
	ok(#bosses >= 6, "Deadmines boss list: " .. #bosses)
	local sel = DM.Route(36)
	ok(#sel > 0 and #sel <= #bosses, "suggested route picks bosses: " .. #sel)
	local shown36 = 0
	for _, d in ipairs(DM.routeDots) do if d:IsShown() then shown36 = shown36 + 1 end end
	ok(shown36 > 0, "the Deadmines route follows the mine tunnels: " .. shown36 .. " dots")
	DM.Show(230)
	ok(#DM.routeDots > 50 and DM.routeDots[1]:IsShown(), "Blackrock Depths route follows walking paths: " .. #DM.routeDots .. " dots")
	local leg = DM.Leg(230, 0, 2)
	local back = DM.Leg(230, 2, 0)
	ok(leg and back and #leg > 3 and leg[1][1] == back[#back][1], "a path reads the same both ways")
	for _, d in ipairs(DM.routeDots) do if d:IsShown() then local _, _, _, x, y = d:GetPoint(); end end
	DM.Show(36)
	DM.SetLayer("route", false)
	local shown = 0
	for _, d in ipairs(DM.routeDots) do if d:IsShown() then shown = shown + 1 end end
	ok(shown == 0, "route layer off: no dots")
	DM.SetLayer("route", true)
	NS.db.settings.dungeonLayers = nil
	ok(not DM.LayerOn("stairs") and DM.LayerOn("link"), "same-floor stairs start hidden, ways to other floors shown")
	local most = 0
	for _, mm in pairs(DM.MAPS) do for _, pg in ipairs(DM.Pages(mm)) do
		local c = 0; for _ in pairs(DM.BigStairs(pg)) do c = c + 1 end
		if c > most then most = c end
	end end
	ok(most <= 4, "at most 4 stairs markers on a page: " .. most)
	DM.SetLayer("stairs", true); DM.Show(109, 2)
	DM.SetLayer("stairs", false)
	NS.db.settings.dungeonLayers = nil
	DM.ToggleRoutePanel()
	DM.SetRoute(36, { 1, 3 })
	ok(#DM.Route(36) == 2, "picked two bosses")
	local sent
	local oldC, oldG = C_ChatInfo, IsInGroup
	C_ChatInfo = { SendAddonMessage = function(p, m, ch) sent = { p, m, ch } end, RegisterAddonMessagePrefix = function() end }
	IsInGroup = function(cat) return cat == nil end
	DM.ShareRoute(36)
	ok(sent and sent[1] == "MapPalD" and sent[3] == "PARTY" and sent[2]:find("^R1:36:%d+:1,3$"), "route goes to the party: " .. (sent and sent[2] or "nothing"))
	DM.SetRoute(36, nil)
	DM.ReceiveRoute(sent[2], "Leader")
	local s2, _, from = DM.Route(36)
	ok(#s2 == 2 and from == "Leader", "a shared route shows who sent it")
	DM.ReceiveRoute("R1:36:999:1", "Other")
	ok(select(3, DM.Route(36)) == "Leader", "a route from a different boss list is ignored")
	DM.SetRoute(36, nil)
	C_ChatInfo, IsInGroup = oldC, oldG
	MapPalDungeonMap:Hide()
end
do
	-- BRD: checked boss order, reordering, gates on the way, quest targets and reminders
	local DM = NS.DungeonMap
	local sel, all = DM.Route(230)
	ok(all[sel[1]][1][1] == "High Interrogator Gerstahn", "BRD suggested order starts with Gerstahn: " .. all[sel[1]][1][1])
	ok(all[sel[#sel]][1][1] == "Emperor Dagran Thaurissan", "and ends with the Emperor: " .. all[sel[#sel]][1][1])
	DM.Show(230)
	DM.ToggleRoutePanel(); DM.ToggleRoutePanel()
	local second = sel[2]
	DM.MoveInRoute(230, second, -1)
	ok(DM.Route(230)[1] == second, "the up arrow moves a boss earlier")
	DM.SetRoute(230, nil)
	local g = DM.GatesOnRoute(230)
	ok(#g >= 3, "a full BRD run passes several doors: " .. #g)
	-- quests: pretend Dark Iron Legacy (Fineous drops Ironfel) and KILL ON SIGHT are in the log
	local oldQ, oldDead, oldName, oldInst = C_QuestLog, UnitIsDead, UnitName, DM.InstanceID
	local log = { [3802] = { { text = "Ironfel: 0/1", finished = false } }, [4081] = { { text = "Anvilrage Guardsman slain: 15/15", finished = true }, { text = "Anvilrage Warden slain: 2/5", finished = false } } }
	C_QuestLog = { IsOnQuest = function(q) return log[q] ~= nil end, IsComplete = function() return false end, GetQuestObjectives = function(q) return log[q] end }
	local t = DM.QuestTargets(230)
	local who = {}
	for _, x in ipairs(t) do who[x[4]] = true end
	ok(who["Fineous Darkvire"] and who["Anvilrage Warden"], "quest targets marked: Fineous and the Wardens")
	ok(not who["Anvilrage Guardsman"], "a finished part is no longer marked")
	DM.Show(230)
	local marks = 0
	for i = 1, 400 do local b = _G.MapPalDungeonMap and nil end
	DM.InstanceID = function() return 230 end
	UnitIsDead = function() return true end
	UnitName = function() return "Fineous Darkvire" end
	local printed
	local oldPrint = NS.Util and NS.Util.Print
	ok(DM.CheckDeadTarget() == true, "killing Fineous says to loot Ironfel")
	ok(not DM.CheckDeadTarget(), "and only once")
	ok(DM.QuestSummary(230) and DM.QuestSummary(230):find("Dark Iron Legacy", 1, true), "chat line on entering names your quests here")
	log = {}
	-- clicks: a boss toggles in the route, a quest mark opens the quest
	local opened
	local oldOpen = QuestMapFrame_OpenToQuestDetails
	QuestMapFrame_OpenToQuestDetails = function(q) opened = q end
	DM.ClickSpot({ quests = { [3802] = true } })
	ok(opened == 3802, "clicking a quest mark opens the quest")
	QuestMapFrame_OpenToQuestDetails = oldOpen
	local bosses = DM.Bosses(230)
	local before = #DM.Route(230)
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(#DM.Route(230) == before, "a plain click on a boss changes nothing")
	local oldAlt = IsAltKeyDown
	IsAltKeyDown = function() return true end
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(#DM.Route(230) == before - 1, "Alt+click a boss on the route takes it off")
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(#DM.Route(230) == before, "Alt+click again puts it back")
	IsAltKeyDown = oldAlt
	ok(DM.ClickHint({ spot = bosses[sel[1]][1] }) == "Alt+click: take it off your route", "boss tooltip says what Alt+click does")
	local shown
	DropPalAPI = { ShowEnemy = function(n) shown = n; return true end }
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(shown == bosses[sel[1]][1][1] and #DM.Route(230) == before, "with DropPal, a plain click on a boss opens its abilities and loot: " .. tostring(shown))
	ok(DM.ClickHint({ spot = bosses[sel[1]][1] }):find("^Click: loot and abilities"), "and the tooltip says so")
	-- 1.43.0: DropPal 2.4 gives a short boss card pinned beside the map instead
	local asked
	DropPalAPI = { ShowEnemy = function(n) shown = "journal " .. n; return true end, Boss = function(n, md, ms)
		asked = n
		return { id = 1, name = n, drops = { { id = 11, pct = 12.5, name = "Big Sword", quality = 4, icon = 1 }, { id = 12, pct = 40, name = "Boots", quality = 3 } },
			spells = { { id = 5, name = "Cleave", icon = 2 } }, moreDrops = 0, moreSpells = 0, immune = "Fear, Stun", loading = 0 }
	end }
	shown = nil
	local who = bosses[sel[1]][1][1]
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	local card = DM.BossCard()
	ok(card and card:IsShown() and asked == who and not shown and card.title:GetText() == who, "click a boss: its card opens beside the map (not the journal)")
	ok(card and card.rows[1]:IsShown() and card.rows[1].text:GetText():find("Big Sword") and card.rows[3].text:GetText() == "Cleave" and not card.rows[4]:IsShown(), "card lists loot, then abilities")
	ok(card and card.immune:GetText():find("Fear, Stun"), "immunities on one line")
	DM.CardJournal()
	ok(shown == "journal " .. who and not card:IsShown(), "Full journal opens DropPal's page in place of the card")
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(card:IsShown(), "click the boss again: card back")
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(not card:IsShown(), "clicking the same boss again closes the card")
	DropPalAPI.Boss = function() return nil end
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(not card:IsShown(), "a boss DropPal doesn't know: no empty card")
	DropPalAPI = nil
	DM.ClickSpot({ spot = bosses[sel[1]][1] })
	ok(not card:IsShown() and #DM.Route(230) == before and DM.ClickHint({ spot = bosses[sel[1]][1] }) == "Alt+click: take it off your route", "without DropPal: no card, no hint, nothing breaks")
	DM.SetRoute(230, nil)
	ok(#DM.QuestTargets(230) == 0, "no quests in the log: nothing marked")
	C_QuestLog, UnitIsDead, UnitName, DM.InstanceID = oldQ, oldDead, oldName, oldInst
	MapPalDungeonMap:Hide()
end
do
	-- Forever has no global GetItemInfo (ErrorPal: 569 tooltip errors in QuestItems.lua)
	local U, oldG, oldC = NS.U, GetItemInfo, C_Item
	GetItemInfo = nil
	C_Item = { GetItemInfo = function(id) if id == 3372 then return "Leaded Vial", "|Hitem:3372|h[Leaded Vial]|h", 1, 25, 0, "", "", 20, "", 0, 0, 7 end end,
		GetItemInfoInstant = function(id) return id, "", "", "", 0, id == 4200 and 12 or 7, 0 end }
	ok(U.ItemInfo(3372) == "Leaded Vial" and U.ItemClass(4200) == 12 and U.ItemClass(3372) == 7, "item info through C_Item when GetItemInfo is gone")
	C_Item = nil
	ok(U.ItemInfo(3372) == nil and U.ItemClass(3372) == nil, "no item API at all: nil, no error")
	local okRoute = pcall(NS.QuestItems.Route, 3372)
	ok(okRoute, "Alt+click routing doesn't error without GetItemInfo")
	NS.Pins.ClearTarget(true)
	GetItemInfo, C_Item = oldG, oldC
end
do
	-- a new route shows a short splash; the same target again doesn't
	local P = NS.Pins
	P.ClearTarget(true)
	if MapPalSplash then MapPalSplash:Hide() end
	P.SetTarget(1454, 0.46, 0.46, "Hagrus <Reagents Vendor>", 132060)
	ok(MapPalSplash and MapPalSplash:IsShown() and strip(MapPalSplash.text:GetText()):find("Heading to Hagrus <Reagents Vendor>, Map1454", 1, true), "route start splash: " .. tostring(MapPalSplash and MapPalSplash.text:GetText()))
	MapPalSplash:Hide()
	P.SetTarget(1454, 0.46, 0.46, "Hagrus <Reagents Vendor>", 132060)
	ok(not MapPalSplash:IsShown(), "same target again: no splash")
	MapPalSplash.scripts.OnUpdate(MapPalSplash, 4)
	P.ClearTarget(true)
end
do
	-- Stratholme: live side / dead side, each from its own way in
	local DM = NS.DungeonMap
	local sel, all = DM.Route(329)
	local names = {}
	for _, i in ipairs(sel) do names[#names + 1] = all[i][1][1] end
	ok(DM.RouteDoor(329) == 1 and #sel > 0 and names[#names]:find("Balnazzar"), "Strat default is the live side, ending at Balnazzar: " .. table.concat(names, ", "))
	DM.Show(329); DM.ToggleRoutePanel()
	DM.UsePreset(329, 2)
	sel, all = DM.Route(329)
	ok(DM.RouteDoor(329) == 2 and all[sel[1]][1][1] == "Magistrate Barthilas" and all[sel[#sel]][1][1] == "Baron Rivendare", "dead side: Service Entrance, Barthilas first, Baron last")
	local pts = DM.Leg(329, "d2", sel[1])
	ok(pts and #pts > 1, "a walking path from the Service Entrance to Barthilas")
	ok(#DM.routeDots > 20, "dead side route draws from the Service Entrance: " .. #DM.routeDots .. " dots")
	local live = DM.Suggested(329, 1)
	local cross = false
	for _, g in ipairs(DM.GatesOnRoute(329)) do if g[4]:find("Elders") then cross = true end end
	ok(not cross, "dead side doesn't go through the Elders' Square gate")
	DM.MoveInRoute(329, sel[2], -1)
	ok(DM.RouteDoor(329) == 2, "reordering keeps the Service Entrance start")
	local sent
	local oldC, oldG = C_ChatInfo, IsInGroup
	C_ChatInfo = { SendAddonMessage = function(p, m, ch) sent = m end, RegisterAddonMessagePrefix = function() end }
	IsInGroup = function(cat) return cat == nil end
	DM.ShareRoute(329)
	ok(sent and sent:find(":d2$"), "a shared dead side route says where it starts: " .. tostring(sent))
	DM.SetRoute(329, nil)
	DM.ReceiveRoute(sent, "Leader")
	ok(DM.RouteDoor(329) == 2, "the receiver starts at the Service Entrance too")
	DM.UsePreset(329, 1)
	ok(DM.RouteDoor(329) == 1 and #DM.Route(329) == #live, "live side button")
	DM.SetRoute(329, nil)
	C_ChatInfo, IsInGroup = oldC, oldG
	DM.ToggleRoutePanel()
	MapPalDungeonMap:Hide()
end
do
	-- every dungeon: checked orders, parts of a dungeon, rares and chests
	local DM = NS.DungeonMap
	local function names(id, k) local all, t = DM.Bosses(id), {}; for _, i in ipairs(DM.Suggested(id, k)) do t[#t + 1] = all[i][1][1] end; return t end
	local dm = names(36)
	ok(dm[#dm - 1] == "Edwin VanCleef", "Deadmines route ends with VanCleef (then Cookie): " .. table.concat(dm, ", "))
	ok(names(230)[2] == "Lord Roccor", "BRD route includes Lord Roccor again")
	ok(names(209)[1] == "Theka the Martyr" and names(209)[8]:find("^Gahz'rilla"), "Zul'Farrak checked order")
	NS.db.settings.dungeonMapPage = { [189] = 4 }
	local sm = names(189, DM.DefaultPreset(189))
	ok(DM.DefaultPreset(189) == 4 and sm[1] == "Scarlet Commander Mograine" and DM.RouteDoor(189) == 4, "SM: looking at the Cathedral suggests the Cathedral run from its entrance")
	local sel = DM.Route(189)
	ok(DM.Leg(189, DM.StartKey(4), sel[1]) ~= nil, "a walking path from the Cathedral entrance")
	NS.db.settings.dungeonMapPage = nil
	ok(#names(429, 3) == 6 and DM.PRESETS[429][3].name == "North", "Dire Maul North part")
	ok(not DM.LayerOn("chest") and DM.LayerOn("rare"), "chests off by default, rare spawns on")
	DM.Show(230)
	local function count(icon) local n = 0; for _, b in ipairs(DM.spotPool or {}) do if b:IsShown() and b.icon:GetTexture() == icon then n = n + 1 end end; return n end
	DM.SetLayer("chest", true); DM.Show(230)
	local shown = 0
	for i = 1, 400 do local b = _G["MapPalDungeonSpot" .. i]; if b and b:IsShown() and b.name == "Relic Coffer" then shown = shown + 1 end end
	DM.SetLayer("chest", false)
	ok(DM.CHESTS[230] and #DM.CHESTS[230] > 3, "BRD has chest spots: " .. (DM.CHESTS[230] and #DM.CHESTS[230] or 0))
	DM.ToggleRoutePanel(); DM.Show(429, 3); DM.RefreshRoutePanel()
	DM.ToggleRoutePanel()
	MapPalDungeonMap:Hide()
end
do
	-- raids: every classic raid has a map, its kill order, walking paths between bosses and its doors
	local DM = NS.DungeonMap
	local function names(id, k) local all, t = DM.Bosses(id), {}; for _, i in ipairs(DM.Suggested(id, k)) do t[#t + 1] = all[i][1][1] end; return t end
	for _, id in ipairs({ 409, 249, 469, 309, 509, 531, 533 }) do
		ok(DM.MAPS[id] and #DM.Bosses(id) >= 1, "raid map " .. id .. ": " .. #DM.Bosses(id) .. " bosses")
		DM.Show(id); MapPalDungeonMap:Hide()
	end
	local mc = names(409)
	ok(mc[1] == "Lucifron" and mc[#mc] == "Ragnaros", "Molten Core: Lucifron first, Ragnaros last")
	local sel = DM.Route(409)
	ok(DM.Leg(409, 0, sel[1]) ~= nil and DM.Leg(409, sel[#sel - 1], sel[#sel]) ~= nil, "Molten Core: walking paths in and to Ragnaros")
	ok(names(469)[#names(469)] == "Nefarian" and DM.Leg(469, 2, 3) ~= nil, "Blackwing Lair ends at Nefarian; Vaelastrasz to Broodlord has a path (steep ramp)")
	ok(#DM.Pages(DM.MAPS[469]) == 2 and #DM.Pages(DM.MAPS[531]) == 2 and #DM.Pages(DM.MAPS[533]) == 2, "floor/part pages for BWL, AQ40, Naxxramas")
	local nx = names(533, 3)
	ok(#DM.PRESETS[533] == 4 and nx[1] == "Patchwerk" and nx[4] == "Thaddius", "Naxxramas Construct Quarter part: " .. table.concat(nx, ", "))
	ok(DM.GATES[533] and #DM.GATES[533] >= 10 and DM.GATES[409] and DM.GATES[309], "raid doors and events")
	ok(DM.QUESTS[409] and DM.QUESTS[531], "raid quests")
	DM.SetRoute(409, nil); DM.SetRoute(469, nil); DM.SetRoute(533, nil)
end
do
	-- opening the world map from MapPal in combat waits for combat to end (the game blocks it: SetPassThroughButtons)
	local U = NS.U
	local oldC, oldT, opened = InCombatLockdown, ToggleWorldMap, 0
	InCombatLockdown = function() return true end
	ToggleWorldMap = function() opened = opened + 1 end
	NS.Minimap.OpenMap()
	ok(opened == 0, "no world map toggle in combat")
	InCombatLockdown = function() return false end
	for _, f in ipairs(T.events.PLAYER_REGEN_ENABLED or {}) do f.scripts.OnEvent(f, "PLAYER_REGEN_ENABLED") end
	ok(opened == 1, "world map opens once combat ends")
	NS.Minimap.OpenMap()
	ok(opened == 2, "and right away out of combat")
	InCombatLockdown, ToggleWorldMap = oldC, oldT
end
-- 1.33.0: Floors view (Scholomance stacked in 3D)
do
	local DM, F = NS.DungeonMap, NS.DungeonMap.Floors
	local d = DM.FLOORS3D[289]
	ok(F.Has(289) and not F.Has(209), "Scholomance has floor pictures, Zul'Farrak (open air) doesn't")
	ok(#d.angles == 8 and #d.pages == 3, "8 angles, 3 floors")
	ok(F.FloorOfPage(d, 3) == 1 and F.FloorOfPage(d, 1) == 3, "page 3 (lower) is floor 1")
	-- every boss lands on the picture at every angle
	local inside = true
	for _, b in ipairs(DM.Bosses(289)) do
		local s = b[1]
		for _, a in ipairs(d.angles) do
			local u, v = F.Project(d, a, s[2], s[3], s.z or 90)
			if u < 0 or u > 1024 or v < 0 or v > 1024 then inside = false end
		end
	end
	ok(inside, "bosses project inside the floor pictures")
	NS.db.settings.dungeonFloors = nil
	DM.Show(289, 2)
	local frame = DM.Parts()
	ok(ViewTab("3d"):IsShown() and ViewTab("3d"):GetText() == "3D", "3D tab on Scholomance")
	F.Toggle()
	ok(NS.db.settings.dungeonFloors == true, "Floors switched on")
	local dy, alpha = F.Offset(d, 3, 2)
	ok(alpha < 0.5 and dy < -300, "upper floor peeled away while looking at the middle")
	local dy1, a1, dim1 = F.Offset(d, 1, 2)
	ok(a1 == 1 and dim1 < 1, "lower floor dimmed")
	F.Rotate(1)
	ok(NS.db.settings.dungeonFloorsAngle == 2, "rotate steps the angle")
	F.Rotate(-1); F.Rotate(-1)
	ok(NS.db.settings.dungeonFloorsAngle == 8, "rotate wraps")
	-- jump-to-floor buttons and fitting the floor in view
	DM.Show(289, 3)
	local z = F.ZoomLevel()
	ok(z > 1.5, "the small lower floor is zoomed in to fill the view: " .. z)
	local fb = F.FloorButtons and true
	DM.Show(289, 1)
	ok(fb and select(1, F.ZoomLevel()) < z, "the big upper floor fits at a smaller zoom")
	local door
	for _, m in ipairs(F.Marks and F.Marks() or {}) do if m:IsShown() and m.door then door = m end end
	ok(door and door.name == "Entrance", "entrance marked in the Floors view on the upper floor")
	do -- 1.43.0: boss marks in 3D open the boss card too; the entrance doesn't
		local bossM
		for _, m in ipairs(F.Marks()) do if m:IsShown() and m.boss == true then bossM = m end end
		local asked
		DropPalAPI = { Boss = function(n) asked = n; return { id = 1, name = n, drops = {}, spells = {}, moreDrops = 0, moreSpells = 0, loading = 0 } end }
		F.ClickMark(door)
		ok(not asked, "clicking the entrance opens no card")
		if bossM then F.ClickMark(bossM) end
		ok(bossM and asked == bossM.name and DM.BossCard():IsShown(), "3D boss mark click opens its card: " .. tostring(asked))
		DM.BossCard():Hide()
		DropPalAPI = nil
	end
	DM.Show(289, 2)
	-- stairwells: lettered at both ends instead of a climb line
	local st = F.stairs or {}
	local both = #st > 0
	for _, w in ipairs(st) do if w.fa == w.fb or not (w.pa and w.pb) then both = false end end
	ok(both, "Scholomance route has lettered stairwells, each joins two floors: " .. #st)
	local seen = {}
	for _, w in ipairs(st) do seen[w.letter] = (seen[w.letter] or 0) + 1 end
	local uniq = true
	for _, c in pairs(seen) do if c > 1 then uniq = false end end
	ok(uniq and st[1] and st[1].letter == "A", "letters A, B, ... one per stairwell")
	local shown = 0
	for _, m in ipairs(F.stairMarks) do if m:IsShown() then shown = shown + 1 end end
	ok(shown == 2 * #st, "two marks per stairwell")
	DM.Show(209, 1)
	ok(not ViewTab("3d"):IsShown(), "no 3D tab on Zul'Farrak")
	DM.Show(289, 1)
	F.Toggle()
	ok(not NS.db.settings.dungeonFloors and DM.View(289) == "drawn", "back to flat")
	NS.db.settings.dungeonFloorsAngle = nil
end
out(fails == 0 and "ALL PASSED (3)" or (fails .. " FAILED"))

-- route cleared while its ground search still runs (ErrorPal: Pins.lua:430 nil nav, 1.43.1)
do
	local P, N = NS.Pins, NS.Nav
	local saved = { Has = N.Has, Busy = N.Busy, Step = N.Step, Cancel = N.Cancel }
	N.Has = function() return true end
	N.Busy = function() return true end
	N.Step = function() return "busy" end
	N.Cancel = function() end
	P.searchKey = "same-target"
	P.nav = nil
	local okc, nav = pcall(P.RouteTo, 1, 0, 0, 100, 100, "same-target", 0)
	ok(okc and nav and nav.searching and nav.guessAll, "target set again mid-search: straight guess, no error " .. tostring(okc and "" or nav))
	for k, v in pairs(saved) do N[k] = v end
	P.nav, P.searchKey = nil, nil
end
-- a route target with no icon of its own is a small plain dot (1.43.2, a player: the framed map icon was too big)
do
	local U = NS.U
	ok(U.TargetTex(nil) == U.PLAIN and U.TargetTex("Interface\\Icons\\INV_Misc_Map_01") == U.PLAIN and U.TargetTex(132048) == 132048, "default target art is the plain dot; quest icons stay")
	local b = CreateFrame("Button")
	b.bg, b.icon = b:CreateTexture(), b:CreateTexture()
	local col
	b.icon.SetVertexColor = function(_, r, g, bl) col = { r, g, bl } end
	ns_ok = pcall(NS.SetIcon, b, U.PLAIN)
	ok(ns_ok and rawget(b, "plainRim") and b.plainRim.shown and b.bg.shown == false and col and not (col[1] == 1 and col[2] == 1 and col[3] == 1), "plain dot: rim, no black square, route colour")
	NS.SetIcon(b, "Interface\\Icons\\INV_Misc_Herb_10")
	ok(b.plainRim.shown == false and col[1] == 1 and col[2] == 1, "a real icon after it: rim gone, colour reset")
end
-- farming spots (1.42.0)
do
	local F = NS.Farm
	local boars = F.MobsNamed("boars")
	local hasMottled = false
	for _, id in ipairs(boars) do if id == 3098 then hasMottled = true end end
	ok(#boars > 3 and hasMottled, "\"boars\" finds every kind of boar: " .. #boars)
	local sw = F.MobsNamed("taloned swoop")
	ok(#sw == 1 and sw[1] == 2971, "exact name finds one mob")
	ok(#F.MobsNamed("wolves") > 0 and #F.MobsNamed("harpies") > 0, "plurals: wolves, harpies")
	ok(not MapPalAPI.CanFarm(6889), "no DropPal: no item farming")
	DropPalAPI = { DroppedBy = function(id)
		if id ~= 6889 then return {} end
		return { { npc = 1194, pct = 70.7 }, { npc = 2971, pct = 59.9 }, { npc = 2969, pct = 51.9 }, { npc = 99999999, pct = 90 } }
	end, FindItem = function(n) if n:lower():find("small egg") then return 6889, "Small Egg" end end }
	ok(MapPalAPI.CanFarm(6889) and #F.Droppers(6889) == 3, "with DropPal: droppers that spawn (unknown mob left out)")
	ok(MapPalAPI.CanFarmName("small eggs") == "item" and MapPalAPI.CanFarmName("boars") == "mob" and MapPalAPI.CanFarmName("zzz qqq") == nil, "typed names: item, mob, nothing")
	-- standing in Mulgore: the swoops there beat Loch Modan's better rate
	local oldP = NS.Geo.Player
	NS.Geo.Player = function() return 1, -2200, -500 end
	local spots = F.Plan(F.Droppers(6889), 20)
	local b = spots[1]
	ok(b and b.inst == 1 and (b.kinds[2971] or b.kinds[2969]) and b.travel, ("Mulgore swoops picked: %d spawns, %.0f%%, %.0f s away, %.0f s to farm"):format(b and b.n or 0, b and b.w * 100 or 0, b and b.travel or -1, b and b.farm or -1))
	local lm
	for _, s in ipairs(spots) do if s.kinds[1194] then lm = s end end
	ok(lm and lm.w > b.w and not lm.travel, "Loch Modan is listed (better rate, other continent)")
	NS.Geo.Player = oldP
	-- a loop round a spot on the map you're on, dots on the world map, stop when the bags are full
	local oldPlayer = T.player
	T.player = { map = 1411, x = 0.5, y = 0.5 }
	NS.mobs[1][99001] = "Test Boar|5|6|-480,2980,-520,3010,-500,3040,-460,3020,-900,2600"
	F.Reset()
	local gm = F.GoMob("test boars", 5)
	ok(gm and NS.Trip.Kind() == "farm" and #NS.Trip.Stops() == 4, "Kill test boars: loop of 4 spawns at the spot (far one left out): " .. #NS.Trip.Stops())
	local dots = 0
	F.Draw(1411, function() dots = dots + 1 end, 100, 100, 1)
	ok(dots >= 6, "world map: ring + every spawn drawn: " .. dots)
	MapPalDB.farm.itemID, MapPalDB.farm.goal = 6889, 3
	C_Item = C_Item or {}
	local oldCount = C_Item.GetItemCount
	C_Item.GetItemCount = function() return 2 end
	F.CheckDone()
	ok(NS.Trip.Kind() == "farm", "2 of 3: keeps farming")
	C_Item.GetItemCount = function() return 3 end
	F.CheckDone()
	ok(NS.Trip.Kind() == nil and MapPalDB.farm == nil, "3 of 3: farm loop stops")
	C_Item.GetItemCount = oldCount
	NS.mobs[1][99001] = nil
	DropPalAPI = nil
	T.player = oldPlayer
end
-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 6) ~= "MapPal" then _G[g] = nil end end
	local m = _G["MapPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["MapPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "MapPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("MapPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   MapPal settings work with no other Pal loaded")
end
-- 1.35.0: quest pickups / turn-ins on by default, objectives optional, boss portraits
do
	local DM = NS.DungeonMap
	ok(DM.LayerOn("qgiver") and not DM.LayerOn("quest"), "pickups/turn-ins on by default, objectives off")
	local oldQ, oldUL, oldP = C_QuestLog, UnitLevel, SetPortraitTextureFromCreatureDisplayID
	local done, log = { [3980] = true }, { [3981] = true, [4134] = false }
	C_QuestLog = {
		IsQuestFlaggedCompleted = function(q) return done[q] == true end,
		IsOnQuest = function(q) return log[q] ~= nil end,
		IsComplete = function(q) return log[q] == true end,
		GetQuestObjectives = function() return {} end,
	}
	UnitLevel = function() return 52 end
	local by = {}
	for _, g in ipairs(DM.QuestGiverMarks(230)) do by[g.name] = g end
	local gor = by["Commander Gor'shak"]
	ok(gor and gor.icon == "Interface\\GossipFrame\\ActiveQuestIcon" and not gor.grey, "complete quest in log: yellow ? at Gor'shak")
	ok(gor and gor.lines[1]:find("Turn in") ~= nil, "tooltip says Turn in")
	local rock = by["Private Rocknot"]
	ok(rock and rock.icon == "Interface\\GossipFrame\\AvailableQuestIcon", "quest you can accept: ! at Rocknot")
	UnitLevel = function() return 30 end
	by = {}
	for _, g in ipairs(DM.QuestGiverMarks(230)) do by[g.name] = g end
	ok(not by["Private Rocknot"], "too low to accept: no !")
	UnitLevel = function() return 52 end
	local calls = 0
	SetPortraitTextureFromCreatureDisplayID = function(tex, d) calls = calls + 1 end
	local pages = DM.Pages(DM.MAPS[230])
	local rings, qmarks = 0, 0
	for p = 1, #pages do
		DM.Show(230, p)
		for _, b in ipairs(DM.spotPool or {}) do
			if b:IsShown() and b.ring:IsShown() then rings = rings + 1 end
			if b:IsShown() and (b.name == "Commander Gor'shak" or b.name == "Private Rocknot") then qmarks = qmarks + 1 end
		end
	end
	ok(calls > 5 and rings > 5, "BRD bosses drawn as portraits: " .. rings)
	ok(qmarks >= 2, "quest ! and ? drawn on BRD: " .. qmarks)
	SetPortraitTextureFromCreatureDisplayID = nil
	DM.Show(230, 1)
	local plain, ringed = 0, 0
	for _, b in ipairs(DM.spotPool or {}) do if b:IsShown() then if b.ring:IsShown() then ringed = ringed + 1 else plain = plain + 1 end end end
	ok(plain > 0 and ringed == 0, "no portrait function: skulls, no ring")
	C_QuestLog, UnitLevel, SetPortraitTextureFromCreatureDisplayID = oldQ, oldUL, oldP
	local sets = {}
	local oldSH = MapPalDungeonMap.SetHeight
	MapPalDungeonMap.SetHeight = function(self, h) sets[#sets + 1] = h end
	NS.db.settings.dungeonPaper = true; DM.Show(230)
	local _, _, py = DM.ZoomLevel()
	ok(sets[#sets] == 556 and math.abs(py) < 1, "game map view keeps the window size, sheet centred: " .. tostring(sets[#sets]))
	DM.Zoom(2); DM.Zoom(1)
	local _, _, py2 = DM.ZoomLevel()
	ok(math.abs(py2 - py) < 1, "zoom back out: parchment still fills the view")
	NS.db.settings.dungeonPaper = nil; DM.Show(230)
	ok(sets[#sets] == 556, "drawn map: full square view again")
	MapPalDungeonMap.SetHeight = oldSH
	MapPalDungeonMap:Hide()
end
do -- 1.36.0: guessed spots for Forever's own bosses
	local DM = NS.DungeonMap
	local b = DM.Bosses(2998)
	local placed = 0
	for _, x in ipairs(b) do if x[2] == 1 and x[1].guess then placed = placed + 1 end end
	ok(placed == 4 and not DM.Unplaced(2998), "Excavation Site: all 4 bosses on the map as guesses")
	ok(DM.Unplaced(2974), "Blackmaw Hold: some bosses still list-only")
	for _, id in ipairs({ 2998, 2970, 3001, 2974 }) do
		for _, x in ipairs(DM.Bosses(id)) do
			if x[1].guess then
				local u, v = DM.ToImage(DM.MAPS[id], x[1][2], x[1][3])
				if not (u > 0 and u < 1 and v > 0 and v < 1) then ok(false, "guess off the picture: " .. x[1][1]) end
			end
		end
	end
	for gid, list in pairs(DM.BOSSGUESS) do
		for name in pairs(list) do
			local found = false
			for _, x in ipairs(DM.MAPS[gid].bosses) do if x[1] == name then found = true end end
			ok(found, "guess names a real boss: " .. name)
		end
	end
	ok(not DM.Unplaced(3039), "Krol'dok: every boss placed")
	DM.Show(2998)
	local shown = 0
	for _, sp in ipairs(DM.spotPool) do if sp:IsShown() and sp.note == "Approximate spot" then shown = shown + 1 end end
	ok(shown == 4, "the 4 guesses are drawn with a guess note: " .. shown)
	MapPalDungeonMap:Hide()
end
do -- 1.52.1: Dungeon Journal spots for missing classic bosses; added last so saved route numbers stay
	local DM = NS.DungeonMap
	local b = DM.Bosses(229)
	ok(b[20][1][1] == "Warchief Rend Blackhand" and b[22][1][1] == "Gizrul the Slavener" and b[22][2] == 2, "Gizrul after the 1.49 event bosses, on the middle floor")
	ok(DM.Leg(229, 4, 22) ~= nil and DM.Leg(90, 0, 6) ~= nil and DM.Leg(129, 0, 6) ~= nil, "walking legs to Gizrul, Grubbis, Tuten'kash")
	ok(DM.Leg(309, 0, 1) ~= nil and DM.Leg(309, 1, 2) ~= nil, "Zul'Gurub: walking legs to Jeklik")
	ok(DM.Leg(2999, 0, 4) == nil and DM.Leg(2999, 0, 1) ~= nil, "Ruins: no route into the closed courtyard (Lordaeron Captain)")
end
do -- 1.38.0: 3D floors at 8 angles for Scholomance, Ragefire Chasm and Blackrock Spire; no 3D for outdoor maps
	local DM, F = NS.DungeonMap, NS.DungeonMap.Floors
	ok(not F.Has(2998), "Excavation Site (outdoor) has no 3D view")
	for _, id in ipairs({ 289, 389, 229, 34, 48, 43, 349, 70, 230, 90, 109, 33, 36, 47, 129, 409, 249, 469, 531 }) do
		local d = DM.FLOORS3D[id]
		ok(d and F.Has(id) and #d.angles == 8, "8 angles: " .. id)
		local miss = 0
		for bi, b in ipairs(DM.Bosses(id)) do
			local s, page = b[1], b[2]
			if s[2] and page and page > 0 then
				local f = F.FloorOfPage(d, page) or 1
				local leg = DM.Leg(id, 0, bi) -- the 3D view takes a boss's height from the path that ends there
				local bz = s.z or (leg and leg[#leg] and leg[#leg][3]) or d.zmid[f]
				for ai, a in ipairs(d.angles) do
					local pu, pv = F.Project(d, a, s[2], s[3], bz)
					local bb = d.bbox[ai][f]
					if not (pu >= bb[1] - 30 and pu <= bb[3] + 30 and pv >= bb[2] - 30 and pv <= bb[4] + 30) then
						miss = miss + 1; out(("  off floor: %d %s angle %d floor %d"):format(id, s[1], ai, f))
					end
				end
			end
		end
		ok(miss == 0, "bosses sit on their floor picture at every angle: " .. id)
		NS.db.settings.dungeonFloors = nil
		DM.Show(id)
		local frame = MapPalDungeonMap
		ok(ViewTab("3d"):IsShown(), "3D tab: " .. id)
		F.Toggle()
		ok(NS.db.settings.dungeonFloors == true, "3D view on: " .. id)
		F.Toggle()
		frame:Hide()
	end
end
do -- 1.44.1: wing maps (Scarlet Monastery, Dire Maul) get one 3D set per wing; buttons list every wing
	local DM, F = NS.DungeonMap, NS.DungeonMap.Floors
	for _, id in ipairs({ 189, 429, 533 }) do
		local pages = DM.Pages(DM.MAPS[id])
		ok(F.Has(id) and DM.FLOORS3D[id].wings, "wings: " .. id)
		for p = 1, #pages do
			local d = F.Data(id, p)
			ok(d and F.FloorOfPage(d, p) and #d.angles == 8, ("page %d of %d has its wing's 3D set"):format(p, id))
		end
		local miss = 0
		for bi, b in ipairs(DM.Bosses(id)) do
			local s, page = b[1], b[2]
			if s[2] and page and page > 0 then
				local d = F.Data(id, page)
				local f = F.FloorOfPage(d, page)
				local leg = DM.Leg(id, 0, bi)
				local bz = s.z or (leg and leg[#leg] and leg[#leg][3]) or d.zmid[f]
				for ai, a in ipairs(d.angles) do
					local pu, pv = F.Project(d, a, s[2], s[3], bz)
					local bb = d.bbox[ai][f]
					if not (pu >= bb[1] - 30 and pu <= bb[3] + 30 and pv >= bb[2] - 30 and pv <= bb[4] + 30) then
						miss = miss + 1; out(("  off wing: %d %s angle %d"):format(id, s[1], ai))
					end
				end
			end
		end
		ok(miss == 0, "bosses sit on their wing picture at every angle: " .. id)
		NS.db.settings.dungeonFloors = true
		DM.Show(id, 2)
		local _, _, sid, spage = DM.Parts()
		ok(sid == id and spage == 2, "3D view shows page 2 of " .. id)
		NS.db.settings.dungeonFloors = nil
		MapPalDungeonMap:Hide()
	end
end
do -- 1.39.0: room names from the game's own WMO groups, on the flat map and the 3D floors
	local DM, F = NS.DungeonMap, NS.DungeonMap.Floors
	local n = 0
	for id, list in pairs(DM.ROOMS) do
		for _, r in ipairs(list) do
			n = n + 1
			ok(DM.Pages(DM.MAPS[id])[r[5]], ("room %s has a real page"):format(r[1]))
		end
	end
	ok(n >= 100, "room names for many dungeons: " .. n)
	NS.db.settings.dungeonFloors = nil
	DM.Show(289, 1)
	local shown = 0
	for _, fs in ipairs(DM.areaLabels) do if fs:IsShown() then shown = shown + 1 end end
	local want = 0
	for _, r in ipairs(DM.ROOMS[289]) do if r[5] == 1 then want = want + 1 end end
	ok(shown == want and want > 0, ("Scholomance upper floor shows its rooms: %d of %d"):format(shown, want))
	F.Toggle()
	local s3 = 0
	for _, fs in ipairs(F.roomLabels) do if fs:IsShown() then s3 = s3 + 1 end end
	ok(s3 == want, "3D floors show the same room names: " .. s3)
	NS.db.settings.dungeonLayers = NS.db.settings.dungeonLayers or {}
	NS.db.settings.dungeonLayers.area = false
	F.Draw()
	s3 = 0
	for _, fs in ipairs(F.roomLabels) do if fs:IsShown() then s3 = s3 + 1 end end
	ok(s3 == 0, "Area names layer off hides them in 3D")
	NS.db.settings.dungeonLayers.area = nil
	DM.Show(48, 1) -- 1.54.3: one floor after Scholomance's three: no leftover pictures
	local pics = 0
	for _, t in ipairs(F.Pictures()) do if t:IsShown() then pics = pics + 1 end end
	ok(pics == 1, "Blackfathom after Scholomance shows one floor picture: " .. pics)
	F.Toggle()
	MapPalDungeonMap:Hide()
end
do -- 1.40.0: the room you're in lights up (the game names it even where it hides your position)
	local DM, F = NS.DungeonMap, NS.DungeonMap.Floors
	local oldII, oldSZ = GetInstanceInfo, GetSubZoneText
	local room = "The Reliquary"
	GetInstanceInfo = function() return "Scholomance", "party", 1, "", 5, 0, false, 289 end
	GetSubZoneText = function() return room end
	local name, parts = DM.HereRoom(289)
	ok(name == "The Reliquary" and parts and #parts >= 1, "knows the room you're in")
	local pg = DM.RoomPage(parts)
	ok(pg and DM.PickPage(289) == pg, "the map opens on that room's floor: " .. tostring(pg))
	NS.db.settings.dungeonFloors = nil
	DM.Show(289)
	local fills, lns = 0, 0
	for _, t in ipairs(DM.roomFill) do if t:IsShown() then fills = fills + 1 end end
	for _, l in ipairs(DM.roomLines) do if l:IsShown() then lns = lns + 1 end end
	ok(fills > 0, "room filled: " .. fills)
	ok(lns > 0 or not DM.LinesOK(), "room outlined: " .. lns)
	local white = false
	for _, fs in ipairs(DM.areaLabels) do if fs:IsShown() and fs:GetText() == "THE RELIQUARY" then white = true end end
	ok(white, "its name is on the map")
	-- every room shape decodes and sits on its page's picture
	local bad = 0
	for id, list in pairs(DM.ROOMSHAPES) do
		for _, r in ipairs(list) do
			local sh = DM.RoomShape(r)
			local m = DM.Pages(DM.MAPS[id])[r[2]]
			if not m or #sh.fill == 0 or #sh.loops == 0 then bad = bad + 1; out("  no shape: " .. id .. " " .. r[1] .. " " .. #sh.fill .. " " .. #sh.loops)
			else
				local b = sh.fill[1]
				local u, v = DM.ToImage(m, b[1], b[2])
				if u < -0.05 or u > 1.05 or v < -0.05 or v > 1.05 then bad = bad + 1; out("  off page: " .. id .. " " .. r[1] .. " p" .. r[2]) end
			end
		end
	end
	ok(bad == 0, "all room shapes decode onto their page: bad " .. bad)
	-- walk into another room: the highlight follows without reopening the map
	room = "Chamber of Summoning"
	DM.RoomChanged()
	ok(DM.hereName == "Chamber of Summoning", "highlight follows you into the next room")
	-- 3D view outlines it too
	F.Toggle()
	local h3 = 0
	for _, l in ipairs(F.hereLines) do if l:IsShown() then h3 = h3 + 1 end end
	ok(h3 > 0 or not DM.LinesOK(), "3D view outlines your room: " .. h3)
	F.Toggle()
	-- a room we don't know, or another dungeon: nothing lit
	room = "Somewhere Else"
	DM.RoomChanged()
	fills = 0
	for _, t in ipairs(DM.roomFill) do if t:IsShown() then fills = fills + 1 end end
	ok(fills == 0 and DM.hereName == nil, "unknown room: nothing lit")
	GetInstanceInfo, GetSubZoneText = oldII, oldSZ
	MapPalDungeonMap:Hide()
end
do -- 1.42.x: one-way drops (WC: jump off the ledge behind Verdan into the water)
	local DM = NS.DungeonMap
	local down = DM.Leg(43, 6, 8)
	local top, h = DM.LegDrop(down)
	ok(top and h > 60, "Verdan > Disciple jumps into the water: " .. tostring(h))
	ok(DM.DropText(h):find("water"), "and says so")
	local up = DM.Leg(43, 8, 6)
	local _, uh = DM.LegDrop(up)
	ok(up and not (uh and uh > 9), "the way back walks (no jumping up the waterfall)")
	local _, h2 = DM.LegDrop(DM.Leg(43, 6, 7))
	ok(not h2, "legs without a shortcut are unchanged")
end
-- 1.45: Drawn / 3D / Game map tabs
do
	local DM = NS.DungeonMap
	NS.db.settings.dungeonPaper, NS.db.settings.dungeonFloors = nil, nil
	DM.Show(230)
	ok(ViewTab("drawn"):IsShown() and ViewTab("3d"):IsShown() and ViewTab("game"):IsShown(), "BRD: all three map tabs")
	DM.SetView("game")
	ok(DM.PaperOn(230) and DM.View(230) == "game", "Game map tab shows the parchment")
	DM.SetView("3d")
	ok(not DM.PaperOn(230) and DM.View(230) == "3d" and NS.db.settings.dungeonFloors, "3D tab: floors on, parchment off")
	DM.SetView("drawn")
	ok(DM.View(230) == "drawn" and not NS.db.settings.dungeonFloors, "Drawn tab")
	DM.Show(2974)
	ok(not ViewTab("drawn"):IsShown() and not ViewTab("3d"):IsShown(), "a map with one kind only: no tabs")
	MapPalDungeonMap:Hide()
end
do -- 1.46 SFK game map: sheets know their floors
	local DM = NS.DungeonMap
	local pp = DM.MAPS[33].paper
	ok(pp and #pp.sheets == 7, "SFK has 7 game map sheets")
	local top = pp.sheets[6]
	ok(DM.SheetHasFloor(33, top, 150) and not DM.SheetHasFloor(33, top, 60), "Tower top: upper floor marks only")
	ok(DM.SheetHasFloor(33, top, nil), "no height: shown")
	ok(DM.SpotOnSheet(pp, top, 6, { "Archmage Arugal", -76.8, 2152.4, "boss" }) and not DM.SpotOnSheet(pp, pp.sheets[1], 1, { "Archmage Arugal", -76.8, 2152.4, "boss" }), "Arugal on Tower top only")
end
do -- 1.46.1 BRS game map: Lower + Upper Spire sheets
	local DM = NS.DungeonMap
	local pp = DM.MAPS[229].paper
	ok(pp and #pp.sheets == 2 and pp.sheets[2].name == "Upper Spire", "BRS has Lower and Upper Spire sheets")
	local drak = { "General Drakkisath", 145.4, -258.3, "boss" }
	for _, pg in ipairs(DM.Pages(DM.MAPS[229])) do for _, sp in ipairs(pg.spots or {}) do if sp[1] == "General Drakkisath" then drak = sp end end end
	ok(DM.SpotOnSheet(pp, pp.sheets[2], 2, drak) and not DM.SpotOnSheet(pp, pp.sheets[1], 1, drak), "Drakkisath on Upper Spire only")
end
-- 1.49: event bosses come last in the boss list (path keys stay put), have legs, and say how they come
do
	local DM = NS.DungeonMap
	local all = DM.Bosses(289)
	ok(all[11][1][1] == "Lady Illucia Barov" and all[14][1][1] == "Darkmaster Gandling", "Scholo: old indices kept, Gandling last")
	ok(DM.PATHS[289]["11>14"] ~= nil, "Scholo: Illucia to Gandling leg")
	ok(all[14][1].tip and all[14][1].tip:find("^Event"), "Gandling says how he comes")
	local sug = DM.Suggested(289)
	ok(all[sug[#sug]][1][1] == "Darkmaster Gandling", "Scholo route ends at Gandling")
	local pp, rend = DM.MAPS[229].paper
	for _, b in ipairs(DM.Bosses(229)) do if b[1][1] == "Warchief Rend Blackhand" then rend = b[1] end end
	ok(rend and DM.SpotOnSheet(pp, pp.sheets[2], 2, rend) and not DM.SpotOnSheet(pp, pp.sheets[1], 1, rend), "Rend on Upper Spire only")
end
-- 1.50 run coach link: route for other Pals, party quests on the map
do
	local DM = NS.DungeonMap
	local run = MapPalAPI.DungeonRun(36)
	local names = {}; for _, st in ipairs(run and run.stops or {}) do names[#names + 1] = st.name end
	ok(run and run.name and #run.stops > 3 and table.concat(names, ","):find("VanCleef"), "Deadmines run has VanCleef: " .. table.concat(names, ","))
	ok(MapPalAPI.DungeonRun(999999) == nil, "no map, no run")
	local ids = MapPalAPI.DungeonQuestIDs(36)
	ok(ids[166], "Deadmines quest ids include The Defias Brotherhood")
	local oldQ = C_QuestLog
	C_QuestLog = { IsOnQuest = function() return false end }
	ok(#DM.BossQuests(36, "Edwin VanCleef") == 0, "no quests: no boss quest lines")
	MapPalAPI.SetGroupQuests(36, { [166] = { who = "Grukk" } })
	local lines = DM.BossQuests(36, "Edwin VanCleef")
	ok(lines[1] and lines[1]:find("Head of VanCleef") and lines[1]:find("for Grukk"), "party quest on the boss: " .. tostring(lines[1]))
	ok(DM.QuestState(166) == nil, "outside the map's quest marks a party quest isn't yours")
	local marks = DM.QuestTargets(36)
	local found = false
	for _, t in ipairs(marks) do for _, l in ipairs(t.lines) do if l:find("for Grukk") then found = true end end end
	ok(found, "party quest marks on the map")
	MapPalAPI.SetGroupQuests(36, nil)
	ok(#DM.BossQuests(36, "Edwin VanCleef") == 0, "cleared")
	C_QuestLog = oldQ
end
out(fails == 0 and "ALL PASSED (4)" or (fails .. " FAILED"))
