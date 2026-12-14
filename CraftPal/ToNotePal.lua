-- Puts a recipe on your NotePal list (when NotePal is installed; CraftPal works
-- without it). Two ways:
--   Track recipe     one "Craft N X" task per step, in-between crafts first
--                    (Bolt of Linen Cloth before the shirt), so NotePal counts
--                    each step's reagents from your bags.
--   Track materials  one task per raw material, totals for all the crafts.
-- Tasks go in a group named after the recipe; tracking it again replaces them.
local _, ns = ...
local U = ns.U
local T = {}
ns.ToNotePal = T

local SOURCE = "CraftPal"

function T.Available()
	local api = rawget(_G, "NotePalAPI")
	return type(api) == "table" and type(api.Set) == "function" and type(api.Clear) == "function"
end

local function ItemWords(id)
	local _, link = U.Item(id)
	return link or ns.Data.Name("i", id) or ("item " .. id)
end

-- Steps, deepest in-between craft first, then the recipe itself.
function T.Steps(key, crafts)
	local rows = ns.Mats.Tree(key, crafts)
	local steps, byId = {}, {}
	for _, r in ipairs(rows) do
		if r.crafts and r.crafts > 0 then
			local s = byId[r.id]
			if s then s.items = s.items + r.crafts * r.made
			else
				s = { id = r.id, items = r.crafts * r.made, depth = r.depth }
				byId[r.id] = s
				steps[#steps + 1] = s
			end
			s.depth = math.max(s.depth, r.depth)
		end
	end
	table.sort(steps, function(a, b) return a.depth > b.depth end)
	return steps
end

function T.TrackRecipe(key, crafts)
	if not T.Available() then return false end
	local api = NotePalAPI
	local kind, id = key:sub(1, 1), tonumber(key:sub(2))
	local name = ns.Data.Name(kind, id) or ("recipe " .. id)
	local group = "Craft " .. name
	api.Clear(SOURCE, group)
	local order = 0
	for _, s in ipairs(T.Steps(key, crafts)) do
		order = order + 1
		api.Set(SOURCE, "step:" .. key .. ":" .. s.id, { text = ("Craft %d %s"):format(s.items, ns.Data.Name("i", s.id) or ("item " .. s.id)),
			group = group, order = order })
	end
	local r = ns.Mats.Get(key)
	local made = r and r.made or 1
	local text
	if kind == "i" then
		text = ("Craft %d %s"):format(crafts * made, name)
	else
		text = ("%s x%d"):format(name, crafts) -- an enchant makes no item to count
	end
	api.Set(SOURCE, "craft:" .. key, { text = text, group = group, order = order + 1,
		note = "From CraftPal" })
	return true
end

function T.TrackMaterials(key, crafts)
	if not T.Available() then return false end
	local api = NotePalAPI
	local kind, id = key:sub(1, 1), tonumber(key:sub(2))
	local name = ns.Data.Name(kind, id) or ("recipe " .. id)
	local group = "Materials for " .. (crafts > 1 and (crafts .. "x ") or "") .. name
	-- one materials list per recipe, whatever the count was last time
	for _, g in ipairs(T.groups or {}) do if g.key == key then api.Clear(SOURCE, g.group) end end
	T.groups = T.groups or {}
	T.groups[#T.groups + 1] = { key = key, group = group }
	api.Clear(SOURCE, group)
	local _, raw = ns.Mats.Tree(key, crafts)
	local ids = {}
	for rid in pairs(raw) do ids[#ids + 1] = rid end
	table.sort(ids)
	for i, rid in ipairs(ids) do
		api.Set(SOURCE, "raw:" .. key .. ":" .. rid, { text = ("%d %s"):format(raw[rid], ItemWords(rid)), group = group, order = i })
	end
	return #ids > 0
end
