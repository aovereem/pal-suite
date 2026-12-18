local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s)
	s = tostring(s):gsub("|T[^|]*|t ?", "")
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function fire(e, ...) for _, f in ipairs(T.events[e]) do f.scripts.OnEvent(f, e, ...) end end
local function joined(lines) local t = {}; for _, l in ipairs(lines) do t[#t + 1] = strip((l[1] or "") .. " | " .. (l[2] or "")) end; return table.concat(t, "\n") end

fire("ADDON_LOADED", "GroupPal")
-- the caches (prep checks 3 s, dungeon ranking 30 s): checked once here, then off so each test reads fresh
do
	local n, real = 0, NS.Prep.ChecksNow
	NS.Prep.ChecksNow = function() n = n + 1; return real() end
	NS.Prep.Dirty(); NS.Prep.Checks(); NS.Prep.Checks(); NS.Prep.Checks()
	local m, realR = 0, NS.Dungeons.RankedNow
	NS.Dungeons.RankedNow = function() m = m + 1; return realR() end
	NS.Dungeons.Dirty(); NS.Dungeons.Ranked(); NS.Dungeons.Ranked()
	NS.Dungeons.Dirty(); NS.Dungeons.Ranked()
	out((n == 1 and m == 2 and "ok   " or "FAIL ") .. "prep checks and dungeon ranking are cached until something changes " .. n .. " " .. m)
	if not (n == 1 and m == 2) then error("cache") end
	NS.Prep.ChecksNow, NS.Dungeons.RankedNow = real, realR
	NS.Prep.Checks = function() return NS.Prep.ChecksNow() end
	NS.Dungeons.Ranked = function() return NS.Dungeons.RankedNow() end
end
ok(GroupPalDB.settings.rollHelp == true, "defaults filled")
ok(GroupPalMinimapButton ~= nil, "minimap button made")

-- Party
local lines, summary = NS.Window.PartyLines()
local txt = joined(lines)
out(strip(summary)); out(txt)
ok(txt:find("Tank   Grukk  32"), "game role shown for the tank")
ok(txt:find("role%?   Me"), "no role yet for me")
ok(txt:find("Missing: Fortitude\n") or txt:find("Missing: Fortitude |"), "I'm missing Fortitude (priest in group)")
ok(not txt:find("Mark of the Wild"), "no druid, so Mark of the Wild isn't asked for")
ok(txt:find("Soulstone on Zul"), "soulstone seen on the priest")
ok(strip(summary):find("1 tank, 0 healer"), "role counts")
ok(strip(summary):find("%(no healer set%)"), "says no healer set")
-- click Zul's row to set healer
for _, l in ipairs(lines) do if strip(l[1]):find("Zul  30") then l[3]() end end
lines = NS.Window.PartyLines()
local zul; for _, l in ipairs(lines) do if strip(l[1]):find("Zul  30") then zul = strip(l[1]) end end
ok(zul and zul:find("^Tank"), "first click sets Tank")
NS.Party.CycleRole("Zul")
lines, summary = NS.Window.PartyLines()
for _, l in ipairs(lines) do if strip(l[1]):find("Zul  30") then zul = strip(l[1]) end end
ok(zul:find("^Healer"), "second click sets Healer")
ok(strip(summary):find("1 tank, 1 healer"), "healer counted")
local tankClick; for _, l in ipairs(lines) do if strip(l[1]):find("Grukk") then tankClick = l[3] end end
ok(tankClick == nil, "a role from the game can't be clicked over")

-- secret buffs
issecretvalue = function(v) return v == "SECRET" end
T.units.party3[4] = { "SECRET" }
lines = NS.Window.PartyLines()
ok(joined(lines):find("buffs hidden"), "hidden buffs say so")
T.units.party3[4] = {}

-- Prep
lines, summary = NS.Window.PrepLines()
txt = joined(lines)
out(strip(summary)); out(txt)
ok(txt:find("Only 5 bag slots free"), "bag space warning")
ok(txt:find("Soul Shards: 3"), "soul shards counted")
ok(txt:find("No Healthstone"), "healthstone reminder for warlocks")
ok(txt:find("Food and drink: 10"), "food counted")
ok(txt:find("Gear is in good repair %(lowest 80%%%)"), "durability ok")
ok(txt:find("Quests for Razorfen Kraul: 2 %(1 done%)"), "dungeon quests counted")
ok(not txt:find("Barrens"), "zone quests not counted")
ok(strip(summary):find("3 things to sort"), "summary counts warnings")
T.chestDur = 30
T.instance = "Razorfen Kraul"
txt = joined((NS.Window.PrepLines()))
ok(txt:find("Razorfen Kraul is tuned for level 24 %(you're 31%)"), "game's level for the dungeon: " .. txt:sub(1, 120))
ok(NS.Data.Dungeon("Blackmaw Hold") and NS.Data.Dungeon("Blackmaw Hold").level == 55, "Forever's own dungeons are known")
ok(NS.Data.Dungeon("Sunken Temple") == NS.Data.Dungeon("The Temple of Atal'Hakkar"), "game and zone names both work")
ok(NS.Data.DungeonByMap(2970).name == "The Drowned City", "found by instance map id")
ok(txt:find("Repair: Chest is at 30%%"), "repair warning")
local warns = NS.Prep.Announce()
ok(#warns == 4 and T.printed[#T.printed]:find("before you pull"), "chat warning on entering")
GroupPalDB.settings.prepChat = false
local n = #T.printed
NS.Prep.Announce()
ok(#T.printed == n, "chat warning can be switched off")
GroupPalDB.settings.prepChat = true

-- Loot
local a = NS.Loot.Advise("item:100")
out(strip(NS.Loot.Text(a)))
ok(strip(a.advice):find("^Need"), "cloth hood is a Need for a warlock")
ok(strip(a.lines[1]):find("Item level 34 vs your Head 20"), "ilvl compared")
ok(strip(NS.Loot.Text(a)):find("Fits Zul"), "priest also fits cloth")
a = NS.Loot.Advise("item:101")
out(strip(NS.Loot.Text(a)))
ok(strip(a.advice):find("^Greed: let them Need"), "mail helm: greed, let them need")
ok(strip(NS.Loot.Text(a)):find("You can't use it %(mail%)"), "can't use mail")
ok(strip(NS.Loot.Text(a)):find("Fits Kaz") == nil and strip(NS.Loot.Text(a)):find("Fits"), "mail fits the level-32 warrior only")
a = NS.Loot.Advise("item:103")
ok(strip(a.advice):find("^Need") and strip(NS.Loot.Text(a)):find("Anyone can wear it"), "empty ring slot = upgrade, anyone")
ok(strip(NS.Loot.Text(a)):find("Worth: vendor"), "vendor value shown")
CashPalAPI = { AuctionPrice = function() return 25000 end }
ok(strip(NS.Loot.Text(NS.Loot.Advise("item:103"))):find("auction"), "CashPal auction price used when loaded")
CashPalAPI = nil

T.rolls[7] = "item:100"
fire("START_LOOT_ROLL", 7, 60000)
ok(GroupPalRollPanel and GroupPalRollPanel:IsShown(), "roll panel shown")
ok(#GroupPalDB.history == 1, "roll kept in history")
fire("CANCEL_LOOT_ROLL", 7)
ok(not GroupPalRollPanel:IsShown(), "roll panel hides after you roll")
T.rolls[8] = "item:102"
fire("START_LOOT_ROLL", 8, 60000)
ok(#GroupPalDB.history == 1, "white items skipped by default")
lines = NS.Window.LootLines()
ok(#lines == 1 and strip(lines[1][1]):find("Cloth Hood"), "loot tab lists the roll")

-- window and clicks
GroupPalMinimapButton.scripts.OnClick(GroupPalMinimapButton, "LeftButton")
ok(GroupPalFrame:IsShown(), "left-click opens the window")
GroupPalMinimapButton.scripts.OnClick(GroupPalMinimapButton, "RightButton")
ok(GroupPalMenu and GroupPalMenu:IsShown(), "right-click opens settings")
GroupPalMinimapButton.scripts.OnEnter(GroupPalMinimapButton)

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do _G[g] = nil end
	local m = _G["GroupPalMenu"]
	assert(m and m.rows and #m.rows > 0, "GroupPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local okR, v = pcall(item[2])
			if not okR then error("GroupPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
		item[3]()
	end
	ok(type(NS.Loot.Advise("item:103")) == "table", "roll help works without CashPal")
	out("ok   GroupPal settings work with no other Pal loaded")
end

-- Automatic notes (the "works alone" block above clicked every setting, so put them back)
T.timers = {}
for k, v in pairs({ atVendor = true, onJoin = true, atEntrance = true, bagsAt = 8, repairAt = 50, prepChat = true }) do GroupPalDB.settings[k] = v end
-- vendor: chest at 30% (set above), 5 bag slots free
MerchantFrame:Show()
fire("MERCHANT_SHOW")
local mn = GroupPalMerchantNote
ok(mn and mn:IsShown(), "vendor note shows when gear and bags are low")
local sl = NS.Auto.ShopLines()
out(strip(sl[1][1])); out(strip(sl[2][1]))
ok(strip(sl[1][1]):find("Chest at 30%%  repair all: 12345") and sl[1][2] == "Repair", "repair line with cost and button")
ok(sl[2] == nil or strip(sl[2][1]):find("5 bag slots free"), "bag line")
ok(strip(sl[2][1]):find("no gray items"), "no grays: no sell button")
mn.rows[1].button.scripts.OnClick()
ok(T.repaired, "Repair button repairs")
T.RunTimers()
table.insert(T.bag, { 4, 2 })
sl = NS.Auto.ShopLines()
ok(#sl == 1 and strip(sl[1][1]):find("1 gray items: 50") and sl[1][2] == "Sell grays", "sell grays offered")
sl[1][3]()
ok(T.used == 1, "sell grays sells each gray")
T.free = 20
NS.Auto.PaintShop()
ok(not mn:IsShown(), "vendor note hides once nothing is low")
T.free = 5
GroupPalDB.settings.atVendor = false
NS.Auto.PaintShop()
ok(not mn:IsShown(), "vendor note can be switched off")
GroupPalDB.settings.atVendor = true
fire("MERCHANT_CLOSED")

-- joining a party, out in the Barrens near Crossroads
T.instance = nil
T.pos = { 1413, 50, 30 }
T.grouped = true
fire("GROUP_ROSTER_UPDATE"); T.RunTimers()
ok(GroupPalNote and GroupPalNote:IsShown(), "note on joining a party")
local nt = strip(GroupPalNote.text:GetText())
out(strip(GroupPalNote.title:GetText())); out(nt)
ok(nt:find("Only 5 bag slots free") and nt:find("No Healthstone"), "lists what's low")
ok(not nt:find("Food and drink"), "doesn't list what's fine")
ok(nt:find("Nearest repair: %S+"), "names a repair vendor")
GroupPalNote:Hide()
fire("GROUP_ROSTER_UPDATE"); T.RunTimers()
ok(not GroupPalNote:IsShown(), "only once per joining")

-- dungeon entrance: Razorfen Kraul at 42.9, 90.2 in the Barrens
T.pos = { 1413, 42.9, 90.4 }
ok(NS.Auto.CheckEntrance(), "note at the Razorfen Kraul entrance")
out(strip(GroupPalNote.title:GetText())); out(strip(GroupPalNote.text:GetText()))
ok(strip(GroupPalNote.title:GetText()):find("Last chance before Razorfen Kraul"), "names the dungeon")
ok(not NS.Auto.CheckEntrance(), "not again for 30 minutes")
T.pos = { 1413, 46.96, 35.70 }
ok(NS.Auto.CheckEntrance() and strip(GroupPalNote.title:GetText()):find("Wailing Caverns"), "meeting stone names the dungeon nearby")
T.pos = { 1413, 60, 60 }
ok(not NS.Auto.CheckEntrance(), "nothing out in the open")
GroupPalDB.settings.atEntrance = false
T.pos = { 1413, 49, 93.9 }
ok(not NS.Auto.CheckEntrance(), "entrance note can be switched off")
local v = NS.Auto.NearestRepair(1413, 50, 30)
ok(v and NS.Auto.RepairText(v):find("yd"), "distance in yards: " .. strip(NS.Auto.RepairText(v)))

-- Dungeons tab: alone, then with WarlockPal / QuestPal / NotePal / MapPal
do
	local DG = NS.Dungeons
	local list = DG.Ranked()
	ok(#list == 0, "alone: no ranking, no errors")
	local lines, summary = NS.Window.DungeonLines()
	ok(#lines == 0 and summary:find("Add WarlockPal"), "alone: says what would rank them")
	WarlockPalAPI = { Places = function() return {
		{ place = "Stratholme", gain = 30, items = { { name = "Thuzadin Mantle", slot = "Shoulders", rank = 1, pct = 18, source = "Baron Rivendare, Stratholme" } } },
		{ place = "Scholomance", gain = 50, items = { { name = "Detention Strap", slot = "Waist", rank = 1, pct = 25, source = "Ras Frostwhisper, Scholomance" }, { name = "X", slot = "Head", rank = 2, pct = 5, source = "Y, Scholomance" } } },
		{ place = "Arathi Highlands", gain = 99, items = { { name = "Z", slot = "Feet", rank = 1, pct = 9, source = "Boss, Arathi Highlands" } } },
	} end }
	QuestPalAPI = { DungeonQuests = function(n) if n == "Stratholme" then return { inLog = { { id = 1, name = "The Archivist" } }, ready = { { id = 2, name = "Dead Man's Plea", giver = "Anthion" } }, locked = 0, later = 0 } end end }
	list = DG.Ranked()
	ok(list[1].name == "Scholomance" and list[2].name == "Stratholme", "most to gain first, dungeons only: " .. tostring(list[1] and list[1].name))
	ok(list[2].quests and #list[2].quests.ready == 1, "quests left for it")
	lines, summary = NS.Window.DungeonLines()
	ok(strip(lines[1][1]):find("Scholomance  2 upgrades") and summary:find("upgrades"), "row says how many upgrades")
	ok(lines[2][4]:find("Thuzadin Mantle") and lines[2][4]:find("Dead Man's Plea"), "tooltip lists items and quests")
	local got
	NotePalAPI = { Set = function(src, key, f) got = { src, key, f } end }
	IsAltKeyDown = function() return T.alt end
	T.alt = true
	lines[2][3]()
	T.alt = false
	ok(got and got[2] == "dungeon:Stratholme" and got[3].text:find("Run Stratholme: Thuzadin Mantle %(Baron Rivendare%); 1 quest") and got[3].map and got[3].map.mapID, "Alt+click: NotePal task with the entrance spot: " .. tostring(got and got[3].text))
	local routed
	MapPalAPI = { RouteTo = function(m, x, y, n) routed = n; return true end }
	lines[2][3]()
	ok(routed == "Stratholme entrance", "click: route to the entrance")
	WarlockPalAPI, QuestPalAPI, NotePalAPI, MapPalAPI = nil, nil, nil, nil
end


-- Run coach (0.6.0): plan from MapPal's route + DropPal's creatures + what the party shares
do
	local C, SH = NS.Coach, NS.Share
	GroupPalDB.settings.coach = true
	T.sent = {}
	C_ChatInfo = { RegisterAddonMessagePrefix = function() return true end,
		SendAddonMessage = function(p, m, ch) T.sent[#T.sent + 1] = { p, m, ch } end }
	SH.Init()
	local oldGII, oldQL = GetInstanceInfo, C_QuestLog
	T.instance = "The Deadmines"
	GetInstanceInfo = function() return "The Deadmines", "party", 1, "", 5, 0, false, 36 end
	local qlog = { { "The Deadmines", true }, { "The Defias Brotherhood", false, 166 }, { "The Barrens", true }, { "Some Barrens Quest", false, 870 } }
	C_QuestLog = { GetNumQuestLogEntries = function() return #qlog end,
		GetInfo = function(i) local q = qlog[i]; return { title = q[1], isHeader = q[2], questID = q[3] } end,
		IsComplete = function() return false end,
		GetTitleForQuestID = function(id) return ({ [166] = "The Defias Brotherhood", [214] = "Red Silk Bandanas" })[id] end,
		GetQuestObjectives = function(id) if id == 166 then return { { text = "Head of Edwin VanCleef: 0/1", type = "item", finished = false } } end end }
	T.items[105] = { "Head of Edwin VanCleef", 1, 1, 1, "", 0, 12, 0 }
	T.grouped = true

	-- alone (no MapPal, no DropPal): still a plan, says what adds the rest
	local map, name, inside = C.Target()
	ok(map == 36 and inside and name == "The Deadmines", "coaches the dungeon you're in")
	local lines, summary = C.Lines()
	local txt = joined(lines)
	ok(txt:find("The Defias Brotherhood") and txt:find("Add MapPal"), "alone: your quests, says what adds the route")
	local q = C.MyQuests(36)
	ok(q[166] == false and q[870] == nil, "your quests: the one under the dungeon's header only")

	DropPalAPI = { Dungeon = function(n)
		if n ~= "The Deadmines" then return nil end
		return {
			{ id = 639, name = "Edwin VanCleef", named = true, rank = 1, spells = { { name = "Thrash" } }, drops = { { id = 100, pct = 15 }, { id = 101, pct = 20 }, { id = 102, pct = 0.5 } }, questDrops = { { id = 105, pct = 100 } } },
			{ id = 644, name = "Rhahk'Zor", named = true, rank = 1, spells = { { name = "Rhahk'Zor Slam" } }, drops = { { id = 103, pct = 30 }, { id = 100, pct = -1 } } },
			{ id = 1729, name = "Defias Evoker", rank = 1, spells = { { name = "Flamestrike" }, { name = "Polymorph" } }, drops = {} },
			{ id = 4417, name = "Defias Taskmaster", rank = 0, spells = { { name = "Lesser Heal" } }, drops = {} },
			{ id = 1732, name = "Defias Squallshaper", rank = 1, spells = { { name = "Frost Nova" } }, drops = {} },
		} end, ShowEnemy = function(n) T.shown = n; return true end }
	local pushed
	MapPalAPI = {
		DungeonRun = function(id) if id == 36 then return { id = 36, name = "The Deadmines", stops = {
			{ name = "Rhahk'Zor", quests = {} }, { name = "Edwin VanCleef", quests = { "Loot Head of VanCleef (The Defias Brotherhood)" } } } } end end,
		DungeonQuestIDs = function(id) return id == 36 and { [166] = true, [214] = true } or {} end,
		SetGroupQuests = function(id, list) pushed = { id, list } end,
		ShowDungeon = function(id) T.mapShown = id; return true end,
	}
	C.Changed()
	-- a party member with GroupPal shares
	fire("CHAT_MSG_ADDON", "GroupPalC", "Q1:36:+:166,214!", "PARTY", "Grukk-Forever")
	fire("CHAT_MSG_ADDON", "GroupPalC", "U1:36:+:101*", "PARTY", "Grukk-Forever")
	fire("CHAT_MSG_ADDON", "GroupPalC", "Q1:36:+:1", "PARTY", "Stranger-Forever")

	ok(SH.members.Grukk and SH.members.Grukk.quests[214] == true and SH.members.Grukk.ups[101] == "bis", "Grukk's quests and best-in-slot drop read")
	ok(SH.For(36).Stranger == nil, "someone not in the group is ignored")
	ok(pushed and pushed[1] == 36 and pushed[2][166] and pushed[2][166].who == "Grukk" and pushed[2][214].complete, "party quests handed to MapPal's map")

	local plan = C.Plan()
	ok(#plan.stops == 2 and plan.stops[2].name == "Edwin VanCleef" and plan.haveMap, "route order from MapPal")
	local vc = plan.stops[2]
	local who = {}
	for _, l in ipairs(vc.loot) do for _, w in ipairs(l.who) do who[l.id .. ":" .. w.name] = w.kind end end
	ok(who["100:Me"] == "up", "Cloth Hood: upgrade for me (34 over my 20)")
	ok(who["101:Grukk"] == "bis", "Mail Helm: best-in-slot for Grukk (he shared it)")
	ok(who["100:Zul"] == "fits" and who["101:Kaz"] == nil, "no GroupPal: fits by class (priest cloth), shaman under 40 not mail")
	ok(who["102:Me"] == nil, "drops under 1% left out")
	local rz = plan.stops[1]
	local unk
	for _, l in ipairs(rz.loot) do if l.id == 100 then unk = l end end
	ok(unk and unk.pct < 0, "drop seen with no chance yet is kept")
	ok(strip(C.StopTip(rz)):find("chance unknown", 1, true), "its chance reads 'chance unknown'")
	local keys = {}
	for _, t in ipairs(plan.trash) do keys[#keys + 1] = t.danger.key end
	ok(table.concat(keys, ",") == "cc,heal,aoe", "trash warnings by how much they matter: " .. table.concat(keys, ","))
	ok(plan.trash[3].mobs[1] == "Defias Evoker" and plan.trash[3].mobs[2] == "Defias Squallshaper", "both area-damage mobs named")

	lines, summary = C.Lines()
	txt = joined(lines)
	out(strip(summary)); out(txt)
	local rows = {}
	for _, l in ipairs(lines) do rows[#rows + 1] = strip(l[1]) end
	ok(rows[1] == "Loot to go for" and rows[2]:find("^1 Gold Ring  Rhahk'Zor") and rows[3]:find("^2 Cloth Hood  Edwin VanCleef"), "loot ranked by upgrade: empty ring slot, then the hood")
	local hood
	for _, l in ipairs(lines) do if strip(l[1]):find("Cloth Hood") then hood = l end end
	ok(strip(hood[2]) == "+14   15%" and strip(hood[4]):find("%+14 item level") and strip(hood[4]):find("From Edwin VanCleef %(boss 2%)"), "hood: best chance of its two bosses, size of upgrade on hover")
	ok(txt:find("Grukk") and not txt:find("Mail Helm"), "Grukk's upgrades as icons, not names")
	ok(txt:find("Head of Edwin VanCleef:  Edwin VanCleef %(boss 2%)"), "quest objective says where: the boss")
	ok(txt:find("Grukk: 2 quests here"), "others' quests as a count")
	ok(not txt:find("Watch out") and not txt:find("The route"), "no route or trash lists: just loot and quests")
	ok(strip(summary):find("Shared by Grukk; no GroupPal: Zul, Kaz"), "says who shared")
	T.shownItem = nil
	DropPalAPI.ShowItem = function(id) T.shownItem = id; return true end
	hood[3]()
	ok(T.shownItem == 100, "click an item: its DropPal page")
	for _, l in ipairs(lines) do if strip(l[1]) == "Open the dungeon map" then l[3]() end end
	ok(T.mapShown == 36, "opens MapPal's dungeon map")

	-- what we send: on a request, our quests and upgrades
	T.sent = {}
	fire("CHAT_MSG_ADDON", "GroupPalC", "H1:36", "PARTY", "Grukk-Forever")
	local sent = {}
	for _ = 1, 20 do if T.ticker then T.ticker() end end
	for _, m in ipairs(T.sent) do sent[#sent + 1] = m[2] .. "@" .. m[3] end
	ok(table.concat(sent, " ") == "Q1:36:+:166@INSTANCE_CHAT U1:36:+:100,103@INSTANCE_CHAT", "answers a request: " .. table.concat(sent, " "))
	local big = {}
	for i = 1, 60 do big[i] = tostring(100000 + i) end
	local ch = SH.Chunks("U1:36:", big)
	ok(#ch == 2 and #ch[1] <= 240 and ch[1]:find("^U1:36:%+:") and ch[2]:find("^U1:36:&:"), "long lists split into messages")

	-- the note on entering
	local nl = C.NoteLines(plan)
	out(table.concat(nl, " / "))
	local _, icons1 = nl[1]:gsub("|T", "")
	ok(#nl == 2 and strip(nl[1]):find("^1 ") and icons1 >= 3 and strip(nl[1]):find("Grukk 1"), "note: quest count, your upgrade icons, Grukk's count " .. icons1)
	local _, icons2 = nl[2]:gsub("|T", "")
	ok(strip(nl[2]) == "Watch: " and icons2 == 3, "note: watch-out icons, no sentences")
	ok(#strip(table.concat(nl, " ")) < 40, "note: few words")
	T.timers = {}
	C.OnEnter()
	T.RunTimers()
	ok(GroupPalNote:IsShown() and strip(GroupPalNote.title:GetText()):find("The Deadmines"), "note shows inside")
	local oldOpen, opened = NS.Window.Open, nil
	NS.Window.Open = function(t) opened = t end
	GroupPalNote.scripts.OnClick(GroupPalNote)
	NS.Window.Open = oldOpen
	ok(opened == "run", "note click opens the run tab")

	-- switched off: nothing sent, nothing read
	GroupPalDB.settings.coach = false
	T.sent = {}
	fire("CHAT_MSG_ADDON", "GroupPalC", "H1:36", "PARTY", "Grukk-Forever")
	ok(#T.sent == 0 and not SH.Ask(36), "off: no sharing")
	GroupPalDB.settings.coach = true

	-- outside: pick a dungeon to plan
	T.instance = nil
	GetInstanceInfo = function() return nil end
	NS.db.coachMap = nil
	lines, summary = C.Lines()
	ok(summary:find("Pick a dungeon") and #lines > 5, "outside: pick a dungeon")
	local picked
	for _, l in ipairs(lines) do if strip(l[1]) == "The Deadmines" then picked = l end end
	picked[3]()
	map, name, inside = C.Target()
	ok(map == 36 and not inside, "picked one to plan")
	lines, summary = C.Lines()
	ok(strip(summary):find("^Planning: The Deadmines"), "plans it outside")

	NS.Window.Open("run")
	ok(GroupPalFrame:IsShown() and GroupPalFrame.rows[1] and strip(GroupPalFrame.rows[1].left:GetText()):find("Planning") == nil, "Run tab paints in the window")
	GroupPalFrame.scripts.OnMouseWheel(GroupPalFrame, -1)
	ok((GroupPalFrame.offset or 0) >= 0, "mouse wheel scrolls without errors")
	GroupPalFrame:Hide()
	-- works alone again
	DropPalAPI, MapPalAPI = nil, nil
	lines = C.Lines()
	ok(#lines > 0, "no other Pal: still draws")
	GetInstanceInfo, C_QuestLog = oldGII, oldQL
	T.grouped = false
end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
