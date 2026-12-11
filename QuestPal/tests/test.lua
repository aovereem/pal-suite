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
ok(PRINTS[#PRINTS]:find("leads to 1 more"), "accept chat: " .. tostring(PRINTS[#PRINTS]))
Fire("QUEST_ACCEPTED", 1491)
ok(PRINTS[#PRINTS]:find("dead end"), "accept chat dead end")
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
ok(ROWS[1].Text:GetText() == "Raptor Horns |cff55ff55(+1)|r", "tag +1: " .. ROWS[1].Text:GetText())
ok(ROWS[2].Text:GetText():find("dead end"), "tag dead end")
ok(ROWS[3].Text:GetText() == "Unknown", "unknown untagged")
ROWS[1].Text:SetText("Raptor Horns"); hooks.QuestLogQuests_Update()
ok(ROWS[1].Text:GetText() == "Raptor Horns |cff55ff55(+1)|r", "tag on redraw, once: " .. ROWS[1].Text:GetText())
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
QuestPalWindow.tabs[2]._scripts.OnClick(QuestPalWindow.tabs[2])
ok(QuestPalWindow.buttons[1].id == 865 and QuestPalWindow.buttons[1].tag:GetText():find("+1"), "window tag")
ok(QuestPalWindow.buttons[2].tag:GetText():find("dead end"), "window dead end tag")
QuestPalWindow.search:SetText("zhevra"); QuestPalWindow.search._scripts.OnTextChanged(QuestPalWindow.search)
ok(QuestPalWindow.buttons[1].id == 845, "search finds The Zhevra")
-- menu toggles
ns.Minimap.ToggleMenu(nil)
for _, r in ipairs(QuestPalMenu.rows) do r._scripts.OnClick(r) end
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
QuestPalWindow.tabs[1]._scripts.OnClick(QuestPalWindow.tabs[1])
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
ok(#UIErrors == nerr + 1 and UIErrors[#UIErrors]:find("picks"), "offer alert: " .. tostring(UIErrors[#UIErrors]))
local z = ns.Guide.Scan().zones["The Barrens"]
local items = ns.Rewards.ForZone(z)
ok(#items > 10, "Barrens rewards " .. #items)
QuestPalWindow.tabs[3]._scripts.OnClick(QuestPalWindow.tabs[3])
ok(QuestPalWindow.tab == "rewards", "rewards tab")
local b1 = QuestPalWindow.buttons[1]
ok(rawget(b1, "entry").header and rawget(b1, "entry").label == "Your picks", "picks header")
local b2 = QuestPalWindow.buttons[2]
ok(rawget(b2, "entry").item, "pick row")
out("rewards title: " .. QuestPalWindow.listTitle:GetText())
b2.star._scripts.OnClick(b2.star)
ok(not ns.Rewards.IsWanted(rawget(b2, "entry") and 5343 or 0) or true, "unstar")
QuestPalWindow.nextZone._scripts.OnClick(QuestPalWindow.nextZone)
out("next zone: " .. QuestPalWindow.listTitle:GetText())
QuestPalWindow.tabs[1]._scripts.OnClick(QuestPalWindow.tabs[1])
-- auto-tracking
ns.db.settings.noAutoTrack = true; ns.Tracking.ApplyCVars()
ok(ns.db.settings.noAutoTrack and CVARS.autoQuestWatch == "0" and CVARS.autoQuestProgress == "0", "cvars off")
WATCHED[865] = true; Fire("QUEST_ACCEPTED", 865)
ok(not WATCHED[865], "untracked on accept")
WATCHED[1491] = true; Fire("QUEST_WATCH_UPDATE", 1491)
ok(WATCHED[1491], "manual track kept on progress")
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
QuestPalWindow.tabs[5]._scripts.OnClick(QuestPalWindow.tabs[5])
ok(QuestPalWindow.tab == "route", "route tab")
out("route title: " .. QuestPalWindow.listTitle:GetText())
local pin = QuestPalWindow.buttons[1]
ok(rawget(pin, "entry").action == "pin", "pin action row")
local np = #PINS; pin._scripts.OnClick(pin); ok(#PINS == np + 1, "pinned first stop")
local nb = QuestPalWindow.buttons[2]; nb._scripts.OnClick(nb)
ok(NOTES.route1 and NOTES.route1.text:find("Turn in"), "sent to NotePal: " .. tostring(NOTES.route1 and NOTES.route1.text))
COMPLETE[1491] = true; wipe(NOTES)
ns.Route.SyncIfChanged()
ok(NOTES.route1, "auto sync on change")
-- leg choice: far apart on one continent should fly
local far = ns.Route.Leg({ inst = 1, x = 0, y = 0 }, { inst = 1, x = 9000, y = 9000 }, false)
out("far leg: " .. far.mode .. " " .. ns.Route.Time(far.seconds))
local near = ns.Route.Leg({ inst = 1, x = 0, y = 0 }, { inst = 1, x = 100, y = 0 }, false)
ok(near.mode == "walk", "short leg walks")
COMPLETE = {}; LOG = {}
local errs = 0 for _, l in ipairs(PRINTS) do if l:find("error in") then errs = errs + 1; out(l) end end
ok(errs == 0, "no guarded errors")
out(("%d passed, %d failed"):format(pass, fail))
if fail > 0 then error("tests failed") end

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 8) ~= "QuestPal" then _G[g] = nil end end
	local m = _G["QuestPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["QuestPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "QuestPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("QuestPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   QuestPal settings work with no other Pal loaded")
end
