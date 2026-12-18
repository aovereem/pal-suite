local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s)
	s = s:gsub("|TInterface\\MoneyFrame\\UI%-(%a)%a-Icon[^|]*|t", function(l) return l:lower() end)
	s = s:gsub("|TInterface\\RaidFrame\\ReadyCheck%-Ready[^|]*|t ", "BEST "):gsub("|T[^|]*|t ?", "")
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function fire(e, ...) T.events[e].scripts.OnEvent(nil, e, ...) end
local function hover(id)
	GameTooltip.lines = {}; GameTooltip.cashPalFor = nil
	PalTip.has[GameTooltip] = nil; PalTip.hinted[GameTooltip] = nil
	NS.Tooltip.Fill(GameTooltip, id)
	PalTip.Finish(GameTooltip)
	return strip(table.concat(GameTooltip.lines, "\n"))
end
-- the same with Shift held: every line
local function shover(id)
	IsShiftKeyDown = function() return true end
	local s = hover(id)
	IsShiftKeyDown = nil
	return s
end
fire("ADDON_LOADED", "CashPal")
ok(CashPalDB and CashPalDB.settings.showMats == true, "defaults filled")
ok(CashPalMinimapButton ~= nil, "minimap button made")

-- nothing known: vendor + disenchant only
local t = hover(1000)
out(t)
ok(t:find("BEST Vendor = 1s 50c"), "vendor price")
ok(not t:find("Disenchant"), "short form: only the best line")
ok(t:find("Hold Shift: price details"), "short form: Shift line")
t = shover(1000)
ok(t:find("Disenchant = no prices yet"), "DE without prices")
ok(not t:find("Auction house"), "no AH line without any data")

-- the hourly fetch, 3h old
CashPalApiData = { fetched = T.now, house = 114, t = T.now - 3 * 3600, items = {
	[1000] = "5000,6000,3", [10940] = "200,250,100", [10998] = "1000,1100,20", [10978] = "3000,3000,5" } }
t = hover(1000)
out(t)
ok(t:find("BEST Auction house = 50s"), "AH lowest from fetch")
ok(not t:find("Vendor") and not t:find("listed"), "short form hides the others")
ok(shover(1000):find("3 listed, 3h ago"), "AH listings and age")
ok(not t:find("after"), "after-cut value only with Shift")
ok(t:find("Hold Shift: price details"), "one Shift line at the bottom")
ok(not t:find("From ="), "source hidden without Shift")
IsShiftKeyDown = function() return true end
t = hover(1000)
ok(t:find("From = the hourly update"), "Shift: source shown")
ok(t:find("After the 5%% cut = 47s 50c"), "Shift: after-cut value")
ok(not t:find("Hold Shift"), "Shift: hint gone")
IsShiftKeyDown = nil
ok(t:find("Strange Dust  20%%  x4%-6 = 2s 0c"), "DE material: chance, (Shift) count, price")
-- weapon lvl 22: 0.2*5 dust*200 + 0.75*1.5 ess*1000 + 0.05*3000 = 200+1125+150 = 1475
ok(t:find("Disenchant = ~14s 75c"), "DE value")
ok(t:find("BEST Auction house = 50s"), "best is AH after 5% cut")

-- other faction ignores the fetch
UnitFactionGroup = function() return "Alliance" end
ok(NS.P.Last(1000) == nil, "alliance ignores horde house")
UnitFactionGroup = function() return "Horde" end

-- a scan is newer and wins
ok(CashPalDB.settings.autoScan == false, "new installs scan only when asked")
fire("AUCTION_HOUSE_SHOW")
T.RunTimers()
ok(not T.replicated, "opening the AH alone does not scan")
fire("AUCTION_HOUSE_CLOSED")
CashPalDB.settings.autoScan = true
fire("AUCTION_HOUSE_SHOW")
T.RunTimers()
ok(T.replicated, "auto scan started when switched on")
T.rep = { { 1000, 1, 9000 }, { 1000, 2, 8000 }, { 1000, 5, 70000 } }
fire("REPLICATE_ITEM_LIST_UPDATE"); T.RunTimers(); T.RunTimers()
local p = NS.P.Last(1000)
ok(p and p.min == 4000 and p.rate == 14000 and p.qty == 8 and p.source == "your scan", "scan saved: lowest 40s, rate, qty")
ok(NS.P.Last(10940) and NS.P.Last(10940).source == "hourly update", "item missing from scan falls back to fetch")
NS.P.Scan()
ok(T.printed[#T.printed]:find("allowed again"), "15 minute cooldown")

-- soulbound: AH not in best
GameTooltip.lines = { "Green Sword", "Soulbound" }; GameTooltip.cashPalFor = nil
GameTooltipTextLeft2 = { GetText = function() return "Soulbound" end }
IsShiftKeyDown = function() return true end
NS.Tooltip.Fill(GameTooltip, 1000)
IsShiftKeyDown = nil
t = strip(table.concat(GameTooltip.lines, "\n"))
ok(t:find("BEST Disenchant") and t:find("Auction house %(soulbound%)"), "soulbound picks DE")
ok(CashPalAPI.Best(GameTooltip, 1000) == "de", "API: best for another Pal")
GameTooltipTextLeft2 = nil

-- random-suffix gear: each suffix gets its own AH price, never the cheapest other suffix
T.items[5000] = { "Councillor's Boots", 2, 51, 4, 29500 }
GetItemInfoInstant = function(id) local i = T.items[id]; if i then return id, "", "", "", 134400, i[4] end end
local OWL, WRATH, SPIRIT = "item:5000::::::::60::::1:12001", "item:5000::::::::60::::1:12002", "item:5000::::::::60::::1:12003"
T.rep = { { 5000, 1, 18000 }, { 5000, 1, 252200 }, { 5000, 1, 258399 } }
local links = { OWL, WRATH, WRATH }
C_AuctionHouse.GetReplicateItemLink = function(i) return links[i + 1] end
CashPalDB.realms["Forever-Horde"].lastRequest = 0
NS.atAH = true; NS.P.Scan()
fire("REPLICATE_ITEM_LIST_UPDATE"); T.RunTimers(); T.RunTimers()
local tipLink
GameTooltip.GetItem = function() return "x", tipLink end
tipLink = WRATH
t = hover(5000)
ok(t:find("Auction house %(this suffix%) = 25g 22s"), "this suffix's own lowest price")
tipLink = SPIRIT
t = shover(5000)
out(t)
ok(t:find("None with this suffix") and t:find("Cheapest of any suffix = 1g 80s") and not t:find("BEST Auction"), "other suffix's price shown but never best")
tipLink = OWL
ok(shover(5000):find("Auction house %(this suffix%) = 1g 80s"), "cheap suffix keeps its own price")
GameTooltip.GetItem = nil; GetItemInfoInstant = nil; C_AuctionHouse.GetReplicateItemLink = nil

-- menu
function Row(label)
	for _, m in ipairs({ CashPalMenu, rawget(_G, "CashPalMenuAdvanced") }) do
		for _, r in ipairs(m and m.rows or {}) do if r.label.text == label then return r end end
	end
	error("no row " .. label)
end
CashPal_OnAddonCompartmentClick()
ok(CashPalMenu and CashPalMenu.shown, "menu opens")
ok(CashPalDB.chars["Me-Forever"].mats == true, "per-character settings filled")
ok(not pcall(Row, "   Vendor price") and not pcall(Row, "      Disenchant materials"), "detail switches gone (always shown)")
ok(shover(1000):find("Strange Dust"), "materials always shown")
Row("Advanced...").scripts.OnClick()
ok(CashPalMenuAdvanced and CashPalMenuAdvanced.shown, "advanced menu opens")
Row("Disenchant value").scripts.OnClick()
t = hover(1000)
ok(not t:find("Disenchant") and t:find("BEST Auction house"), "disenchant off: gone from the tooltip and from Best")
Row("Disenchant value").scripts.OnClick()
ResellPalDB = { settings = { autoScan = false } }
local was = CashPalDB.settings.autoScan
Row("Scan when the AH opens").scripts.OnClick()
ok(CashPalDB.settings.autoScan == not was and ResellPalDB.settings.autoScan == CashPalDB.settings.autoScan, "auto-scan switch shared with ResellPal")
Row("Scan when the AH opens").scripts.OnClick()
ResellPalDB = nil
Row("CashPal on tooltips").scripts.OnClick()
ok(hover(1000) == "", "whole tooltip section off")
Row("CashPal on tooltips").scripts.OnClick()
ok(hover(1000):find("CashPal"), "and back on")
-- names: never "item N" for a disenchant material the game hasn't loaded
ok(NS.U.ItemName(11176) == "Dream Dust", "known material name while uncached")
ok(NS.U.ItemName(2589) == "Linen Cloth" and CashPalDB.names[2589] == "Linen Cloth", "game name saved")
local saveGI = NS.U.GetItemInfo; NS.U.GetItemInfo = function() return nil end
ok(NS.U.ItemName(2589) == "Linen Cloth", "saved name used when the game forgets it")
ok(NS.U.ItemName(424242) == "item 424242", "unknown item still says item N")
NS.U.GetItemInfo = saveGI
-- cheapest bag items
T.items[6948] = { "Hearthstone", 1, 1, 15, 0 }
T.items[3000] = { "Gray Junk", 0, 10, 4, 7 }
T.items[3001] = { "Quest Thing", 1, 10, 12, 0 }
T.items[3002] = { "Mystery", 1, 10, 15, 0 }
T.items[6256] = { "Fishing Pole", 1, 1, 2, 5, 20 }
T.bag = { -- [slot] = { id, count, bound }
	{ 2589, 1 }, { 6948, 1, true }, { 3000, 1 }, { 3001, 1 }, { 3002, 1 }, { 1000, 1, true }, { 2589, 20 }, { 6256, 1 },
}
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and #T.bag or 0 end,
	GetContainerItemInfo = function(bag, slot) local r = bag == 0 and T.bag[slot]
		if r then return { itemID = r[1], stackCount = r[2], isBound = r[3] or false } end end }
local GI = GetItemInfo
GetItemInfo = function(id) local i = T.items[id]; local r = { GI(id) }; if i then r[13] = i[6] end; return unpack(r, 1, 13) end
NS.U.GetItemInfo = GetItemInfo
ContainerFrame1 = CreateFrame("Frame", "ContainerFrame1"); ContainerFrame1.name = "ContainerFrame1"; ContainerFrame1.shown = true
function ContainerFrame1:GetID() return 0 end
ContainerFrame1.EnumerateValidItems = false -- the old frames have none
for j = 1, #T.bag do
	local b = CreateFrame("Button", "ContainerFrame1Item" .. j); b.shown = true
	local slot = #T.bag - j + 1 -- the old frames number buttons backwards
	b.GetID = function() return slot end
end
NS.Bags.Init()
CashPalDB.settings.markCount = 3
T.RunTimers()
local m = NS.Bags.marked
ok(m["0:1"] and m["0:3"] and not m["0:2"] and not m["0:4"] and not m["0:5"] and not m["0:8"], "marks linen + junk, skips hearth/quest/unknown/pole")
ok(m["0:7"] and not m["0:6"], "20 linen marked before the soulbound sword (DE value)")
local b1 = ContainerFrame1Item8 -- slot 1
ok(b1.cashPalMark and b1.cashPalMark.shown, "button for slot 1 shows the mark")
ok(not ContainerFrame1Item7.cashPalMark or not ContainerFrame1Item7.cashPalMark.shown, "hearthstone button unmarked")
ok(hover(3000):find("safe to destroy"), "tooltip says safe to destroy")
Row("Mark cheapest bag items").scripts.OnClick() -- 3 -> 5
ok(CashPalDB.settings.markCount == 5, "menu cycles count")
for _ = 1, 2 do Row("Mark cheapest bag items").scripts.OnClick() end -- 10, 0
ok(CashPalDB.settings.markCount == 0, "menu turns marking off")
T.RunTimers()
ok(not next(NS.Bags.marked) and not b1.cashPalMark.shown, "off clears marks")
ReloadUI = function() T.reloaded = true end
Row("Reload to load new prices").scripts.OnClick()
ok(T.reloaded, "reload button")

-- stack values: hovering 20 linen in bag 0 slot 7
T.prices = nil
local owner = { GetBagID = function() return 0 end, GetID = function() return 7 end }
GameTooltip.GetOwner = function() return owner end
t = hover(2589)
out(t)
ok(t:find("CashPal = each   stack of 20"), "stack header")
ok(t:find("Vendor = 13c   2s 60c"), "vendor each and stack")
owner = nil
t = hover(2589)
ok(t:find("Vendor = 13c") and not t:find("stack"), "single item has no stack column")
GameTooltip.GetOwner = nil

-- guild sharing
local sent = {}
IsInGuild = function() return true end
GetTime = function() return T.now end
Ambiguate = function(n) return (n:gsub("%-.*", "")) end
C_ChatInfo = { RegisterAddonMessagePrefix = function() end,
	SendAddonMessage = function(p, m, ch) sent[#sent + 1] = m; return 0 end }
local tick
C_Timer.NewTicker = function(_, f) tick = f; return { Cancel = function() tick = nil end } end
local function drain() for _ = 1, 500 do if not tick then break end; tick() end end
local S, P = NS.Share, NS.P
ok(S.N36(S.B36(1795102393)) == 1795102393, "base36 round trip")
-- a new scan 10 minutes later: the sword moved, linen unchanged-ish
T.now = T.now + 600
CashPalDB.realms["Forever-Horde"].lastRequest = 0
P.Realm().prices[2589] = nil
NS.atAH = true; NS.P.Scan()
T.rep = { { 1000, 1, 3000 }, { 2589, 20, 200 } }
fire("REPLICATE_ITEM_LIST_UPDATE"); T.RunTimers(); T.RunTimers()
drain()
out(table.concat(sent, "\n"))
ok(sent[1] and sent[1]:find("^S:"), "scan starts a stream")
ok(sent[#sent]:find("^E:"), "stream ends")
local datas = 0
for _, m in ipairs(sent) do if m:find("^D:") then datas = datas + 1; ok(#m <= 255, "message fits") end end
ok(datas == 1 and sent[2]:find(S.B36(1000) .. "%." .. S.B36(3000) .. "%.1") and sent[2]:find(S.B36(2589) .. "%."), "only the two items seen in this scan are sent")
local stream = sent; sent = {}

-- the same scan again 20 minutes later: nothing moved, nothing sent
T.now = T.now + 1200
CashPalDB.realms["Forever-Horde"].lastRequest = 0
NS.P.Scan()
fire("REPLICATE_ITEM_LIST_UPDATE"); T.RunTimers(); T.RunTimers(); drain()
ok(#sent == 0, "unchanged prices are not sent again")
ok(P.Last(1000).t == T.now, "but the seen time is fresh")

-- a guildie (another realm record stands in for another player) receives the stream
local myRealm = GetRealmName
GetRealmName = function() return "Guildie" end
CashPalApiData = nil
ok(P.Last(1000) == nil, "guildie starts empty")
for _, m in ipairs(stream) do S.net:Receive("CashPal", m, "GUILD", "Bob-Forever") end
p = P.Last(1000)
ok(p and p.min == 3000 and p.qty == 1 and p.source == "guild: Bob", "guild price stored with listing count")
IsShiftKeyDown = function() return true end
local gt = hover(1000)
ok(gt:find("From = Bob %(guild%)"), "Shift: guildie named as the source")
IsShiftKeyDown = nil
ok(not P.Realm().synced, "a scan's changes alone do not count as caught up")
GetRealmName = myRealm; sent = {}; S.Push(0); drain(); local full = sent; sent = {}
GetRealmName = function() return "Guildie" end
for _, m in ipairs(full) do S.net:Receive("CashPal", m, "GUILD", "Bob-Forever") end
ok(P.Realm().synced and P.Realm().synced > T.now - 60, "caught up after a stream from the start")
ok(P.Last(10940) and P.Last(10940).min == 200, "older changes arrive too (fetch prices)")
-- an older price for the sword does not replace the newer one
S.net:Receive("CashPal", "D:" .. S.B36(T.now - 9999) .. ":" .. S.B36(1000) .. ".1.1", "GUILD", "Old-Forever")
ok(P.Last(1000).min == 3000, "newest wins")
S.net:Receive("CashPal", "D:" .. S.B36(T.now + 99999) .. ":" .. S.B36(1000) .. ".5.1", "GUILD", "Future-Forever")
ok(P.Last(1000).t <= T.now, "a clock running ahead is clamped")
ok(S.Status():find("guild: %d+ from"), "menu shows guild status")
GetRealmName = myRealm

-- someone logs in behind us: we answer their hello once
sent = {}
S.net:Receive("CashPal", "H:0", "GUILD", "New-Forever")
S.net:Receive("CashPal", "H:0", "GUILD", "New-Forever")
T.RunTimers(); drain()
local starts = 0
for _, m in ipairs(sent) do if m:find("^S:") then starts = starts + 1 end end
ok(starts == 1, "one stream answers the hello")
-- someone else already answered: we stay quiet
sent = {}
S.net:Receive("CashPal", "H:5", "GUILD", "New2-Forever")
S.net:Receive("CashPal", "S:0:" .. S.B36(T.now + 10), "GUILD", "Other-Forever")
T.RunTimers(); drain()
ok(#sent == 0, "no second stream when a guildie covers it")
-- combat holds messages
sent = {}
InCombatLockdown = function() return true end
S.Hello(); drain()
ok(#sent == 0, "nothing sent in combat")
InCombatLockdown = function() return false end
drain()
ok(#sent == 1 and sent[1]:find("^H:"), "sent after combat")
-- the menu switch
Row("Share with my guild").scripts.OnClick()
ok(CashPalDB.settings.shareGuild == false, "menu turns sharing off")
sent = {}
S.net:Receive("CashPal", "H:0", "GUILD", "New3-Forever"); T.RunTimers(); drain()
ok(#sent == 0, "off: no answers")

for _, l in ipairs(T.printed) do if l:find("error") then ok(false, "printed error: " .. l) end end
-- while a scan is being read, the tooltip says prices may move
NS.P.busy, NS.P.progress = true, 0.42
ok(shover(1000):find("Updating prices from your scan%.%.%. 42%%"), "tooltip shows scan progress")
NS.P.busy, NS.P.progress = false, nil
ok(not hover(1000):find("Updating prices"), "no progress line when idle")
out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 7) ~= "CashPal" then _G[g] = nil end end
	local m = _G["CashPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["CashPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "CashPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("CashPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   CashPal settings work with no other Pal loaded")
end
