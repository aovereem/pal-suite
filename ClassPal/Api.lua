-- For other Pals (GroupPal, MapPal, NotePal...): your best-in-slot list at your level,
-- for whatever class you play, set against what you wear.
--   ClassPalAPI.version            1
--   ClassPalAPI.Class()            -> "MAGE", "WARRIOR"... (nil if the game hides it)
--   ClassPalAPI.Spec()             -> spec key, label ("frost", "Frost")
--   ClassPalAPI.BisFor(itemID)     -> { slot, rank (1 = best), gain, pct, worn, source, place } or nil
--   ClassPalAPI.Upgrades()         -> { { id, name, slot, rank, gain, pct, source, place, quest }, ... } best first
--   ClassPalAPI.Places()           -> { { place, gain, items = { upgrade, ... } }, ... } most to gain first
--   ClassPalAPI.Compare(link)      -> { score, worn, gain, pct } for any item, or { cannot = true }
--   ClassPalAPI.Picks(level)       -> the whole ranked list at a level, with set picks and what you wear
--   ClassPalAPI.TooltipOn()        -> true when ClassPal adds its score to item tooltips
--   ClassPalAPI.SheetOn()          -> true when ClassPal's character sheet is running
--   ClassPalAPI.OpenSheet(tab)     -> opens it ("char" or a tab key); false if it's off
--   ClassPalAPI.OpenList()         -> opens the best-in-slot list (ClassPal window, Gear tab)
--   ClassPalAPI.stamp()            -> changes when the answers may have changed
-- Same shapes as WarlockPalAPI. Until every Pal reads ClassPalAPI, ClassPal also answers
-- as WarlockPalAPI when WarlockPal isn't there (non-warlocks get BiS in GroupPal, MapPal...).
-- name is the game's item name, or "item 12345" while the game is still loading it.
local _, ns = ...
local U = ns.U

local function Safe(fn, ...)
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
end

local function Plan() return Safe(ns.Plan.Build) or { byItem = {}, list = {} } end

local function Out(e)
	if not e then return nil end
	return { id = e.id, name = (ns.Plan.Label(e.id)), slot = e.slot, rank = e.rank, gain = e.gain, pct = e.pct,
		worn = e.worn, source = e.source, place = e.place, quest = e.quest, quality = e.quality }
end

local A = {
	version = 1,
	stamp = function() return ns.stamp end,
	Class = function() return U.Class() end,
	Spec = function()
		local W = ns.Weights.For(U.Class(), ns.Profile())
		if W then return W.key, W.label end
	end,
	BisFor = function(itemID)
		return Out(Plan().byItem[tonumber(itemID) or 0])
	end,
	Upgrades = function()
		local out = {}
		for _, e in ipairs(Plan().list) do out[#out + 1] = Out(e) end
		return out
	end,
	Places = function()
		local by, out = {}, {}
		for _, e in ipairs(Plan().list) do
			if e.place then
				local g = by[e.place]
				if not g then g = { place = e.place, gain = 0, items = {} }; by[e.place] = g; out[#out + 1] = g end
				g.gain = g.gain + e.gain
				g.items[#g.items + 1] = Out(e)
			end
		end
		table.sort(out, function(a, b) return a.gain > b.gain end)
		return out
	end,
	Compare = function(link) return Safe(ns.Plan.Compare, link) end,
	-- The whole list at a level (for a class Pal's own sheet): { level, mine, twoHand,
	--   lists = { group = { { id, name, quality, req, source, tag, score, set, setN, setBonus, own }, ... } },
	--   worn = { [inventory slot] = { score, id, link } } (your level only) }
	-- groups: head neck shoulder back chest wrist hands waist legs feet finger trinket mh oh ranged
	Picks = function(level)
		local okB, plan = pcall(ns.Plan.Build, level)
		if not okB or not plan.picks then return nil end
		local out = { level = plan.level, mine = plan.level == U.Level(), twoHand = plan.twoHand, lists = {}, worn = {} }
		for _, r in ipairs(ns.Gear.ROWS) do
			local list = {}
			for i, p in ipairs(plan.picks[r[2]] or {}) do
				if i > 6 then break end
				local it = p.item
				list[#list + 1] = { id = it.id, name = (ns.Plan.Label(it.id)), quality = it.quality, req = it.req,
					source = (ns.Plan.Source(it)), tag = it.tag, score = p.score, set = p.set, setN = p.setN,
					setBonus = p.setBonus, own = p.own }
			end
			out.lists[r[2]] = list
			if out.mine then
				for _, s in ipairs(r[3]) do
					local sc, id = ns.Gear.Worn(s, plan.w)
					local okL, link = pcall(GetInventoryItemLink, "player", s)
					out.worn[s] = { score = sc or 0, id = id, link = okL and type(link) == "string" and not U.Secret(link) and link or nil }
				end
			end
		end
		return out
	end,
	-- Does ClassPal put its score on item tooltips? (another Pal can then leave its own off)
	TooltipOn = function() return ns.db and ns.db.tooltip ~= false or false end,
	-- ClassPal's character sheet (another Pal's own sheet stands down while it runs)
	SheetOn = function()
		if ns.db then return ns.db.sheetOn ~= false end
		return true -- before ClassPal's settings load: it will run unless switched off
	end,
	OpenList = function()
		if not ns.Window then return false end
		ns.Window.tab = "gear"; ns.Window.Open(); return true
	end,
	OpenSheet = function(tab)
		if not (ns.Sheet and ns.Sheet.Frame and ns.Sheet.Frame()) then return false end
		ns.Sheet.Open(tab); return true
	end,
}
ClassPalAPI = A
ns.API = A

-- Stand in for WarlockPalAPI only when WarlockPal isn't loaded (it keeps its own).
ns.On("PLAYER_LOGIN", function()
	if rawget(_G, "WarlockPalAPI") == nil then
		WarlockPalAPI = A
		ns.aliased = true
	end
end)
