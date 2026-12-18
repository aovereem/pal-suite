-- Smart tasks: NotePal reads what you type and works out what to track.
--   "Craft 1 Black Dragonscale Helm"   the recipe's reagents, counted from your bags
--   "Farm 125 Linen Cloth on shaman"   an item count from your bags
--   "Kill 10 boars"                     a count you bump with the mouse wheel
--   "Get friendly with Durotar Supply and Logistics"   reputation progress
--   "When in city, Train Expert Tailoring"            a reminder when you get there
-- Places can be a zone or area name, "city" (any capital), or the bank,
-- auction house, mailbox, vendor, trainer, flight master, inn or a dungeon.
-- Recipes come from your profession windows (open one once) and from
-- CraftPal's saved recipes when CraftPal is installed.
local _, ns = ...
local S = {}
ns.Smart = S

local function Lower(s) return s and s:lower() or "" end
local function Trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function DB() return ns.db end

---------------------------------------------------------------------------
-- Items: name -> id. The game only knows names of items it has seen, so we
-- also remember every name we resolve (db.itemNames) and look in your bags,
-- in the recipes we know and in item links you shift-click into the box.
---------------------------------------------------------------------------

local function ItemInfo(id)
	local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not f then return end
	return f(id)
end

-- Once a minute at most per item: the board redraws when items load, so asking on
-- every redraw for an item that never loads would go round and round (and makes
-- item tooltips flicker while the game keeps loading).
local asked = {}
local function RequestItem(id)
	local now = GetTime and GetTime() or 0
	if asked[id] and now - asked[id] < 60 then return end
	asked[id] = now
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

function S.Remember(id, name)
	local db = DB()
	if not (db and id and name and name ~= "") then return end
	db.itemNames = db.itemNames or {}
	db.itemNames[Lower(name)] = id
end

local function ItemName(id)
	local name = ItemInfo(id)
	if name then S.Remember(id, name) else RequestItem(id) end
	return name
end
S.ItemName = ItemName

local function Quality(id)
	local _, _, q = ItemInfo(id)
	return q
end

-- Every item id we know a recipe for (as output or reagent).
local function RecipeItemIds()
	local ids = {}
	for id, rec in pairs(S.Recipes()) do
		ids[#ids + 1] = id
		for _, r in ipairs(rec.r) do ids[#ids + 1] = r[1] end
	end
	return ids
end

local function Variants(name)
	local n = Lower(Trim(name))
	local out = { n }
	if n:sub(-1) == "s" then out[#out + 1] = n:sub(1, -2) end
	if n:sub(-2) == "es" then out[#out + 1] = n:sub(1, -3) end
	out[#out + 1] = n .. "s"
	return out
end

-- Finds an item by name. Returns id, proper name or nil.
function S.FindItem(name)
	if not name or Trim(name) == "" then return end
	local db = DB()
	local wanted = {}
	for _, v in ipairs(Variants(name)) do wanted[v] = true end
	-- remembered names
	if db and db.itemNames then
		for v in pairs(wanted) do
			local id = db.itemNames[v]
			if id then return id, ItemName(id) or name end
		end
	end
	-- the game's cache, by exact name
	for v in pairs(wanted) do
		local n, link = ItemInfo(v)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id then S.Remember(id, n) return id, n end
	end
	-- your bags, then everything in our recipes
	local function Try(id)
		local n = ItemName(id)
		if n and wanted[Lower(n)] then return id, n end
	end
	if ns.Track then
		for _, e in ipairs(ns.Track.Bags()) do
			local id, n = Try(e.id)
			if id then return id, n end
		end
	end
	for _, id in ipairs(RecipeItemIds()) do
		local hit, n = Try(id)
		if hit then return hit, n end
	end
	-- things vendors sell, from MapPal (when it's installed): "Buy 20 Leaded Vial"
	local mp = rawget(_G, "MapPalAPI")
	if type(mp) == "table" and type(mp.VendorItem) == "function" then
		for v in pairs(wanted) do
			local ok, id, n = pcall(mp.VendorItem, v)
			if ok and id then S.Remember(id, n); return id, n end
		end
	end
end

---------------------------------------------------------------------------
-- Recipes: db.recipes[outputItemID] = { made = n, r = { {itemID, count}, ... } }
---------------------------------------------------------------------------

-- CraftPal keeps reagents as "made:id36*n.id36*n" under "i<itemID>".
local function CraftPalRecipes(out)
	local cp = rawget(_G, "CraftPalDB")
	local all = type(cp) == "table" and cp.reagents
	if type(all) ~= "table" then return end
	for key, s in pairs(all) do
		local id = type(key) == "string" and tonumber(key:match("^i(%d+)$"))
		if id and type(s) == "string" and not out[id] then
			local made, rest = s:match("^(%d+):(.*)$")
			local r = {}
			for part in (rest or ""):gmatch("[^%.]+") do
				local rid, n = part:match("^(%w+)%*(%d+)$")
				rid = rid and tonumber(rid, 36)
				if rid then r[#r + 1] = { rid, tonumber(n) } end
			end
			if #r > 0 then out[id] = { made = tonumber(made) or 1, r = r } end
		end
	end
end

local recipeCache
function S.Recipes()
	if recipeCache then return recipeCache end
	local out = {}
	local db = DB()
	if db and db.recipes then for id, rec in pairs(db.recipes) do out[id] = rec end end
	CraftPalRecipes(out)
	recipeCache = out
	return out
end
function S.ForgetRecipeCache() recipeCache = nil end

local function Learn(id, name, made, reagents)
	local db = DB()
	if not (db and id and #reagents > 0) then return end
	db.recipes = db.recipes or {}
	db.recipes[id] = { made = math.max(1, made or 1), r = reagents }
	recipeCache = nil
	if name then S.Remember(id, name) end
end

local function IdFromLink(link)
	return link and tonumber(link:match("item:(%d+)")), link and link:match("%[(.-)%]")
end

-- Reads the open profession window. Both the modern and the classic API.
function S.LearnTradeSkill()
	local n = 0
	local T = C_TradeSkillUI
	if T and T.GetAllRecipeIDs and T.GetRecipeSchematic then
		if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return 0 end
		for _, rid in ipairs(T.GetAllRecipeIDs() or {}) do
			local info = T.GetRecipeInfo and T.GetRecipeInfo(rid)
			if not info or info.learned ~= false then
				local ok, sch = pcall(T.GetRecipeSchematic, rid, false)
				if ok and sch and sch.outputItemID and sch.outputItemID > 0 and type(sch.reagentSlotSchematics) == "table" then
					local r = {}
					for _, slot in ipairs(sch.reagentSlotSchematics) do
						local first = slot.reagents and slot.reagents[1]
						if first and first.itemID and (slot.reagentType == nil or slot.reagentType == 1) and (slot.quantityRequired or 0) > 0 then
							r[#r + 1] = { first.itemID, slot.quantityRequired }
						end
					end
					Learn(sch.outputItemID, info and info.name, sch.quantityMin, r)
					n = n + 1
				end
			end
		end
		if n > 0 then return n end
	end
	if GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillItemLink then
		for i = 1, GetNumTradeSkills() or 0 do
			local name, kind = GetTradeSkillInfo(i)
			if kind ~= "header" and kind ~= "subheader" then
				local id, linkName = IdFromLink(GetTradeSkillItemLink(i))
				local r = {}
				for j = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i)) or 0 do
					local _, _, count = GetTradeSkillReagentInfo(i, j)
					local rid, rname = IdFromLink(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, j))
					if rid and count then
						r[#r + 1] = { rid, count }
						S.Remember(rid, rname)
					end
				end
				if id then
					Learn(id, linkName or name, GetTradeSkillNumMade and GetTradeSkillNumMade(i), r)
					n = n + 1
				end
			end
		end
	end
	return n
end

-- A recipe by the name of what it makes.
function S.FindRecipe(name)
	local wanted = {}
	for _, v in ipairs(Variants(name)) do wanted[v] = true end
	for id, rec in pairs(S.Recipes()) do
		local n = ItemName(id)
		if n and wanted[Lower(n)] then return id, rec, n end
	end
end

---------------------------------------------------------------------------
-- Reputation
---------------------------------------------------------------------------

S.STANDINGS = { hated = 1, hostile = 2, unfriendly = 3, neutral = 4, friendly = 5, honored = 6, revered = 7, exalted = 8 }
-- Standing names as the game words them (FACTION_STANDING_LABEL1..8, so they follow the client's
-- language); the typed list is only the fallback.
-- (Task text is parsed in English words, so NextRank keeps S.STANDING_WORDS.)
local STANDING_FALLBACK = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
S.STANDING_WORDS = STANDING_FALLBACK
S.STANDING_NAMES = setmetatable({}, { __index = function(_, i)
	local g = type(i) == "number" and rawget(_G, "FACTION_STANDING_LABEL" .. i)
	if type(g) == "string" and g ~= "" then return g end
	return STANDING_FALLBACK[i]
end })
-- Reputation where each standing starts (neutral = 0).
S.THRESHOLD = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 }

-- Factions for suggestions before you've met them (classic + Season of Discovery).
S.FACTIONS = {
	"Orgrimmar", "Darkspear Trolls", "Thunder Bluff", "Undercity", "Stormwind", "Ironforge", "Darnassus",
	"Gnomeregan Exiles", "Booty Bay", "Gadgetzan", "Everlook", "Ratchet", "Bloodsail Buccaneers",
	"Argent Dawn", "Thorium Brotherhood", "Timbermaw Hold", "Cenarion Circle", "Hydraxian Waterlords",
	"Zandalar Tribe", "Brood of Nozdormu", "Wintersaber Trainers", "Frostwolf Clan", "Stormpike Guard",
	"Warsong Outriders", "Silverwing Sentinels", "The Defilers", "League of Arathor", "Ravenholdt",
	"Darkmoon Faire", "Shen'dralar", "Durotar Supply and Logistics", "Azeroth Commerce Authority",
	"Emerald Wardens", "Wardens of Time",
}

-- Your factions: { {name=, standing=1..8, value=} }
function S.Factions()
	local out = {}
	local R = C_Reputation
	if R and R.GetNumFactions and R.GetFactionDataByIndex then
		for i = 1, R.GetNumFactions() or 0 do
			local d = R.GetFactionDataByIndex(i)
			if d and d.name and not (d.isHeader and not d.isHeaderWithRep) then
				out[#out + 1] = { name = d.name, standing = d.reaction, value = d.currentStanding }
			end
		end
	elseif GetNumFactions and GetFactionInfo then
		for i = 1, GetNumFactions() or 0 do
			local name, _, standing, _, _, value, _, _, isHeader, _, hasRep = GetFactionInfo(i)
			if name and (not isHeader or hasRep) then
				out[#out + 1] = { name = name, standing = standing, value = value }
			end
		end
	end
	return out
end

function S.FindFaction(name)
	local l = Lower(Trim(name))
	if l == "" then return end
	local partial
	for _, f in ipairs(S.Factions()) do
		local fl = Lower(f.name)
		if fl == l or fl == "the " .. l then return f end
		if not partial and fl:find(l, 1, true) then partial = f end
	end
	return partial
end

---------------------------------------------------------------------------
-- Places
---------------------------------------------------------------------------

S.CAPITALS = { "Orgrimmar", "Undercity", "Thunder Bluff", "Stormwind City", "Ironforge", "Darnassus" }
S.ZONES = {
	"Durotar", "Mulgore", "The Barrens", "Tirisfal Glades", "Silverpine Forest", "Ashenvale", "Stonetalon Mountains",
	"Thousand Needles", "Desolace", "Dustwallow Marsh", "Feralas", "Tanaris", "Azshara", "Felwood", "Un'Goro Crater",
	"Winterspring", "Silithus", "Moonglade", "Teldrassil", "Darkshore", "Elwynn Forest", "Dun Morogh", "Westfall",
	"Loch Modan", "Redridge Mountains", "Duskwood", "Wetlands", "Hillsbrad Foothills", "Alterac Mountains",
	"Arathi Highlands", "Stranglethorn Vale", "Badlands", "Swamp of Sorrows", "The Hinterlands", "Searing Gorge",
	"Blasted Lands", "Burning Steppes", "Western Plaguelands", "Eastern Plaguelands", "Deadwind Pass",
	"Razor Hill", "Sen'jin Village", "Crossroads", "Camp Taurajo", "Ratchet", "Booty Bay", "Gadgetzan", "Everlook",
	"Tarren Mill", "Hammerfall", "Kargath", "Stonard", "Brill", "The Sepulcher", "Splintertree Post", "Bloodhoof Village",
	"Valley of Trials", "Light's Hope Chapel", "Cenarion Hold", "Thorium Point", "Grom'gol Base Camp",
}
for _, c in ipairs(S.CAPITALS) do table.insert(S.ZONES, 1, c) end

-- Places you reach by opening a window, and the events that say so.
S.SPOTS = {
	bank = { label = "the bank", open = "BANKFRAME_OPENED", close = "BANKFRAME_CLOSED" },
	ah = { label = "the auction house", open = "AUCTION_HOUSE_SHOW", close = "AUCTION_HOUSE_CLOSED" },
	mail = { label = "a mailbox", open = "MAIL_SHOW", close = "MAIL_CLOSED" },
	vendor = { label = "a vendor", open = "MERCHANT_SHOW", close = "MERCHANT_CLOSED" },
	trainer = { label = "a trainer", open = "TRAINER_SHOW", close = "TRAINER_CLOSED" },
	flight = { label = "a flight master", open = "TAXIMAP_OPENED", close = "TAXIMAP_CLOSED" },
}
local SPOT_WORDS = {
	bank = "bank", ["the bank"] = "bank", ["auction house"] = "ah", ["the auction house"] = "ah", ah = "ah", ["the ah"] = "ah",
	mailbox = "mail", ["the mailbox"] = "mail", ["a mailbox"] = "mail", mail = "mail", ["the mail"] = "mail",
	vendor = "vendor", ["a vendor"] = "vendor", ["the vendor"] = "vendor", merchant = "vendor", ["a merchant"] = "vendor", shop = "vendor",
	trainer = "trainer", ["a trainer"] = "trainer", ["the trainer"] = "trainer", ["my trainer"] = "trainer",
	["flight master"] = "flight", ["a flight master"] = "flight", ["the flight master"] = "flight", ["flight path"] = "flight",
	inn = "inn", ["an inn"] = "inn", ["the inn"] = "inn", town = "city", city = "city", ["a city"] = "city", ["the city"] = "city",
	capital = "city", ["a capital"] = "city", dungeon = "dungeon", ["a dungeon"] = "dungeon", instance = "dungeon",
}
S.open = {} -- spot key -> true while that window is open

-- The place key we store: a spot key above, or "zone:<lowercase name>".
local function PlaceKey(text)
	local l = Lower(Trim(text))
	if SPOT_WORDS[l] then return SPOT_WORDS[l] end
	if #l >= 3 then return "zone:" .. l end
end

function S.PlaceLabel(key)
	if not key then return "" end
	local spot = S.SPOTS[key]
	if spot then return spot.label end
	if key == "city" then return "a city" end
	if key == "inn" then return "an inn" end
	if key == "dungeon" then return "a dungeon" end
	return (key:gsub("^zone:", ""):gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end))
end

local function ZoneTexts()
	local out = {}
	for _, fname in ipairs({ "GetRealZoneText", "GetZoneText", "GetSubZoneText", "GetMinimapZoneText" }) do
		local f = rawget(_G, fname)
		if type(f) == "function" then
			local ok, t = pcall(f)
			if ok and type(t) == "string" and t ~= "" then out[#out + 1] = Lower(t) end
		end
	end
	return out
end

-- Every zone and area you pass through, for suggestions (db.places).
function S.NotePlaces()
	local db = DB()
	if not db then return end
	db.places = db.places or {}
	for _, fname in ipairs({ "GetRealZoneText", "GetZoneText", "GetSubZoneText" }) do
		local f = rawget(_G, fname)
		if type(f) == "function" then
			local ok, t = pcall(f)
			if ok and type(t) == "string" and #t >= 3 then db.places[t] = true end
		end
	end
end

function S.InPlace(key)
	if not key then return false end
	if S.SPOTS[key] then return S.open[key] and true or false end
	if key == "inn" then return IsResting and IsResting() and true or false end
	if key == "dungeon" then
		local inside, kind = false, nil
		if IsInInstance then inside, kind = IsInInstance() end
		return inside and (kind == "party" or kind == "raid") or false
	end
	local zones = ZoneTexts()
	if key == "city" then
		for _, z in ipairs(zones) do
			for _, c in ipairs(S.CAPITALS) do if z == Lower(c) then return true end end
		end
		return false
	end
	local want = key:gsub("^zone:", "")
	for _, z in ipairs(zones) do
		if z == want or z:find(want, 1, true) then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Reading a task
---------------------------------------------------------------------------

-- Splits a place off the front or back: "When in city, X", "In Durotar: X",
-- "At the bank: X", "X when in Orgrimmar", "X at the bank".
local function SplitPlace(text)
	local l = Lower(text)
	local place, rest = l:match("^when%s+[ia][nt]%s+(.-)%s*[,:]%s*()")
	if not place then place, rest = l:match("^[ia][nt]%s+(.-)%s*:%s*()") end
	if not place then place, rest = l:match("^next time [ia][nt]%s+(.-)%s*[,:]%s*()") end
	if place and rest then
		local key = PlaceKey(place)
		if key then return key, Trim(text:sub(rest)) end
	end
	local at = l:match("()%s+when%s+[ia][nt]%s+[^,]+$")
	if at then
		local key = PlaceKey(l:sub(at):match("when%s+[ia][nt]%s+(.+)$"))
		if key then return key, Trim(text:sub(1, at - 1)) end
	end
	for word, key in pairs(SPOT_WORDS) do
		if S.SPOTS[key] and #word > 4 then
			local s = l:find("%s+at%s+" .. word:gsub("%p", "%%%0") .. "$")
			if s then return key, Trim(text:sub(1, s - 1)) end
		end
	end
	return nil, text
end

-- "1g 20s", "1.5g", "50s 3c", "120" (gold) -> copper
function S.ParseMoney(t)
	t = Lower(t or "")
	local total, any = 0, false
	for n, u in t:gmatch("([%d%.]+)%s*([gsc])") do
		local v = tonumber(n)
		if v then
			total = total + v * (u == "g" and 10000 or u == "s" and 100 or 1)
			any = true
		end
	end
	if not any then
		local g = tonumber(t:match("^%s*([%d%.]+)%s*$"))
		if g then return math.floor(g * 10000) end
		return nil
	end
	return math.floor(total)
end

-- copper -> "1g 20s 5c" (plain text, so it can sit in a task you edit)
function S.Money(c)
	if not c then return "?" end
	c = math.floor(c)
	local g, s2, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s2 > 0 then out[#out + 1] = s2 .. "s" end
	if cp > 0 or #out == 0 then out[#out + 1] = cp .. "c" end
	return table.concat(out, " ")
end

local function Ago(t)
	if not t then return "" end
	local now = time and time() or t
	local m = math.max(0, math.floor((now - t) / 60))
	if m < 2 then return "just now" end
	if m < 60 then return m .. " min ago" end
	if m < 48 * 60 then return math.floor(m / 60) .. " h ago" end
	return math.floor(m / 1440) .. " days ago"
end

local STRIP_TAIL = { "%s+on%s+.+$", "%s+for%s+.+$", "%s+from%s+.+$", "%s+in%s+.+$", "%s+at%s+.+$" }

-- An item name, maybe followed by "on shaman", "for my alt"...
-- Returns id, proper name, and the part of the text that named it.
local function ResolveName(name)
	local id, n = S.FindItem(name)
	if id then return id, n, name end
	for _, pat in ipairs(STRIP_TAIL) do
		local short = name:gsub(pat, "")
		if short ~= name then
			id, n = S.FindItem(short)
			if id then return id, n, short end
		end
	end
end

-- Works out what a line of text tracks. Returns a spec table:
--   kind = nil | "item" | "craft" | "rep" | "count" | "quest"
--   id, need, name, faction, target, where
function S.Parse(text)
	text = Trim(text)
	local spec = {}
	local where, body = SplitPlace(text)
	spec.where = where
	local l = Lower(body)

	-- an item link shift-clicked into the text
	local linkId, linkName = body:match("|Hitem:(%d+)[^|]*|h%[(.-)%]|h")
	linkId = tonumber(linkId)
	if linkId then S.Remember(linkId, linkName) end

	-- Craft N <item>
	local cn, cname = l:match("^craft%s+(%d+)%s*x?%s+(.+)$")
	if not cn then cname = l:match("^craft%s+(.+)$") or l:match("^make%s+(.+)$") end
	if cname then
		if not cn then
			local nm, q = cname:match("^(.-)%s*[x]%s*(%d+)$")
			if not nm then nm, q = cname:match("^(.-)%s+%((%d+)%)$") end
			if nm and nm ~= "" then cname, cn = nm, q end
		end
		local n = tonumber(cn) or 1
		local at = l:find(cname, 1, true) or 1
		local raw = body:sub(at, at + #cname - 1)
		spec.kind, spec.need = "craft", n
		if linkId then
			spec.id, spec.name = linkId, linkName
		else
			local id, _, pname = S.FindRecipe(raw)
			local used = raw
			if not id then
				for _, pat in ipairs(STRIP_TAIL) do
					local short = raw:gsub(pat, "")
					if short ~= raw then id, _, pname = S.FindRecipe(short); used = short end
					if id then break end
				end
			end
			spec.id, spec.name = id, pname or raw
			if id then spec.typed = used end
		end
		return spec
	end

	-- Sell N X [for price each]: counts down as they leave your bags
	local sn, sname = l:match("^sell%s+(%d+)%s*x?%s+(.+)$")
	if sname then
		local raw = body:sub(#body - #sname + 1)
		local id, iname, used
		if linkId then id, iname = linkId, linkName else id, iname, used = ResolveName(raw) end
		spec.kind, spec.need = "sell", tonumber(sn)
		spec.id, spec.name, spec.typed = id, iname or raw, used
		spec.price = S.ParseMoney(l:match("%sfor%s+(.-)%s*e?a?c?h?$") or "")
		return spec
	end

	-- Track price of X [below 1g]: the latest auction price (CashPal)
	local pname = l:match("^track%s+price%s+of%s+(.+)$") or l:match("^price%s+of%s+(.+)$")
		or l:match("^price%s+(.+)$") or l:match("^watch%s+(.+)%s+price.*$") or l:match("^watch%s+price%s+of%s+(.+)$")
	if pname then
		local target, want
		local cut = pname:match("^(.-)%s+below%s+.+$") or pname:match("^(.-)%s+under%s+.+$")
		if cut then
			target = S.ParseMoney(pname:match("%s+below%s+(.+)$") or pname:match("%s+under%s+(.+)$"))
			want = "below"
		else
			cut = pname:match("^(.-)%s+above%s+.+$") or pname:match("^(.-)%s+over%s+.+$")
			if cut then target = S.ParseMoney(pname:match("%s+above%s+(.+)$") or pname:match("%s+over%s+(.+)$")); want = "above" end
		end
		local nameL = cut or pname
		local at = l:find(nameL, 1, true) or 1
		local raw = body:sub(at, at + #nameL - 1)
		local id, iname
		if linkId then id, iname = linkId, linkName else id, iname = S.FindItem(raw) end
		spec.kind, spec.id, spec.name, spec.typed = "price", id, iname or raw, id and not linkId and raw or nil
		spec.target, spec.want = target, want
		return spec
	end

	-- Get friendly with X / Friendly with X / Reach revered with X
	local w1, w2, fac = l:match("^(%a+)%s+(%a+)%s+with%s+(.+)$")
	local standing = w2 and S.STANDINGS[w2]
	if not standing then
		w1, fac = l:match("^(%a+)%s+with%s+(.+)$")
		standing = w1 and S.STANDINGS[w1]
	end
	if standing and fac then
		local raw = body:sub(#body - #fac + 1)
		local f = S.FindFaction(raw)
		spec.kind, spec.target = "rep", standing
		spec.faction = f and f.name or raw
		if f then spec.typed = raw end
		return spec
	end

	-- "Grind rep with X", "X rep", "reputation with X": aim for your next rank
	local rfac = l:match("^.-rep%s+with%s+(.+)$") or l:match("^.-reputation%s+with%s+(.+)$")
		or l:match("^%a+%s+(.-)%s+rep$") or l:match("^(.-)%s+rep$") or l:match("^(.-)%s+reputation$")
	if rfac and rfac ~= "" then
		local raw = body:sub(#body - #rfac + 1)
		local tail = l:match("%s+rep$") or l:match("%s+reputation$")
		if tail then raw = body:sub(#body - #rfac - #tail + 1, #body - #tail) end
		local f = S.FindFaction(raw)
		spec.kind = "rep"
		spec.faction = f and f.name or raw
		if f then spec.typed = raw end
		spec.target = math.min(8, math.max(5, ((f and f.standing) or 4) + 1))
		return spec
	end

	-- counts: "Farm 125 X", "125 X", "X x125", "X (125)"
	local verb, n, name = body:match("^(%a+)%s+(%d+)%s*x?%s+(.+)$")
	if not n then n, name = body:match("^(%d+)%s*x?%s+(.+)$") end
	if not n then name, n = body:match("^(.-)%s+[xX]%s*(%d+)$") end
	if not n then name, n = body:match("^(.-)%s+%((%d+)%)$") end
	n = tonumber(n)
	if n and n > 0 and name then
		spec.need = n
		local id, iname
		local used
		if linkId then id, iname = linkId, linkName else id, iname, used = ResolveName(name) end
		if id then
			spec.kind, spec.id, spec.name, spec.typed = "item", id, iname, used
		else
			spec.kind, spec.name = "count", name
		end
		return spec
	end
	if linkId then
		spec.kind, spec.id, spec.name, spec.need = "item", linkId, linkName, 1
		return spec
	end

	-- a quest in your log, by its title
	if ns.Track then
		local title = l:gsub("^do%s+", ""):gsub("^finish%s+", ""):gsub("^complete%s+", ""):gsub("^turn in%s+", ""):gsub("^quests?%s+", ""):gsub("^track%s+", "")
		for _, q in ipairs(ns.Track.Quests()) do
			if q.title and Lower(q.title) == title then
				spec.kind, spec.id, spec.name = "quest", q.id, q.title
				return spec
			end
		end
	end
	return spec
end

local FIELDS = { "kind", "id", "need", "name", "faction", "target", "where", "have", "ticks", "owner", "price", "want", "seen",
	"met", "ready", "turnedIn", "status", "prog", "parts", "inside" }

-- Swaps what you typed ("durotar") for the real name ("Durotar Supply and
-- Logistics") and starts the line with a capital.
local function Tidy(text, typed, proper)
	if typed and proper and typed ~= proper and not text:find("|H") then
		local s0 = Lower(text):find(Lower(typed), 1, true)
		if s0 then text = text:sub(1, s0 - 1) .. proper .. text:sub(s0 + #typed) end
	end
	return (text:gsub("^%l", string.upper))
end

-- The proper spelling of a place you typed, if we know it.
local function ProperPlace(key)
	local want = key and key:match("^zone:(.+)$")
	if not want then return end
	for _, z in ipairs(S.ZONES) do if Lower(z) == want then return z end end
	local db = DB()
	for z in pairs(db and db.places or {}) do if Lower(z) == want then return z end end
end

-- Re-reads item.text and sets what it tracks.
function S.Apply(item)
	for _, k in ipairs(FIELDS) do item[k] = nil end
	local spec = S.Parse(item.text or "")
	local proper = spec.kind == "rep" and spec.faction or spec.name
	local text = Tidy(item.text or "", spec.typed, proper)
	local place = ProperPlace(spec.where)
	if place then text = Tidy(text, (spec.where:gsub("^zone:", "")), place) end
	item.text = text
	spec.typed = nil
	for k, v in pairs(spec) do item[k] = v end
	if item.kind == "quest" then item.owner = UnitName and UnitName("player") end
	if item.where then item.inside = S.InPlace(item.where) end
	return item
end

---------------------------------------------------------------------------
-- Progress for the new kinds: returns met (bool or nil) and status lines,
-- and sets item.prog = { have, need } and, for crafts, item.parts.
---------------------------------------------------------------------------

local function Count(id) return ns.Track and ns.Track.ItemCount(id) or 0 end

function S.Status(item)
	local kind = item.kind
	if kind == "count" then
		-- an item we couldn't name yet may turn up in your bags later
		local id, n = ResolveName(item.name or "")
		if id then
			item.kind, item.id, item.name = "item", id, n
			return S.Status(item)
		end
		local have, need = item.have or 0, item.need or 1
		item.prog = { have, need }
		return have >= need, { { text = ("%d / %d (mouse wheel on the list to count)"):format(have, need), good = have >= need } }
	elseif kind == "item" then
		local have, need = Count(item.id), item.need or 1
		item.prog = { have, need }
		return have >= need, { { text = ("%d / %d in your bags"):format(have, need), good = have >= need } }
	elseif kind == "craft" then
		if not item.id then
			local id, _, n = S.FindRecipe(item.name or "")
			if id then item.id, item.name = id, n end
		end
		local need = item.need or 1
		local made = item.id and Count(item.id) or 0
		item.prog = { made, need }
		local rec = item.id and S.Recipes()[item.id]
		if not rec then
			item.parts = nil
			return made >= need and item.id ~= nil, { { text = "Open your profession window once so NotePal learns this recipe.", grey = true } }
		end
		local crafts = math.ceil(need / (rec.made or 1))
		local parts, lines = {}, {}
		for _, r in ipairs(rec.r) do
			local rid, per = r[1], r[2]
			local pneed = per * crafts
			local have = Count(rid)
			local done = have >= pneed or (item.ticks and item.ticks[rid]) or made >= need
			parts[#parts + 1] = { id = rid, need = pneed, have = have, done = done and true or false }
			lines[#lines + 1] = { text = ("%s %d / %d"):format(ItemName(rid) or ("Item " .. rid), have, pneed), good = done }
		end
		item.parts = parts
		return made >= need, lines
	elseif kind == "sell" then
		if not item.id then
			local id, n = ResolveName(item.name or "")
			if id then item.id, item.name = id, n end
		end
		local need = item.need or 1
		local have = item.id and Count(item.id) or need
		local gone = math.max(0, need - have)
		item.prog = { gone, need }
		local lines = { { text = ("%d still in your bags"):format(math.min(have, need)), good = have == 0 } }
		if item.price then lines[#lines + 1] = { text = "Sell for " .. S.Money(item.price) .. " each" } end
		return item.id ~= nil and have == 0, lines
	elseif kind == "price" then
		if not item.id then
			local id, n = S.FindItem(item.name or "")
			if id then item.id, item.name = id, n end
		end
		item.prog = nil
		local api = rawget(_G, "CashPalAPI")
		if not item.id then return nil, { { text = "Shift-click the item into the line, or have it in your bags once.", grey = true } } end
		if not (api and api.AuctionPrice) then return nil, { { text = "Needs CashPal for auction prices.", grey = true } } end
		local ok, price, when = pcall(api.AuctionPrice, item.id)
		if not ok or not price then
			item.seen = nil
			return nil, { { text = "No auction price seen yet. Scan the auction house with CashPal.", grey = true } }
		end
		item.seen = { price, when }
		local lines = { { text = ("Lowest on the auction house: %s (%s)"):format(S.Money(price), Ago(when)) } }
		local met
		if item.target and item.want then
			met = (item.want == "below" and price <= item.target) or (item.want == "above" and price >= item.target)
			lines[#lines + 1] = { text = ("Tell me when it's %s %s"):format(item.want, S.Money(item.target)), good = met }
		end
		return met, lines
	elseif kind == "rep" then
		local f = S.FindFaction(item.faction or "")
		local target = item.target or 5
		local goal = S.THRESHOLD[target] or 3000
		if not f then
			item.prog = nil
			return nil, { { text = "Not on your reputation list yet", grey = true } }
		end
		item.faction = f.name
		local value = f.value or 0
		item.prog = { value, goal }
		local met = (f.standing or 0) >= target or value >= goal
		local now = S.STANDING_NAMES[f.standing or 4] or "?"
		return met, { { text = ("%s, %d / %d"):format(now, value, goal), good = met } }
	end
end

function S.Handles(kind)
	return kind == "count" or kind == "craft" or kind == "rep" or kind == "sell" or kind == "price"
end

-- The price as shown after a price-watch task: "12s 30c, 2 h ago".
function S.PriceText(item)
	if not item.seen then return nil end
	return S.Money(item.seen[1]) .. ", " .. Ago(item.seen[2])
end

---------------------------------------------------------------------------
-- Colouring for the on-screen list
---------------------------------------------------------------------------

local GREEN, BLUE, PLACE = "|cff7ddc5a", "|cff7aa7ff", "|cff9ab8d8"
local CLASSES = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }

-- "shaman" -> "[Ss][Hh][Aa]..." so gsub can match any case.
local function AnyCase(s)
	return (s:gsub("%a", function(c) return "[" .. c:upper() .. c:lower() .. "]" end):gsub("([%-%.%(%)%+%*%?%^%$])", "%%%1"))
end

local function Paint(text, word, color)
	if not word or word == "" then return text end
	local s, e = text:lower():find(word:lower(), 1, true)
	if not s then return text end
	return text:sub(1, s - 1) .. color .. text:sub(s, e) .. "|r" .. text:sub(e + 1)
end

local function QualityColor(id)
	local q = id and Quality(id)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c and c.hex then return c.hex end
	if c and c.r then return ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) end
	return BLUE
end

-- The text as shown on the list: verb green, item in its quality colour,
-- faction blue, class names in class colours, place greyed.
function S.Display(item)
	local text = item.text or ""
	if text:find("|H") then return text end -- has a link: keep the game's colours
	local where, body = SplitPlace(text)
	local prefix = ""
	if where then
		local cut = #text - #body
		prefix = PLACE .. text:sub(1, cut) .. "|r"
		text = body
	end
	local k = item.kind
	if k == "craft" or k == "item" or k == "count" or k == "rep" or k == "sell" or k == "price" then
		local first = text:match("^(%a+)%s")
		if first and not tonumber(first) and Lower(first) ~= Lower((item.name or ""):match("^(%a+)") or "") then
			local stop = (k == "rep") and text:lower():find("%swith%s") or nil
			local verbEnd = stop and (stop + 4) or #first
			local num = text:sub(verbEnd + 1):match("^%s+%d+")
			if num and k ~= "rep" then verbEnd = verbEnd + #num end
			text = GREEN .. text:sub(1, verbEnd) .. "|r" .. text:sub(verbEnd + 1)
		end
		if k == "rep" then
			text = Paint(text, (item.faction or ""):gsub("^The ", ""), BLUE)
		elseif item.id and (k == "craft" or k == "item" or k == "sell" or k == "price") then
			text = Paint(text, item.name, QualityColor(item.id))
		end
	end
	for _, c in ipairs(CLASSES) do
		local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c:upper()]
		local hex = col and (col.colorStr and ("|c" .. col.colorStr) or (col.r and ("|cff%02x%02x%02x"):format(col.r * 255, col.g * 255, col.b * 255)))
		if hex then
			text = text:gsub("%f[%a]" .. AnyCase(c) .. "%f[%A]", function(m) return hex .. m .. "|r" end)
		end
	end
	return prefix .. text
end

---------------------------------------------------------------------------
-- Suggestions while typing: places, reputations, recipes, items, quests.
-- Each: { label = shown, text = what goes in the box, select = {from, to}
-- to highlight (a number to change), quest = {id, title} to track a quest }
---------------------------------------------------------------------------

local MAX_SUGGEST = 8

-- The actions NotePal knows, in the order they're offered.
-- what: the kind of thing that comes next, for the suggestions after it.
S.ACTIONS = {
	{ text = "Get friendly with ", what = "rep", help = "reputation" },
	{ text = "Get honored with ", what = "rep", help = "reputation" },
	{ text = "Get revered with ", what = "rep", help = "reputation" },
	{ text = "Get exalted with ", what = "rep", help = "reputation" },
	{ text = "Craft ", what = "craft", help = "a recipe you know, with its reagents" },
	{ text = "Farm ", what = "item", help = "an item, counted from your bags" },
	{ text = "Collect ", what = "item", help = "an item, counted from your bags" },
	{ text = "Buy ", what = "item", help = "an item, counted from your bags" },
	{ text = "Sell ", what = "item", help = "counts down as they leave your bags" },
	{ text = "Track price of ", what = "price", help = "the latest auction price (CashPal)" },
	{ text = "Kill ", help = "a count you bump with the mouse wheel" },
	{ text = "Quest ", what = "quest", help = "track a quest from your log" },
	{ text = "Turn in ", what = "quest", help = "track a quest from your log" },
	{ text = "Train ", help = "a note" },
	{ text = "When in ", what = "place", help = "a reminder when you get there" },
	{ text = "When at the bank, ", help = "a reminder at the bank" },
	{ text = "When at the auction house, ", help = "a reminder at the auction house" },
	{ text = "When at a mailbox, ", help = "a reminder at a mailbox" },
	{ text = "When at a vendor, ", help = "a reminder at any vendor" },
	{ text = "When at a trainer, ", help = "a reminder at any trainer" },
}
-- What an empty line offers: one row per action.
S.MENU = {
	{ "Get friendly with ", "Get <rank> with", "reputation progress", "Interface\\Icons\\INV_Misc_Note_02" },
	{ "Craft ", "Craft", "a recipe, with its reagents", "Interface\\Icons\\Trade_BlackSmithing" },
	{ "Farm ", "Farm / Collect / Buy", "an item, counted from your bags", "Interface\\Icons\\INV_Misc_Bag_10" },
	{ "Sell ", "Sell", "counts down as they leave your bags", "Interface\\Icons\\INV_Misc_Coin_02" },
	{ "Track price of ", "Track price of", "the latest auction price (CashPal)", "Interface\\Icons\\INV_Misc_Coin_17" },
	{ "Kill ", "Kill", "a count you bump with the mouse wheel", "Interface\\Icons\\Ability_DualWield" },
	{ "Quest ", "Quest", "a quest from your log, with its objectives", "Interface\\GossipFrame\\AvailableQuestIcon" },
	{ "Train ", "Train", "a note to visit a trainer", "Interface\\Icons\\INV_Misc_Book_09" },
	{ "When in ", "When in <place>,", "a reminder when you get there", "Interface\\Icons\\INV_Misc_Map_01" },
	{ "When at ", "When at <the bank / a vendor...>,", "a reminder when you open it", "Interface\\Icons\\INV_Misc_Map_01" },
}
function S.ActionMenu()
	local out = {}
	for _, m in ipairs(S.MENU) do
		out[#out + 1] = { text = m[1], label = "|cff7ddc5a" .. m[2] .. "|r  |cffaaaaaa" .. m[3] .. "|r", icon = m[4] }
	end
	return out
end

local ITEM_VERBS = { sell = "Sell", farm = "Farm", collect = "Collect", buy = "Buy", get = "Get", gather = "Gather", loot = "Loot",
	mine = "Mine", skin = "Skin", fish = "Fish", make = "Make" }

local ICON_PLACE, ICON_REP, ICON_QUEST = "Interface\\Icons\\INV_Misc_Map_01", "Interface\\Icons\\INV_Misc_Note_02", "Interface\\GossipFrame\\AvailableQuestIcon"
local ICON_ACTION = "Interface\\Icons\\INV_Misc_Note_01"

local function Places()
	local list, seen = {}, {}
	for _, z in ipairs(S.ZONES) do list[#list + 1] = z; seen[z] = true end
	local db = DB()
	if db and db.places then
		local extra = {}
		for z in pairs(db.places) do if not seen[z] then extra[#extra + 1] = z end end
		table.sort(extra)
		for _, z in ipairs(extra) do list[#list + 1] = z end
	end
	return list
end

-- Factions matching q: yours first (with standing), then ones you haven't met.
local function Factions(q)
	local out, mine = {}, {}
	for _, f in ipairs(S.Factions()) do
		mine[Lower(f.name)] = true
		if q == "" or Lower(f.name):find(q, 1, true) then out[#out + 1] = f end
	end
	for _, name in ipairs(S.FACTIONS) do
		if not mine[Lower(name)] and (q == "" or Lower(name):find(q, 1, true)) then out[#out + 1] = { name = name } end
	end
	return out
end

local function RepLabel(f)
	return "|cff7ddc5aReputation|r " .. f.name .. (f.standing and (" |cffaaaaaa(" .. S.STANDING_NAMES[f.standing] .. ")|r") or "")
end

local function NextRank(f)
	return Lower(S.STANDING_WORDS[math.min(8, math.max(5, ((f and f.standing) or 4) + 1))])
end

-- Items matching q: your bags and every item name we've learned; for "Buy",
-- also what vendors sell (MapPal, when it's installed).
local function Items(q, verb)
	local out, seen = {}, {}
	if #q < 2 then return out end
	for _, e in ipairs(ns.Track and ns.Track.Bags() or {}) do
		if Lower(e.name):find(q, 1, true) and not seen[e.id] then
			seen[e.id] = true
			out[#out + 1] = { id = e.id, name = e.name, icon = e.icon, note = e.count .. " in bags", count = e.count }
		end
	end
	local db = DB()
	for lname, id in pairs(db and db.itemNames or {}) do
		if lname:find(q, 1, true) and not seen[id] then
			local n = ItemName(id)
			if n then
				seen[id] = true
				out[#out + 1] = { id = id, name = n, icon = ns.Track and ns.Track.ItemIcon(id) }
			end
		end
	end
	local mp = rawget(_G, "MapPalAPI")
	if verb == "buy" and type(mp) == "table" and type(mp.VendorSearch) == "function" then
		local ok, list = pcall(mp.VendorSearch, q, 8)
		for _, e in ipairs(ok and type(list) == "table" and list or {}) do
			if not seen[e.id] then
				seen[e.id] = true
				out[#out + 1] = { id = e.id, name = e.name, icon = ns.Track and ns.Track.ItemIcon(e.id), note = "vendors sell it" }
			end
		end
	end
	return out
end

local function Recipes(q)
	local out = {}
	for id in pairs(S.Recipes()) do
		local n = ItemName(id)
		if n and (q == "" or Lower(n):find(q, 1, true)) then out[#out + 1] = { id = id, name = n } end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- Each suggestion: { label, text (what goes in the box), select = {from, to}
-- (0-based, a number to change), quest = {id, title} to track a quest, icon }.
-- The first word picks the action; what follows is completed to match it.
function S.Suggest(input)
	local raw = (input or ""):gsub("^%s+", "")
	local l = Lower(raw)
	local out, seen = {}, {}
	if l == "" then return S.ActionMenu() end

	-- "When in Westfall, <task>": suggest the task part as usual
	local pre, rest = raw:match("^([Ww][Hh][Ee][Nn]%s+[IiAa][NnTt]%s+[^,:]+[,:]%s*)(.*)$")
	if pre then
		local inner
		if rest == "" then
			inner = {}
			for _, a in ipairs(S.ACTIONS) do
				if a.text:sub(1, 5) ~= "When " then
					inner[#inner + 1] = { label = "|cff7ddc5a" .. a.text .. "|r|cffaaaaaa" .. a.help .. "|r", text = a.text, icon = "Interface\\Icons\\INV_Misc_Note_01" }
				end
			end
		else
			inner = S.Suggest(rest)
		end
		for _, s in ipairs(inner) do
			if #out >= MAX_SUGGEST then break end
			local text = s.text
			if s.quest then text = "Quest " .. s.quest.title end -- tracked with the reminder, by its title
			out[#out + 1] = { label = s.label, icon = s.icon, text = pre .. text,
				select = s.select and { s.select[1] + #pre, s.select[2] + #pre } or nil }
		end
		return out
	end
	local function Add(s)
		if #out >= MAX_SUGGEST or seen[s.text] then return end
		seen[s.text] = true
		out[#out + 1] = s
	end

	-- "Get friendly with dur" -> factions
	local head, q = l:match("^(%a+%s+%a+%s+with%s+)(.*)$")
	if head and not S.STANDINGS[head:match("^%a+%s+(%a+)")] then head = nil end
	if not head then
		head, q = l:match("^(%a+%s+with%s+)(.*)$")
		if head and not S.STANDINGS[head:match("^(%a+)")] then head = nil end
	end
	if not head then head, q = l:match("^(.-reputation%s+with%s+)(.*)$") end
	if not head then head, q = l:match("^(.-rep%s+with%s+)(.*)$") end
	if head then
		for _, f in ipairs(Factions(q)) do
			Add({ label = RepLabel(f), text = raw:sub(1, #head) .. f.name, icon = ICON_REP })
		end
		return out
	end

	-- "When in ra" -> places, "When at" -> spots
	q = l:match("^when%s+in%s+([^,:]*)$")
	if q then
		for _, z in ipairs(Places()) do
			if q == "" or Lower(z):find(q, 1, true) then
				Add({ label = "|cff9ab8d8Reminder|r when in " .. z, text = "When in " .. z .. ", ", icon = ICON_PLACE })
			end
		end
		Add({ label = "|cff9ab8d8Reminder|r in any city", text = "When in a city, ", icon = ICON_PLACE })
		return out
	end
	if l:match("^when%s+at%s+[^,:]*$") or l == "when" or l == "when " then
		for _, a in ipairs(S.ACTIONS) do
			if a.text:sub(1, 5) == "When " and Lower(a.text):find(l, 1, true) == 1 then
				Add({ label = "|cff9ab8d8" .. a.text:gsub(",%s*$", "") .. "|r", text = a.text, icon = ICON_PLACE })
			end
		end
		return out
	end

	-- "Craft 2 run" -> recipes
	local cn, cq = l:match("^craft%s+(%d*)%s*(.*)$")
	if cq then
		local n = tonumber(cn) or 1
		for _, r in ipairs(Recipes(cq)) do
			local text = "Craft " .. n .. " " .. r.name
			Add({ label = "|cff7ddc5aCraft|r " .. r.name, text = text, select = cn == "" and { 6, 7 } or nil,
				icon = ns.Track and ns.Track.ItemIcon(r.id) })
		end
		if #out == 0 and cq ~= "" then
			Add({ label = "|cffaaaaaaOpen your profession window once so NotePal learns its recipes.|r", text = raw })
		end
		return out
	end

	-- "Quest fi", "Turn in fi", "Track fi" -> quests: your log first (any
	-- length), then every quest you can do
	q = l:match("^turn%s+in%s+(.*)$") or l:match("^quests?%s+(.*)$") or l:match("^track%s+(.*)$")
	if not q and (l == "quest" or l == "quests") then q = "" end
	if q and ns.Track then
		for _, e in ipairs(ns.Track.Quests()) do
			if e.title and (q == "" or Lower(e.title):find(q, 1, true)) then
				Add({ label = "|cffffd200Quest|r " .. e.title .. " |cffaaaaaa(in your log)|r", text = "Turn in " .. e.title, quest = { id = e.id, title = e.title }, icon = ICON_QUEST })
			end
		end
		for _, r in ipairs(#q >= 2 and ns.Track.Search(q) or {}) do
			if r.kind == "quest" then
				Add({ label = "|cffffd200Quest|r " .. r.name .. " |cffaaaaaa" .. (r.note or "") .. "|r", text = "Turn in " .. r.name, quest = { id = r.id, title = r.name }, icon = ICON_QUEST })
			end
		end
		return out
	end

	-- "Track price of run" -> items
	q = l:match("^track%s+price%s+of%s+(.*)$") or l:match("^price%s+of%s+(.*)$")
	if q then
		for _, it in ipairs(Items(q)) do
			Add({ label = "|cff7ddc5aTrack price of|r " .. it.name, text = "Track price of " .. it.name, icon = it.icon })
		end
		if #out == 0 and #q >= 2 then
			Add({ label = "|cffaaaaaaShift-click the item from your bags or chat to pick it.|r", text = raw })
		end
		return out
	end

	-- "Farm 20 run" -> items; "Get fr" -> ranks first
	local verb, num, iq = l:match("^(%a+)%s+(%d*)%s*(.*)$")
	if verb and ITEM_VERBS[verb] then
		if verb == "get" and num == "" then
			for _, a in ipairs(S.ACTIONS) do
				if a.what == "rep" and Lower(a.text):find(l, 1, true) == 1 then
					Add({ label = "|cff7ddc5a" .. a.text .. "|r|cffaaaaaa<reputation>|r", text = a.text, icon = ICON_REP })
				end
			end
		end
		for _, it in ipairs(Items(iq, verb)) do
			local n = tonumber(num) or (verb == "sell" and it.count) or 20
			local text = ITEM_VERBS[verb] .. " " .. n .. " " .. it.name
			Add({ label = "|cff7ddc5a" .. ITEM_VERBS[verb] .. "|r " .. it.name .. (it.note and (" |cffaaaaaa(" .. it.note .. ")|r") or ""),
				text = text, select = num == "" and { #ITEM_VERBS[verb] + 1, #ITEM_VERBS[verb] + 1 + #tostring(n) } or nil, icon = it.icon })
		end
		return out
	end

	-- A first word on its own: finish the action ("fa" -> "Farm ").
	if not l:find("%s") then
		for _, a in ipairs(S.ACTIONS) do
			if Lower(a.text):find(l, 1, true) == 1 then
				Add({ label = "|cff7ddc5a" .. a.text:gsub(",%s*$", "") .. "|r |cffaaaaaa" .. a.help .. "|r", text = a.text, icon = ICON_ACTION })
			end
		end
	end
	if #l < 3 then return out end

	-- Any other word: what it could be, best guess first.
	for _, f in ipairs(Factions(l)) do
		Add({ label = RepLabel(f), text = "Get " .. NextRank(f) .. " with " .. f.name, icon = ICON_REP })
	end
	for _, z in ipairs(Places()) do
		if Lower(z):find(l, 1, true) then
			Add({ label = "|cff9ab8d8Reminder|r when in " .. z, text = "When in " .. z .. ", ", icon = ICON_PLACE })
		end
	end
	for _, r in ipairs(Recipes(l)) do
		Add({ label = "|cff7ddc5aCraft|r " .. r.name, text = "Craft 1 " .. r.name, select = { 6, 7 }, icon = ns.Track and ns.Track.ItemIcon(r.id) })
	end
	for _, it in ipairs(Items(l)) do
		Add({ label = "|cff7ddc5aFarm|r " .. it.name .. (it.note and (" |cffaaaaaa(" .. it.note .. ")|r") or ""), text = "Farm 20 " .. it.name, select = { 5, 7 }, icon = it.icon })
	end
	if ns.Track then
		for _, r in ipairs(ns.Track.Search(raw)) do
			if r.kind == "quest" then
				Add({ label = "|cffffd200Quest|r " .. r.name, text = "Turn in " .. r.name, quest = { id = r.id, title = r.name }, icon = ICON_QUEST })
			end
		end
	end
	return out
end
