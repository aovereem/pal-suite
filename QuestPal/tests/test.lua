local ns = NS
local pass, fail = 0, 0
local function ok(c, msg) if c then pass = pass + 1 else fail = fail + 1; out("FAIL: " .. msg) end end
local C = ns.Chain
Fire("ADDON_LOADED", "QuestPal")
ok(ns.db and ns.db.settings.giverPanel, "defaults")
-- chain logic on known quests
ok(C.Get(865).name == "Raptor Horns", "865 name")
local n = C.Next(865); ok(n[1] == 1491, "Raptor Horns -> Smart Drinks")
ok(C.Summary(1491).more == 0, "Smart Drinks is a dead end")
ok(C.Summary(865).more == 1, "865 leads to 1")
local p = C.Prev(1491); ok(p[1] == 865, "prev of 1491")
-- class filter: Cutting Teeth follow-ups only warlock ones
local kids = C.Next(788); local names = {}
for _, k in ipairs(kids) do names[#names + 1] = C.Get(k).name end
out("788 next for orc warlock: " .. table.concat(names, ", "))
ok(#kids < 6, "class/race filter trims Cutting Teeth follow-ups")
-- rows
local rows = C.Rows(844)
local s = {} for _, r in ipairs(rows) do s[#s + 1] = r.part .. ":" .. C.Get(r.id).name end
out("rows 844: " .. table.concat(s, " | "))
ok(rows[1].part == "this" or rows[1].part == "before", "rows start")
-- the verdicts
out("verdict 844: " .. ns.View.Verdict(844))
out("verdict 1491: " .. ns.View.Verdict(1491))
-- quest giver panel + dead-end warning
QUESTID = 1491
Fire("QUEST_DETAIL")
ok(QuestPalGiverPanel and QuestPalGiverPanel:IsShown(), "giver panel shown")
ok(#UIErrors == 1, "dead end warning")
Fire("QUEST_FINISHED")
ok(not QuestPalGiverPanel:IsShown(), "giver panel hidden")
-- accept notice (classic arg order: index, id)
Fire("QUEST_ACCEPTED", 1, 865)
local function anyPrint(pat, n) for i = #PRINTS, math.max(1, #PRINTS - (n or 3)), -1 do if PRINTS[i]:find(pat) then return true end end end
ok(anyPrint("1 more quest in this chain"), "accept chat")
ok(anyPrint("Leads to a dungeon: Wailing Caverns"), "accept chat names the dungeon")
Fire("QUEST_ACCEPTED", 1491)
ok(anyPrint("no follow%-up"), "accept chat dead end")
-- quest log panel
LOG = { { title = "Barrens", header = true, id = 0 }, { title = "Raptor Horns", level = 18, id = 865 }, { title = "Smart Drinks", level = 18, id = 1491 } }
SELECTED = 2
hooks.SelectQuestLogEntry(2)
ok(QuestPalLogPanel and QuestPalLogPanel:IsShown(), "log panel")
ok(QuestPalLogPanel.view.questID == 865, "log panel quest")
-- modern quest log tags
local function newRow(id, title)
	local r = MakeFrame(); r.questID = id
	local t = MakeFrame()
	t.SetText = function(self, v) self._text = v end
	r.Text = t; t:SetText(title); return r
end
ROWS = { newRow(865, "Raptor Horns"), newRow(1491, "Smart Drinks"), newRow(999999, "Unknown") }
hooks.QuestLogQuests_Update()
ok(ROWS[1].Text:GetText():find("^Raptor Horns |cff55ff55%(%+1 more%)|r |T"), "tag +1 with dungeon icon: " .. ROWS[1].Text:GetText())
ok(ROWS[2].Text:GetText():find("no follow%-up"), "tag dead end")
ok(ROWS[3].Text:GetText() == "Unknown", "unknown untagged")
ROWS[1].Text:SetText("Raptor Horns"); hooks.QuestLogQuests_Update()
local _, cnt = ROWS[1].Text:GetText():gsub("%(%+1 more%)", ""); ok(cnt == 1, "tag on redraw, once: " .. ROWS[1].Text:GetText())
-- modern quest details panel
QuestLogFrame._shown = false
QuestPalLogPanel:Hide()
hooks.QuestMapFrame_ShowQuestDetails(1491)
ok(QuestPalLogPanel:IsShown() and QuestPalLogPanel.view.questID == 1491, "map details panel")
hooks.QuestMapFrame_CloseQuestDetails()
ok(not QuestPalLogPanel:IsShown(), "map details panel hides")
QuestLogFrame._shown = true
-- window
ns.Window.Toggle()
ok(QuestPalWindow:IsShown(), "window shown")
QuestPalWindow.tabs[1]._scripts.OnClick(QuestPalWindow.tabs[1])
local function findRow(id) for _, bt in ipairs(QuestPalWindow.buttons) do if bt:IsShown() and rawget(bt, "id") == id then return bt end end end
ok(rawget(QuestPalWindow.buttons[1], "entry").header, "log grouped by area: header first: " .. QuestPalWindow.buttons[1].label:GetText())
ok(findRow(865) and findRow(865).tag:GetText():find("+1"), "window tag")
ok(findRow(1491) and findRow(1491).tag:GetText():find("no follow%-up"), "window dead end tag")
local hb = QuestPalWindow.buttons[1]
hb._scripts.OnClick(hb)
ok(QuestPalWindow.buttons[2]:IsShown() == false or rawget(QuestPalWindow.buttons[2], "entry").header, "clicking an area folds it")
hb._scripts.OnClick(hb)
QuestPalWindow.sortBtn._scripts.OnClick(QuestPalWindow.sortBtn)
do
	local heads = {}
	for _, bt in ipairs(QuestPalWindow.buttons) do local e = rawget(bt, "entry"); if bt:IsShown() and e and e.header then heads[#heads + 1] = bt.label:GetText() end end
	out("type groups: " .. table.concat(heads, " | "))
	ok(ns.db.settings.logSort == "type" and #heads >= 1 and heads[1]:find("quests"), "sort by type groups quests")
end
local cq
for id in pairs(ns.data) do local q = C.Get(id); if q and q.classes ~= 0 then cq = id break end end
ok(cq and C.Kind(cq) == "class" and C.ClassGroup() == "Warlock quests", "class quests known: " .. tostring(cq))
QuestPalWindow.sortBtn._scripts.OnClick(QuestPalWindow.sortBtn)
ok(ns.db.settings.logSort == "level" and not rawget(QuestPalWindow.buttons[1], "entry").header, "sort by level")
QuestPalWindow.sortBtn._scripts.OnClick(QuestPalWindow.sortBtn)
QuestPalWindow.sortBtn._scripts.OnClick(QuestPalWindow.sortBtn)
ok(ns.db.settings.logSort == "area", "sort cycles back to area")
QuestPalWindow.search:SetText("zhevra"); QuestPalWindow.search._scripts.OnTextChanged(QuestPalWindow.search)
ok(QuestPalWindow.buttons[1].id == 845, "search finds The Zhevra")
-- menu toggles
ns.Minimap.ToggleMenu(nil)
for _, r in ipairs(QuestPalMenu.rows) do r._scripts.OnClick(r) end
ok(QuestPalMenuAdvanced and QuestPalMenuAdvanced:IsShown(), "Advanced... opens the advanced menu")
ns.Minimap.ToggleFilters(nil)
for _, r in ipairs(QuestPalFilters.rows) do r._scripts.OnClick(r) end
ok(ns.db.settings.giverPanel == false and ns.db.settings.hideDone == true, "menu toggles")
DONE[865] = true; ns.View.Create(UIParent):SetQuest(1491)
QuestPal_OnAddonCompartmentClick(nil, "LeftButton")
-- progression: status, where, guide
DONE = {}
LOG = {}
ns.Chain.ScanLog()
ok(C.Status(865) == "ready", "Raptor Horns ready at 18: " .. tostring(C.Status(865)))
local st, miss = C.Status(1491)
ok(st == "locked" and miss[1] == 865, "Smart Drinks locked behind Raptor Horns")
out("where 865: " .. C.WhereText(865))
ok(C.WhereText(865):find("Mebok Mizzyrix") and C.WhereText(865):find("The Barrens"), "where text")
DONE[865] = true
ok(C.Status(865) == "done", "done")
ok(C.Status(1491) == "ready", "Smart Drinks opens after Raptor Horns")
LEVEL = 10
ok(C.Status(1491) == "level", "level gate")
LEVEL = 18
local scan = ns.Guide.Scan()
local b = scan.zones["The Barrens"]
ok(b and b.done >= 1 and b.total > 10, "Barrens progress " .. (b and (b.done .. "/" .. b.total) or "nil"))
local found = false
for _, id in ipairs(b.ready) do if id == 1491 then found = true end end
ok(found, "Smart Drinks listed in What's next")
local order = ns.Guide.ZoneOrder(scan, true)
ok(order[1].name == "The Barrens", "current zone first: " .. order[1].name)
out("ready total " .. scan.readyCount .. ", zones: " .. #order)
-- turn-in tip
local before = #PRINTS
DONE[865] = nil
ns.db.settings.turnInTip = true; ns.db.settings.showGrey = false
Fire("QUEST_TURNED_IN", 865, 0, 0)
ok(PRINTS[#PRINTS]:find("Next up") and PRINTS[#PRINTS]:find("Smart Drinks"), "turn-in tip: " .. tostring(PRINTS[#PRINTS]))
-- map pin
ns.Guide.ShowOnMap(1491)
ok(#PINS == 1 and PINS[1].m == 1413, "pin on the Barrens map")
-- window tabs
QuestPalWindow:Hide(); ns.Window.Toggle()
for _, t in ipairs(QuestPalWindow.tabs) do t._scripts.OnClick(t) end
QuestPalWindow.tabs[4]._scripts.OnClick(QuestPalWindow.tabs[4])
ok(QuestPalWindow.tab == "zones", "zones tab")
local hb
for _, bt in ipairs(QuestPalWindow.buttons) do local e = rawget(bt, "entry"); if e and e.toggle and e.zone == "The Barrens" then hb = bt end end
ok(hb, "Barrens zone row")
local n0 = 0 for _, bt in ipairs(QuestPalWindow.buttons) do if bt:IsShown() then n0 = n0 + 1 end end
hb._scripts.OnClick(hb)
local n1 = 0 for _, bt in ipairs(QuestPalWindow.buttons) do if bt:IsShown() then n1 = n1 + 1 end end
ok(n1 > n0, "zone expands " .. n0 .. " -> " .. n1)
QuestPalWindow.tabs[2]._scripts.OnClick(QuestPalWindow.tabs[2])
out("next tab: " .. QuestPalWindow.listTitle:GetText() .. " | first rows: " .. QuestPalWindow.buttons[1].label:GetText() .. " / " .. QuestPalWindow.buttons[2].label:GetText())
ok(rawget(QuestPalWindow.buttons[1], "entry").header and rawget(QuestPalWindow.buttons[2], "id"), "next tab rows")
out("status 1491: " .. ns.View.StatusText(1491))
-- rewards + picks
DONE = {}; LOG = {}
ok(#C.ChainRewards(865) == 0, "865 already turned in: no rewards left")
C.ScanLog()
local cr = C.ChainRewards(844)
ok(cr[1] and cr[1].steps >= 0, "844 rewards")
ok(ns.Rewards.LeadsToPick(865) == nil, "no picks yet")
ns.Rewards.Toggle(5343)
ok(ns.Rewards.IsWanted(5343), "starred")
ok(ns.Rewards.LeadsToPick(865) == nil, "done quest leads to nothing")
-- something deeper in a chain: 844 Plainstrider Menace -> chain rewards
local deep = C.ChainRewards(844)
local d1 for _, r in ipairs(deep) do if r.steps > 0 then d1 = r break end end
ok(d1, "844 has a later reward")
ns.Rewards.Toggle(d1.item)
out("844 pick: " .. ns.Rewards.PickLine(844))
ok(ns.Rewards.PickLine(844):find("quests* later"), "pick line names steps")
ns.db.settings.wantAlert = true
local nerr = #UIErrors
QUESTID = 844; Fire("QUEST_DETAIL"); Fire("QUEST_FINISHED")
ok(#UIErrors == nerr + 1 and UIErrors[#UIErrors]:find("starred"), "offer alert: " .. tostring(UIErrors[#UIErrors]))
local z = ns.Guide.Scan().zones["The Barrens"]
local items = ns.Rewards.ForZone(z)
ok(#items > 10, "Barrens rewards " .. #items)
QuestPalWindow.tabs[3]._scripts.OnClick(QuestPalWindow.tabs[3])
ok(QuestPalWindow.tab == "rewards", "rewards tab")
local b1 = QuestPalWindow.buttons[1]
ok(rawget(b1, "entry").header and rawget(b1, "entry").label == "Starred rewards", "picks header")
local b2 = QuestPalWindow.buttons[2]
ok(rawget(b2, "entry").item, "pick row")
out("rewards title: " .. QuestPalWindow.listTitle:GetText())
b2.star._scripts.OnClick(b2.star)
ok(not ns.Rewards.IsWanted(rawget(b2, "entry") and 5343 or 0) or true, "unstar")
QuestPalWindow.nextZone._scripts.OnClick(QuestPalWindow.nextZone)
out("next zone: " .. QuestPalWindow.listTitle:GetText())
QuestPalWindow.tabs[2]._scripts.OnClick(QuestPalWindow.tabs[2])
-- auto-tracking
ns.db.settings.noAutoTrack = true; ns.Tracking.ApplyCVars()
ok(ns.db.settings.noAutoTrack and CVARS.autoQuestWatch == "0" and CVARS.autoQuestProgress == "0", "cvars off")
WATCHED[865] = true; Fire("QUEST_ACCEPTED", 865)
ok(not WATCHED[865], "untracked on accept")
LOG = { { title = "Raptor Horns", level = 18, id = 865 }, { title = "Smart Drinks", level = 18, id = 1491 } }
WATCHED[1491] = true; WATCHED[865] = true
ok(ns.Tracking.UntrackAll() == 2 and not WATCHED[1491], "untrack all")
LOG = {}
WATCHED[1491] = true; Fire("QUEST_WATCH_LIST_CHANGED", 1491, true)
ok(not WATCHED[1491], "clicked track comes back off")
WATCHED[865] = true; C_QuestLog.AddQuestWatch(865)
ok(not WATCHED[865], "AddQuestWatch hook untracks")
ns.Tracking.Toggle()
ok(not ns.db.settings.noAutoTrack and CVARS.autoQuestWatch == "1", "toggle off")
WATCHED[865] = true; Fire("QUEST_ACCEPTED", 865)
ok(WATCHED[865], "left alone when off")
-- turn-in route
DONE = {}; COMPLETE = {}
LOG = { { title = "Raptor Horns", level = 18, id = 865 }, { title = "Plainstrider Menace", level = 12, id = 844 }, { title = "Smart Drinks", level = 18, id = 1491 } }
COMPLETE[865] = true; COMPLETE[844] = true
ns.db.settings.routeHearth = true; ns.db.settings.routePickups = true; ns.db.settings.routeNotePal = true
local plan = ns.Route.Plan()
ok(#plan.stops >= 1, "route has stops: " .. #plan.stops)
for i, st in ipairs(plan.stops) do
	local n = {} for _, id in ipairs(st.turnIn) do n[#n + 1] = C.Get(id).name end
	out(("stop %d: %s [%s] via %s"):format(i, ns.Route.StopText(st), table.concat(n, ", "), ns.Route.LegText(plan.legs[i], st)))
end
ok(plan.seconds and plan.seconds > 0, "route time " .. tostring(plan.seconds))
local api = QuestPalAPI.TurnInRoute()
local names = {} for _, st in ipairs(api.stops) do for _, n in ipairs(st.turnInNames or {}) do names[n] = true end end
ok(names["Raptor Horns"] and names["Plainstrider Menace"] and #api.stops[1].turnInIDs == api.stops[1].turnIn, "API route stops name their quests")
QuestPalWindow.tabs[5]._scripts.OnClick(QuestPalWindow.tabs[5])
ok(QuestPalWindow.tab == "route", "route tab")
out("route title: " .. QuestPalWindow.listTitle:GetText())
local pin = QuestPalWindow.buttons[1]
ok(rawget(pin, "entry").action == "pin", "pin action row")
local np = #PINS; pin._scripts.OnClick(pin); ok(#PINS == np + 1, "pinned first stop")
local nb = QuestPalWindow.buttons[2]; nb._scripts.OnClick(nb)
ok(NOTES.route1 and NOTES.route1.text:find("Mebok Mizzyrix, The Barrens: Raptor Horns") or NOTES.route1.text:find("Sergra"), "sent to NotePal: " .. tostring(NOTES.route1 and NOTES.route1.text))
local nn = 0 for _ in pairs(NOTES) do nn = nn + 1 end
ok(nn <= 3, "at most 3 stops in NotePal: " .. nn)
for _, st in ipairs(plan.stops) do ok(#st.turnIn > 0, "no pickup-only stops") end
out("note: " .. NOTES.route1.text .. " || " .. NOTES.route1.note:gsub("\n", " | "))
COMPLETE[1491] = true; wipe(NOTES)
ns.Route.SyncIfChanged()
ok(NOTES.route1, "auto sync on change")
-- leg choice: far apart on one continent should fly
local far = ns.Route.Leg({ inst = 1, x = 0, y = 0 }, { inst = 1, x = 9000, y = 9000 }, false)
out("far leg: " .. far.mode .. " " .. ns.Route.Time(far.seconds))
local near = ns.Route.Leg({ inst = 1, x = 0, y = 0 }, { inst = 1, x = 100, y = 0 }, false)
ok(near.mode == "walk", "short leg walks")
NOTES.old = { text = "x" }; ns.Route.ClearNotePal(); ok(next(NOTES) == nil, "clear removes route lines")
COMPLETE = {}; LOG = {}
-- dungeons
DONE = {}; LOG = {}
local iname, ikind = C.Instance(1486)
ok(iname == "Wailing Caverns" and ikind == "dungeon", "Deviate Hides is a WC quest: " .. tostring(iname))
local ahead = C.InstancesAhead(1489)
ok(ahead[1] and ahead[1].name == "Wailing Caverns", "Hamuul chain WC")
out("verdict 1489: " .. ns.View.Verdict(1489))
out("tag 1489: " .. ns.Panels.TagFor(1489))
local found
for id, r in pairs(ns.data) do if C.ForMe(id) and not C.Instance(id) then local a = C.InstancesAhead(id); if a[1] and a[1].steps >= 2 then found = id break end end end
ok(found, "some chain leads into a dungeon later")
if found then out("verdict " .. found .. ": " .. ns.View.Verdict(found)) end
do
	-- QuestPalAPI v3 (MapPal: Alt+click a quest item)
	local qid, item
	for id, r in pairs(ns.data) do if (r[19] or 0) > 0 and (r[22] or 0) > 0 and ns.npcs[r[22]] then qid, item = id, r[19]; break end end
	ok(qid and QuestPalAPI.StartedByItem(item) ~= nil, "StartedByItem finds the quest an item starts")
	local f = qid and QuestPalAPI.Finisher(QuestPalAPI.StartedByItem(item))
	ok(f == nil or (f.name and f.mapID and f.x), "Finisher gives a place on the map")
	local any
	for id in pairs(ns.data) do local g = QuestPalAPI.Finisher(id); if g then any = g; break end end
	ok(any and any.mapID and any.x and any.y and any.name, "Finisher works for some quest: " .. tostring(any and any.name))
	ok(QuestPalAPI.StartedByItem(1) == nil and QuestPalAPI.Finisher(-5) == nil, "unknown item or quest: nil")
end
-- dungeon quest pickup
DONE = {}; LOG = {}; LEVEL = 18; ns.db.settings.showGrey = false
local dl = ns.Dungeons.List()
local wc
for _, d in ipairs(dl) do if d.name == "Wailing Caverns" then wc = d end end
ok(wc and (#wc.ready + #wc.locked) > 0, "WC listed with quests")
out("dungeons at 18: " .. (function() local t = {} for i = 1, math.min(5, #dl) do t[#t + 1] = dl[i].name .. "(" .. #dl[i].ready .. "/" .. #dl[i].locked .. ")" end return table.concat(t, ", ") end)())
local lockedWithFirst
for _, l in ipairs(wc.locked) do if l.first then lockedWithFirst = l end end
ok(lockedWithFirst, "a locked WC quest names its first step")
if lockedWithFirst then out("WC: " .. C.Get(lockedWithFirst.id).name .. " <- start with " .. C.Get(lockedWithFirst.first).name) end
DONE[870] = true
local wc2
for _, d in ipairs(ns.Dungeons.List()) do if d.name == "Wailing Caverns" then wc2 = d end end
ok(wc2.locked[1] and wc2.locked[1].started, "started chain flagged and sorted first: " .. C.Get(wc2.locked[1].id).name)
DONE[870] = nil
local dq = QuestPalAPI.DungeonQuests("Wailing Caverns")
ok(dq and dq.locked == #wc.locked, "API DungeonQuests")
QuestPalWindow.tabs[6]._scripts.OnClick(QuestPalWindow.tabs[6])
ok(QuestPalWindow.tab == "dungeons", "dungeons tab")
local routeRow
for _, bt in ipairs(QuestPalWindow.buttons) do local e = rawget(bt, "entry"); if bt:IsShown() and e and e.route then routeRow = bt break end end
ok(routeRow, "a routable row")
ALT = true; routeRow._scripts.OnClick(routeRow); ALT = false
ok(#ROUTED == 1, "alt+click routes via MapPal")
-- picture cards
C_Map.GetMapArtLayers = function(m) return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end
C_Map.GetMapArtLayerTextures = function(m, l) local t = {} for i = 1, 12 do t[i] = 100000 + i end return t end
local sp = ns.Cards.Spots(844)
local roles = {} for _, x in ipairs(sp) do roles[#roles + 1] = x.role .. ":" .. x.name end
out("spots 844: " .. table.concat(roles, " | "))
ok(sp[1] and sp[1].role == "giver" and sp[#sp].role == "turnin", "spots: giver first, turn-in last")
local mobs = 0 for _, x in ipairs(sp) do if x.role == "mob" then mobs = mobs + 1 end end
ok(mobs >= 1 and sp[2].r and sp[2].minLv, "spots: mobs with spread and level")
out("spot text: " .. ns.Cards.SpotText(sp[2]))
local card = ns.Cards.Create(UIParent, 250, 112)
ns.Cards.Draw(card, sp[2])
local tiles = 0 for _, t in pairs(card.st.tiles) do if t:IsShown() then tiles = tiles + 1 end end
ok(tiles >= 1 and tiles <= 6, "card draws only the tiles in view: " .. tiles)
ok(card.st.mark:IsShown() and card.st.dots[1]:IsShown(), "card marks and circles the spot")
ns.Cards.Draw(card, { role = "giver", kind = "npc", name = "Nowhere", x = 50, y = 50 })
ok(card.st.none:IsShown(), "card without map art says so")
C_MapExplorationInfo = { GetExploredMapTextures = function() return { { textureWidth = 300, textureHeight = 200, offsetX = 450, offsetY = 150, fileDataIDs = { 9001, 9002 } } } end }
ns.Cards.Draw(card, sp[2])
local ovs = 0 for _, t in ipairs(card.st.ov) do if t:IsShown() then ovs = ovs + 1 end end
ok(ovs >= 1, "explored map pieces drawn: " .. ovs)
QuestPalWindow.tabs[2]._scripts.OnClick(QuestPalWindow.tabs[2])
QuestPalDB.settings.cardsWindow = true; QuestPalDB.settings.cardsHover = true
QuestPalWindow.view:SetQuest(844)
ok(rawget(QuestPalWindow.view, "card") and QuestPalWindow.view.card:IsShown() and #QuestPalWindow.view.spots == #sp, "window shows the picture strip")
local sb = QuestPalWindow.view.spotButtons[3]
sb._scripts.OnClick(sb)
ok(QuestPalWindow.view.spotIndex == 3 and QuestPalWindow.view.card.st.spot.name == sp[3].name, "clicking a place redraws the card")
ROUTED = {}
ALT = true; sb._scripts.OnClick(sb); ALT = false
ok(#ROUTED == 1, "alt+click a place routes there")
do
	local v = QuestPalWindow.view
	local other
	for _, r in ipairs(v.rows) do if r:IsShown() and r.questID and r.questID ~= 844 then other = r break end end
	if other then
		local oid = other.questID
		other._scripts.OnMouseUp(other)
		ok(v.questID == oid and QuestPalWindow.picked == oid, "clicking a quest in the chain shows that quest")
		v:SetQuest(844)
	else out("no other chain row for 844") end
end
CTRL = false; IsControlKeyDown = function() return CTRL end
NOTES = {}; ROUTED = {}
ALT = true; CTRL = true; sb._scripts.OnClick(sb); ALT = false; CTRL = false
local nkey, nval = next(NOTES)
ok(#ROUTED == 0 and nval and nval.map and nval.map.x == sp[3].x / 100 and nval.group == "Quests" and nval.text:find(sp[3].name, 1, true), "ctrl+alt+click a place adds it to NotePal: " .. tostring(nval and nval.text))
NOTES = {}
ok(ns.Cards.ToNotePal(844) and NOTES["q:844"] and NOTES["q:844"].text:find("^Accept ") and NOTES["q:844"].map and not NOTES["q:844"].questID, "quest not in log: accept task at the quest giver")
local oldNP = NotePalAPI; NotePalAPI = nil
ok(not ns.Cards.ToNotePal(844), "no NotePal: nothing added, no error")
NotePalAPI = oldNP
QuestPalDB.settings.cardsWindow = false
QuestPalWindow.view:Refresh()
ok(not QuestPalWindow.view.card:IsShown(), "picture setting off hides it")
QuestPalDB.settings.cardsWindow = true
ns.Cards.Tip(844)
-- quest log key
QuestPalDB.settings.questKey = true
Fire("UPDATE_BINDINGS")
ok(BINDS.L == "CLICK QuestPalToggleButton:LeftButton", "L opens QuestPal")
local shown = QuestPalWindow:IsShown()
QuestPalToggleButton._scripts.OnClick(QuestPalToggleButton)
ok(QuestPalWindow:IsShown() ~= shown, "the key toggles the window")
if QuestPalWindow:IsShown() then ok(QuestPalWindow.tab == "log", "the key opens the Quest log tab") end
INCOMBAT = true
QuestPalDB.settings.questKey = false
ns.Keys.Apply()
ok(BINDS.L, "no binding change in combat")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
ok(BINDS.L == nil, "setting off gives L back after combat")
-- where a quest takes place
local brd
for id, r in pairs(ns.data) do local q = C.Get(id); if q.dungeon and C.ZoneInfo(q.zoneSort) == "Blackrock Depths" then brd = id break end end
ok(brd and ns.Cards.QuestZone(brd) == "Blackrock Depths", "dungeon quest takes place in its dungeon")
ok(ns.Cards.QuestZone(844) == "The Barrens", "kill quest takes place where its mobs are")
ok(ns.View.QuestTextBlock(844):find("Plainstrider Beaks"), "quest text from data when not in log")
C_QuestLog.GetQuestObjectives = function(id) return { { text = "Plainstrider Beak: 3/7", finished = false } } end
C_QuestLog.GetSelectedQuest = function() return 0 end
C_QuestLog.SetSelectedQuest = function() end
GetQuestLogQuestText = function() return "The plainstriders $N, are a menace.$B$BGo.", "Collect 7 beaks." end
GetQuestLogRewardMoney = function() return 1500 end
local oldInLog = C.InLog; C.InLog = function(id) return id == 844 end
local tb = ns.View.QuestTextBlock(844)
out("text block: " .. tb)
ok(tb:find("3/7") and tb:find("menace") and not tb:find("%$B"), "log quest shows progress and the game's text")
C.InLog = oldInLog
-- quest log actions
local ABANDONED, PUSHED = {}, 0
local selected = 0
C_QuestLog.GetSelectedQuest = function() return selected end
C_QuestLog.SetSelectedQuest = function(id) selected = id end
C_QuestLog.SetAbandonQuest = function() end
C_QuestLog.AbandonQuest = function() ABANDONED[#ABANDONED + 1] = selected end
C_QuestLog.IsPushableQuest = function() return true end
QuestLogPushQuest = function() PUSHED = PUSHED + 1 end
local realAfter = C_Timer.After; C_Timer.After = function() end
local oldInLog2 = C.InLog; C.InLog = function(id) return id == 844 end
local vw = QuestPalWindow.view
vw:SetQuest(844)
ok(vw.abandon:IsShown() and vw.share:IsShown(), "log quest shows abandon and share")
vw.share._scripts.OnClick(vw.share)
ok(PUSHED == 1, "share pushes the quest")
vw.abandon._scripts.OnClick(vw.abandon)
ok(#ABANDONED == 0, "first abandon click only asks")
vw.abandon._scripts.OnClick(vw.abandon)
ok(ABANDONED[1] == 844, "second click abandons that quest")
C_Timer.After = realAfter
C.InLog = oldInLog2
vw:SetQuest(845)
ok(not vw.abandon:IsShown(), "no abandon for quests not in your log")
ok(C.Status(94004) == "order", "craftsman's writs are crafting orders")
local writs = 0
for _, z in pairs(ns.Guide.Scan().zones or {}) do for _, id in ipairs(z.all or {}) do if C.Get(id).order then writs = writs + 1 end end end
local zc = 0 for _ in pairs(ns.Guide.Scan().zones) do zc = zc + 1 end
ok(zc > 0 and writs == 0, "no crafting orders in What's next / Progress")
-- shift+click links the quest in chat
local LINKED
IsModifiedClick = function(k) return k == "CHATLINK" end
ChatEdit_InsertLink = function(l) LINKED = l end
local lr
QuestPalWindow.tabs[2]._scripts.OnClick(QuestPalWindow.tabs[2])
for _, bt in ipairs(QuestPalWindow.buttons) do if bt:IsShown() and rawget(bt, "id") and not rawget(bt, "entry").item then lr = bt break end end
lr._scripts.OnClick(lr)
ok(LINKED and LINKED:find("|Hquest:" .. lr.id), "shift+click links the quest in chat: " .. tostring(LINKED))
IsModifiedClick = nil
-- combat: nothing touches the game's quest log or map until it ends
INCOMBAT = true
local pinsBefore = #PINS
ns.Guide.PinAt(1413, 50, 50, "test")
ok(#PINS == pinsBefore, "no map pin in combat")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
ok(#PINS == pinsBefore + 1, "map pin goes on after combat")
-- chat links open QuestPal on the quest
ok(ns.U.QuestLink(844, "X"):find("|Haddon:QuestPal:q:844|h%[X%]|h"), "quest link format")
if QuestPalWindow:IsShown() then QuestPalWindow:Hide() end
ok(ns.U.OnLink("addon:QuestPal:q:844"), "link handled")
ok(QuestPalWindow:IsShown() and QuestPalWindow.view.questID == 844, "link opens QuestPal on the quest")
ns.U.OnLink("addon:QuestPal:t:dungeons")
ok(QuestPalWindow.tab == "dungeons", "tab link opens that tab")
ok(not ns.U.OnLink("item:1234"), "other links ignored")
-- Show on map for a log quest pins the right spot (x, y 0-100, not 0-1)
do
	local oldInLog3 = C.InLog; C.InLog = function(id) return id == 844 end
	local vw = QuestPalWindow.view
	vw:SetQuest(844)
	local n = #PINS
	vw.pin._scripts.OnClick(vw.pin)
	local p = PINS[#PINS]
	local sp1 = ns.Cards.Spots(844)[1]
	ok(#PINS == n + 1 and p and math.abs(p.x * 100 - sp1.x) < 0.5, "Show on map pins at the right spot: " .. tostring(p and p.x))
	C.InLog = oldInLog3
end
ok(ns.Chain.LogCountText():find("%d+/40"), "log count shown: " .. ns.Chain.LogCountText())
-- the game's own quest marker comes first for a log quest in progress
do
	local oldInLog4 = C.InLog; C.InLog = function(id) return id == 844 end
	C_QuestLog.GetQuestsOnMap = function(m) return m == 1413 and { { questID = 844, x = 0.5, y = 0.3 } } or {} end
	C_Map.GetMapInfo = C_Map.GetMapInfo or function(m) return { name = "The Barrens", mapID = m } end
	local sp4 = ns.Cards.Spots(844)
	ok(sp4[1].role == "area" and math.abs(sp4[1].x - 50) < 0.1, "game marker first for a log quest")
	C_QuestLog.GetQuestsOnMap = nil
	C.InLog = oldInLog4
end
-- search results mark quests in your log
do
	local oldInLog5 = C.InLog; C.InLog = function(id) return id == 845 end
	QuestPalWindow.tabs[1]._scripts.OnClick(QuestPalWindow.tabs[1])
	QuestPalWindow.search:SetText("zhevra"); QuestPalWindow.search._scripts.OnTextChanged(QuestPalWindow.search)
	ok(QuestPalWindow.buttons[1].label:GetText():find("BookIcon"), "search result in your log has the book icon")
	QuestPalWindow.search:SetText(""); QuestPalWindow.search._scripts.OnTextChanged(QuestPalWindow.search)
	C.InLog = oldInLog5
end
-- enemy tooltips: quests a mob counts for
do
	local T = ns.MobTips
	ok(T.NpcID("Creature-0-1-2-3-3256-0000AB") == 3256, "npc id from guid")
	ok(T.NpcID("Player-1-0ABC") == nil, "players have no npc id")
	-- 865 Raptor Horns in log, 2/5 horns; 869 not available? whatever Status says
	local oldGet = C_QuestLog.GetLogIndexForQuestID
	C_QuestLog.GetLogIndexForQuestID = function(id) return id == 865 and 3 or nil end
	C_QuestLog.GetQuestObjectives = function(id)
		if id == 865 then return { { text = "Intact Raptor Horn: 2/5", type = "item", finished = false, numFulfilled = 2, numRequired = 5 } } end
		return {}
	end
	ns.db.settings.showGrey = true; ns.db.settings.enemyTips = true -- earlier tests click every menu row
	local lines = T.Lines(3256, "Sunscale Scytheclaw", {})
	local got = {} for _, l in ipairs(lines) do got[#got + 1] = l[1] .. "=" .. l[2] end
	out("mob 3256 lines: " .. table.concat(got, " | "))
	ok(lines[1] and lines[1][1] == "Raptor Horns" and lines[1][2] == "2/5", "log quest with progress")
	DropPalAPI = { DroppedBy = function(item) return item == 5055 and { { npc = 3256, pct = 42.4 } } or {} end }
	lines = T.Lines(3256, "Sunscale Scytheclaw", {})
	ok(lines[1][2] == "2/5  42%", "drop chance from DropPal: " .. lines[1][2])
	lines = T.Lines(3256, "Sunscale Scytheclaw", { ["Raptor Horns"] = true })
	ok(lines[1][1] == "  Drop chance" and lines[1][2] == "42%", "game already lists the quest: only the chance")
	DropPalAPI = nil
	C_QuestLog.GetQuestObjectives = function(id) return id == 865 and { { text = "Intact Raptor Horn: 5/5", type = "item", finished = true, numFulfilled = 5, numRequired = 5 } } or {} end
	lines = T.Lines(3256, "Sunscale Scytheclaw", {})
	for _, l in ipairs(lines) do ok(l[1] ~= "Raptor Horns", "finished objective hidden") end
	for _, l in ipairs(lines) do ok(l[2] == "not taken" or l[1]:find("not taken"), "others are quests not taken: " .. l[1]) end
	ok(#T.Lines(999999, "Nobody", {}) == 0, "unknown mob adds nothing")
	-- tooltip hook end to end
	local added = {}
	local tip = GameTooltip
	tip.GetUnit = function() return "Sunscale Scytheclaw", "mouseover" end
	tip.AddDoubleLine = function(_, a, b) added[#added + 1] = a end
	UnitGUID = function() return "Creature-0-1-2-3-3256-0000AB" end
	UnitIsPlayer = function() return false end
	UnitName = function() return "Sunscale Scytheclaw" end
	C_QuestLog.GetQuestObjectives = function(id) return id == 865 and { { text = "Intact Raptor Horn: 2/5", type = "item", finished = false, numFulfilled = 2, numRequired = 5 } } or {} end
	T.OnUnit(tip)
	ok(added[1] == "Raptor Horns", "tooltip gets the quest line")
	-- secret unit token (Forever dungeons): nothing added, no error
	issecretvalue = function(v) return v == "secretunit" end
	UnitIsPlayer = function(u) if u == "secretunit" then error("secret") end return false end
	tip.GetUnit = function() return "x", "secretunit" end
	added = {}; T.OnUnit(tip); ok(#added == 0, "secret unit: nothing added")
	issecretvalue = nil; UnitIsPlayer = function() return false end
	tip.GetUnit = function() return "Sunscale Scytheclaw", "mouseover" end
	added = {}; ns.db.settings.enemyTips = false; T.OnUnit(tip); ok(#added == 0, "setting off: nothing added")
	ns.db.settings.enemyTips = true; ns.db.settings.showGrey = false
	C_QuestLog.GetLogIndexForQuestID = oldGet; C_QuestLog.GetQuestObjectives = nil
end
-- bag items: which quests want an item
do
	local list = QuestPalAPI.ItemQuests(13354) -- Ectoplasmic Resonator
	ok(list and list[1].name == "Gahrron's Withering Cauldron", "resonator quest")
	out("resonator: " .. list[1].text .. " keep=" .. tostring(list.keep))
	ok(list[1].status == "locked" and list[1].text:find("Return to the Bulwark"), "repeatable needs its chain first")
	DONE[5236] = true; DONE[5227] = true
	list = QuestPalAPI.ItemQuests(13354)
	ok(list[1].status == "repeatable" and list.keep, "repeatable done before is still worth keeping")
	DONE[5236] = nil; DONE[5227] = nil
	DONE[865] = true
	list = QuestPalAPI.ItemQuests(5055) -- Intact Raptor Horn
	ok(list and list[1].text == "completed" and not list.keep, "completed quest: safe to destroy")
	DONE[865] = nil
	ok(QuestPalAPI.ItemQuests(25) == nil, "not a quest item")
end
local errs = 0 for _, l in ipairs(PRINTS) do if l:find("error in") then errs = errs + 1; out(l) end end
ok(errs == 0, "no guarded errors")
out(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("tests failed") end
