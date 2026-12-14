local passes, fails = 0, 0
local function ok(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL " .. m) end end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strlower = string.lower
function UnitLevel() return 20 end
function UnitClass() return "Warlock", "WARLOCK" end
function UnitRace() return "Orc", "Orc" end
Fire("ADDON_LOADED", "NotePal")
ok(NotePalFrame ~= nil, "window made")
ok(NotePalMinimapButton ~= nil, "minimap button made")
NotePalMinimapButton._scripts.OnClick(NotePalMinimapButton, "LeftButton")
ok(NotePalFrame:IsShown(), "left-click opens NotePal")
NotePalMinimapButton._scripts.OnClick(NotePalMinimapButton, "RightButton")
ok(NotePalMenu and NotePalMenu:IsShown(), "right-click opens settings")
for _, r in ipairs(NotePalMenu.rows) do r._scripts.OnClick(r) end
ok(NotePalDB.minimapHide == true, "menu hides the button")
ok(NotePalDB.tab == "tips", "menu opened the tips tab")
for _, t in ipairs(NotePalFrame.tabs) do t._scripts.OnClick(t) end
ok(NotePalDB.tab == "tips", "bottom tabs switch")
NotePalMinimapButton._scripts.OnEnter(NotePalMinimapButton)

-- Smart tasks and the on-screen list
local S = NS.Smart
ok(NotePalBoard ~= nil and NotePalBoard:IsShown(), "on-screen list made and shown")
CraftPalDB = { reagents = { i3382 = "1:1vz*1.1w1*2.2kr*1" } } -- 2447, 2449, 3371 in base 36
S.ForgetRecipeCache()
local function add(t) NotePalBoardInput:SetText(t); NotePalBoardInput._scripts.OnEnterPressed(NotePalBoardInput); return NotePalDB.items[#NotePalDB.items] end
local c = add("Craft 2 Weak Troll's Blood Elixir")
ok(c.kind == "craft" and c.id == 3382 and c.need == 2, "craft reads the recipe from CraftPal")
ok(c.parts and #c.parts == 3 and c.parts[2].id == 2449 and c.parts[2].need == 4 and c.parts[2].have == 1, "craft lists reagents x2 with bag counts")
ok(c.parts[1].need == 2 and c.parts[1].have == 3 and c.parts[1].done, "reagent you have enough of is ticked")
ok(NotePalBoardInput:GetText() == "", "add line clears after Enter")
local it = add("Farm 5 Peacebloom on shaman")
ok(it.kind == "item" and it.id == 2447 and it.need == 5 and it.prog[1] == 3, "item count from bags, 'on shaman' ignored for the name")
ok(S.Display(it):find("ff0070de") or S.Display(it):find("|c"), "class name coloured")
local cnt = add("Kill 10 boars")
ok(cnt.kind == "count" and cnt.need == 10, "unknown thing becomes a manual count")
GetNumFactions = function() return 2 end
GetFactionInfo = function(i) if i == 1 then return "Durotar Supply and Logistics", "", 4, 0, 3000, 1200 end return "Orgrimmar", "", 6, 9000, 21000, 9500 end
local r = add("Get friendly with durotar supply")
ok(r.kind == "rep" and r.faction == "Durotar Supply and Logistics" and r.prog[1] == 1200 and r.prog[2] == 3000 and not r.done, "reputation progress")
local r2 = add("Honored with Orgrimmar")
ok(r2.kind == "rep" and r2.done, "reputation already reached ticks itself")
ZONE = "Durotar"; SUB = "Razor Hill"
GetZoneText = function() return ZONE end; GetSubZoneText = function() return SUB end
local w = add("When in city, Train Expert Tailoring")
ok(w.where == "city" and w.kind == nil, "place reminder read")
local w2 = add("Sell greys at the vendor")
ok(w2.where == "vendor", "spot reminder read (suffix)")
PRINTS = {}
ZONE, SUB = "Undercity", "Ruins of Lordaeron"
Fire("ZONE_CHANGED_NEW_AREA")
ok(NotePalAlert and NotePalAlert:IsShown() and NotePalAlert.text._text == "When in city, Train Expert Tailoring", "alert on arriving in a city")
local n = #PRINTS
Fire("ZONE_CHANGED")
ok(#PRINTS == n, "no repeat alert while still there")
Fire("MERCHANT_SHOW")
ok(NotePalAlert.text._text == "Sell greys at the vendor", "alert at a vendor")
local c2 = add("Craft Weak Troll's Blood Elixir x3")
ok(c2.kind == "craft" and c2.id == 3382 and c2.need == 3, "craft amount after the name")
local r3 = add("Grind rep with Orgrimmar")
ok(r3.kind == "rep" and r3.faction == "Orgrimmar" and r3.target == 7, "rep with no rank aims for the next one")
local r4 = add("Durotar Supply rep")
ok(r4.kind == "rep" and r4.faction == "Durotar Supply and Logistics" and r4.target == 5, "'<faction> rep' works")
-- suggestions
NotePalBoardInput._scripts.OnTextChanged(NotePalBoardInput, true)
local sug = S.Suggest("durotar")
local hasZone, hasRep
for _, x in ipairs(sug) do
	if x.text == "When in Durotar, " then hasZone = true end
	if x.text == "Get friendly with Durotar Supply and Logistics" then hasRep = true end
end
ok(hasZone and hasRep, "typing durotar suggests the zone and the reputation")
local hasArea
for _, x in ipairs(S.Suggest("lordae")) do if x.text == "When in Ruins of Lordaeron, " then hasArea = true end end
ok(hasArea, "areas you've been to are suggested")
local function has(list, text) for _, x in ipairs(list) do if x.text == text then return x end end end
ok(has(S.Suggest("get friendly with dur"), "get friendly with Durotar Supply and Logistics"), "after 'with' it completes the reputation")
ok(has(S.Suggest("fa"), "Farm "), "first word completes to an action")
local g = add("get friendly with durotar")
ok(g.text == "Get friendly with Durotar Supply and Logistics", "saving fills in the full faction name")
local fp = add("farm 3 peacebloom")
ok(fp.text == "Farm 3 Peacebloom", "saving fixes the item's spelling")
GetQuestLogTitle = function(i) return "Fire Plume Forged", 57, nil, false, nil, 1, nil, 9999 end
GetNumQuestLogEntries = function() return 1 end
local qs = S.Suggest("quest f")
ok(qs[1] and qs[1].quest and qs[1].quest.id == 9999, "'quest f' lists quests in your log")
ok(S.Suggest("quest")[1] and S.Suggest("quest")[1].quest, "'quest' alone lists your log")
local wq = S.Suggest("When in Westfall, quest fi")
ok(wq[1] and wq[1].text == "When in Westfall, Quest Fire Plume Forged" and not wq[1].quest, "quest suggestions after a place keep the place")
local wqi = add("When in Westfall, Quest Fire Plume Forged")
ok(wqi.kind == "quest" and wqi.id == 9999 and wqi.where == "zone:westfall", "quest with a place reminder")
-- suggestions while changing a task
local ed = NotePalBoardEditor
ed.item = fp; ed:Show(); ed:SetText("When in west")
ed._scripts.OnTextChanged(ed, true)
ed._scripts.OnTabPressed(ed)
ok(ed:GetText() == "When in Westfall, ", "Tab completes while changing a task")
ed:SetText("When in Westfall, quest fi"); ed._scripts.OnTextChanged(ed, true); ed._scripts.OnTabPressed(ed)
ok(ed:GetText() == "When in Westfall, Quest Fire Plume Forged", "quest picked while changing a task goes into the text")
ed._scripts.OnEnterPressed(ed)
ok(fp.kind == "quest" and fp.where == "zone:westfall", "changed task saved as quest + reminder")
local menu = S.Suggest("")
ok(#menu == 10 and menu[1].text == "Get friendly with " and menu[9].text == "When in ", "empty line lists the actions")
ok(S.Suggest("When at ")[1] ~= nil, "'When at' lists the spots")
-- API
ok(NotePalAPI and NotePalAPI.version == 2, "API is there")
NotePalAPI.Set("QuestPal", "stop1", { text = "Turn in Raptor Horns", group = "Turn-in route", order = 2, questID = 865, place = "Orgrimmar" })
NotePalAPI.Set("QuestPal", "stop0", { text = "Turn in Something", group = "Turn-in route", order = 1 })
NotePalAPI.Set("QuestPal", "stop1", { text = "Turn in Raptor Horns", group = "Turn-in route", order = 2, questID = 865, place = "Orgrimmar" })
local nStops, stop1 = 0
for _, it2 in ipairs(NotePalDB.items) do if it2.source == "QuestPal" then nStops = nStops + 1; if it2.key == "stop1" then stop1 = it2 end end end
ok(nStops == 2, "Set with the same key updates, no duplicates")
ok(stop1.kind == "quest" and stop1.id == 865 and stop1.where == "zone:orgrimmar" and stop1.text == "When in Orgrimmar, Turn in Raptor Horns", "questID and place")
ok(NotePalAPI.Get("QuestPal", "stop1").text == stop1.text, "Get")
NS.Board.Refresh()
local heads = 0
for _, r in ipairs(NS.Board.rows) do if r._shown and r.head then heads = heads + 1 end end
ok(heads == 1, "a group shows one heading")
-- Alt+click maps the path through MapPal, only when MapPal is there
NotePalAPI.Set("QuestPal", "stop0", { text = "Turn in Something", group = "Turn-in route", order = 1, map = { mapID = 1411, x = 0.4, y = 0.6, name = "Gornek" } })
local stop0
for _, it2 in ipairs(NotePalDB.items) do if it2.key == "stop0" then stop0 = it2 end end
ok(stop0.map and stop0.map.mapID == 1411, "Set keeps a spot")
ok(not NS.Board.CanMap(stop0), "no MapPal: no map option")
local routed
MapPalAPI = { version = 1, RouteTo = function(m, x, y, n) routed = { m, x, y, n }; return true end, RouteToQuest = function(id) routed = { "q", id }; return true end }
ok(NS.Board.CanMap(stop0) and NS.Board.MapPath(stop0) and routed[1] == 1411 and routed[4] == "Gornek", "Alt+click a spot routes with MapPal")
ok(NS.Board.CanMap(stop1) and NS.Board.MapPath(stop1) and routed[2] == 865, "Alt+click a quest routes with MapPal")
MapPalAPI = nil
NotePalAPI.Clear("QuestPal", "Turn-in route")
ok(NotePalAPI.Get("QuestPal", "stop1") == nil, "Clear removes the group")
-- sell + price
BAGS[2447] = 3
local sl = add("Sell 5 Peacebloom for 1g 20s each")
ok(sl.kind == "sell" and sl.id == 2447 and sl.price == 12000 and sl.prog[1] == 2 and sl.prog[2] == 5, "sell counts what left your bags")
BAGS[2447] = 0; NS.UpdateTracked(true)
ok(sl.done, "sell ticks when none are left")
BAGS[2447] = 3
CashPalAPI = { AuctionPrice = function(id) if id == 2447 then return 4500, 1700000000 - 7200 end end }
local pw = add("Track price of Peacebloom below 50s")
ok(pw.kind == "price" and pw.id == 2447 and pw.target == 5000 and pw.done, "price watch reads CashPal and ticks under target")
ok(S.PriceText(pw) == "45s, 2 h ago", "price text")
ok(S.ParseMoney("1.5g") == 15000 and S.ParseMoney("2g 3s 4c") == 20304, "money parse")
-- tips from another Pal
NotePalAPI.RegisterTips("WarlockPal", function(level) return { { text = "Class stuff", head = true }, { text = "Train now: X", add = "Train X" } } end, { class = "WARLOCK" })
local got = false
NotePalFrame:Show(); NotePalDB.tab = "tips"
-- the game's quest tracker under the list
ObjectiveTrackerFrame = MakeFrame()
local function Rect(f, l, r, tp, b) f.GetLeft = function() return l end; f.GetRight = function() return r end; f.GetTop = function() return tp end; f.GetBottom = function() return b end end
Rect(ObjectiveTrackerFrame, 100, 300, 500, 200); Rect(NotePalBoard, 150, 450, 450, 300)
NotePalDB.board.collapsed = nil; NotePalDB.board.hidden = nil; NotePalDB.board.tracker = nil
NS.Board.Refresh()
ok(not ObjectiveTrackerFrame:IsShown(), "tracker hidden while the list sits on it")
Rect(NotePalBoard, 600, 900, 450, 300); NS.Board.Refresh()
ok(ObjectiveTrackerFrame:IsShown(), "tracker back once the list moves away")
NotePalDB.board.tracker = "show"; Rect(NotePalBoard, 150, 450, 450, 300); NS.Board.Refresh()
ok(ObjectiveTrackerFrame:IsShown(), "'shown' setting keeps it")
NotePalDB.board.tracker = nil
-- pinned by the top-left corner
NotePalBoard.GetLeft = function() return 120 end; NotePalBoard.GetTop = function() return 640 end
NS.Board.SavePos()
ok(NotePalDB.board.pos[1] == "TOPLEFT" and NotePalDB.board.pos[2] == "BOTTOMLEFT" and NotePalDB.board.pos[4] == 640, "list pinned by its top-left")
local sc = S.Suggest("troll's")
local hasCraft
for _, x in ipairs(sc) do if x.text == "Craft 1 Weak Troll's Blood Elixir" then hasCraft = true end end
ok(hasCraft, "suggests crafts you know")
-- editing in place
local idx
for i, it2 in ipairs(NotePalDB.items) do if it2 == cnt then idx = i end end
NotePalBoardEditor.item = cnt; NotePalBoardEditor:Show(); NotePalBoardEditor:SetText("Kill 12 boars")
NotePalBoardEditor._scripts.OnEnterPressed(NotePalBoardEditor)
ok(cnt.need == 12 and NotePalDB.items[idx] == cnt, "edit re-reads the task")
NotePalBoardEditor.item = cnt; NotePalBoardEditor:Show(); NotePalBoardEditor:SetText("")
NotePalBoardEditor._scripts.OnEnterPressed(NotePalBoardEditor)
local still = false
for _, it2 in ipairs(NotePalDB.items) do if it2 == cnt then still = true end end
ok(still, "clearing the text does not remove the task")
NS.Board.Refresh()
local rr
for _, r in ipairs(NS.Board.rows) do if r.item == cnt and not r.part and not r.info and r._shown then rr = r end end
ok(rr ~= nil, "task has a row")
rr.del._scripts.OnMouseDown(rr.del)
rr.del._scripts.OnUpdate(rr.del, 1)
rr.del._scripts.OnMouseUp(rr.del)
local kept = false
for _, it2 in ipairs(NotePalDB.items) do if it2 == cnt then kept = true end end
ok(kept, "letting go of the x early keeps the task")
rr.del._scripts.OnMouseDown(rr.del)
rr.del._scripts.OnUpdate(rr.del, 1.2)
rr.del._scripts.OnUpdate(rr.del, 1)
kept = false
for _, it2 in ipairs(NotePalDB.items) do if it2 == cnt then kept = true end end
ok(not kept, "holding the x for 2 seconds removes the task")
-- learn a recipe from the profession window (modern API in the mock)
Fire("TRADE_SKILL_SHOW")
ok(NotePalDB.recipes and NotePalDB.recipes[2454] and NotePalDB.recipes[2454].r[2][1] == 765, "learns recipes from the profession window")
-- Alt+click on a craft task breaks it down, again folds it back up
ok(NS.Board.CanBreak(c), "a craft task can be broken down")
local before = #NotePalDB.items
NS.Board.ToggleBreakdown(c)
local subs = #NotePalDB.items - before
ok(subs > 0 and c.broken, "breaking down adds material tasks")
NS.Board.ToggleBreakdown(c)
ok(#NotePalDB.items == before and not c.broken, "second Alt+click folds them back up")
-- "Buy" tasks and MapPal's vendors: unknown item names resolve through MapPal,
-- Alt+click heads to the nearest seller, the tooltip names it
NS.UpdateTracked(true)
local unknown = add("Buy 20 Leaded Vial")
ok(unknown.kind == "count", "no MapPal: an item the game hasn't seen stays a count")
local vroute
MapPalAPI = { version = 2, RouteTo = function() return true end,
	SoldBy = function(id) return id == 3372 and 12 or 0 end,
	VendorItem = function(name) if name:lower() == "leaded vial" then return 3372, "Leaded Vial" end end,
	VendorSearch = function(q) if ("leaded vial"):find(q, 1, true) then return { { id = 3372, name = "Leaded Vial" } } end return {} end,
	NearestVendor = function(id) return { name = "Hagrus", title = "Reagents Vendor", zone = "Orgrimmar", far = "120 yd", mapID = 1454, x = 0.46, y = 0.46 } end,
	RouteToVendor = function(id) vroute = id; return true end }
local buy = add("Buy 20 leaded vial")
ok(buy.kind == "item" and buy.id == 3372 and buy.need == 20, "with MapPal: vendor items resolve by name " .. tostring(buy.kind) .. " " .. tostring(buy.id) .. " " .. tostring(buy.text))
NS.UpdateTracked(true)
ok(unknown.kind == "item" and unknown.id == 3372, "the earlier count task upgrades too")
ok(NS.Board.CanMap(buy) and NS.Board.MapPath(buy) and vroute == 3372, "Alt+click a Buy task heads to the nearest seller")
local sug = S.Suggest("Buy lead")
local hasV
for _, x in ipairs(sug) do if x.text == "Buy 20 Leaded Vial" then hasV = true end end
ok(hasV, "Buy suggests what vendors sell")
NS.Board.Refresh()
local brow
for _, r in ipairs(NS.Board.rows) do if r.item == buy and not r.part and r._shown then brow = r end end
GameTooltip.lines = nil
local tipLines = {}
local oldAdd = GameTooltip.AddLine
GameTooltip.AddLine = function(self, l) tipLines[#tipLines + 1] = l end
if brow and brow._scripts.OnEnter then brow._scripts.OnEnter(brow) end
GameTooltip.AddLine = oldAdd
local named, hint
for _, l in ipairs(tipLines) do
	if l:find("Nearest seller: Hagrus <Reagents Vendor>, Orgrimmar", 1, true) then named = true end
	if l:find("nearest seller (MapPal)", 1, true) then hint = true end
end
ok(brow and named and hint, "tooltip names the nearest seller and the Alt+click")
BAGS[3372] = 20; NS.UpdateTracked(true)
ok(not NS.Board.CanMap(buy), "once you have them, no more routing to a vendor")
BAGS[3372] = 5; buy.done, buy.met, unknown.done, unknown.met = nil, nil, nil, nil; NS.UpdateTracked(true)
MapPalAPI = nil
ok(not NS.Board.CanMap(buy), "MapPal gone: no vendor routing")
-- talking to a vendor who sells something on your list (works alone)
local stock = { "|cffffffff|Hitem:2320|h[Coarse Thread]|h|r", "|cffffffff|Hitem:3372|h[Leaded Vial]|h|r" }
GetMerchantNumItems = function() return #stock end
GetMerchantItemLink = function(i) return stock[i] end
NotePalDB.board.merchantAlert = nil -- the menu test above clicked every row
local hits = NS.Board.CheckMerchant()
ok(hits and #hits == 1 and hits[1]:find("Leaded Vial") and hits[1]:find("15 more"), "vendor alert: sells Leaded Vial, 15 more needed " .. tostring(hits and hits[1]))
NotePalDB.board.merchantAlert = false
ok(NS.Board.CheckMerchant() == nil, "vendor alert can be switched off")
NotePalDB.board.merchantAlert = nil
stock = { "|cffffffff|Hitem:2320|h[Coarse Thread]|h|r" }
ok(NS.Board.CheckMerchant() == nil, "no alert when the vendor has nothing you need")
Fire("MERCHANT_SHOW")
GetMerchantNumItems, GetMerchantItemLink = nil, nil
for i = #NotePalDB.items, 1, -1 do if NotePalDB.items[i] == buy or NotePalDB.items[i] == unknown then table.remove(NotePalDB.items, i) end end
-- old saved items still work
NotePalDB.items[#NotePalDB.items + 1] = { text = "Inferno quest chain: ask your warlock trainer." }
NS.UpdateTracked(true)
ok(NotePalBoard:IsShown(), "plain notes still show")
io.write(("%d passed, %d failed\n"):format(passes, fails))
for _, l in ipairs(PRINTS) do io.write("print: " .. l .. "\n") end

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 7) ~= "NotePal" then _G[g] = nil end end
	local m = _G["NotePalMenu"]
	if not (m and m.rows) then NS.ToggleMenu(nil); m = _G["NotePalMenu"] end
	assert(m and m.rows and #m.rows > 0, "NotePal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("NotePal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   NotePal settings work with no other Pal loaded")
end
