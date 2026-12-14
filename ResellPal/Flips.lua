-- The flip maths. For each item the fetcher sends (Data.lua):
--   how many sell a day and the middle price they sold at, over 7 days and over
--   the last day (to spot a falling price or a market that died), the middle
--   listing price now, and the cheapest listings.
-- A flip: buy the cheapest listings, then relist just under what is left (never
-- above the usual price), so that every unit bought still makes the wanted margin
-- after the auction house cut. Never buys more than the market sells in the
-- chosen number of days, nor more than the budget.
local _, ns = ...
local U = ns.U
local F = {}
ns.F = F

local MIN_RECENT_HOURS = 4 -- the last-day numbers count only with this much watching behind them
local FALLING = 0.85 -- last day's price below 85% of the 7-day price: falling
local CRASHED = 0.70 -- half of what is listed now is under 70% of the 7-day price: falling

-- Item kinds, by the game's item class. Unknown classes count as "other".
F.KINDS = {
	{ key = "consumables", label = "Consumables (potions, food, scrolls...)", classes = { [0] = true } },
	{ key = "tradegoods", label = "Trade goods, reagents, gems", classes = { [7] = true, [5] = true, [3] = true } },
	{ key = "recipes", label = "Recipes", classes = { [9] = true } },
	{ key = "gear", label = "Weapons and armor (risky: random stats)", classes = { [2] = true, [4] = true } },
	{ key = "other", label = "Everything else", classes = nil },
}

function F.Kind(id)
	local c = U.ClassID(id)
	for _, k in ipairs(F.KINDS) do
		if k.classes and c and k.classes[c] then return k.key end
	end
	return "other"
end

local parsed = {}
-- { perDay, usual, falling, ladder (from the fetch), truncated, raw numbers } or nil.
function F.Stats(id)
	local d = ResellPalData
	local s = d and d.items and d.items[id]
	if not s then return nil end
	local p = parsed[id]
	if p and p.s == s then return p end
	local a, b, c, e, m, rest = s:match("^([%d.]+),(%d+),([%d.]+),(%d+),(%d+)|(.*)$")
	if not a then return nil end
	local lad, dec = rest:match("^([^|]*)|?(.*)$")
	local ladder = {}
	for price, q in lad:gmatch("(%d+):(%d+)") do ladder[#ladder + 1] = { tonumber(price), tonumber(q) } end
	p = { s = s, perDay7 = tonumber(a), usual7 = tonumber(b), perDay1 = tonumber(c), usual1 = tonumber(e),
		middle = tonumber(m), ladder = ladder, truncated = lad:sub(-1) == "+", deciles = {} }
	for v in (dec or ""):gmatch("%d+") do p.deciles[#p.deciles + 1] = tonumber(v) end
	p.soldWeek = p.perDay7 * (d.hours or 0) / 24
	p.recentOk = (d.hoursRecent or 0) >= MIN_RECENT_HOURS
	-- the cautious reading: the lower of the two. No sales in the last day = not selling.
	p.perDay = p.recentOk and math.min(p.perDay7, p.perDay1) or p.perDay7
	p.usual = (p.recentOk and p.usual1 > 0) and math.min(p.usual7, p.usual1) or p.usual7
	p.fallingSold = p.recentOk and p.usual1 > 0 and p.usual1 < p.usual7 * FALLING
	parsed[id] = p
	return p
end

-- The price half of everything listed is under.
function F.Middle(ladder)
	local total = 0
	for _, l in ipairs(ladder) do total = total + l[2] end
	local c = 0
	for _, l in ipairs(ladder) do
		c = c + l[2]
		if c >= total / 2 then return l[1] end
	end
	return nil
end

-- Falling: the last day sold well under the week, or most listings now sit well under it.
-- middle is the live one when there is a live scan.
function F.Falling(st, middle)
	middle = middle or st.middle
	return st.fallingSold or (middle and middle > 0 and middle < st.usual7 * CRASHED) or false
end

-- o = { cut, margin, minProfit, days, budget } -> best plan or nil. truncated: the
-- ladder stops before the last listing, so nothing is known past its end.
-- { units, cost, maxPrice, relist, profit, levels }
function F.Plan(ladder, usual, perDay, o, truncated)
	if not ladder or #ladder == 0 or not usual or usual <= 0 then return nil end
	local keep = (1 - o.cut)
	local ceiling = usual * keep * (1 - o.margin) -- no unit above this can ever pay
	local cap = math.max(1, math.floor(perDay * o.days + 0.5))
	local units, cost, best = 0, 0, nil
	for i = 1, #ladder do
		local p, q = ladder[i][1], ladder[i][2]
		if p > ceiling then break end
		local take = math.min(q, cap - units)
		local limit = take < q and "day" or nil
		if o.budget and o.budget > 0 and cost + take * p > o.budget then take = math.floor((o.budget - cost) / p); limit = "gold" end
		if take <= 0 then break end
		units, cost = units + take, cost + take * p
		local nextP = (take < q) and p or (ladder[i + 1] and ladder[i + 1][1])
		if not nextP and truncated then break end
		local relist = nextP and math.min(usual, nextP - 1) or usual
		local net = relist * keep
		local profit = math.floor(units * net - cost)
		if p <= net * (1 - o.margin) and profit >= (o.minProfit or 0) and (not best or profit > best.profit) then
			best = { units = units, cost = cost, maxPrice = p, relist = relist, profit = profit, levels = i, limit = limit, cap = cap }
		end
		if take < q then break end
	end
	if best then
		-- how many are listed at or under the top price, so the screen can say
		-- "all of them" or why it stops short (a day's share, your gold, or no more profit)
		local avail = 0
		for i = 1, #ladder do if ladder[i][1] <= best.maxPrice then avail = avail + ladder[i][2] end end
		best.avail = avail
		if best.units >= avail then best.limit = nil
		elseif not best.limit then best.limit = best.units >= cap and "day" or "profit" end
	end
	return best
end

-- What to list one at, given the listings: 1c under the cheapest, never above usual.
function F.RelistPrice(ladder, usual)
	local low = ladder and ladder[1] and ladder[1][1]
	if not low then return usual end
	if not usual or usual <= 0 then return low - 1 end
	return math.min(usual, low - 1)
end

-- Price history (middle listing price): { now, day, yesterday, week, old, oldAge } or nil.
local trends = {}
function F.Trend(id)
	local d = ResellPalData
	local s = d and d.trend and d.trend[id]
	if not s then return nil end
	local t = trends[id]
	if t and t.s == s then return t end
	local a, b, c, w, o, age = s:match("^(%d+),(%d+),(%d+),(%d+),(%d+),(%d+)$")
	if not a then return nil end
	t = { s = s, now = tonumber(a), day = tonumber(b), yesterday = tonumber(c), week = tonumber(w), old = tonumber(o), oldAge = tonumber(age) }
	local cur = t.day > 0 and t.day or t.now
	local function pct(from) return (from > 0 and cur > 0) and (cur / from - 1) or nil end
	t.cur = cur
	t.d1, t.d7, t.dOld = pct(t.yesterday), pct(t.week), pct(t.old)
	trends[id] = t
	return t
end

---------------------------------------------------------------------------
-- Suffix variants. "Knight's Breastplate of the Beast" and "... of Spirit" are one
-- item id with different bonus ids, and sell for very different prices. The game's
-- suggested sell price can follow the cheapest variant, so a good one sometimes gets
-- listed far under what it sells for. Each variant is keyed "itemID:bonus1.bonus2".
---------------------------------------------------------------------------

-- "itemID:bonus.bonus" from an item link or item string, nil when it has no bonus ids.
-- item:ID:enchant:gem1:gem2:gem3:gem4:suffix:unique:linkLevel:spec:mask:context:numBonus:bonus...
function F.VariantKey(link)
	local s = link and link:match("item:([%-%d:]+)")
	if not s then return nil end
	local f = {}
	for v in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
	local id, n = tonumber(f[1]), tonumber(f[13])
	if not id or not n or n < 1 then return nil end
	local b = {}
	for i = 14, 13 + n do
		local v = tonumber(f[i])
		if not v then return nil end
		b[#b + 1] = v
	end
	return id .. ":" .. table.concat(b, ".")
end

-- An item string the game can name and show: "item:ID::::::::::::N:b1:b2".
function F.VariantString(key)
	local id, bonus = key:match("^(%d+):([%d.]+)$")
	if not id then return nil end
	local b = {}
	for v in bonus:gmatch("%d+") do b[#b + 1] = v end
	return ("item:%s::::::::::::%d:%s"):format(id, #b, table.concat(b, ":"))
end

local vparsed = {}
-- { sold (this week), usual (middle sold price), ladder (from the fetch) } or nil.
function F.Variant(key)
	local d = ResellPalData
	local s = d and d.variants and d.variants[key]
	if not s then return nil end
	local p = vparsed[key]
	if p and p.s == s then return p end
	local n, med, rest = s:match("^(%d+),(%d+)|(.*)$")
	if not n then return nil end
	local lad, q = rest:match("^([^|]*)|?(.*)$")
	local q25, q75 = (q or ""):match("^(%d+)%.(%d+)")
	local last, age = (q or ""):match("|(%d+),(%d+)$")
	local ladder = {}
	for price, q in lad:gmatch("(%d+):(%d+)") do ladder[#ladder + 1] = { tonumber(price), tonumber(q) } end
	p = { s = s, sold = tonumber(n), usual = tonumber(med), median = tonumber(med), ladder = ladder, q25 = tonumber(q25), q75 = tonumber(q75),
		last = tonumber(last), lastAge = tonumber(age) }
	-- a suffix sells a few times a week: when its newest sale (within 3 days) went for
	-- less than the week's middle, plan with that, not with an older, higher price
	if p.last and p.lastAge and p.lastAge <= 72 and p.last < p.usual then
		p.usual, p.byLast = p.last, true
		if p.q25 and p.q25 > p.usual then p.q25 = p.usual end
	end
	vparsed[key] = p
	return p
end

-- Base item ids that have priced variants, so the scan only asks links for those.
local bases, basesFor
function F.VariantBases()
	local d = ResellPalData
	if basesFor == d and bases then return bases end
	bases, basesFor = {}, d
	for key in pairs(d and d.variants or {}) do
		local id = tonumber(key:match("^(%d+):"))
		if id then bases[id] = true end
	end
	return bases
end

---------------------------------------------------------------------------
-- Confidence: the chance the units you buy sell at break-even or better within
-- about 2 days. Fitted on 535 deals found in 2 weeks of past snapshots and checked
-- against what then sold (cross-checked: deals scored 30% sold 29% of the time,
-- 76% -> 80%, 87% -> 87%). What matters most, in order: buying only a small share
-- of a day's sales, the price not falling, how many of the week's sales were above
-- your break-even. A margin that looks huge is a warning sign, not a plus.
-- Gear suffixes have few sales and only quartiles, so their score is rougher.
---------------------------------------------------------------------------
local W = { bias = 1.617, days = -2.331, buffer = -0.961, falling = -0.233, above = 0.534, volume = 0.235 }

-- plan, { perDay, deciles (9), soldWeek (sales seen this week), falling } -> chance 0-1, details
function F.Confidence(plan, m)
	local breakeven = plan.cost / (plan.units * 0.95)
	local days = math.min(2, plan.units / math.max(0.1, m.perDay))
	local buffer = 1 - breakeven / plan.relist
	local above, n = 0, #m.deciles
	for _, v in ipairs(m.deciles) do if v >= breakeven then above = above + 1 end end
	local above9 = n > 0 and above * 9 / n or 4.5
	local z = W.bias + W.days * days + W.buffer * buffer + W.falling * (m.falling and 1 or 0)
		+ W.above * (above9 - 7) / 2 + W.volume * (math.log(math.max(1, m.soldWeek)) / math.log(10) - 2)
	local c = 1 / (1 + math.exp(-z))
	return c, { breakeven = breakeven, days = days, aboveShare = n > 0 and above / n or nil, buffer = buffer }
end

-- Plain words for a confidence.
function F.ConfidenceWord(c)
	if c >= 0.7 then return "High", 0.25, 1, 0.25 end
	if c >= 0.5 then return "Fair", 1, 0.82, 0 end
	return "Low", 1, 0.3, 0.3
end

-- Gear: the chance it resells at break-even or better within about 4 days. Fitted
-- on 2,739 gear deals found in past snapshots (cross-checked: scored 13% sold 17%,
-- 36% -> 34%, 45% -> 46%, 52% -> 59%). Gear flips are much less sure than
-- consumables; buying under a day of that suffix's sales helps most.
local G = { bias = 0.006, days = -0.369, buffer = 0.252, above = 0.538, volume = 0.254 }

-- plan, { perWeek, q25, usual, q75 } -> chance 0-1, details
function F.GearConfidence(plan, v)
	local breakeven = plan.cost / (plan.units * 0.95)
	local perDay = math.max(0.01, v.perWeek / 7)
	local days = math.min(8, plan.units / perDay)
	local buffer = 1 - breakeven / plan.relist
	local above = 0
	for _, q in ipairs({ v.q25 or v.usual, v.usual, v.q75 or v.usual }) do if q >= breakeven then above = above + 1 end end
	local z = G.bias + G.days * days + G.buffer * buffer + G.above * (above - 3)
		+ G.volume * (math.log(math.max(1, v.perWeek)) / math.log(10) - 1)
	return 1 / (1 + math.exp(-z)), { breakeven = breakeven, days = days, aboveShare = above / 3, buffer = buffer, gear = true }
end

---------------------------------------------------------------------------
-- Daily history for the chart: three weeks, oldest day first. Each series has
-- historyDays entries; nil where the fetcher was not watching that day.
--   sold   the middle price it actually sold at that day
--   listed the middle listing price that day
--   units  how many sold a day
---------------------------------------------------------------------------
local hist = {}
function F.History(id)
	local d = ResellPalData
	local s = d and d.history and d.history[id]
	if not s then return nil end
	local h = hist[id]
	if h and h.s == s then return h end
	local n = d.historyDays or 21
	local parts = {}
	for part in (s .. ";"):gmatch("([^;]*);") do parts[#parts + 1] = part end
	local function Series(str)
		local out, i = {}, 0
		for v in ((str or "") .. ","):gmatch("([^,]*),") do
			i = i + 1
			out[i] = v ~= "" and tonumber(v, 36) or nil
		end
		return out
	end
	h = { s = s, days = n, sold = Series(parts[1]), listed = Series(parts[2]), units = Series(parts[3]) }
	-- the newest sold price, and what it was a day, a week and ~3 weeks before it
	local last
	for i = n, math.max(1, n - 2), -1 do if h.sold[i] then last = i; break end end
	if last then
		local function Near(i, span)
			for k = 0, span do
				if h.sold[i - k] then return h.sold[i - k], i - k end
				if k > 0 and h.sold[i + k] and i + k < last then return h.sold[i + k], i + k end
			end
		end
		h.cur = h.sold[last]
		local function Change(v) return v and v > 0 and (h.cur / v - 1) or nil end
		h.d1 = Change((Near(last - 1, 1)))
		h.d7 = Change((Near(last - 7, 2)))
		local first
		for i = 1, last - 10 do if h.sold[i] then first = i; break end end
		h.dOld = first and Change(h.sold[first])
		h.oldAge = first and (n - first)
	end
	hist[id] = h
	return h
end

---------------------------------------------------------------------------
-- Selling: what to post something you own at.
--   price   undercut the cheapest listing by 1c, never above what it usually sells for,
--           and skip a few dumped-cheap ones that will be gone within hours anyway
--   notes   plain warnings: prices low right now, falling, more than sells in a day,
--           sells slowly, or the vendor pays more
-- ladder is the listings now (cheapest first), usual what it usually sold for,
-- perDay how many sell a day, vendor the vendor price for one.
---------------------------------------------------------------------------
function F.SellAdvice(ladder, usual, perDay, have, o)
	o = o or {}
	local cut = o.cut or 0.05
	local a = { notes = {}, usual = usual, perDay = perDay, have = have or 1 }
	local function Note(good, text) a.notes[#a.notes + 1] = { good = good, text = text } end
	ladder = ladder or {}
	a.low = ladder[1] and ladder[1][1]
	if not usual or usual <= 0 then
		a.price = a.low and a.low - 1
		a.word = "Unknown"
		Note(false, "No sales seen yet, so there's no usual price to go by.")
		return a
	end
	-- a handful dumped far under the usual price sells out fast: price against the rest
	local skip, skipped, i = (perDay or 0) * 0.25, 0, 1
	while ladder[i] and ladder[i][1] < usual * 0.85 and skipped + ladder[i][2] <= skip do
		skipped = skipped + ladder[i][2]
		i = i + 1
	end
	local against = ladder[i] and ladder[i][1]
	a.price = against and math.min(usual, against - 1) or usual
	if skipped > 0 then
		Note(true, ("Skips %d cheap one%s under %s: about a quarter day's sales, likely gone soon."):format(skipped, skipped == 1 and "" or "s", U.Money(against or usual)))
	end
	a.net = math.floor(a.price * (1 - cut))
	a.word = "Post"
	if a.price < usual * 0.85 then
		a.word = "Hold"
		Note(false, ("Listings are %d%% under the usual sale price (%s). Holding a day or two may pay more.")
			:format(math.floor((1 - a.price / usual) * 100 + 0.5), U.Money(usual)))
	end
	if o.falling then
		a.word = "Hold"
		Note(false, "The price is falling: what it sells for dropped this last day.")
	end
	if perDay and perDay < 1 then
		Note(false, ("Sells slowly: about %s a week."):format(("%.0f"):format(perDay * 7)))
	elseif perDay and a.have > perDay then
		Note(false, ("You have %d and about %d sell a day: post a day's worth at a time so you don't flood the price down."):format(a.have, math.floor(perDay + 0.5)))
	end
	if o.vendor and o.vendor > 0 and a.net <= o.vendor then
		a.word = "Vendor"
		Note(false, ("The vendor pays %s; after the 5%% cut the auction house nets %s."):format(U.Money(o.vendor), U.Money(a.net)))
	end
	if o.paid and o.paid > 0 then
		a.breakeven = math.ceil(o.paid / (1 - cut))
		if a.price < a.breakeven then Note(false, ("Under your break-even of %s (you paid %s)."):format(U.Money(a.breakeven), U.Money(o.paid))) end
	end
	if #a.notes == 0 then Note(true, "Priced just under the cheapest listing, at or below what it usually sells for.") end
	return a
end
