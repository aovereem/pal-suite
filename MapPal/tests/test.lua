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
local handled = T.click(nil, "LeftButton")
T.alt = false
ok(handled and #MapPalDB.pins == 1, "Alt+click drops a pin")
ok(P.IsTarget(MapPalDB.pins[1]), "new pin becomes the target")
ok(MapPalPinEditor and MapPalPinEditor.shown, "editor opens")
ok(not T.click(nil, "LeftButton"), "plain click does nothing")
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
	ok(Tr.Say(ship) == "boat to Booty Bay", "says boat to Booty Bay")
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
out(fails == 0 and "ALL PASSED (3)" or (fails .. " FAILED"))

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
