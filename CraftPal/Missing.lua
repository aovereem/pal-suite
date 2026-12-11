-- Recipes nobody in the guild knows yet, from two places:
--   recipe items (Pattern:, Plans:, Formula: ...) that CashPal has seen on the
--   auction house, with their price, and
--   the full recipe list your profession window shows (modern client only),
--   including the ones you haven't learned.
local _, ns = ...
local U = ns.U
local Mi = {}
ns.Missing = Mi

local PREFIXES = { "Recipe: ", "Pattern: ", "Plans: ", "Schematic: ", "Formula: ", "Manual: ", "Design: ", "Technique: ", "Book: " }
Mi.SUBCLASS = {
	[1] = "Leatherworking", [2] = "Tailoring", [3] = "Engineering", [4] = "Blacksmithing", [5] = "Cooking",
	[6] = "Alchemy", [7] = "First Aid", [8] = "Enchanting", [9] = "Fishing", [10] = "Jewelcrafting", [11] = "Inscription",
}
local RECIPE_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9

function Mi.Taught(name)
	if not name then return nil end
	for _, p in ipairs(PREFIXES) do
		if name:sub(1, #p) == p then return name:sub(#p + 1) end
	end
	return nil
end

-- From a profession window scan: every recipe it lists, learned or not.
function Mi.LearnAll(prof, all)
	if not prof or not next(all) then return end
	ns.db.allRecipes[prof] = ns.db.allRecipes[prof] or {}
	local t = ns.db.allRecipes[prof]
	for key, name in pairs(all) do t[key] = name end
end

-- Recipe item ids CashPal knows a price for (recomputed when its data changes).
local recipeIDs, recipeStamp
local function RecipeItems()
	local api, db = CashPalApiData, CashPalDB
	local stamp = tostring(api and api.t) .. ":" .. tostring(type(db) == "table" and db.realms ~= nil)
	if recipeIDs and recipeStamp == stamp then return recipeIDs end
	recipeStamp = stamp
	recipeIDs = {}
	local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not instant then return recipeIDs end
	local seen = {}
	local function Consider(id)
		id = tonumber(id)
		if not id or seen[id] then return end
		seen[id] = true
		local _, _, _, _, _, classID, subclassID = instant(id)
		if classID == RECIPE_CLASS and Mi.SUBCLASS[subclassID] then
			recipeIDs[#recipeIDs + 1] = { id = id, prof = Mi.SUBCLASS[subclassID] }
		end
	end
	if type(api) == "table" and type(api.items) == "table" then for id in pairs(api.items) do Consider(id) end end
	if type(db) == "table" and type(db.realms) == "table" then
		local r = db.realms[(GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?")]
		if r and type(r.prices) == "table" then for id in pairs(r.prices) do Consider(id) end end
	end
	return recipeIDs
end

-- Lower-case names of everything someone in the guild can make.
local function KnownNames()
	local known = {}
	for key in pairs(ns.Data.Index()) do
		local name = ns.Data.Name(key:sub(1, 1), tonumber(key:sub(2)))
		if name then known[name:lower()] = true end
	end
	return known
end

-- rows: { kind, id (the recipe item, or the product when not on the AH), name, prof, price, onAH }
-- Also returns how many recipe item names are still loading.
function Mi.Rows(query, profFilter)
	query = (query or ""):lower()
	local known = KnownNames()
	local keys = ns.Data.Index()
	local rows, listed, waiting = {}, {}, 0
	for _, e in ipairs(RecipeItems()) do
		if not profFilter or e.prof == profFilter then
			local name = ns.Data.Name("i", e.id)
			local taught = Mi.Taught(name)
			if not name then
				waiting = waiting + 1
			elseif taught and not known[taught:lower()] and not listed[taught:lower()] then
				listed[taught:lower()] = true
				if query == "" or taught:lower():find(query, 1, true) then
					rows[#rows + 1] = { kind = "i", id = e.id, name = taught, prof = e.prof, price = ns.Mats.Price(e.id), onAH = true }
				end
			end
		end
	end
	for prof, list in pairs(ns.db.allRecipes) do
		if not profFilter or prof == profFilter then
			for key, rname in pairs(list) do
				local kind, id = key:sub(1, 1), tonumber(key:sub(2))
				local name = ns.Data.Name(kind, id) or (type(rname) == "string" and rname) or nil
				if name and not keys[key] and not known[name:lower()] and not listed[name:lower()] then
					listed[name:lower()] = true
					if query == "" or name:lower():find(query, 1, true) then
						rows[#rows + 1] = { kind = kind, id = id, name = name, prof = prof, onAH = false }
					end
				end
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.onAH ~= b.onAH then return a.onAH end
		if a.prof ~= b.prof then return a.prof < b.prof end
		return a.name < b.name
	end)
	return rows, waiting
end
