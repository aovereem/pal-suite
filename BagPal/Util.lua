-- Small helpers: chat output and errors reported once.
local _, ns = ...
local U = {}
ns.U = U

function U.Print(msg)
	print("|cff7fd4ffBagPal|r " .. tostring(msg))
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
	return ok, err
end

U.GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
U.GetItemSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell

function U.NumSlots(bag)
	if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
	return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- Free slots in a bag and its family (0 = any item; other values = soul bag, quiver...).
function U.FreeSlots(bag)
	local f = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	if not f then return 0, 0 end
	local free, family = f(bag)
	return free or 0, family or 0
end

-- The bags we show: backpack and the equipped bags (bank stays the game's own).
function U.LastBag()
	return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
end

-- { id, count, icon, quality, locked, link, bound } for a bag slot, or nil when it is empty.
function U.SlotInfo(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local i = C_Container.GetContainerItemInfo(bag, slot)
		if not i or not i.itemID then return nil end
		return { id = i.itemID, count = i.stackCount or 1, icon = i.iconFileID, quality = i.quality,
			locked = i.isLocked, link = i.hyperlink, bound = i.isBound }
	end
	if GetContainerItemInfo then
		local icon, count, locked, quality, _, _, link = GetContainerItemInfo(bag, slot)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id then return { id = id, count = count or 1, icon = icon, quality = quality, locked = locked, link = link } end
	end
end

function U.IsQuestItem(bag, slot)
	local f = (C_Container and C_Container.GetContainerItemQuestInfo) or GetContainerItemQuestInfo
	if not f then return false end
	local ok, a, b = pcall(f, bag, slot)
	if not ok then return false end
	if type(a) == "table" then return a.isQuestItem or (a.questID ~= nil), a.questID ~= nil and not a.isActive end
	local c = select(4, pcall(f, bag, slot))
	return a == true or a == 1 or b ~= nil, b ~= nil and not c
end

-- 123456 -> "12g 34s 56c" with the game's coin icons.
function U.Money(copper)
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(tonumber(copper) or 0) end
	copper = math.floor(tonumber(copper) or 0)
	local g, sv, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
	local I = "|TInterface\\MoneyFrame\\UI-%sIcon:12:12:2:0|t"
	local out = {}
	if g > 0 then out[#out + 1] = g .. I:format("Gold") end
	if g > 0 or sv > 0 then out[#out + 1] = sv .. I:format("Silver") end
	out[#out + 1] = c .. I:format("Copper")
	return table.concat(out, " ")
end

local FAMILY = { [1] = "Quiver", [2] = "Ammo pouch", [4] = "Soul bag", [8] = "Leather bag", [32] = "Herb bag",
	[64] = "Enchanting bag", [128] = "Engineering bag", [1024] = "Mining bag" }
function U.FamilyName(f)
	if f == 0 then return "Bags" end
	return FAMILY[f] or "Special bag"
end
