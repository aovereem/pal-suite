-- Profession leveling planner: which of your recipes still give skill points,
-- and what each point costs at auction house prices.
-- Each time a profession window opens (or updates after a skill-up) we keep
-- every learned recipe's colour at your current skill:
--   orange  always gives a point     yellow  usually (about 3 in 4)
--   green   rarely (about 1 in 4)    grey    never
-- Cost per point = materials at AH prices / chance. "Net" also counts selling
-- what you make on the AH (after the 5% cut). Prices need CashPal.
local _, ns = ...
local U = ns.U
local L = {}
ns.Level = L

local WORDS = { optimal = 0, difficult = 0, medium = 1, easy = 2, trivial = 3 }
L.CHANCE = { [0] = 1, [1] = 0.75, [2] = 0.25, [3] = 0 }
L.COLOR = { [0] = "ff8040", [1] = "ffff00", [2] = "40bf40", [3] = "808080" }
L.WORD = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "grey" }
local CUT = 0.95

-- The game's difficulty (a number on the modern client, a word on classic) -> 0..3.
function L.Norm(v)
	v = U.Clean(v)
	if type(v) == "number" then return (v >= 0 and v <= 3) and v or nil end
	if type(v) == "string" then return WORDS[v:lower()] end
	return nil
end

-- From a profession window scan: key -> 0..3 for every learned recipe.
function L.Record(prof, colors)
	if not prof or not next(colors) then return end
	local mine = ns.Data.Mine()
	mine.level = mine.level or {}
	local p = ns.Scan.Professions()[prof]
	local rank = p and p[1]
	local old = mine.level[prof]
	if old and old.rank == rank and old.colors then
		-- same skill: keep what collapsed headers hid this time (classic window)
		for key, diff in pairs(colors) do old.colors[key] = diff end
		old.t = time()
	else
		mine.level[prof] = { rank = rank, max = p and p[2], t = time(), colors = colors }
	end
	ns.Data.MarkDirty()
end

-- Your professions that have colours recorded, crafting ones only.
function L.MyProfessions()
	local out = {}
	for prof, e in pairs(ns.Data.Mine().level or {}) do
		if e.colors and next(e.colors) then out[#out + 1] = prof end
	end
	table.sort(out)
	return out
end

-- -> rows, entry. Each row: { key, kind, id, name, diff, chance, cost (materials of one
-- craft), perPoint, netPerPoint, canMake, priced }
function L.Rows(prof, query, countResale, withGrey)
	query = (query or ""):lower()
	local e = prof and (ns.Data.Mine().level or {})[prof]
	local rows = {}
	if not e then return rows, nil end
	for key, diff in pairs(e.colors) do
		local kind, id = key:sub(1, 1), tonumber(key:sub(2))
		local name = ns.Data.Name(kind, id) or ("recipe " .. id)
		local chance = L.CHANCE[diff] or 0
		if (withGrey or chance > 0) and (query == "" or name:lower():find(query, 1, true)) then
			local row = { key = key, kind = kind, id = id, name = name, diff = diff, chance = chance }
			local cost = ns.Mats.Cost(key)
			if cost then
				local can
				for _, r in ipairs(cost.rows) do
					local n = math.floor(r.have / r.need)
					if not can or n < can then can = n end
				end
				row.canMake = can or 0
				if cost.missingPrices == 0 and chance > 0 then
					row.priced = true
					row.cost = cost.total
					row.perPoint = cost.total / chance
					local resale = cost.product and cost.product * cost.made * CUT or 0
					row.resale = cost.product and resale or nil
					row.netPerPoint = (cost.total - resale) / chance
				end
			end
			rows[#rows + 1] = row
		end
	end
	local function SortValue(r)
		if not r.priced then return nil end
		return countResale and r.netPerPoint or r.perPoint
	end
	table.sort(rows, function(a, b)
		local va, vb = SortValue(a), SortValue(b)
		if va and vb and va ~= vb then return va < vb end
		if (va ~= nil) ~= (vb ~= nil) then return va ~= nil end
		if a.diff ~= b.diff then return a.diff < b.diff end
		return a.name < b.name
	end)
	return rows, e
end

-- "Alchemy 145/225 · 12 recipes still give points" and whether the colours are out of date.
function L.Header(prof, e, n)
	if not e then return "" end
	local now = ns.Scan.Professions()[prof]
	local text = ("%s %d/%d · %d recipes still give points"):format(prof, e.rank or 0, e.max or 0, n)
	if now and e.rank and now[1] ~= e.rank then
		text = text .. (" · |cffff7777colours are from skill %d, press Open %s to update|r"):format(e.rank, prof)
	end
	return text
end
