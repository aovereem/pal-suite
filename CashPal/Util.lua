-- Small helpers: chat output, money text, errors reported once.
local _, ns = ...
local U = {}
ns.U = U

local floor = math.floor

function U.Print(msg)
	print("|cffffd100CashPal|r " .. tostring(msg))
end

-- 21313 -> "2g 13s 13c", coloured like the game's own coins.
function U.Money(copper)
	if not copper then return "-" end
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(copper) end
	copper = floor(copper + 0.5)
	local g, s, c = floor(copper / 10000), floor((copper % 10000) / 100), copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = ("|cffffd100%dg|r"):format(g) end
	if s > 0 then out[#out + 1] = ("|cffc7c7cf%ds|r"):format(s) end
	if c > 0 or #out == 0 then out[#out + 1] = ("|cffeda55f%dc|r"):format(c) end
	return table.concat(out, " ")
end

function U.Ago(seconds)
	if seconds < 60 then return "just now" end
	if seconds < 3600 then return ("%dm ago"):format(floor(seconds / 60)) end
	if seconds < 86400 then return ("%dh ago"):format(floor(seconds / 3600)) end
	return ("%dd ago"):format(floor(seconds / 86400))
end

-- Runs fn; an error goes to chat once per place, since this client may have
-- Lua errors switched off and a silent failure looks like the addon doing nothing.
local reported = {}
function U.Guard(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		U.Print(("something went wrong in %s (shown once): %s"):format(where, tostring(err)))
	end
	return ok
end

U.GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- "itemID:bonus1.bonus2" from an item link: random-suffix gear ("of the Owl", "of
-- Shadow Wrath") is one item id with different bonus ids, and each suffix sells for a
-- very different price. Nil when the link has no bonus ids.
-- item:ID:enchant:gem1:gem2:gem3:gem4:suffix:unique:linkLevel:spec:mask:context:numBonus:bonus...
function U.SuffixKey(link)
	local s = type(link) == "string" and link:match("item:([%-%d:]+)")
	if not s then return nil end
	local f = {}
	for v in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
	local id, n = tonumber(f[1]), tonumber(f[13])
	if not (id and n and n > 0) then return nil end
	local b = {}
	for i = 1, n do
		local v = tonumber(f[13 + i])
		if not v then return nil end
		b[#b + 1] = v
	end
	return id .. ":" .. table.concat(b, ".")
end

-- Weapons and armor: the only items with random suffixes.
local gearCache = {}
function U.IsGear(id)
	local g = gearCache[id]
	if g == nil then
		local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
		local class = f and select(6, f(id))
		g = class == 2 or class == 4
		gearCache[id] = g
	end
	return g
end

-- Names we already know, so a line never reads "item 11176" while the game is
-- still loading the item (it forgets item data often, so names would flip back
-- and forth). Every name the game gives us is saved in CashPalDB.names; these
-- are the disenchant materials, which the tooltip lists most.
U.KNOWN_NAMES = {
	[10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust", [16204] = "Illusion Dust",
	[10938] = "Lesser Magic Essence", [10998] = "Lesser Astral Essence", [11134] = "Lesser Mystic Essence",
	[11174] = "Lesser Nether Essence", [16202] = "Lesser Eternal Essence",
	[10939] = "Greater Magic Essence", [11082] = "Greater Astral Essence", [11135] = "Greater Mystic Essence",
	[11175] = "Greater Nether Essence", [16203] = "Greater Eternal Essence",
	[10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard", [11138] = "Small Glowing Shard",
	[11139] = "Large Glowing Shard", [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
	[14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard", [20725] = "Nexus Crystal",
}

-- An item's name for display: from the game, else saved, else "item 12345".
function U.ItemName(id)
	local name = U.GetItemInfo(id)
	if not name and C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(id) end
	local saved = ns.db and ns.db.names
	if name then
		if saved and saved[id] ~= name then saved[id] = name end
		return name
	end
	PalTip.Ask(id) -- once a minute at most: asking on every redraw keeps tooltips flickering
	return (saved and saved[id]) or U.KNOWN_NAMES[id] or ("item " .. id)
end

-- Asks the game for items ahead of time, so their names are ready.
function U.Preload(ids)
	for id in pairs(ids) do PalTip.Ask(id) end
end
