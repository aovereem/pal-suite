-- The ResellPal window, in the game's own frame style, with tabs at the bottom:
--   Flips       items that sell every day, listed under their usual price right now
--   Gear deals  weapons and armor listed under what their exact suffix sells for
--   Movers      how prices moved over a day, a week and about 3 weeks
--   Sell        what's in your bags and what to post it at
--   Farm, Run   the gold autopilot (Gold*.lua): what to farm for the most gold an
--               hour, and what you really make (drawn by GoldPage.lua, not columns)
-- Each deal carries a confidence: the chance it sells at break-even or better within
-- about 2 days (see Flips.lua). Hover any row for the reasons in plain words.
local _, ns = ...
local U, F, S = ns.U, ns.F, ns.Scan
local W = {}
ns.Window = W

local ROWS, ROW_H, MAXCOLS = 15, 22, 8
local SLIM = 0.15 -- a return under 15% is flagged as slim

local MONEY = (ns.Kit and ns.Kit.MONEY_W or 108) + 10 -- a money column: gold, silver, copper lined up
local PAGES = {
	{
		key = "flips", tab = "Flips",
		blurb = "Items that sell every day, listed cheap right now. Buy them and relist at the price shown.",
		cols = { -- key, title, width, justify, tooltip, "money"
			{ "item", "Item", 200, "LEFT", "Click a row for its price chart." },
			{ "conf", "Confidence", 90, "LEFT", "How likely it sells at break-even or better within 2 days, from tests on past auctions." },
			{ "buy", "Buy", 70, "RIGHT", "How many to buy. \"all 89\": every listing up to the price. \"89 of 480\": ResellPal stops short on purpose (hover the row)." },
			{ "maxPrice", "Pay up to", MONEY, "RIGHT", "The most to pay for one.", "money" },
			{ "relist", "Relist at", MONEY, "RIGHT", "What to list each one at.", "money" },
			{ "profit", "Profit", MONEY, "RIGHT", "What you keep once they all sell, after the 5% cut. Grey when it's slim (under 15% of what you spend).", "money" },
			{ "perDay", "Sells/day", 62, "RIGHT", "How many sell a day." },
		},
		sorts = { conf = true, profit = true, perDay = true },
	},
	{
		key = "gear", tab = "Gear deals",
		blurb = "Gear listed under what its exact suffix (of the Bear, of Spirit...) sells for.",
		cols = {
			{ "item", "Item", 200, "LEFT", "Click a row for this suffix's sales." },
			{ "conf", "Confidence", 90, "LEFT", "How likely it resells at break-even or better within 4 days. Gear is riskier: the best score about 60%." },
			{ "buy", "Buy", 70, "RIGHT", "How many to buy." },
			{ "maxPrice", "Pay up to", MONEY, "RIGHT", "The most to pay for one.", "money" },
			{ "relist", "Relist at", MONEY, "RIGHT", "What to list it at.", "money" },
			{ "profit", "Profit", MONEY, "RIGHT", "What you keep once it sells, after the 5% cut.", "money" },
			{ "sold", "Sold/week", 62, "RIGHT", "How many of this suffix sell a week." },
		},
		sorts = { conf = true, profit = true, sold = true },
	},
	{
		key = "movers", tab = "Movers",
		blurb = "What things sold for, and how that changed. Click a row for its chart.",
		cols = {
			{ "item", "Item", 210, "LEFT", "Click a row for its price chart." },
			{ "cur", "Sold at", MONEY, "RIGHT", "The middle price it sold for on its latest day. Grey: no sales, so the middle listing instead.", "money" },
			{ "d1", "1 day", 62, "RIGHT", "Change against the day before. x2.5 means 2.5 times the price." },
			{ "d7", "1 week", 62, "RIGHT", "Change against a week ago." },
			{ "dOld", "3 weeks", 62, "RIGHT", "Change against the oldest day on record, up to 3 weeks ago." },
			{ "low", "Cheapest", MONEY, "RIGHT", "The cheapest listing now.", "money" },
			{ "perDay", "Sells/day", 62, "RIGHT", "How many sold a day this week." },
			{ "raid", "Raid", 44, "CENTER", "Raiders use it up every week." },
		},
		sorts = { cur = true, d1 = true, d7 = true, dOld = true, perDay = true },
	},
	{
		key = "sell", tab = "Sell",
		blurb = "What's in your bags and what to post it at. The auction house's Sell tab shows the same price.",
		cols = {
			{ "item", "Item", 200, "LEFT", "Click a row for its price chart." },
			{ "have", "Have", 50, "RIGHT", "How many are in your bags." },
			{ "word", "Advice", 62, "CENTER", "Post: go ahead. Hold: prices are low or falling. Vendor: the vendor pays more." },
			{ "price", "Post at", MONEY, "RIGHT", "Just under the cheapest listing, never above what it usually sells for.", "money" },
			{ "usual", "Usually sells", MONEY, "RIGHT", "What it usually sold for this week.", "money" },
			{ "value", "Worth", MONEY, "RIGHT", "What all of yours bring at the post price, after the 5% cut.", "money" },
			{ "perDay", "Sells/day", 62, "RIGHT", "How many sell a day." },
		},
		sorts = { have = true, price = true, perDay = true, value = true },
	},
	{ key = "farm", tab = "Farm", custom = true, cols = {}, sorts = {}, blurb = "" },
	{ key = "run", tab = "Run", custom = true, cols = {}, sorts = {}, blurb = "" },
}
local BY_KEY = {}
for i, p in ipairs(PAGES) do
	p.index = i; BY_KEY[p.key] = p
	p.colIndex = {}
	for j, c in ipairs(p.cols) do p.colIndex[c[1]] = j end
end

local frame, rows, list, offset = nil, {}, {}, 0

local function Set() return ns.db.settings end
local function Page() return BY_KEY[Set().page] or PAGES[1] end

local function Options()
	local s = Set()
	local budget = s.budget
	if budget == 0 then budget = (GetMoney and GetMoney()) or 0 end
	return { cut = s.cut, margin = s.margin, minProfit = s.minProfit, days = s.days, budget = budget }
end

local function Sorted(out, key, desc)
	table.sort(out, function(a, b)
		local x, y = a[key], b[key]
		if x == nil and y == nil then return a.id < b.id end
		if x == nil then return false end -- unknown always last
		if y == nil then return true end
		if x ~= y then if desc then return x > y else return x < y end end
		return a.id < b.id
	end)
	return out
end

local function SortOf(page)
	local s = Set()
	s.sorts = s.sorts or {}
	local cur = s.sorts[page.key]
	if not cur then cur = { key = page.key == "movers" and "d7" or (page.key == "sell" and "value" or "profit"), desc = true }; s.sorts[page.key] = cur end
	return cur
end

---------------------------------------------------------------------------
-- Building the lists
---------------------------------------------------------------------------

-- Gear scores run lower (the best gear deals resell about 6 times in 10), so its bar tops out at 40%.
local function Keep(r, s)
	local min = s.minConf or 0
	if r.key then min = math.min(min, 0.4) end
	return min <= 0 or r.conf >= min
end

function W.BuildFlips()
	local d = ResellPalData
	local out = {}
	if not (d and d.items) then return out end
	local s, o = Set(), Options()
	for id in pairs(d.items) do
		local st = F.Stats(id)
		if st and st.perDay >= s.minSold and s.kinds[F.Kind(id)] then
			local ladder, truncated, middle = S.Ladder(id, st)
			local falling = F.Falling(st, middle)
			local plan = not (s.skipFalling and falling) and F.Plan(ladder, st.usual, st.perDay, o, truncated)
			if plan then
				local conf, why = F.Confidence(plan, { perDay = st.perDay, deciles = st.deciles, soldWeek = st.soldWeek, falling = falling })
				local r = { id = id, st = st, plan = plan, low = ladder[1] and ladder[1][1], falling = falling, why = why,
					conf = conf, profit = plan.profit, roi = plan.profit / math.max(1, plan.cost), perDay = st.perDay }
				if Keep(r, s) then out[#out + 1] = r end
			end
		end
	end
	local so = SortOf(BY_KEY.flips)
	return Sorted(out, so.key, so.desc)
end

function W.BuildGear()
	local d = ResellPalData
	local out = {}
	if not (d and d.variants) then return out end
	local s, o = Set(), Options()
	o.days = 7 -- gear sells slowly: up to a week's sales of that suffix; the confidence says how risky that is
	for key in pairs(d.variants) do
		local v = F.Variant(key)
		if v and v.sold >= s.gearMinSold then
			-- sales were only seen while WoW ran: scale them up to a whole week
			local perWeek = v.sold * 168 / math.max(24, d.hours or 168)
			local ladder, link = S.VariantLadder(key, v)
			local plan = F.Plan(ladder, v.usual, perWeek / 7, o, false)
			if plan then
				local conf, why = F.GearConfidence(plan, { perWeek = perWeek, q25 = v.q25, usual = v.usual, q75 = v.q75 })
				local r = { id = tonumber(key:match("^(%d+)")), key = key, link = link, v = v, plan = plan, why = why, conf = conf,
					low = ladder[1] and ladder[1][1], profit = plan.profit, roi = plan.profit / math.max(1, plan.cost),
					sold = math.floor(perWeek + 0.5), perWeek = perWeek }
				if Keep(r, s) then out[#out + 1] = r end
			end
		end
	end
	local so = SortOf(BY_KEY.gear)
	return Sorted(out, so.key, so.desc)
end

-- What you own, from your bags, with the price to post it at.
function W.BuildSell()
	local out = {}
	local d = ResellPalData
	if not (d and d.items and C_Container and C_Container.GetContainerNumSlots) then return out end
	local held = {} -- key -> { id, key, link, count }
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.itemID and not info.isBound then
				local id = info.itemID
				local key = F.VariantBases()[id] and F.VariantKey(info.hyperlink)
				if key and not F.Variant(key) then key = nil end
				local k = key or id
				local h = held[k]
				if not h then h = { id = id, key = key, link = key and info.hyperlink, count = 0 }; held[k] = h end
				h.count = h.count + (info.stackCount or 1)
			end
		end
	end
	for _, h in pairs(held) do
		local r = W.SellRow(h.id, h.key, h.count, h.link)
		if r then out[#out + 1] = r end
	end
	local so = SortOf(BY_KEY.sell)
	return Sorted(out, so.key, so.desc)
end

-- One item's selling advice: also used by the hint at the auction house's Sell tab.
function W.SellRow(id, key, count, link)
	local cut = Set().cut
	local vendor = select(11, U.Info(link or id, id))
	local paid = ns.db.paid and ns.db.paid[id]
	if key then
		local v = F.Variant(key)
		if not v then return nil end
		local hours = ResellPalData.hours or 168
		local perWeek = v.sold * 168 / math.max(24, hours)
		local ladder, llink = S.VariantLadder(key, v)
		local a = F.SellAdvice(ladder, v.usual, perWeek / 7, count, { cut = cut, vendor = vendor, paid = paid and paid.avg })
		return { id = id, key = key, link = link or llink, v = v, a = a, have = count, price = a.price, low = a.low, usual = v.usual,
			perDay = perWeek / 7, word = a.word, value = a.net and a.net * count }
	end
	local st = F.Stats(id)
	if not st then return nil end
	local ladder, _, middle = S.Ladder(id, st)
	local a = F.SellAdvice(ladder, st.usual, st.perDay, count, { cut = cut, vendor = vendor, paid = paid and paid.avg, falling = F.Falling(st, middle) })
	return { id = id, st = st, a = a, have = count, price = a.price, low = a.low, usual = st.usual, perDay = st.perDay,
		word = a.word, value = a.net and a.net * count }
end

function W.BuildMovers()
	local d = ResellPalData
	local out = {}
	if not (d and d.trend) then return out end
	local s = Set()
	for id in pairs(d.trend) do
		local st, t = F.Stats(id), F.Trend(id)
		local h = F.History(id)
		if h and h.cur then t = { cur = h.cur, d1 = h.d1, d7 = h.d7, dOld = h.dOld, sold = true } end
		local raid = ns.RAID[id]
		if st and t and t.cur > 0 and st.perDay7 >= s.minSold and (s.moversRaid and raid or (not s.moversRaid and s.kinds[F.Kind(id)])) then
			local ladder = S.Ladder(id, st)
			out[#out + 1] = { id = id, st = st, t = t, raid = raid, low = ladder[1] and ladder[1][1],
				perDay = st.perDay7, cur = t.cur, d1 = t.d1, d7 = t.d7, dOld = t.dOld, listedOnly = not t.sold }
		end
	end
	local so = SortOf(BY_KEY.movers)
	return Sorted(out, so.key, so.desc)
end

function W.Build()
	local key = Page().key
	if Page().custom then return {} end
	if key == "movers" then return W.BuildMovers() end
	if key == "gear" then return W.BuildGear() end
	if key == "sell" then return W.BuildSell() end
	return W.BuildFlips()
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

local GREEN, ORANGE, RED, GREY = "|cff40ff40", "|cffffa040", "|cffff5050", "|cff9d9d9d"

local Kit = ns.Kit
local function StatusText()
	local d = ResellPalData
	if S.CheckStuck then S.CheckStuck() end
	if S.requested and not S.busy then return Kit.Color("gold", "Waiting for the auction house scan...") end
	if S.progress then return Kit.Color("gold", ("Reading the scan... %d%%"):format(math.floor(S.progress * 100))) .. Kit.Color("grey", "  prices change as it reads") end
	if S.live then return Kit.Fact(Kit.Color("good", "Live"), "your scan, " .. U.Ago(U.Now() - S.live.t), "label") end
	if not d then
		local got, n, who = ns.Share and ns.Share.Receiving()
		if got then return Kit.Color("gold", ("Getting sales numbers from %s... %d%%"):format(who, math.floor(got * 100 / math.max(1, n)))) end
		return Kit.Color("bad", "No sales numbers yet.") .. Kit.Color("grey", "  A guildie with ResellPal or the price updater sends them.")
	end
	if d.shared then
		return Kit.Fact(Kit.Color("gold", "Guild prices"), "from " .. tostring(d.from) .. ", " .. U.Ago(U.Now() - d.t), "label") .. Kit.Color("grey", "  Scan at the auction house for live prices.")
	end
	return Kit.Fact(Kit.Color("gold", "Hourly prices"), U.Ago(U.Now() - d.t), "label") .. Kit.Color("grey", "  Cheap ones may be gone: scan at the auction house.")
end

local function Pct(v)
	if not v then return GREY .. "-|r" end
	local p = math.floor(v * 100 + 0.5)
	local color = p >= 15 and GREEN or (p <= -15 and RED or "|cffcccccc")
	if v >= 1 then -- doubled or more: "x3.4" reads easier than "+240%"
		local x = v + 1
		return (x >= 10 and "%sx%.0f|r" or "%sx%.1f|r"):format(color, x)
	end
	return ("%s%+d%%|r"):format(color, p)
end

local function ConfText(c)
	local word, r, g, b = F.ConfidenceWord(c)
	return ("|cff%02x%02x%02x%d%%  %s|r"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), math.floor(c * 100 + 0.5), word)
end

local function VariantName(r)
	local str = r.link or F.VariantString(r.key)
	local name, _, quality = U.Info(str or r.id, r.id)
	if name then U.SavedName(r.key, name, quality) else name, quality = U.SavedName(r.key) end
	if not name then
		if str then PalTip.Ask(str) end -- once a minute at most: this list repaints every second
		local base, q, _, loaded = U.Item(r.id)
		if not loaded then return GREY .. "Loading name...|r", q end
		return base, q
	end
	return name, quality
end

local function SearchAH(id)
	if not id then return end
	local name = U.GetItemInfo(id)
	if not name then return end
	local ah = AuctionHouseFrame
	if not (ah and ah:IsShown()) then U.Print("open the auction house to search for " .. name); return end
	if ns.AHTab and ns.AHTab.docked then
		-- the search bar lives on the Buy tab; the open chart stays, under the auction house
		if ns.Chart and ns.Chart.Reanchor then ns.Chart.Reanchor(ah) end
		ns.AHTab.ToBuy()
	end
	-- never fill in or start the game's search ourselves (it taints the auction house):
	-- hand over the name, picked and ready to copy
	if not (ns.AHTab and ns.AHTab.CopyName(name)) then U.Print("search the auction house for " .. name) end
end

W.SearchAH = SearchAH

-- Why the confidence is what it is, as plus and minus points.
local function Reasons(r)
	local out, w = {}, r.why
	local function Add(good, text) out[#out + 1] = (good and (GREEN .. "+ ") or (ORANGE .. "- ")) .. text .. "|r" end
	local share = w.days
	if w.gear then
		if share <= 1 then Add(true, "You'd buy under a day's sales of this suffix")
		else Add(false, ("You'd buy about %.0f days' sales of this suffix"):format(share)) end
	elseif share <= 0.25 then Add(true, "You'd buy a small share of a day's sales")
	elseif share <= 0.5 then Add(true, "You'd buy under half a day's sales")
	else Add(false, ("You'd buy %s of sales: harder to sell them all fast"):format(share >= 1 and (("%.1f days"):format(share)) or "most of a day")) end
	if w.aboveShare and not w.gear then
		local n = math.floor(w.aboveShare * 10 + 0.5)
		Add(n >= 7, ("About %d in 10 of this week's sales were above your break-even"):format(n))
	elseif w.aboveShare then
		Add(w.aboveShare >= 1, w.aboveShare >= 1 and "Even its cheaper sales this week beat your break-even" or "Some of this week's sales were under your break-even")
	end
	if r.falling then Add(false, "Price is falling") elseif r.st then Add(true, "Price is holding steady") end
	local week = r.st and r.st.soldWeek or r.perWeek or 0
	if week < 20 then Add(false, ("Only %d sold this week: thin evidence"):format(math.floor(week + 0.5))) end
	if w.buffer > 0.35 then Add(false, "The margin looks unusually big: check the listings before you buy") end
	return out
end

-- Why a deal buys fewer than are listed at its price.
local function LimitText(p)
	if p.limit == "gold" then return "Stops at what your gold covers (Settings: Budget)." end
	if p.limit == "profit" then return "Buying more would mean relisting cheaper, for less profit." end
	local days = Set().days
	local share = days == 0.25 and "a quarter of a day's" or (days == 0.5 and "half a day's" or (days == 1 and "a day's" or (days .. " days'")))
	return ("Stops at %s sales (%d) so they resell fast. Change it in Settings: Buy at most."):format(share, p.cap or p.units)
end

local function Line(label, value) GameTooltip:AddDoubleLine(label, value, 0.8, 0.8, 0.8, 1, 1, 1) end
local function Grey(text) GameTooltip:AddLine(text, 0.62, 0.62, 0.62, true) end

local function ShowRowTip(row)
	local r = row.data
	if not r then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local str = r.key and (r.link or F.VariantString(r.key))
	if not (str and pcall(GameTooltip.SetHyperlink, GameTooltip, str)) then
		if GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.id) else GameTooltip:SetText(U.Item(r.id)) end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("ResellPal", 1, 0.82, 0)
	if r.plan then
		local p = r.plan
		Line("Buy", (p.limit and ("%d of %d"):format(p.units, p.avail) or ("all %d"):format(p.units)) .. ", up to " .. U.Money(p.maxPrice))
		if p.limit then GameTooltip:AddLine(LimitText(p), 1, 0.82, 0, true) end
		Line("You spend", U.Money(p.cost))
		Line("Relist at", U.Money(p.relist))
		Line("Break-even", U.Money(r.why.breakeven))
		Line("Profit", U.Money(p.profit) .. (r.roi < SLIM and Kit.Color("grey", "  slim") or ""))
		GameTooltip:AddLine(" ")
		local word, cr, cg, cb = F.ConfidenceWord(r.conf)
		GameTooltip:AddLine(("Confidence %d%%: %s"):format(math.floor(r.conf * 100 + 0.5), word), cr, cg, cb)
		Grey(("About %d in 10 deals like this sold at break-even or better within %s."):format(math.floor(r.conf * 10 + 0.5), r.key and "4 days" or "2 days"))
		for _, line in ipairs(Reasons(r)) do GameTooltip:AddLine(line, 1, 1, 1, true) end
		local c = S.checked[r.key or r.id]
		if c and (not S.live or c.t >= S.live.t) then
			GameTooltip:AddLine(Kit.Badge("best", "Still listed") .. Kit.Color("grey", " (your search, " .. U.Ago(U.Now() - c.t) .. ")"))
		elseif not S.live then
			GameTooltip:AddLine("From the hourly update: search to check it's still there.", 1, 0.63, 0.25, true)
		end
	elseif r.a then
		Line("Post at", U.Money(r.price))
		if r.a.net then Line("You get, after the cut", U.Money(r.a.net)) end
		Line("Cheapest now", U.Money(r.low))
		for _, n in ipairs(r.a.notes) do GameTooltip:AddLine((n.good and (GREEN .. "+ ") or (ORANGE .. "- ")) .. n.text .. "|r", 1, 1, 1, true) end
	else
		local st, t = r.st, r.t
		Line(r.listedOnly and "Listed at now" or "Sold at now", U.Money(t.cur))
		if t.d7 then Line("A week ago", U.Money(t.cur / (1 + t.d7))) end
		Line("Sells a day", ("%.0f"):format(st.perDay7))
	end
	local have = U.Count(r.id)
	if have > 0 and not r.a then Line("You have", have) end
	GameTooltip:AddLine(" ")
	Grey(r.key and "Click: this suffix's sales and a search button." or "Click: its price chart and a search button.")
	GameTooltip:Show()
end

local WORD = { Post = "good", Hold = "bad", Vendor = "gold", Unknown = "grey" }
local FILL = {
	flips = function(put, r)
		put("conf", ConfText(r.conf))
		-- a tick when your own search just confirmed the listing is still there
		local ck = S.checked[r.key or r.id]
		local ok = ck and ck.min and (not S.live or ck.t >= S.live.t)
		local p = r.plan
		put("buy", (ok and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. (p.limit and ("%d of %d"):format(p.units, p.avail) or ("all %d"):format(p.units)))
		put("maxPrice", p.maxPrice)
		put("relist", p.relist)
		put("profit", r.profit, r.roi < SLIM and "grey" or "good")
		put("perDay", r.perDay and ("%.0f"):format(r.perDay))
		put("sold", r.sold)
	end,
	movers = function(put, r)
		put("cur", r.cur, r.listedOnly and "grey" or "white")
		put("d1", Pct(r.d1))
		put("d7", Pct(r.d7))
		put("dOld", Pct(r.dOld))
		put("low", r.low)
		put("perDay", ("%.0f"):format(r.perDay))
		put("raid", r.raid and Kit.Color("gold", "raid") or "")
	end,
	sell = function(put, r)
		put("have", r.have)
		put("word", Kit.Color(WORD[r.word] or "grey", r.word))
		put("price", r.price, r.word == "Post" and "white" or "grey")
		put("usual", r.usual)
		put("value", r.value)
		put("perDay", r.perDay and (r.perDay < 1 and "<1" or ("%.0f"):format(r.perDay)))
	end,
}
FILL.gear = FILL.flips

local function Summary(page)
	if #list == 0 then return "" end
	local range = Kit.Fact("Showing", ("%d-%d of %d"):format(offset + 1, math.min(#list, offset + ROWS), #list))
	if page.key == "sell" then
		local total, post = 0, 0
		for _, r in ipairs(list) do if r.word == "Post" then post = post + 1; total = total + (r.value or 0) end end
		return range .. "    " .. Kit.Fact("Ready to post", post) .. "    " .. Kit.Fact("Worth", U.Money(total, true))
	end
	if page.key == "movers" then
		local up, down = 0, 0
		for _, r in ipairs(list) do
			if r.d7 and r.d7 >= 0.15 then up = up + 1 elseif r.d7 and r.d7 <= -0.15 then down = down + 1 end
		end
		return range .. "    " .. Kit.Fact("This week", Kit.Badge("up", up .. " up") .. "  " .. Kit.Badge("down", down .. " down"))
	end
	local high = 0
	for _, r in ipairs(list) do if r.conf >= 0.7 then high = high + 1 end end
	return range .. "    " .. Kit.Fact("High confidence", high)
end

-- An empty list says why, and what to do.
local EMPTY = {
	flips = { "No flips right now", "Scan at the auction house for live listings, or loosen the filters in Settings." },
	gear = { "No gear deals right now", "Scan at the auction house. Gear deals need the price updater: guild sharing doesn't carry them." },
	movers = { "No price history yet", "The price updater builds it while WoW runs. Guild sharing doesn't carry it." },
	sell = { "Nothing to sell here", "Nothing in your bags has auction house sales on record yet." },
}

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------

local function Paint()
	if not frame then return end
	local page = Page()
	frame.status:SetText(StatusText())
	frame.blurb:SetText(page.blurb)
	-- Farm and Run draw their own panel in the list area
	local custom = page.custom and ns.Gold and ns.Gold.Page
	frame.list:SetShown(not custom)
	for _, b in ipairs(frame.listButtons) do b:SetShown(not custom) end
	if custom then
		frame.empty:Hide()
		frame.raidOnly:Hide()
		if frame.scroll then frame.scroll:Hide() end
		U.Guard("the " .. page.tab .. " tab", ns.Gold.Page.Paint, frame, page.key, frame.goldForce)
		frame.goldForce = nil
		frame:SelectTab(page.key)
		return
	elseif ns.Gold and ns.Gold.Page then
		ns.Gold.Page.Hide()
	end
	frame.empty:Set(EMPTY[page.key][1], EMPTY[page.key][2])
	frame.empty:SetShown(#list == 0)
	for i = 1, ROWS do
		local row, r = rows[i], list[offset + i]
		row.data = r
		if r then
			local name, quality, icon = U.Item(r.id)
			if r.key then name, quality = VariantName(r) end
			local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
			row.icon:SetTexture(icon)
			if name:sub(1, 5) == "item " then name = GREY .. "Loading name...|r" end
			row.cells[1]:SetText((c and c.hex or "|cffffffff") .. name .. "|r")
			for j = 2, MAXCOLS do row.cells[j]:SetText(""); row.money[j]:Set(nil) end
			FILL[page.key](function(key, v, kind)
				local j = page.colIndex[key]
				if not j then return end
				if page.cols[j][6] == "money" then row.money[j]:Set(v, kind)
				else row.cells[j]:SetText(v == nil and Kit.Color("grey", "-") or tostring(v)); Kit.Paint(row.cells[j], kind or "white") end
			end, r)
			local sel = ns.Chart and ns.Chart.Current()
			if row.sel then row.sel:SetShown(sel and sel.id == r.id and sel.key == r.key and true or false) end
			row:Show()
		else
			row:Hide()
		end
	end
	frame.summary:SetText(Summary(page))
	local so = SortOf(page)
	for _, h in ipairs(frame.headers) do
		local on = h:IsShown() and h.key == so.key
		h.mark:SetShown(on)
		h.arrow:SetShown(on)
		if on then h.arrow:SetText(so.desc and "v" or "^") end
	end
	frame.raidOnly:SetShown(page.key == "movers")
	frame.raidOnly:SetChecked(Set().moversRaid and true or false)
	if frame.scroll then
		frame.scroll:SetMinMaxValues(0, math.max(0, #list - ROWS))
		frame.scroll.lock = true
		frame.scroll:SetValue(offset)
		frame.scroll.lock = false
		frame.scroll:SetShown(#list > ROWS)
	end
	frame:SelectTab(page.key)
end

-- Places the headers and row cells for the current page.
local function Layout()
	local cols = Page().cols
	local x = 0
	for i = 1, MAXCOLS do
		local c, h = cols[i], frame.headers[i]
		local lead = i == 1 and 26 or 0 -- room for the icon
		if c then
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", frame.list, "TOPLEFT", x, 0)
			h:SetSize(c[3] + lead, 18)
			h.text:ClearAllPoints()
			h.text:SetPoint("LEFT", lead + 2, 0)
			h.text:SetPoint("RIGHT", -12, 0)
			h.text:SetJustifyH(c[4])
			h.text:SetText(c[2])
			h.key, h.col = c[1], c
			h:Show()
		else
			h:Hide()
		end
		for _, row in ipairs(rows) do
			local t, m = row.cells[i], row.money[i]
			t:ClearAllPoints()
			m:ClearAllPoints()
			local money = c and c[6] == "money"
			if c and not money then
				t:SetPoint("LEFT", x + lead + 2, 0)
				t:SetWidth(c[3] - 12)
				t:SetJustifyH(c[4])
			end
			if money then m:SetPoint("RIGHT", row, "LEFT", x + c[3] - 10, 0) end
			t:SetShown(c and not money and true or false)
			m:SetShown(money and true or false)
		end
		if c then x = x + c[3] + lead end
	end
end

function W.Rebuild()
	if not (frame and frame:IsShown()) then return end
	list = W.Build()
	offset = math.max(0, math.min(offset, #list - ROWS))
	Paint()
end
W.Refresh = function() if frame and frame:IsShown() then Paint() end end

local function SetPage(key)
	Set().page = key
	offset = 0
	if frame then frame.goldForce = true end
	Layout()
	W.Rebuild()
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------

local function MakeFrame()
	local width = 0
	for _, p in ipairs(PAGES) do
		local w = 26
		for _, c in ipairs(p.cols) do w = w + c[3] end
		width = math.max(width, w)
	end
	local tabs = {}
	for _, p in ipairs(PAGES) do tabs[#tabs + 1] = { p.key, p.tab } end
	return Kit.Window({ name = "ResellPalWindow", title = "ResellPal", width = width + 48, height = 146 + ROWS * ROW_H,
		pos = Set, tabs = tabs, onTab = function(key) SetPage(key) end })
end

local function Button(parent, text, w, onClick, tip)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 22)
	b:SetText(text)
	b:SetScript("OnClick", function(self) U.Guard(text, onClick, self) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(text, 1, 1, 1)
		GameTooltip:AddLine(tip, nil, nil, nil, true); GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function Build()
	local f = MakeFrame()

	-- top: where the prices come from, and what this page is for
	f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.status:SetPoint("TOPLEFT", 16, -30)
	f.status:SetPoint("RIGHT", -16, 0)
	f.status:SetJustifyH("LEFT")
	f.blurb = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	Kit.Paint(f.blurb, "grey")
	f.blurb:SetPoint("TOPLEFT", 16, -48)
	f.blurb:SetPoint("RIGHT", -150, 0)
	f.blurb:SetJustifyH("LEFT")

	local ok, cb = pcall(CreateFrame, "CheckButton", nil, f, "UICheckButtonTemplate")
	if not ok then cb = CreateFrame("CheckButton", nil, f) end
	cb:SetSize(24, 24)
	cb:SetPoint("TOPRIGHT", -110, -42)
	cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetText("Raid items only")
	cb:SetScript("OnClick", function(self)
		Set().moversRaid = self:GetChecked() and true or false
		offset = 0
		W.Rebuild()
	end)
	f.raidOnly = cb

	-- the list, in the game's sunken panel
	f.inset = Kit.Inset(f)
	f.inset:SetPoint("TOPLEFT", 10, -66)
	f.inset:SetPoint("BOTTOMRIGHT", -10, 36)
	f.list = CreateFrame("Frame", nil, f.inset)
	f.list:SetPoint("TOPLEFT", 6, -4)
	f.list:SetPoint("BOTTOMRIGHT", -22, 4)
	f.headers = {}
	for i = 1, MAXCOLS do
		local h = CreateFrame("Button", nil, f.list)
		h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") -- gold, like the game's own column titles
		h.arrow = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		h.arrow:SetPoint("RIGHT", -2, 0)
		h.mark = h:CreateTexture(nil, "BACKGROUND")
		h.mark:SetAllPoints()
		h.mark:SetColorTexture(1, 0.82, 0, 0.12)
		local hl = h:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.06)
		h:SetScript("OnClick", function(self)
			local page = Page()
			if not page.sorts[self.key] then return end
			local so = SortOf(page)
			if so.key == self.key then so.desc = not so.desc else so.key, so.desc = self.key, true end
			offset = 0
			W.Rebuild()
		end)
		h:SetScript("OnEnter", function(self)
			local c = self.col
			GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(c[2], 1, 1, 1)
			GameTooltip:AddLine(c[5], nil, nil, nil, true)
			if Page().sorts[c[1]] then GameTooltip:AddLine("Click to sort.", 0.62, 0.62, 0.62, true) end
			GameTooltip:Show()
		end)
		h:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.headers[i] = h
	end
	local rule = f.list:CreateTexture(nil, "ARTWORK")
	rule:SetColorTexture(1, 0.82, 0, 0.35)
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 0, -19)
	rule:SetPoint("TOPRIGHT", 0, -19)

	for i = 1, ROWS do
		local row = CreateFrame("Button", nil, f.list)
		row:SetHeight(ROW_H)
		row:SetPoint("TOPLEFT", 0, -22 - (i - 1) * ROW_H)
		row:SetPoint("RIGHT", 0, 0)
		local hl = row:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 0.82, 0, 0.10)
		row.sel = row:CreateTexture(nil, "BACKGROUND", nil, 1)
		row.sel:SetAllPoints()
		row.sel:SetColorTexture(1, 0.82, 0, 0.18)
		row.sel:Hide()
		if i % 2 == 0 then
			local bg = row:CreateTexture(nil, "BACKGROUND")
			bg:SetAllPoints()
			bg:SetColorTexture(1, 1, 1, 0.035)
		end
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(ROW_H - 4, ROW_H - 4)
		row.icon:SetPoint("LEFT", 4, 0)
		row.cells, row.money = {}, {}
		for c = 1, MAXCOLS do
			local t = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			t:SetWordWrap(false)
			row.cells[c] = t
			row.money[c] = Kit.Money(row)
			row.money[c]:EnableMouse(false)
		end
		row:SetScript("OnClick", function(self) if self.data and ns.Chart then U.Guard("opening the chart", ns.Chart.Toggle, self.data, frame) end end)
		row:SetScript("OnEnter", ShowRowTip)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		rows[i] = row
	end

	-- a plain scroll bar on the right, plus the mouse wheel anywhere on the window
	local sc = CreateFrame("Slider", nil, f)
	sc:SetOrientation("VERTICAL")
	sc:SetWidth(14)
	sc:SetPoint("TOPRIGHT", f.inset, "TOPRIGHT", -6, -26)
	sc:SetPoint("BOTTOMRIGHT", f.inset, "BOTTOMRIGHT", -6, 6)
	sc:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
	sc:SetValueStep(1)
	sc:SetScript("OnValueChanged", function(self, v)
		if self.lock then return end
		offset = math.floor(v + 0.5)
		Paint()
	end)
	f.scroll = sc
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		offset = math.max(0, math.min(offset - delta * 3, #list - ROWS))
		Paint()
	end)

	f.empty = Kit.Empty(f.inset)

	-- bottom: what's shown, then the main action on the right (as in the game's own windows)
	f.summary = Kit.Footer(f)
	local scan = Button(f, "Scan Auction House", 150, function() S.Request() end,
		"Read every listing for live prices. The auction house must be open; the game allows one scan every 15 minutes.")
	scan:SetPoint("BOTTOMRIGHT", -10, 8)
	local settings = Button(f, "Settings", 90, function(self) ns.Menu.Toggle(self) end,
		"Filters, budget and how much to buy.")
	settings:SetPoint("RIGHT", scan, "LEFT", -6, 0)
	local kindItems = { { header = "Show in the list" } }
	for _, k in ipairs(F.KINDS) do
		kindItems[#kindItems + 1] = { k.label, function() return Kit.OnOff(Set().kinds[k.key]) end,
			function() Set().kinds[k.key] = not Set().kinds[k.key] end }
	end
	local kindMenu = Kit.Menu({ name = "ResellPalKinds", title = "Item kinds", width = 300, items = kindItems,
		after = function() offset = 0; W.Rebuild() end })
	local kinds = Button(f, "Item kinds", 90, function(self) kindMenu:Toggle(self) end,
		"Which kinds of item the flip list and Movers show: consumables, trade goods, recipes, gear...")
	kinds:SetPoint("RIGHT", settings, "LEFT", -6, 0)
	f.listButtons = { scan, settings, kinds }

	f:SetScript("OnShow", function() U.Guard("building the list", W.Rebuild) end)
	-- names and icons arrive a moment after the first look; status times tick on
	f:SetScript("OnUpdate", function(self, el)
		self.t = (self.t or 0) + el
		if self.t > 1 then self.t = 0; Paint() end
	end)
	frame = f
	Layout()
	f:Hide()
	return f
end

-- for AHTab.lua: the window, the pages, and switching page without opening it
function W.Frame() frame = frame or Build(); return frame end
function W.PageList()
	local out = {}
	for _, p in ipairs(PAGES) do
		if not p.custom then out[#out + 1] = { key = p.key, tab = p.tab, blurb = p.blurb } end -- Farm and Run stay off the auction house
	end
	return out
end
function W.SetPage(key)
	frame = frame or Build()
	if BY_KEY[key] and key ~= Page().key then Set().page = key; offset = 0; Layout() end
	W.Rebuild()
end

function W.Toggle()
	local A = ns.AHTab
	if A and A.docked then return A.ToBuy() end -- on the auction house: back to its Buy tab
	if A and A.Open(Page().key) then return end -- auction house open: show it as a tab there
	frame = frame or Build()
	frame:SetShown(not frame:IsShown())
end

function W.Show(page)
	if ns.AHTab and ns.AHTab.Open(page or Page().key) then return end
	frame = frame or Build()
	if page and BY_KEY[page] and page ~= Page().key then Set().page = page; offset = 0; Layout() end
	if frame:IsShown() then W.Rebuild() else frame:Show() end
end
