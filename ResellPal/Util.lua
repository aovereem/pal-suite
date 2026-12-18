-- Small helpers: chat output, money text, errors reported once.
local _, ns = ...
local U = {}
ns.U = U

local floor = math.floor

function U.Print(msg)
	print("|cff33ff99ResellPal|r " .. tostring(msg))
end

-- 21313 -> "2g 13s 13c", coloured like the game's own coins. short drops copper above 1g.
function U.Money(copper, short)
	if not copper then return "-" end
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(copper, short) end
	copper = floor(copper + 0.5)
	local neg = copper < 0
	if neg then copper = -copper end
	local g, s, c = floor(copper / 10000), floor((copper % 10000) / 100), copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = ("|cffffd100%dg|r"):format(g) end
	if s > 0 and not (short and g >= 100) then out[#out + 1] = ("|cffc7c7cf%ds|r"):format(s) end
	if (c > 0 and not (short and g > 0)) or #out == 0 then out[#out + 1] = ("|cffeda55f%dc|r"):format(c) end
	return (neg and "-" or "") .. table.concat(out, " ")
end

function U.Ago(seconds)
	if seconds < 60 then return "just now" end
	if seconds < 3600 then return ("%dm ago"):format(floor(seconds / 60)) end
	if seconds < 86400 then return ("%dh ago"):format(floor(seconds / 3600)) end
	return ("%dd ago"):format(floor(seconds / 86400))
end

function U.Now() return (GetServerTime and GetServerTime()) or time() end

-- Runs fn; an error goes to chat once per place, since a silent failure looks
-- like the addon doing nothing.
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
U.GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- name, quality, icon; the name is "item 12345" while the game is still loading it.
-- The game drops item data now and then, so every name it gives is kept in the saved
-- variables and used while the game is still loading it again.
function U.SavedName(key, name, quality)
	local db = ns.db
	if not db then return nil end
	db.names = db.names or {}
	if name then db.names[key] = (quality or 1) .. ":" .. name; return name, quality end
	local s = db.names[key]
	if s then local q, n = s:match("^(%d+):(.*)$"); return n, tonumber(q) end
end

-- Item info only for items the game already has. GetItemInfo on any other item makes
-- the game load it; ResellPal's lists repaint every second and the game drops loaded
-- items again now and then, so a long Gear deals list kept dozens of items loading
-- all the time and the item tooltip you were hovering flickered to "Retrieving item
-- information" (0.11.2, PalTip watch: 82 loads in 10s, all gear from this list).
-- Missing items are asked for at most once a minute (PalTip.Ask); the saved name fills in.
function U.Cached(id)
	local f = C_Item and C_Item.IsItemDataCachedByID
	if type(f) ~= "function" or not id then return true end -- can't tell: old behaviour
	local ok, yes = pcall(f, id)
	return not ok or yes == true
end

function U.Info(x, id)
	id = id or tonumber(x) or (type(x) == "string" and tonumber(x:match("item:(%d+)")))
	if id and not U.Cached(id) then PalTip.Ask(id); return nil end
	return U.GetItemInfo(x)
end

function U.Item(id)
	local name, _, quality, _, _, _, _, _, _, icon = U.Info(id, id)
	if name then U.SavedName(id, name, quality)
	else
		local n, q = U.SavedName(id)
		if n then name, quality = n, q end
	end
	if not name then PalTip.Ask(id) end
	if not icon and U.GetItemInfoInstant then icon = select(5, U.GetItemInfoInstant(id)) end
	return name or ("item " .. id), quality or 1, icon or 134400, name ~= nil
end

function U.ClassID(id)
	if not U.GetItemInfoInstant then return nil end
	return (select(6, U.GetItemInfoInstant(id)))
end

function U.Count(id)
	local f = (C_Item and C_Item.GetItemCount) or GetItemCount
	if not f then return 0 end
	local ok, n = pcall(f, id, true) -- bags and bank
	return ok and n or 0
end
