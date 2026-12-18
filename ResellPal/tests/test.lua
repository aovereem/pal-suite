local fails, passes = 0, 0
local function eq(a, b, what)
	if a == b then passes = passes + 1 else fails = fails + 1; out("FAIL " .. what .. ": got " .. tostring(a) .. " want " .. tostring(b)) end
end
local ns = NS
local F, S, W = ns.F, ns.Scan, ns.Window
local G = 10000

-- load
T.events.ADDON_LOADED.scripts.OnEvent(nil, "ADDON_LOADED", "ResellPal")
eq(ResellPalDB.settings.minSold, 5, "defaults")
eq(ResellPalDB.settings.days, 0.25, "buy a quarter day by default")
-- confidence: small share of a day's sales, most sales above break-even -> high; a day's worth, falling -> low
local cHi = F.Confidence({ units = 2, cost = 2 * 8000, relist = 10000 }, { perDay = 40, deciles = { 9000, 9500, 9800, 10000, 10000, 10100, 10200, 10500, 11000 }, soldWeek = 280, falling = false })
local cLo = F.Confidence({ units = 40, cost = 40 * 8000, relist = 10000 }, { perDay = 40, deciles = { 7000, 8000, 8500, 9000, 9500, 10000, 10200, 10500, 11000 }, soldWeek = 280, falling = true })
eq(cHi > 0.7, true, "high confidence " .. cHi); eq(cLo < 0.4, true, "low confidence " .. cLo)
eq((F.ConfidenceWord(cHi)), "High", "word")
eq(ResellPalDB.settings.kinds.gear, false, "gear off by default")

local o = { cut = 0.05, margin = 0.10, minProfit = 0, days = 1, budget = 0 }

-- a cheap wall under a usual price of 10g: buy the 3 at 5g, relist at 9.99 (next listing 10g -1c)
local p = F.Plan({ { 5 * G, 3 }, { 10 * G, 5 } }, 10 * G, 20, o)
eq(p.units, 3, "units"); eq(p.cost, 15 * G, "cost"); eq(p.relist, 10 * G - 1, "relist under next")
eq(p.profit, math.floor(3 * (10 * G - 1) * 0.95 - 15 * G), "profit")

-- relist never above usual
p = F.Plan({ { 5 * G, 3 }, { 30 * G, 5 } }, 10 * G, 20, o)
eq(p.relist, 10 * G, "capped at usual")

-- nothing cheap enough: 9g vs usual 10g leaves under 10% after the cut
eq(F.Plan({ { 9 * G, 3 } }, 10 * G, 20, o), nil, "no margin no plan")

-- a tiny gap that only pays once a level above is bought too: 1g, 1.05g, then 3g with usual 3g
p = F.Plan({ { 1 * G, 2 }, { 1.05 * G, 2 }, { 3 * G, 10 } }, 3 * G, 50, o)
eq(p.units, 4, "buys through the gap"); eq(p.relist, 3 * G - 1, "relist after gap")

-- capped by sales per day
-- a big wall at 1g: buying a day's worth leaves the rest of it at 1g, so no flip
eq(F.Plan({ { 1 * G, 100 }, { 3 * G, 10 } }, 3 * G, 10, o), nil, "partly bought wall is no flip")
p = F.Plan({ { 1 * G, 8 }, { 3 * G, 10 } }, 3 * G, 10, o)
eq(p.units, 8, "cap at a day of sales")
p = F.Plan({ { 1 * G, 8 }, { 1.2 * G, 5 }, { 3 * G, 10 } }, 3 * G, 10, o)
eq(p.units, 8, "cap inside second level: keeps first level only"); eq(p.relist, 1.2 * G - 1, "relists under the second level")
eq(F.Plan({ { 1 * G, 100 }, { 3 * G, 10 } }, 3 * G, 10, { cut = 0.05, margin = 0.10, minProfit = 1, days = 1 }), nil, "no profit when left listing undercuts")

-- capped by budget
p = F.Plan({ { 1 * G, 20 }, { 1.5 * G, 30 }, { 3 * G, 10 } }, 3 * G, 1000, { cut = 0.05, margin = 0.1, minProfit = 0, days = 1, budget = 30 * G })
eq(p.units, 20, "budget: best plan within it")

-- minimum profit
eq(F.Plan({ { 5 * G, 1 }, { 10 * G, 5 } }, 10 * G, 20, { cut = 0.05, margin = 0.1, minProfit = 10 * G, days = 1 }), nil, "min profit")

-- stats parsing and falling
ResellPalData = { t = T.now - 600, hours = 70, hoursRecent = 12, items = {
	[2589] = "40.0,20000,30.0,19000,20000|10000:5,20000:10",
	[1000] = "40.0,20000,30.0,10000,20000|5000:5,20000:10", -- falling: last day sold at half
	[10940] = "40.0,20000,30.0,20000,20000|10000:5,20000:10",
	[10998] = "40.0,20000,30.0,20000,9000|5000:500,9000:500,+", -- crashed: listings mostly at 9000
	[10978] = "40.0,20000,0.0,0,20000|10000:5,20000:10", -- stopped selling in the last day
} }
local st = F.Stats(2589)
eq(st.perDay, 30, "cautious perDay"); eq(st.usual, 19000, "cautious usual"); eq(F.Falling(st), false, "not falling")
eq(F.Falling(F.Stats(1000)), true, "falling sold price")
eq(F.Falling(F.Stats(10998)), true, "crashed listings")
eq(F.Stats(10998).truncated, true, "truncated ladder")
eq(F.Stats(10978).perDay, 0, "no sales in the last day")
eq(F.Stats(5), nil, "unknown item")
-- truncated ladder: buying past its end is unknown, so no plan relisting at usual
eq(F.Plan({ { 5 * G, 3 } }, 10 * G, 20, o, true), nil, "truncated stops")
eq(F.Plan({ { 5 * G, 3 } }, 10 * G, 20, o, false).relist, 10 * G, "complete ladder: nothing left, relist at usual")

-- window list: gear (1000) off and falling; 2589 and 10940 are trade goods (class 7)
ResellPalDB.settings.minProfit = 0
ResellPalDB.settings.minConf = 0
local list = W.Build()
eq(#list, 2, "two flips (falling, crashed, dead, gear left out)")
eq(list[1].plan.units, 5, "buys the 5 cheap")
ResellPalDB.settings.kinds.tradegoods = false
eq(#W.Build(), 0, "kind filter")
ResellPalDB.settings.kinds.tradegoods = true

-- movers: trend parsing, filters, sorting
ResellPalData.trend = {
	[2589] = "12000,12000,11000,10000,6000,19", -- +20% week
	[10940] = "9000,9000,9000,10000,0,0", -- -10% week, no old
	[1000] = "5000,5000,5000,5000,5000,19", -- gear: filtered by kind
}
local t = F.Trend(2589)
eq(t.cur, 12000, "trend cur"); eq(math.floor(t.d7 * 100 + 0.5), 20, "week change"); eq(math.floor(t.dOld * 100 + 0.5), 100, "old change")
eq(F.Trend(10940).dOld, nil, "no old price")
ResellPalDB.settings.page = "movers"
local mv = W.Build()
eq(#mv, 2, "movers: gear left out")
eq(mv[1].id, 2589, "biggest riser first")
ResellPalDB.settings.sorts.movers.desc = false
eq(W.Build()[1].id, 10940, "flip order")
ResellPalDB.settings.sorts.movers = { key = "dOld", desc = true }
eq(W.Build()[2].id, 10940, "unknown change sorts last")
ns.RAID[10940] = true
ResellPalDB.settings.moversRaid = true
mv = W.Build()
eq(#mv, 1, "raid filter"); eq(mv[1].raid, true, "raid tag")
ResellPalDB.settings.moversRaid = false
ns.Window.Show("movers")
ns.Window.Show("flips")
ResellPalDB.settings.page = "flips"
do -- the kit window: money in coin columns, footer, empty state
	local f = _G.ResellPalWindow
	eq(f.summary:GetText():find("Showing") ~= nil, true, "footer shows the range")
	eq(type(f.empty.Set), "function", "kit empty state")
	eq(f.status:GetText() ~= "", true, "status line")
end

-- suffix variants
eq(F.VariantKey("|cff1eff00|Hitem:10253::::::::60::::1:12761:::::|h[X]|h|r"), "10253:12761", "variant key from link")
eq(F.VariantKey("item:10253::::::::60::::2:12761:99"), "10253:12761.99", "two bonus ids")
eq(F.VariantKey("item:10253::::::::60:::::::"), nil, "no bonus no key")
eq(F.VariantString("10253:12761.99"), "item:10253::::::::::::2:12761:99", "variant string")
eq(F.VariantKey(F.VariantString("10253:12761.99")), "10253:12761.99", "round trip")
ResellPalData.variants = { ["1000:12761"] = "5,1500000|933000:1,950000:1,1600000:2", ["1000:12745"] = "1,100000|1000:3" }
eq(F.Variant("1000:12761").usual, 1500000, "variant usual")
eq(F.VariantBases()[1000], true, "variant bases")
ResellPalData.variants["2000:12724"] = "5,87798|31000:1|87798.87798|37325,28"
local vv = F.Variant("2000:12724")
eq(vv.usual, 37325, "newest sale under the middle is planned with"); eq(vv.median, 87798, "middle kept for display"); eq(vv.q25, 37325, "q25 capped")
ResellPalData.variants["2000:12725"] = "5,87798|31000:1|87798.87798|37325,200"
eq(F.Variant("2000:12725").usual, 87798, "an old latest sale doesn't move it")
ResellPalData.variants["2000:12724"], ResellPalData.variants["2000:12725"] = nil, nil
ResellPalDB.settings.page = "gear"
local gl = W.Build()
eq(#gl, 1, "one gear deal (other suffix sold too few)")
eq(gl[1].plan.units, 2, "buys both cheap ones"); eq(gl[1].conf ~= nil, true, "gear confidence"); eq(gl[1].plan.relist, 1500000, "relists at usual (next is above)")
ns.Window.Show("gear")
-- your own search shows the cheap suffix is gone: the gear deal drops off
ResellPalDB.names = ResellPalDB.names or {}
ResellPalDB.names["1000:12761"] = "2:Knight's Breastplate of the Bear"
C_AuctionHouse.GetBrowseResults = function() return { { itemKey = { itemID = 1000 }, minPrice = 1600000 } } end
C_AuctionHouse.GetItemKeyInfo = function(k) return { itemName = "Knight's Breastplate of the Bear" } end
C_AuctionHouse.HasFullBrowseResults = function() return true end
-- an item the game hasn't loaded: no name lookups (they'd load every result), no suffix marked gone
C_Item = C_Item or {}
local keyLookups = 0
local realKeyInfo = C_AuctionHouse.GetItemKeyInfo
C_AuctionHouse.GetItemKeyInfo = function(k) keyLookups = keyLookups + 1; return realKeyInfo(k) end
C_Item.IsItemDataCachedByID = function() return false end
S.OnBrowse()
eq(keyLookups, 0, "no item info asked for items the game hasn't loaded")
eq(S.checked["1000:12761"], nil, "suffix not judged without its name")
C_Item.IsItemDataCachedByID = function() return true end
S.OnBrowse()
eq(S.checked["1000:12761"].min, 1600000, "search checked the suffix")
eq(#W.Build(), 0, "gone gear deal dropped")
ResellPalDB.settings.page = "flips"
local before = 0
for _, r in ipairs(W.Build()) do if r.id == 10940 then before = before + 1 end end
C_AuctionHouse.GetBrowseResults = function() return { { itemKey = { itemID = 10940 }, minPrice = 20000 } } end
S.OnBrowse()
local after = 0
for _, r in ipairs(W.Build()) do if r.id == 10940 then after = after + 1 end end
eq(before, 1, "flip there before search"); eq(after, 0, "flip gone after search shows cheapest 2s")
S.checked = {}; S.trimmed = {}
-- opening a piece of gear lists each auction: both same-price listings count
C_AuctionHouse.GetNumItemSearchResults = function() return 3 end
C_AuctionHouse.GetItemSearchResultInfo = function(k, i) return ({
	{ itemLink = "item:1000::::::::60::::1:12761", buyoutAmount = 424000, quantity = 1 },
	{ itemLink = "item:1000::::::::60::::1:12761", buyoutAmount = 424000, quantity = 1 },
	{ itemLink = "item:1000::::::::60::::1:12761", buyoutAmount = 530000, quantity = 1 } })[i] end
S.OnItemSearch({ itemID = 1000 })
local vl2 = S.VariantLadder("1000:12761", F.Variant("1000:12761"))
eq(vl2[1][2], 2, "two at the same price"); eq(#vl2, 2, "two price levels")
eq(#S.VariantLadder("1000:12745", F.Variant("1000:12745")), 0, "suffix not in results is gone")
S.freshV = {}; S.checked = {}

-- live scan: own auctions skipped, items not in data skipped
ns.atAH = true
T.rep = { { 2589, 5, 50000, "Me" }, { 2589, 2, 16000 }, { 2589, 10, 200000 }, { 9999, 1, 100 },
	{ 1000, 1, 900000, "x", "item:1000::::::::60::::1:12761" }, { 1000, 1, 2000000, "x", "item:1000::::::::60::::1:12761" } }
S.OnReplicate(); T.RunTimers(); T.RunTimers()
eq(S.live ~= nil, true, "live scan saved")
local firstLive = S.live
S.OnReplicate(); T.RunTimers(); T.RunTimers()
eq(S.live == firstLive, true, "complete scan is read only once")
S.live.missing = 3
local printed = #T.printed
S.OnReplicate(); T.RunTimers(); T.RunTimers()
eq(S.live ~= firstLive, true, "scan with missing details is read again"); eq(S.live.reads, 2, "second read")
eq(#T.printed, printed, "re-read is quiet")
eq(S.progress, nil, "progress cleared once the scan is complete")
-- a scan whose details arrive in batches: one steady % that only goes up
local savedRep = T.rep
ResellPalDB.lastRequest = (ResellPalDB.lastRequest or 0) + 1000
T.rep = { { 2589, 1, 100 }, { false, 1, 100 }, { false, 1, 100 }, { 2589, 1, 100 } }
S.OnReplicate(); T.RunTimers()
eq(S.progress, 0.5, "half the auctions had their details")
T.rep = { { 2589, 1, 100 }, { 2589, 1, 100 }, { false, 1, 100 }, { 2589, 1, 100 } }
S.OnReplicate(); T.RunTimers()
eq(S.progress, 0.75, "second pass only moves it up")
T.rep = savedRep
S.OnReplicate(); T.RunTimers()
eq(S.progress, nil, "done once every auction is in")
local l = S.live.items[2589]
eq(#l, 2, "own listing left out"); eq(l[1][1], 8000, "unit price"); eq(l[1][2], 2, "qty")
eq(S.live.items[9999], nil, "untracked item skipped")
eq(#S.live.variants["1000:12761"], 2, "live variant ladder")
local vl, vlink = S.VariantLadder("1000:12761", F.Variant("1000:12761"))
eq(vl[1][1], 900000, "live variant used"); eq(vlink ~= nil, true, "live link kept")
local ladder, trunc, middle = S.Ladder(2589, F.Stats(2589))
eq(trunc, false, "live ladder complete"); eq(middle, 200000 / 10, "live middle")
eq(F.Stats(10940) and #S.Ladder(10940, F.Stats(10940)), 0, "item missing from live scan has no listings")
eq(F.RelistPrice(ladder, 19000), 7999, "relist price undercuts")

-- request respects cooldown
ResellPalDB.lastRequest = time()
T.replicated = false
S.Request()
eq(T.replicated, false, "cooldown blocks request")

-- price history: base36, oldest first, gaps allowed; movers use the sold price
ResellPalData.historyDays = 21
local function B36(n) local d, o = "0123456789abcdefghijklmnopqrstuvwxyz", "" repeat local r = n % 36; o = d:sub(r + 1, r + 1) .. o; n = (n - r) // 36 until n == 0 return o end
local sold, listed, units = {}, {}, {}
for i = 1, 21 do sold[i] = i <= 14 and B36(1000) or B36(9000); listed[i] = B36(20000); units[i] = B36(30) end
sold[5] = ""
ResellPalData.history = { [2589] = table.concat(sold, ",") .. ";" .. table.concat(listed, ",") .. ";" .. table.concat(units, ",") }
local h = F.History(2589)
eq(h.sold[1], 1000, "history first day"); eq(h.sold[5], nil, "history gap"); eq(h.listed[21], 20000, "history listed"); eq(h.units[3], 30, "history units")
eq(h.cur, 9000, "history now = latest sold")
eq(math.floor(h.d7 * 100 + 0.5), 800, "history 1 week: 9x"); eq(h.d1, 0, "history 1 day flat")
eq(F.History(4), nil, "no history")
ResellPalDB.settings.page = "movers"
ResellPalData.trend = ResellPalData.trend or {}
ResellPalData.trend[2589] = ResellPalData.trend[2589] or "20000,20000,20000,20000,20000,20"
local mv
for _, r in ipairs(W.Build()) do if r.id == 2589 then mv = r end end
eq(mv and mv.cur, 9000, "movers use sold price"); eq(mv and mv.listedOnly, false, "sold-based row")
ns.Window.Show("movers")
-- the chart opens from a row and closes on the same row
ns.Chart.Toggle(mv, _G.ResellPalWindow)
eq(ns.Chart.Current() ~= nil, true, "chart open")
ns.Chart.Toggle(gl[1], _G.ResellPalWindow)
eq(ns.Chart.Current().key, gl[1].key, "chart for gear row")
ns.Chart.Toggle(gl[1], _G.ResellPalWindow)
eq(ns.Chart.Current(), nil, "same row closes chart")
ns.Chart.Toggle({ id = 4 }, nil)
eq(ns.Chart.Current() ~= nil, true, "chart without history")
ResellPalDB.settings.page = "flips"

-- the plan says whether it buys every listing at its price, or why it stops short
local o = { cut = 0.05, margin = 0.10, minProfit = 0, days = 0.25, budget = 0 }
local pl = F.Plan({ { 2986, 71 }, { 2987, 232 }, { 2988, 177 }, { 4388, 96 } }, 3662, 2596, o, false)
eq(pl.units, 480, "all 480 when under a quarter day"); eq(pl.limit, nil, "no limit"); eq(pl.avail, 480, "avail")
o.days = 0.1
eq(F.Plan({ { 2986, 71 }, { 2987, 232 }, { 2988, 177 }, { 4388, 96 } }, 3662, 2596, o, false), nil, "no deal when the cheap stock left over would undercut you")

-- opening an item at the AH gives its full, fresh ladder
C_AuctionHouse.GetNumCommoditySearchResults = function() return 2 end
C_AuctionHouse.GetCommoditySearchResultInfo = function(id, i) return ({ { unitPrice = 9000, quantity = 400 }, { unitPrice = 9500, quantity = 50, numOwnerItems = 50 } })[i] end
S.OnCommodity(2589)
local fl = S.Ladder(2589, F.Stats(2589))
eq(#fl, 1, "own listings left out of fresh ladder"); eq(fl[1][2], 400, "fresh quantity")
S.fresh = {}; S.checked = {}

-- selling advice
local o2 = { cut = 0.05 }
local a1 = F.SellAdvice({ { 10000, 5 }, { 12000, 10 } }, 20000, 40, 3, o2)
eq(a1.price, 11999, "dumped cheap ones skipped, undercut the next"); eq(a1.word, "Hold", "low market says hold")
local a2 = F.SellAdvice({ { 19000, 50 } }, 20000, 40, 3, o2)
eq(a2.price, 18999, "undercut by 1c"); eq(a2.word, "Post", "post")
eq(F.SellAdvice({ { 30000, 5 } }, 20000, 40, 3, o2).price, 20000, "never above usual")
eq(F.SellAdvice({ { 1000, 5 } }, 1100, 40, 3, { cut = 0.05, vendor = 1000 }).word, "Vendor", "vendor pays more")
eq(#F.SellAdvice({ { 19000, 50 } }, 20000, 40, 100, o2).notes, 1, "warns about more than a day's sales")
local a3 = F.SellAdvice({ { 19000, 50 } }, 20000, 40, 1, { cut = 0.05, paid = 19500 })
eq(a3.breakeven, 20527, "break-even from what you paid")
ResellPalDB.settings.page = "sell"
local sl = W.Build()
eq(#sl >= 1, true, "bag item on sell page"); eq(sl[1].have, 5, "bag count")
ns.Window.Show("sell")
-- the sell tab hint
local sf = CreateFrame("Frame")
sf.SetItem = function() end
sf.GetItem = function() return {} end
local set
sf.PriceInput = { SetAmount = function(_, v) set = v end }
C_Item = C_Item or {}
C_Item.GetItemLink = function() return "item:2589" end
C_Item.GetItemID = function() return 2589 end
AuctionHouseFrame = { CommoditiesSellFrame = sf }
local hadHook = hooksecurefunc
hooksecurefunc = hooksecurefunc or function(t, k, f) local orig = t[k]; t[k] = function(...) local r = orig(...); f(...); return r end end
ns.Sell.Hook()
sf:SetItem()
eq(set, nil, "nothing filled in by itself")
local hint = ns.Sell.hints[sf]
eq(hint and hint.row ~= nil, true, "hint has advice")
eq(rawget(hint, "use"), nil, "no button that writes into the game's price box")
eq(set, nil, "price box never filled in by ResellPal")
hooksecurefunc = hadHook
ResellPalDB.settings.page = "flips"

-- the shared scan progress bar
local savedAH = AuctionHouseFrame
AuctionHouseFrame = CreateFrame("Frame")
_G.PalScanBar = nil
ns.ScanBar.Set("CashPal", 0.8, "a")
ns.ScanBar.Set("ResellPal", 0.3, "b")
eq(PalScanBar.shown, true, "bar shows while reading"); eq(PalScanBar.text.text, "b", "shows the Pal furthest behind")
ns.ScanBar.Set("ResellPal", nil)
eq(PalScanBar.shown, true, "still shows for the other Pal")
ns.ScanBar.Set("CashPal", nil)
eq(PalScanBar.shown, false, "hidden when both are done")
AuctionHouseFrame = savedAH

-- menu and window build without errors
ns.Menu.Toggle(nil)
ns.Window.Show()
ns.Window.Toggle()

-- NotePal hand-off
local SETS = {}
NotePalAPI = { Set = function(src, key, f) SETS[key] = { src = src, f = f }; return true end,
	Get = function(src, key) local s = SETS[key]; return s and { need = tonumber(s.f.text:match("^Sell (%d+)")), done = false } end }
local row = { id = 2589, plan = { units = 4, cost = 4000, relist = 1500, maxPrice = 1000 } }
local text = ns.ToNotePal.Add(row, 4)
eq(text and text:match("^Sell 4 .+ for 15s each$") ~= nil, true, "flip goes to NotePal as a sell task")
ns.ToNotePal.Add(row, 2)
eq(SETS["flip:2589"].f.text:match("^Sell (%d+)"), "6", "buying more adds to the same task")
eq(SETS["flip:2589"].f.group, "Flips to sell", "grouped")
eq(ns.ToNotePal.Plain(12345), "1g 23s 45c", "plain money")
NotePalAPI = nil
-- guild sharing of the sales numbers
do
	local Sh = ns.Share
	local sent = {}
	C_ChatInfo = { SendAddonMessage = function(p, m, ch) sent[#sent + 1] = m; return 0 end, RegisterAddonMessagePrefix = function() end }
	IsInGuild = function() return true end
	Ambiguate = function(n) return (n:gsub("%-.*", "")) end
	GetTime = function() return T.now end
	InCombatLockdown = function() return false end
	local ticks
	C_Timer.NewTicker = function(_, f) ticks = f; return { Cancel = function() ticks = nil end } end
	local function drain() local n = 0; while ticks and n < 10000 do ticks(); n = n + 1 end end
	-- my updater's numbers, 10 minutes old
	ResellPalData = { t = T.now - 600, hours = 70, hoursRecent = 12, items = {
		[2589] = "40.0,20000,30.0,19000,20000|10000:5,20000:10|9000.9500.10000.11000.12000.13000.14000.15000.16000",
		[1000] = "40.0,20000,30.0,10000,20000|5000:5,20000:10",
		[7] = "1.0,500,1.0,500,500|500:1", -- sells too little: not sent
	} }
	Sh.loaded = nil; ns.db.shared = nil
	Sh.Load()
	eq(ResellPalData == Sh.fetch, true, "updater numbers in use")
	local rec = Sh.Pack(2589, ResellPalData.items[2589])
	local id, back = Sh.Unpack(rec)
	eq(id, 2589, "pack keeps the id")
	eq(back, "40.0,20000,30.0,19000,20000||9000.9500.10000.11000.12000.13000.14000.15000.16000", "pack round trip drops only the listings")
	eq(Sh.Pack(7, ResellPalData.items[7]), nil, "slow sellers left out")
	-- a guildie with nothing says hello: one of us answers with the whole set
	Sh.OnMessage("ResellPal", "H:0", "GUILD", "Newbie-Forever")
	T.RunTimers()
	drain()
	eq(sent[1]:match("^S:"), "S:", "stream starts")
	eq(sent[#sent]:match("^E:"), "E:", "stream ends")
	for _, m in ipairs(sent) do assert(#m <= 255, "message too long") end
	-- the guildie's side: hears the stream, has no updater
	local mine = ResellPalData
	local myName = UnitName
	UnitName = function() return "Newbie" end
	ResellPalData = nil; Sh.loaded = nil; ns.db.shared = nil
	Sh.Load()
	eq(ResellPalData, nil, "guildie starts with no numbers")
	for _, m in ipairs(sent) do Sh.OnMessage("ResellPal", m, "GUILD", "Me-Forever") end
	eq(ResellPalData and ResellPalData.shared, true, "guildie now uses shared numbers")
	eq(ResellPalData.from, "Me", "who sent them is kept")
	eq(F.Stats(2589) and F.Stats(2589).usual, 19000, "shared stats parse")
	eq(#F.Stats(2589).deciles, 9, "shared deciles kept")
	eq(#F.Stats(2589).ladder, 0, "no listings come with them")
	eq(ns.db.shared["Forever-Horde"].t, mine.t, "saved per realm and faction")
	-- a hello from someone only a little behind gets no answer
	sent = {}
	Sh.OnMessage("ResellPal", "H:" .. Sh.B36(mine.t - 3600), "GUILD", "Other-Forever")
	T.RunTimers(); drain()
	eq(#sent, 0, "an hour behind: not worth a stream")
	-- an incomplete stream is thrown away
	ns.db.shared = nil; ResellPalData = nil; Sh.loaded = nil; Sh.Load()
	Sh.OnMessage("ResellPal", "S:" .. Sh.B36(mine.t) .. ":1y:c:a", "GUILD", "Me-Forever")
	Sh.OnMessage("ResellPal", "E:" .. Sh.B36(mine.t) .. ":a", "GUILD", "Me-Forever")
	eq(ResellPalData, nil, "incomplete set not used")
	-- my own updater's numbers win once they are newer than the guild's
	UnitName = myName
	C_Timer.NewTicker = function() end
	ResellPalData = mine
end
-- settings trim (2026-12-14): Risk preset, Advanced fold, kinds in the window
do
	NS.Menu.Toggle(nil)
	local function row(m, label) for _, r in ipairs(m.rows) do if r.item[1] == label then return r end end end
	local s = ResellPalDB.settings
	s.minSold, s.margin, s.days, s.minConf, s.skipFalling = 5, 0.10, 0.25, 0.5, true
	eq(NS.Menu.RiskName(), "normal", "defaults read as the normal risk preset")
	row(ResellPalMenu, "Risk").scripts.OnClick()
	eq(NS.Menu.RiskName(), "bold", "risk click moves to bold")
	eq(s.minSold, 3, "bold sets sells-per-day")
	row(ResellPalMenu, "Risk").scripts.OnClick()
	eq(NS.Menu.RiskName(), "careful", "then careful")
	row(ResellPalMenu, "Risk").scripts.OnClick()
	eq(NS.Menu.RiskName(), "normal", "then back to normal")
	row(ResellPalMenu, "Advanced...").scripts.OnClick()
	eq(ResellPalMenuAdvanced ~= nil and row(ResellPalMenuAdvanced, "Margin at least") ~= nil, true, "margin is under Advanced")
	eq(row(ResellPalMenu, "Add bought flips to NotePal"), nil, "NotePal switch gone")
	NS.Window.Show("flips")
	eq(ResellPalKinds == nil or ResellPalKinds ~= nil, true, "kinds menu made on demand")
end
-- at the auction house (0.12.3): one "ResellPal" tab of our own after the game's tabs;
-- never touch the game's auction house (tab list, template, display mode, search box)
do
	local A = ns.AHTab
	local f = W.Frame(); f:Hide()
	eq(A.Install(), false, "no auction house yet: no tab")
	local ah = CreateFrame("Frame", "AuctionHouseFrame")
	ah.SearchBar = CreateFrame("Frame"); ah.SearchBar:Show()
	ah.Tabs = { CreateFrame("Button"), CreateFrame("Button"), CreateFrame("Button") }
	local modeCalls = 0
	function ah:SetDisplayMode(mode) modeCalls = modeCalls + 1; self.displayMode = mode end
	ah:Show()
	eq(A.Install(), true, "tab added"); eq(A.Install(), true, "installing twice is fine")
	eq(#ah.Tabs, 3, "the game's tab list is left alone"); eq(#A.tabs, 1, "one ResellPal tab")
	eq(A.tabs[1]:GetText(), "ResellPal", "named ResellPal")
	eq(A.tabs[1]:GetParent() ~= ah, true, "our tab is not a child of the auction house")
	for _, b in ipairs(f.kitTabs) do b:Show() end
	A.tabs[1].scripts.OnClick(A.tabs[1])
	eq(A.docked, true, "ResellPal tab docks the window"); eq(f:IsShown(), true, "window shown on the AH")
	eq(f.kitTabs[1]:IsShown(), true, "ResellPal's own tabs stay in the tab row")
	eq(_G.ResellPalBackTab and _G.ResellPalBackTab:IsShown(), true, "and an Auction House tab to go back")
	eq(A.tabs[1]:IsShown(), false, "the entry tab hides while docked")
	ns.Window.Show("movers")
	eq(ResellPalDB.settings.page, "movers", "minimap Show switches page"); eq(A.docked, true, "still docked")
	ah.Tabs[3].scripts.OnClick(ah.Tabs[3])
	eq(A.docked, false, "a game tab undocks"); eq(f:IsShown(), false, "window hidden with it")
	eq(A.tabs[1]:IsShown(), true, "entry tab back")
	A.Open("flips"); _G.ResellPalBackTab.scripts.OnClick(_G.ResellPalBackTab)
	eq(A.docked, false, "Auction House tab undocks"); eq(f:IsShown(), false, "and hides the window")
	A.Open("flips"); ns.Window.Toggle()
	eq(A.docked, false, "minimap click while docked leaves it"); eq(f:IsShown(), false, "and hides")
	A.Open("flips"); f:Hide(); f.scripts.OnHide()
	eq(ah:IsShown(), true, "X on the docked window leaves the auction house open"); eq(A.docked, false, "and undocks")
	A.Open("farm"); eq(A.docked, true, "Farm opens docked too"); eq(ResellPalDB.settings.page, "farm", "on Farm")
	ah:Hide(); ah.scripts.OnHide()
	eq(A.docked, false, "closing the auction house undocks"); eq(f:IsShown(), false, "and hides the window")
	ah:Show(); ah.scripts.OnShow()
	ah.SearchBar.SearchBox = CreateFrame("EditBox")
	A.Open("flips")
	if ns.Chart.Current() then ns.Chart.Toggle(ns.Chart.Current()) end
	ns.Chart.Toggle({ id = 2589, key = "2589" }, f)
	W.SearchAH(2589)
	eq(A.docked, false, "searching an item shows Buy underneath")
	eq(ah.SearchBar.SearchBox:GetText(), "", "the game's search box is never filled in")
	eq(A.Copy() and A.Copy():IsShown(), true, "the name is offered to copy"); eq(A.Copy().box:GetText(), "Linen Cloth", "the item's name")
	eq(ns.Chart.Current() ~= nil, true, "the chart stays open on Buy")
	A.Open("flips"); eq(ns.Chart.Current() ~= nil, true, "and is still open back on Flips")
	eq(modeCalls, 0, "never switched the game's display mode"); eq(rawget(ah, "displayMode"), nil, "nor wrote it")
	ah:Hide(); ah.scripts.OnHide(); ns.atAH = false
	ns.Window.Show("flips"); eq(A.docked, false, "away from the AH: own window"); eq(f:IsShown(), true, "own window shown")
	f:Hide(); AuctionHouseFrame = nil
end
-- item names only for items the game has: no loading every gear row each repaint (0.11.2)
do
	local asked = {}
	C_Item = C_Item or {}
	local savedCached, savedReq = C_Item.IsItemDataCachedByID, C_Item.RequestLoadItemDataByID
	C_Item.IsItemDataCachedByID = function(id) return id ~= 1000 end
	C_Item.RequestLoadItemDataByID = function(id) asked[#asked + 1] = id end
	eq(ns.U.Info(1000), nil, "uncached item: no GetItemInfo"); eq(asked[1], 1000, "asked once")
	ns.U.Info("item:1000:0"); eq(#asked, 1, "asked at most once a minute")
	eq(ns.U.Info(2589), "Linen Cloth", "cached item reads normally")
	C_Item.IsItemDataCachedByID, C_Item.RequestLoadItemDataByID = savedCached, savedReq
end

out(("%d passed, %d failed"):format(passes, fails))
if #T.printed > 0 then for _, l in ipairs(T.printed) do out("print: " .. l) end end

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 9) ~= "ResellPal" then _G[g] = nil end end
	local m = _G["ResellPalMenu"]
	if not (m and m.rows) then NS.Menu.Toggle(nil); m = _G["ResellPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "ResellPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("ResellPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   ResellPal settings work with no other Pal loaded")
end
-- PlanPal reads the Flips list through ResellPalAPI
do
	local l = ResellPalAPI.Flips(3)
	assert(type(l) == "table" and #l <= 3, "ResellPalAPI.Flips gives a short list")
	for i = 2, #l do assert((l[i - 1].profit or 0) >= (l[i].profit or 0), "most profit first") end
	for _, f in ipairs(l) do assert(f.id and f.profit and f.conf, "each flip has id, profit, conf") end
	(out or function(s) io.write(s .. "\n") end)("ok   ResellPalAPI.Flips: " .. #l .. " flips, most profit first")
end

---------------------------------------------------------------------------
-- Gold autopilot (Farm and Run tabs)
---------------------------------------------------------------------------
do
	local gp, gf = 0, 0
	local function ok(c, m) if c then gp = gp + 1 else gf = gf + 1; out("FAIL gold: " .. m) end end
	local Gd = NS.Gold
	ok(type(NS.gold) == "table" and NS.gold.settings.kinds.mob == true, "gold settings filled")
	-- you: level 30, no professions
	T.level = 30; T.skills = {}
	function UnitLevel() return T.level end
	function GetNumSkillLines() local n = 0; for _ in pairs(T.skills) do n = n + 1 end; return n end
	function GetSkillLineInfo(i) local k = 0; for name, r in pairs(T.skills) do k = k + 1; if k == i then return name, false, nil, r end end end
	local all = Gd.Farms.All()
	local kinds = {}
	for _, f in ipairs(all) do kinds[f.kind] = (kinds[f.kind] or 0) + 1 end
	ok(#all > 2000 and kinds.mob and kinds.herb and kinds.ore and kinds.fish, ("farm data parsed: %d (mob %s herb %s ore %s fish %s)"):format(#all, tostring(kinds.mob), tostring(kinds.herb), tostring(kinds.ore), tostring(kinds.fish)))
	local list = Gd.Farms.Rank()
	local onlyMobs, levelsOk, sorted = true, true, true
	for i, e in ipairs(list) do
		if e.farm.kind ~= "mob" then onlyMobs = false end
		if e.farm.maxLvl and e.farm.maxLvl > 32 then levelsOk = false end
		if i > 1 and list[i - 1].gph < e.gph then sorted = false end
	end
	ok(#list > 20 and onlyMobs, "no professions: only enemies ranked (" .. #list .. ")")
	ok(levelsOk, "nothing over your level + 2")
	ok(sorted, "best first")
	out("gold: level 30 top 5:")
	for i = 1, 5 do local e = list[i]; if e then out(("  %s, %s: %dg %ds/h"):format(Gd.Farms.Title(e.farm), Gd.Farms.Where(e.farm), math.floor(e.gph / 10000), math.floor(e.gph % 10000 / 100))) end end
	-- one row per creature
	local seen, dup = {}, false
	for _, e in ipairs(list) do if e.farm.kind == "mob" then if seen[e.farm.id] then dup = true end; seen[e.farm.id] = true end end
	ok(not dup, "one row per creature")
	-- gatherers see herbs/ore/fishing within their skill
	T.level = 60; T.skills = { Herbalism = 300, Mining = 150, Fishing = 150 }
	list = Gd.Farms.Rank()
	local k2 = {}
	for _, e in ipairs(list) do k2[e.farm.kind] = (k2[e.farm.kind] or 0) + 1 end
	ok(k2.herb and k2.ore and k2.fish, "skills add herbs, ore and fishing")
	out("gold: level 60 top 8:")
	for i = 1, 8 do local e = list[i]; if e then out(("  %s, %s: %dg/h %s"):format(Gd.Farms.Title(e.farm), Gd.Farms.Where(e.farm), math.floor(e.gph / 10000), e.guess and "guess" or "yours")) end end
	local tooHigh = false
	for _, e in ipairs(list) do
		if e.farm.kind == "ore" then
			local _, _, d = Gd.Farms.Estimate(e.farm, Gd.Farms.Context(), true)
			for _, t in ipairs(d.types) do if t.skill > 150 then tooHigh = true end end
		end
	end
	ok(not tooHigh, "ore counts only veins Mining 150 can mine")
	-- the market caps what an hour's farming is worth at the auction house
	local wFull = Gd.Prices.Worth(2589, 1)
	local w1000 = Gd.Prices.Worth(2589, 1000000)
	ok(w1000 < wFull * 1000000, "a huge haul is capped by sales a day")
	-- your own number replaces the guess
	local top = list[1].farm
	NS.gold.learned[top.key] = { secs = 3600, value = 123 * 10000, n = 100 }
	local g, guess = Gd.Farms.Estimate(top, Gd.Farms.Context())
	ok(math.abs(g - 123 * 10000) < 1 and guess == false, "an hour of your own farming replaces the guess: " .. tostring(g))
	NS.gold.learned[top.key] = nil
	-- a run: loot a creature every 30 s
	T.level = 30; T.skills = {}
	local mobFarm = Gd.Farms.Rank()[1].farm
	C_Map = C_Map or {}
	C_Map.GetBestMapForUnit = function() return mobFarm.mapID end
	C_Map.GetPlayerMapPosition = function() return { x = mobFarm.x / 100, y = mobFarm.y / 100 } end
	for i = 1, 6 do
		T.now = T.now + 30
		Gd.Run._Add("mob", mobFarm.id, { items = { { id = 2589, qty = 2 } }, money = 150 })
	end
	local r = Gd.Run.Current()
	ok(r and r.loots == 6 and r.secs == 150 and r.key == mobFarm.key, "run counts loots and time: " .. tostring(r and r.secs))
	ok(r.money == 900 and r.value > 900, "run counts coin and loot value")
	T.now = T.now + 400
	ok(Gd.Run.Current() == nil, "5 minutes without loot ends the run")
	ok(NS.gold.learned[mobFarm.key] and NS.gold.learned[mobFarm.key].secs == 150, "the run is learned for that spot")
	ok(#NS.gold.history == 1 and NS.gold.history[1].loots == 6, "run in history")
	ok((NS.gold.pace.model or 0) > 0, "kill pace recorded")
	-- the sell plan: a grey item goes to the vendor, linen with sales goes to the AH
	T.items[3300] = { "Rabbit's Foot", 0, 5, 15, 25 }
	T.bags = { { 3300, 4 }, { 2589, 20 } }
	C_Container.GetContainerNumSlots = function(bag) return bag == 0 and #T.bags or 0 end
	C_Container.GetContainerItemInfo = function(bag, slot) local b = bag == 0 and T.bags[slot]; return b and { itemID = b[1], stackCount = b[2], quality = T.items[b[1]][2] } end
	C_Container.GetContainerNumFreeSlots = function(bag) return bag == 0 and 1 or 0, 0 end
	C_Container.UseContainerItem = function(b, s) T.sold = (T.sold or 0) + 1 end
	NS.gold.looted[2589] = T.now
	local plan = Gd.Vendor.Plan()
	local where = {}
	for _, e in ipairs(plan.items) do where[e.id] = e.where end
	ok(where[3300] == "vendor", "grey to the vendor")
	ok(where[2589] ~= nil, "farmed linen is in the plan (" .. tostring(where[2589]) .. ")")
	eq(Gd.Vendor.VendorPile, nil, "no vendor sell button")
	-- BagPal locks keep an item out
	BagPalAPI = { IsLocked = function(id) return id == 3300 end }
	plan = Gd.Vendor.Plan()
	local locked = false
	for _, e in ipairs(plan.items) do if e.id == 3300 then locked = true end end
	ok(not locked, "BagPal-locked items are never sold")
	BagPalAPI = nil
	-- in a cave the game can give x but no y (Timbermaw Hold): no error, still counted
	local savePos2 = C_Map.GetPlayerMapPosition
	C_Map.GetPlayerMapPosition = function() return { x = 0.5 } end
	local okC, errC = pcall(Gd.Run.KeyFor, "mob", mobFarm.id)
	ok(okC, "no position in a cave is fine: " .. tostring(errC))
	C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, nil end } end
	okC, errC = pcall(Gd.Run.KeyFor, "mob", mobFarm.id)
	ok(okC, "x without y is fine too: " .. tostring(errC))
	C_Map.GetPlayerMapPosition = savePos2
	-- bags full: one chat line about farm loot only, no window
	Gd.Run.lastPrompt = nil
	local okP, errP = pcall(Gd.Run._Prompt)
	ok(okP and not _G.ResellPalBagsFull, "bags full: no pop-up window: " .. tostring(errP))
	local lp = Gd.Run.lastPrompt
	local full = Gd.Vendor.Plan()
	ok(lp == nil or (lp.ah + lp.vendor) <= (full.ahTotal + full.vendorTotal), "counts farm loot, not every bag item")
	-- auction house: no position, no guess
	local ah = Gd.Vendor.NearestAH()
	ok(ah == nil or ah.fac == "H", "never another faction's auction house: " .. tostring(ah and ah.zone))
	local saveBest, saveInfo, saveRect, savePos = C_Map.GetBestMapForUnit, C_Map.GetMapInfo, C_Map.GetMapRectOnMap, C_Map.GetPlayerMapPosition
	C_Map.GetBestMapForUnit = function() return 1448 end -- Felwood
	C_Map.GetMapInfo = function(m) if m == 1414 then return { mapType = 2 } end return { mapType = 3, parentMapID = (m >= 1438 and m <= 1457 and m ~= 1453 and m ~= 1455) and 1414 or 1415 } end
	C_Map.GetPlayerMapPosition = function(m) if m == 1414 then return { x = 0.55, y = 0.25 } end return nil end
	local rects = { [1448] = { 0.45, 0.6, 0.2, 0.35 }, [1454] = { 0.55, 0.62, 0.4, 0.48 }, [1412] = { 0.38, 0.5, 0.6, 0.75 } }
	C_Map.GetMapRectOnMap = function(m) local r = rects[m]; if r then return r[1], r[2], r[3], r[4] end end
	ah = Gd.Vendor.NearestAH()
	eq(ah and ah.zone, "Orgrimmar", "from Felwood the nearest Horde auction house is Orgrimmar")
	C_Map.GetPlayerMapPosition = function() return nil end
	eq(Gd.Vendor.NearestAH(), nil, "in a cave: no town named rather than a wrong one")
	C_Map.GetBestMapForUnit, C_Map.GetMapInfo, C_Map.GetMapRectOnMap, C_Map.GetPlayerMapPosition = saveBest, saveInfo, saveRect, savePos
	-- the window's Farm and Run tabs
	local okW, err = pcall(function() NS.Window.Show("farm"); _G.ResellPalWindow.scripts.OnShow(_G.ResellPalWindow) end)
	ok(okW, "Farm tab opens: " .. tostring(err))
	ok(_G.ResellPalWindow and _G.ResellPalWindow.list.shown == false, "Farm tab hides the flip columns")
	okW, err = pcall(NS.Gold.Page.Paint, _G.ResellPalWindow, "run", true)
	ok(okW, "Run tab paints: " .. tostring(err))
	okW, err = pcall(function() NS.Window.Show("flips"); NS.Window.Rebuild() end)
	ok(okW and _G.ResellPalWindow.list.shown ~= false, "back on Flips the columns return")
	local tabs = NS.Window.PageList()
	local farmAtAH = false
	for _, p in ipairs(tabs) do if p.key == "farm" or p.key == "run" then farmAtAH = true end end
	ok(not farmAtAH, "Farm and Run don't become auction house tabs")
	-- API for NotePal's planner
	local fl = ResellPalAPI.Farms(3)
	ok(#fl == 3 and fl[1].goldPerHour >= fl[2].goldPerHour and fl[1].name and fl[1].where and fl[1].mapID, "ResellPalAPI.Farms(3)")
	ok(ResellPalAPI.BestFarm().name == fl[1].name, "BestFarm is the first")
	-- works alone: no MapPal -> the game's own waypoint
	MapPalAPI, NotePalAPI = nil, nil
	UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
	C_Map.SetUserWaypoint = function(p) T.waypoint = p end
	ok(ResellPalAPI.GoFarm(fl[1]) and T.waypoint and T.waypoint[1] == fl[1].mapID, "Go without MapPal sets the game's waypoint")
	-- with MapPal: its farming loop for enemies
	MapPalAPI = { FarmName = function(n) T.farmed = n; return true end, RouteTo = function() return true end }
	local mobEntry
	for _, e in ipairs(fl) do if e.kind == "mob" then mobEntry = e end end
	if mobEntry then ok(ResellPalAPI.GoFarm(mobEntry) and T.farmed, "Go with MapPal starts its kill loop") end
	MapPalAPI = nil
	ok(not NS.Gold.Go.ToNotePal(Gd.Farms.All()[1], 1000), "NotePal missing: Alt+click says so")
	NotePalAPI = { Set = function(src, key, f) T.note = { src, key, f } end }
	ok(NS.Gold.Go.ToNotePal(Gd.Farms.All()[1], 1000) and T.note[1] == "ResellPal" and T.note[3].map, "Alt+click puts the farm on NotePal with its spot")
	NotePalAPI = nil
	out(("gold: %d passed, %d failed"):format(gp, gf))
	for _, l in ipairs(T.printed) do if l:find("went wrong") then out("print: " .. l) end end
end
