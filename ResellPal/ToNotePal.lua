-- Flips you buy go on your NotePal list as "Sell N <item> for <price> each",
-- so you know what to relist at. The task counts down as they leave your bags.
--   Automatic: when you buy a commodity ResellPal suggested (setting on by default).
--   By hand: the "Add to NotePal" button on an item's price chart.
-- Does nothing without NotePal.
local _, ns = ...
local U = ns.U
local T = {}
ns.ToNotePal = T

local function API()
	local a = rawget(_G, "NotePalAPI")
	return a and a.Set and a
end
function T.Available() return API() ~= nil end

-- Plain "1g 20s" (NotePal tasks are text you can edit, so no coin pictures).
local function Plain(c)
	c = math.floor((c or 0) + 0.5)
	local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if cp > 0 or #out == 0 then out[#out + 1] = cp .. "c" end
	return table.concat(out, " ")
end
T.Plain = Plain

local function Name(id)
	local name = U.GetItemInfo and U.GetItemInfo(id)
	if not name and U.SavedName then name = U.SavedName(id) end
	return name or ("item " .. id)
end

local function Count(id)
	local f = (C_Item and C_Item.GetItemCount) or GetItemCount
	return f and f(id) or 0
end

-- r: a flip row ({ id, key?, plan }). extra: units just bought (added to any
-- earlier task for the same item). Returns the task text, or nil.
function T.Add(r, extra)
	local api = API()
	if not (api and r and r.id and r.plan) then return nil end
	local p = r.plan
	local key = "flip:" .. (r.key or r.id)
	local n
	if extra then
		local old = api.Get and api.Get("ResellPal", key)
		n = ((old and not old.done and old.need) or 0) + extra
	else
		n = Count(r.id)
		if n <= 0 then n = p.units end
	end
	local name = Name(r.id)
	local text = ("Sell %d %s for %s each"):format(n, name, Plain(p.relist))
	local breakeven = p.cost and p.units and p.units > 0 and p.cost / (p.units * 0.95)
	api.Set("ResellPal", key, { text = text, group = "Flips to sell", done = false,
		note = "Bought to flip. Relist at " .. Plain(p.relist) .. (breakeven and (", break-even " .. Plain(breakeven)) or "") .. "." })
	return text
end

-- The suggested flip for an item: the open chart's row, else today's list.
local function RowFor(id)
	local cur = ns.Chart and ns.Chart.Current and ns.Chart.Current()
	if cur and cur.id == id and cur.plan then return cur end
	if ns.Window and ns.Window.BuildFlips then
		for _, r in ipairs(ns.Window.BuildFlips()) do
			if r.id == id then return r end
		end
	end
end

-- Commodity purchases: note what you confirmed, add it once the purchase succeeds.
local pending
function T.Hook()
	if not (hooksecurefunc and C_AuctionHouse and C_AuctionHouse.ConfirmCommoditiesPurchase) then return end
	hooksecurefunc(C_AuctionHouse, "ConfirmCommoditiesPurchase", function(itemID, quantity)
		if not (ns.db and ns.db.settings.toNotePal and API()) then return end
		U.Guard("adding to NotePal", function()
			local r = RowFor(itemID)
			pending = r and { r = r, n = tonumber(quantity) or 1 } or nil
		end)
	end)
end

function T.OnPurchased()
	local p = pending
	pending = nil
	if not p then return end
	local text = T.Add(p.r, p.n)
	if text then U.Print("added to NotePal: " .. text) end
end
function T.OnFailed() pending = nil end
