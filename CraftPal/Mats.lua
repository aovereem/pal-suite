-- Materials: each recipe's reagents (learned when a crafter opens their
-- profession window, then shared with the guild on request), how many of each
-- are in your bags, and what they cost at CashPal's auction house prices.
--   M:<key>                  "does anyone know the reagents of <key>?"  GUILD
--   N:<key>:<made>:<id*n.id*n>  the answer, from anyone who has it        GUILD
-- <key> is "i<itemID>" for crafted items, "s<spellID>" for enchants.
local _, ns = ...
local U = ns.U
local M = {}
ns.Mats = M

local parsed = {}

-- list = { { itemID, count }, ... }; made = how many one craft makes.
function M.Learn(key, made, list)
	if not key or #list == 0 then return end
	local parts = {}
	for _, r in ipairs(list) do parts[#parts + 1] = U.Enc(r[1]) .. "*" .. U.Enc(r[2]) end
	local s = U.Enc(made and made > 0 and made or 1) .. ":" .. table.concat(parts, ".")
	if ns.db.reagents[key] ~= s then
		ns.db.reagents[key] = s
		ns.Data.MarkDirty()
	end
end

local function Parse(s)
	local made, rest = s:match("^([%w]+):(.+)$")
	if not made then return nil end
	local list = {}
	for id, n in rest:gmatch("([%w]+)%*([%w]+)") do
		id, n = U.Dec(id), U.Dec(n)
		if id and n and id > 0 and n > 0 then list[#list + 1] = { id, n } end
	end
	if #list == 0 then return nil end
	return { made = U.Dec(made) or 1, list = list }
end

-- -> { made, list } or nil when nobody has told us yet
function M.Get(key)
	local s = ns.db.reagents[key]
	if not s then return nil end
	local p = parsed[s]
	if not p then
		p = Parse(s)
		parsed[s] = p
	end
	return p
end

-- ---------------------------------------------------------------- sharing
local asked, answering = {}, {}

function M.Ask(key)
	if M.Get(key) then return end
	local now = GetTime()
	if asked[key] and now - asked[key] < 60 then return end
	asked[key] = now
	ns.Comm.Send("M:" .. key)
end

function M.Asked(key) return asked[key] ~= nil end

local function OnAsk(who, text)
	local key = text:match("^M:([is]%d+)$")
	if not key or not ns.db.reagents[key] or answering[key] then return end
	answering[key] = true
	-- whoever's timer ends first answers; the others hear it and stay quiet
	U.After(0.5 + math.random() * 2.5, function()
		if answering[key] then
			answering[key] = nil
			ns.Comm.Send("N:" .. key .. ":" .. ns.db.reagents[key])
		end
	end)
end

local function OnAnswer(who, text)
	local key, s = text:match("^N:([is]%d+):(.+)$")
	if not key then return end
	answering[key] = nil
	if not ns.db.reagents[key] and Parse(s) then
		ns.db.reagents[key] = s
		ns.Data.MarkDirty()
	end
end

-- ---------------------------------------------------------------- prices
-- CashPal's last auction house price (lowest listed), in copper, and when it was seen.
-- Reads CashPal's saved prices and its hourly fetch file; nil without CashPal.
function M.Price(id)
	local best, seen
	local db = CashPalDB
	if type(db) == "table" and type(db.realms) == "table" then
		local r = db.realms[(GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")]
		local s = r and r.prices and r.prices[id]
		if type(s) == "string" then
			local min, t = s:match("^(%d+),%d+,%d+,(%d+)")
			best, seen = tonumber(min), tonumber(t)
		end
	end
	local api = CashPalApiData
	if type(api) == "table" and type(api.items) == "table" and api.t and (not seen or api.t > seen) then
		local s = api.items[id]
		local min = type(s) == "string" and s:match("^(%d+)")
		if min then best, seen = tonumber(min), api.t end
	end
	return best, seen
end

function M.HavePrices()
	return type(CashPalDB) == "table" or type(CashPalApiData) == "table"
end

function M.InBags(id)
	local count = (C_Item and C_Item.GetItemCount) or GetItemCount
	return count and U.Clean(count(id, false)) or 0
end

-- Everything the materials panel and tooltip show for one recipe:
-- { made, rows = { { id, need, have, price } }, total, toBuy, missingPrices,
--   product (AH price of one crafted item), buyTotal (product x made), saving }
function M.Cost(key)
	local r = M.Get(key)
	if not r then return nil end
	local out = { made = r.made, rows = {}, total = 0, toBuy = 0, missingPrices = 0 }
	for _, e in ipairs(r.list) do
		local id, need = e[1], e[2]
		local have = M.InBags(id)
		local price = M.Price(id)
		out.rows[#out.rows + 1] = { id = id, need = need, have = have, price = price }
		if price then
			out.total = out.total + price * need
			out.toBuy = out.toBuy + price * math.max(0, need - have)
		else
			out.missingPrices = out.missingPrices + 1
		end
	end
	if key:sub(1, 1) == "i" then
		local p = M.Price(tonumber(key:sub(2)))
		if p then
			out.product = p
			out.buyTotal = p * r.made
			if out.missingPrices == 0 then out.saving = out.buyTotal - out.total end
		end
	end
	return out
end

function M.Init()
	ns.Comm.On("M", OnAsk)
	ns.Comm.On("N", OnAnswer)
end

-- ---------------------------------------------------------------- breakdown
-- The materials of `crafts` crafts of `key`, broken down through every reagent
-- you can craft yourself (Bolt of Linen Cloth -> Linen Cloth), as far as needed.
-- What your bags already hold of an in-between item is not crafted again.
-- -> rows { id, need, have, price, depth, crafts (when you'd craft it), made },
--    raw  { [itemID] = total needed of things you don't craft }
function M.Tree(key, crafts, canCraft)
	canCraft = canCraft or function(k) return ns.Board.ICanCraft(k) end
	local rows, raw = {}, {}
	local function Walk(k, n, depth, seen)
		local r = M.Get(k)
		if not r then return end
		for _, e in ipairs(r.list) do
			local id, per = e[1], e[2]
			local need = per * n
			local row = { id = id, need = need, have = M.InBags(id), price = M.Price(id), depth = depth }
			rows[#rows + 1] = row
			local sub = "i" .. id
			local sr = depth < 5 and not seen[sub] and M.Get(sub)
			if sr and canCraft(sub) then
				row.made = sr.made
				row.crafts = math.ceil(math.max(0, need - row.have) / sr.made)
				if row.crafts > 0 then
					seen[sub] = true
					Walk(sub, row.crafts, depth + 1, seen)
					seen[sub] = nil
				end
			else
				raw[id] = (raw[id] or 0) + need
			end
		end
	end
	Walk(key, math.max(1, crafts or 1), 0, { [key] = true })
	return rows, raw
end
