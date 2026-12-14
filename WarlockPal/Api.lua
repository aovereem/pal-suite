-- For other Pals (MapPal, GroupPal): the character sheet's best-in-slot list,
-- scored with your weights at your level, set against what you wear.
--   WarlockPalAPI.version            1
--   WarlockPalAPI.BisFor(itemID)     -> { slot, rank (1 = best), gain (score over what you wear, 0 if not better),
--                                         pct (gain as % of what you wear), worn = true if you have it on } or nil
--   WarlockPalAPI.Upgrades()         -> list of { id, name, slot, rank, gain, pct, source, place, quest } that beat
--                                         what you wear, best first (your level, the sheet's PvP/raid settings)
--   WarlockPalAPI.Places()           -> upgrades grouped by where they come from (a dungeon, or a zone's named boss):
--                                         { { place, gain, items = { upgrade, ... } } }, most to gain first
--   WarlockPalAPI.stamp()            -> changes when the answers may have changed (gear, level, weights)
local _, ns = ...
local stamp, cache = 1, nil

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() stamp = stamp + 1; cache = nil end)

-- "Boss, Dungeon" -> Dungeon (and quests "Quest (Dungeon)")
local function Place(source)
	if type(source) ~= "string" then return nil end
	local q = source:match("^Quest %((.+)%)$")
	if q then return q, true end
	local p = source:match(", ([^,]+)$")
	if p then return p, false end
	return nil
end

local function Build()
	local now = GetTime and GetTime() or 0
	-- sheet settings (PvP/raid gear) can change too: look again after 30 s anyway
	if cache and cache.stamp == stamp and now - cache.t < 30 then return cache end
	local Bis = ns.Bis
	cache = { stamp = stamp, t = now, byItem = {}, list = {} }
	if not (Bis and Bis.Compute and Bis.ROWS and ns.db) then return cache end
	local level = UnitLevel and UnitLevel("player") or 60
	local ok, picks = pcall(Bis.Compute, Bis, level)
	if not ok or type(picks) ~= "table" then return cache end
	local seenRow = {}
	for _, row in ipairs(Bis.ROWS) do
		local label, slot, n, slots = row[1], row[2], row[3], row[4]
		-- what you wear there (the better of two for rings/trinkets)
		-- what you wear there; two rings/trinkets: a new one replaces the weaker
		local worn, wornIDs = nil, {}
		for _, s in ipairs(slots) do
			local okW, score, id = pcall(Bis.Worn, s, level)
			score = okW and score or 0
			if okW and id then wornIDs[id] = true end
			if worn == nil or score < worn then worn = score end
		end
		worn = worn or 0
		if not seenRow[slot] then
			seenRow[slot] = true
			for rank, p in ipairs(picks[slot] or {}) do
				if rank > 3 then break end
				local it = p.item
				local isWorn = wornIDs[it.id] or false
				local gain = isWorn and 0 or math.max(0, (p.score or 0) - worn)
				local e = { id = it.id, name = it.name, slot = label, rank = rank, gain = gain,
					pct = worn > 0 and gain / worn * 100 or (gain > 0 and 100 or 0), worn = isWorn, source = it.source }
				e.place, e.quest = Place(it.source)
				if not cache.byItem[it.id] or cache.byItem[it.id].rank > rank then cache.byItem[it.id] = e end
				if gain > 0 then cache.list[#cache.list + 1] = e end
			end
		end
	end
	table.sort(cache.list, function(a, b) return a.gain > b.gain end)
	return cache
end

WarlockPalAPI = {
	version = 1,
	stamp = function() return stamp end,
	BisFor = function(itemID)
		local ok, c = pcall(Build)
		return ok and c.byItem[tonumber(itemID) or 0] or nil
	end,
	Upgrades = function()
		local ok, c = pcall(Build)
		return ok and c.list or {}
	end,
	Places = function()
		local ok, c = pcall(Build)
		if not ok then return {} end
		local by, out = {}, {}
		for _, e in ipairs(c.list) do
			if e.place then
				local g = by[e.place]
				if not g then g = { place = e.place, gain = 0, items = {} }; by[e.place] = g; out[#out + 1] = g end
				g.gain = g.gain + e.gain
				g.items[#g.items + 1] = e
			end
		end
		table.sort(out, function(a, b) return a.gain > b.gain end)
		return out
	end,
}
-- weights or sheet settings changed: answer again next time
function ns.ApiChanged() stamp = stamp + 1; cache = nil end
if ns.Weights and type(ns.Weights.Changed) == "function" and hooksecurefunc then hooksecurefunc(ns.Weights, "Changed", ns.ApiChanged) end
