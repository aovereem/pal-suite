-- Small helpers: chat output, money text, errors reported once.
local _, ns = ...
local U = {}
ns.PlanU = U

local floor = math.floor

function U.Print(msg)
	print("|cffffd200NotePal:|r " .. tostring(msg))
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

function U.After(sec, fn)
	if C_Timer and C_Timer.After then C_Timer.After(sec, fn) end
end

U.GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Ask the game to load an item, once a minute at most per item.
local asked = {}
function U.Ask(id)
	local now = GetTime and GetTime() or 0
	if asked[id] and now - asked[id] < 60 then return end
	asked[id] = now
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- An item's name for display, or "item 12345" while the game is still loading it.
function U.ItemName(id)
	local name = U.GetItemInfo(id)
	if not name and C_Item and C_Item.GetItemNameByID then name = C_Item.GetItemNameByID(id) end
	if not name then U.Ask(id) end
	return name or ("item " .. id)
end
