-- The ResellPal window, in the game's own frame style, with three tabs at the bottom:
--   Flips       items that sell every day, listed under their usual price right now
--   Gear deals  weapons and armor listed under what their exact suffix sells for
--   Movers      how prices moved over a day, a week and about 3 weeks
-- Each deal carries a confidence: the chance it sells at break-even or better within
-- about 2 days (see Flips.lua). Hover any row for the reasons in plain words.
local _, ns = ...
local U, F, S = ns.U, ns.F, ns.Scan
local W = {}
ns.Window = W

local ROWS, ROW_H, MAXCOLS = 15, 22, 8
local SLIM = 0.15 -- a return under 15% is flagged as slim

local PAGES = {
	{
		key = "flips", tab = "Flips",
		blurb = "Cheap listings of items that sell every day. Buy them, then relist at the price shown.",
		cols = { -- key, title, width, justify, tooltip
			{ "item", "Item", 210, "LEFT", "Click a row to see its price chart." },
			{ "conf", "Confidence", 92, "LEFT", "Chance it sells at break-even or better within about 2 days, from testing on past auction data." },
			{ "profit", "Profit", 82, "RIGHT", "What you keep once everything sells at the relist price, after the 5% auction house cut." },
			{ "roi", "Return", 70, "RIGHT", "Profit as a share of what you spend. Under 15% is marked slim: one undercut can eat it." },
			{ "buy", "Buy", 170, "RIGHT", "How many to buy, and the most to pay for one. \"all 89\" means every listing at or under that price; \"89 of 480\" means ResellPal stops short on purpose: hover the row to see why." },
			{ "relist", "Relist at", 82, "RIGHT", "Price each to list them at." },
			{ "perDay", "Sells/day", 70, "RIGHT", "How many sell a day." },
		},
		sorts = { conf = true, profit = true, roi = true, perDay = true },
	},
	{
		key = "gear", tab = "Gear deals",
		blurb = "Gear listed far under what its exact suffix (of the Bear, of Spirit...) sells for, often posted at the game's suggested price.",
		cols = {
			{ "item", "Item", 210, "LEFT", "The exact suffix. Click a row for its sales this week and a button to search the auction house." },
			{ "conf", "Confidence", 92, "LEFT", "Chance it resells at break-even or better within about 4 days, from testing on past gear deals. Gear is riskier: the best score about 60%." },
			{ "profit", "Profit", 82, "RIGHT", "What you keep once it sells at the relist price, after the 5% cut." },
			{ "roi", "Return", 70, "RIGHT", "Profit as a share of what you spend. Under 15% is marked slim." },
			{ "buy", "Buy", 170, "RIGHT", "How many to buy, and the most to pay for one. \"all 89\" means every listing at or under that price; \"89 of 480\" means ResellPal stops short on purpose: hover the row to see why." },
			{ "relist", "Relist at", 82, "RIGHT", "Price each to list them at." },
			{ "sold", "Sold/week", 70, "RIGHT", "How many of this exact suffix sell a week (scaled up from the hours the price updater watched)." },
		},
		sorts = { conf = true, profit = true, roi = true, sold = true },
	},
	{
		key = "movers", tab = "Movers",
		blurb = "What things sold for, and how that moved. Green went up, red went down. Click a row for its chart.",
		cols = {
			{ "item", "Item", 230, "LEFT", "Click a row to see its price chart." },
			{ "cur", "Sold at", 90, "RIGHT", "The middle price it actually sold for on its latest day of sales. Grey when there were no sales to go by and this is the middle listing price instead." },
			{ "d1", "1 day", 70, "RIGHT", "Change in sold price against the day before. x2.5 means 2.5 times the price." },
			{ "d7", "1 week", 70, "RIGHT", "Change in sold price against a week ago. x2.5 means 2.5 times the price." },
			{ "dOld", "~3 weeks", 70, "RIGHT", "Change in sold price against the oldest day on record, up to 3 weeks ago." },
			{ "low", "Lowest", 90, "RIGHT", "The cheapest listing now." },
			{ "perDay", "Sells/day", 70, "RIGHT", "How many sold a day over the last 7 days." },
			{ "raid", "Raid", 50, "CENTER", "Raiders use it up every week (flasks, potions, elixirs, food, their herbs)." },
		},
		sorts = { cur = true, d1 = true, d7 = true, dOld = true, perDay = true },
	},
	{
		key = "sell", tab = "Sell",
		blurb = "What's in your bags and what to post it at. At the auction house's Sell tab, ResellPal also shows this price with a button to use it.",
		cols = {
			{ "item", "Item", 210, "LEFT", "Click a row to see its price chart." },
			{ "have", "You have", 70, "RIGHT", "How many are in your bags." },
			{ "price", "Post at", 90, "RIGHT", "The price to post one at: just under the cheapest listing, never above what it usually sells for." },
			{ "low", "Lowest now", 90, "RIGHT", "The cheapest listing now (from your scan or search, else the hourly fetch)." },
			{ "usual", "Usually sells", 90, "RIGHT", "What it usually sold for this week." },
			{ "perDay", "Sells/day", 70, "RIGHT", "How many sell a day." },
			{ "word", "Advice", 70, "CENTER", "Post: go ahead. Hold: prices are low or falling now. Vendor: the vendor pays more. Hover a row for why." },
			{ "value", "Worth", 86, "RIGHT", "What all of yours would bring at the post price, after the 5% cut." },
		},
		sorts = { have = true, price = true, perDay = true, value = true },
	},
}
local BY_KEY = {}
for i, p in ipairs(PAGES) do p.index = i; BY_KEY[p.key] = p end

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
	local vendor = select(11, U.GetItemInfo(link or id))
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
	if key == "movers" then return W.BuildMovers() end
	if key == "gear" then return W.BuildGear() end
	if key == "sell" then return W.BuildSell() end
	return W.BuildFlips()
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

local GREEN, ORANGE, RED, GREY = "|cff40ff40", "|cffffa040", "|cffff5050", "|cff9d9d9d"

local function StatusText()
	local d = ResellPalData
	if S.CheckStuck then S.CheckStuck() end
	if (S.busy and not S.quiet) or S.requested then return "|cffffd100Scanning the auction house...|r" end
	if S.live then return GREEN .. "Live:|r listings from your scan " .. U.Ago(U.Now() - S.live.t) end
	if not d then
		local got, n, who = ns.Share and ns.Share.Receiving()
		if got then return ("|cffffd100Getting sales numbers from %s (guild): %d%%|r"):format(who, math.floor(got * 100 / math.max(1, n))) end
		return RED .. "No sales numbers yet.|r They come from a guildie running ResellPal, or from the price updater on a PC."
	end
	if d.shared then
		return ORANGE .. "Sales numbers from " .. tostring(d.from) .. " (guild), " .. U.Ago(U.Now() - d.t) .. ".|r Scan at the auction house for live listings."
	end
	return ORANGE .. "Listings from the hourly update, " .. U.Ago(U.Now() - d.t) .. ".|r Cheap ones may be gone: scan at the auction house for live listings."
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

local function ReturnText(roi)
	local p = math.floor(roi * 100 + 0.5)
	if roi < SLIM then return ORANGE .. p .. "% slim|r" end
	return p .. "%"
end

local function VariantName(r)
	local str = r.link or F.VariantString(r.key)
	local name, _, quality = U.GetItemInfo(str or r.id)
	if name then U.SavedName(r.key, name, quality) else name, quality = U.SavedName(r.key) end
	if not name then
		if str and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, str) end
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
	local sb = AuctionHouseFrame and AuctionHouseFrame:IsShown() and AuctionHouseFrame.SearchBar
	if not sb then U.Print("open the auction house to search for " .. name); return end
	sb.SearchBox:SetText('"' .. name .. '"') -- quotes: exact name only
	sb:StartSearch()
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
	if p.limit == "profit" then return "Stops here: buying more would mean relisting cheaper, for less profit overall." end
	local days = Set().days
	local share = days == 0.25 and "a quarter of a day's" or (days == 0.5 and "half a day's" or (days == 1 and "a day's" or (days .. " days'")))
	return ("Stops at %s sales (%d), so they resell fast. In tests, buying more than that sold far less surely. Change it in Settings: Buy at most."):format(share, p.cap or p.units)
end

local function ShowRowTip(row)
	local r = row.data
	if not r then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local str = r.key and (r.link or F.VariantString(r.key))
	if not (str and pcall(GameTooltip.SetHyperlink, GameTooltip, str)) then
		if GameTooltip.SetItemByID then GameTooltip:SetItemByID(r.id) else GameTooltip:SetText(U.Item(r.id)) end
	end
	GameTooltip:AddLine(" ")
	if r.plan then
		local p = r.plan
		GameTooltip:AddLine("ResellPal", 1, 0.82, 0)
		if p.limit then
			GameTooltip:AddDoubleLine("Buy", ("%d of the %d listed at or under %s"):format(p.units, p.avail, U.Money(p.maxPrice)), 1, 1, 1, 1, 1, 1)
			GameTooltip:AddLine(LimitText(p), 1, 0.82, 0, true)
		else
			GameTooltip:AddDoubleLine("Buy", ("all %d listed at or under %s"):format(p.units, U.Money(p.maxPrice)), 1, 1, 1, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("You spend", U.Money(p.cost), 1, 1, 1, 1, 1, 1)
		GameTooltip:AddDoubleLine("Relist at", U.Money(p.relist) .. " each", 1, 1, 1, 1, 1, 1)
		GameTooltip:AddDoubleLine("Break-even", U.Money(r.why.breakeven) .. " each", 1, 1, 1, 1, 1, 1)
		GameTooltip:AddDoubleLine("Profit if all sell", ("%s (%s)"):format(U.Money(p.profit), ReturnText(r.roi)), 1, 1, 1, 1, 1, 1)
		GameTooltip:AddLine(" ")
		local word, cr, cg, cb = F.ConfidenceWord(r.conf)
		GameTooltip:AddLine(("Confidence: %d%% (%s)"):format(math.floor(r.conf * 100 + 0.5), word), cr, cg, cb)
		GameTooltip:AddLine(("In tests on past auction data, about %d in 10 deals like this sold at break-even or better within %s.")
			:format(math.floor(r.conf * 10 + 0.5), r.key and "4 days" or "2 days"), 0.8, 0.8, 0.8, true)
		for _, line in ipairs(Reasons(r)) do GameTooltip:AddLine(line, 1, 1, 1, true) end
		if r.key then GameTooltip:AddLine("Gear resells far less surely than potions and herbs: in tests the best gear deals sold about 6 times in 10.", 0.8, 0.8, 0.8, true) end
		local c = S.checked[r.key or r.id]
		if c and (not S.live or c.t >= S.live.t) then
			GameTooltip:AddLine(("Checked against your search %s: still listed."):format(U.Ago(U.Now() - c.t)), 0.25, 1, 0.25, true)
		elseif not S.live then
			GameTooltip:AddLine(("These listings are from the hourly update, %s. Click the row and search to check: a deal that's gone drops off the list."):format(U.Ago(U.Now() - (ResellPalData and ResellPalData.t or 0))), 1, 0.63, 0.25, true)
		end
	else
		if r.a then
			GameTooltip:AddLine("ResellPal: selling", 1, 0.82, 0)
			GameTooltip:AddDoubleLine("Post one at", U.Money(r.price), 1, 1, 1, 1, 1, 1)
			if r.a.net then GameTooltip:AddDoubleLine("You get after the cut", U.Money(r.a.net), 1, 1, 1, 1, 1, 1) end
			GameTooltip:AddDoubleLine("Usually sells for", U.Money(r.usual), 1, 1, 1, 1, 1, 1)
			for _, n in ipairs(r.a.notes) do GameTooltip:AddLine((n.good and (GREEN .. "+ ") or (ORANGE .. "- ")) .. n.text .. "|r", 1, 1, 1, true) end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Click: its price chart.", 0.6, 0.6, 0.6, true)
			GameTooltip:Show()
			return
		end
		local st, t = r.st, r.t
		GameTooltip:AddLine("ResellPal", 1, 0.82, 0)
		GameTooltip:AddDoubleLine("Listed at now", U.Money(t.cur), 1, 1, 1, 1, 1, 1)
		if t.week > 0 then GameTooltip:AddDoubleLine("A week ago", U.Money(t.week), 1, 1, 1, 1, 1, 1) end
		if t.old > 0 then GameTooltip:AddDoubleLine(("%d days ago"):format(t.oldAge), U.Money(t.old), 1, 1, 1, 1, 1, 1) end
		GameTooltip:AddDoubleLine("Sold this week", ("%.0f a day, middle price %s"):format(st.perDay7, U.Money(st.usual7)), 1, 1, 1, 1, 1, 1)
	end
	local have = U.Count(r.id)
	if have > 0 then GameTooltip:AddDoubleLine("You have", have, 1, 1, 1, 1, 1, 1) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(r.key and "Click: this suffix's sales, and a button to search the auction house." or "Click: its price chart, and a button to search the auction house.", 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local FILL = {
	flips = function(c, r)
		c[2]:SetText(ConfText(r.conf))
		c[3]:SetText(U.Money(r.profit, true))
		c[4]:SetText(ReturnText(r.roi))
		-- a tick when your own search just confirmed the listing is still there
		local ck = S.checked[r.key or r.id]
		local ok = ck and ck.min and (not S.live or ck.t >= S.live.t)
		c[5]:SetText((ok and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. (r.plan.limit and ("%d of %d up to %s"):format(r.plan.units, r.plan.avail, U.Money(r.plan.maxPrice, true))
			or ("all %d up to %s"):format(r.plan.units, U.Money(r.plan.maxPrice, true))))
		c[6]:SetText(U.Money(r.plan.relist, true))
		c[7]:SetText(r.perDay and ("%.0f"):format(r.perDay) or r.sold)
	end,
	movers = function(c, r)
		c[2]:SetText(r.listedOnly and (GREY .. U.Money(r.cur, true) .. "|r") or U.Money(r.cur, true))
		c[3]:SetText(Pct(r.d1))
		c[4]:SetText(Pct(r.d7))
		c[5]:SetText(Pct(r.dOld))
		c[6]:SetText(U.Money(r.low, true))
		c[7]:SetText(("%.0f"):format(r.perDay))
		c[8]:SetText(r.raid and "|cffffd100raid|r" or "")
	end,
}
FILL.gear = FILL.flips
local WORD = { Post = GREEN, Hold = ORANGE, Vendor = "|cffffd100", Unknown = GREY }
FILL.sell = function(c, r)
	c[2]:SetText(r.have)
	c[3]:SetText(U.Money(r.price, true))
	c[4]:SetText(U.Money(r.low, true))
	c[5]:SetText(U.Money(r.usual, true))
	c[6]:SetText(r.perDay and (r.perDay < 1 and "<1" or ("%.0f"):format(r.perDay)) or "-")
	c[7]:SetText((WORD[r.word] or "") .. r.word .. "|r")
	c[8]:SetText(U.Money(r.value, true))
end

local function Summary(page)
	if #list == 0 then return "" end
	local range = ("Showing %d-%d of %d"):format(offset + 1, math.min(#list, offset + ROWS), #list)
	if page.key == "sell" then
		local total, post = 0, 0
		for _, r in ipairs(list) do if r.word == "Post" then post = post + 1; total = total + (r.value or 0) end end
		return ("%s  ·  %d ready to post, worth %s after the cut"):format(range, post, U.Money(total, true))
	end
	if page.key == "movers" then
		local up, down = 0, 0
		for _, r in ipairs(list) do
			if r.d7 and r.d7 >= 0.15 then up = up + 1 elseif r.d7 and r.d7 <= -0.15 then down = down + 1 end
		end
		return ("%s  ·  %d up 15%%+ this week, %d down"):format(range, up, down)
	end
	local high = 0
	for _, r in ipairs(list) do if r.conf >= 0.7 then high = high + 1 end end
	return ("%s  ·  %d with high confidence"):format(range, high)
end

local EMPTY = {
	flips = "No flips right now.\n\nScan at the auction house for live listings, or loosen the filters in Settings.",
	gear = "No gear deals right now.\n\nScan at the auction house for live listings. Gear deals need the price updater on your PC: guild sharing doesn't carry them.",
	movers = "No price history yet.\n\nThe price updater on a PC builds it while WoW runs. Guild sharing doesn't carry it.",
	sell = "Nothing in your bags sells at the auction house.\n\nItems show here once the price updater has seen them sell.",
}

---------------------------------------------------------------------------
-- Painting
---------------------------------------------------------------------------

local function Paint()
	if not frame then return end
	local page = Page()
	frame.status:SetText(StatusText())
	frame.blurb:SetText(page.blurb)
	frame.empty:SetText(EMPTY[page.key])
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
			FILL[page.key](row.cells, r)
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
	if PanelTemplates_SetTab then pcall(PanelTemplates_SetTab, frame, page.index) end
	for i, t in ipairs(frame.tabs) do if t.fallback then t:SetEnabled(i ~= page.index) end end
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
			local t = row.cells[i]
			t:ClearAllPoints()
			if c then
				t:SetPoint("LEFT", x + lead + 2, 0)
				t:SetWidth(c[3] - 12)
				t:SetJustifyH(c[4])
				t:Show()
			else
				t:Hide()
			end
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
	Layout()
	W.Rebuild()
end

---------------------------------------------------------------------------
-- The frame
---------------------------------------------------------------------------

local function SetTitle(f, text)
	if f.SetTitle then f:SetTitle(text) return end
	local t = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
	if t then t:SetText(text) return end
	t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	t:SetPoint("TOP", 0, -6)
	t:SetText(text)
end

local function MakeFrame()
	local width = 0
	for _, c in ipairs(PAGES[1].cols) do width = width + c[3] end
	width = width + 26 + 50
	local height = 150 + ROWS * ROW_H
	-- The game's standard window (title bar, close button, inset), else a plain one.
	local ok, f = pcall(CreateFrame, "Frame", "ResellPalWindow", UIParent, "ButtonFrameTemplate")
	if not ok or not f then
		f = CreateFrame("Frame", "ResellPalWindow", UIParent, "BackdropTemplate")
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
		end
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -4, -4)
	else
		if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
		if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
	end
	f:SetSize(width, height)
	SetTitle(f, "ResellPal")
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		Set().pos = { p, rp, x, y }
	end)
	local pos = Set().pos
	if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER") end
	return f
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
	f.status:SetPoint("TOPLEFT", 18, -32)
	f.status:SetPoint("RIGHT", -18, 0)
	f.status:SetJustifyH("LEFT")
	f.blurb = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.blurb:SetTextColor(0.8, 0.8, 0.8)
	f.blurb:SetPoint("TOPLEFT", 18, -50)
	f.blurb:SetPoint("RIGHT", -150, 0)
	f.blurb:SetJustifyH("LEFT")

	local ok, cb = pcall(CreateFrame, "CheckButton", nil, f, "UICheckButtonTemplate")
	if not ok then cb = CreateFrame("CheckButton", nil, f) end
	cb:SetSize(24, 24)
	cb:SetPoint("TOPRIGHT", -110, -44)
	cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
	cb.label:SetText("Raid items only")
	cb:SetScript("OnClick", function(self)
		Set().moversRaid = self:GetChecked() and true or false
		offset = 0
		W.Rebuild()
	end)
	f.raidOnly = cb

	-- the list
	f.list = CreateFrame("Frame", nil, f)
	f.list:SetPoint("TOPLEFT", 14, -72)
	f.list:SetPoint("BOTTOMRIGHT", -30, 40)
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
			if Page().sorts[c[1]] then GameTooltip:AddLine("Click to sort; click again to reverse.", 0.6, 0.6, 0.6, true) end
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
		row.cells = {}
		for c = 1, MAXCOLS do
			local t = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			t:SetWordWrap(false)
			row.cells[c] = t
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
	sc:SetPoint("TOPRIGHT", -12, -94)
	sc:SetPoint("BOTTOMRIGHT", -12, 44)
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

	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.empty:SetPoint("CENTER", f.list, "CENTER", 0, 0)
	f.empty:SetWidth(420)
	f.empty:SetTextColor(0.7, 0.7, 0.7)

	-- bottom: what's shown, then the main action on the right (as in the game's own windows)
	f.summary = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.summary:SetTextColor(0.8, 0.8, 0.8)
	f.summary:SetPoint("BOTTOMLEFT", 18, 16)
	local scan = Button(f, "Scan Auction House", 150, function() S.Request() end,
		"Read every listing now, for live prices. Needs the auction house open; the game allows it once every 15 minutes (shared with CashPal).")
	scan:SetPoint("BOTTOMRIGHT", -12, 10)
	local settings = Button(f, "Settings", 90, function(self) ns.Menu.Toggle(self) end,
		"Filters, budget, margin, how much to buy, and more.")
	settings:SetPoint("RIGHT", scan, "LEFT", -6, 0)

	-- tabs along the bottom edge, like the auction house and character windows
	f.tabs = {}
	for i, p in ipairs(PAGES) do
		local okT, t = pcall(CreateFrame, "Button", "ResellPalWindowTab" .. i, f, "PanelTabButtonTemplate")
		if not okT or not t then
			t = CreateFrame("Button", "ResellPalWindowTab" .. i, f, "UIPanelButtonTemplate")
			t:SetSize(100, 22)
			t.fallback = true
		end
		t:SetID(i)
		t:SetText(p.tab)
		if not t.fallback and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0) end
		if i == 1 then t:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12, 2) else t:SetPoint("TOPLEFT", f.tabs[i - 1], "TOPRIGHT", 3, 0) end
		t:SetScript("OnClick", function() SetPage(p.key) end)
		f.tabs[i] = t
	end
	f.numTabs = #PAGES
	f.Tabs = f.tabs
	if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, f, #PAGES) end

	f:SetScript("OnShow", function() U.Guard("building the list", W.Rebuild) end)
	-- names and icons arrive a moment after the first look; status times tick on
	f:SetScript("OnUpdate", function(self, el)
		self.t = (self.t or 0) + el
		if self.t > 1 then self.t = 0; Paint() end
	end)
	tinsert(UISpecialFrames, "ResellPalWindow")
	frame = f
	Layout()
	f:Hide()
	return f
end

function W.Toggle()
	frame = frame or Build()
	frame:SetShown(not frame:IsShown())
end

function W.Show(page)
	frame = frame or Build()
	if page and BY_KEY[page] and page ~= Page().key then Set().page = page; offset = 0; Layout() end
	if frame:IsShown() then W.Rebuild() else frame:Show() end
end
