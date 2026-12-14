-- Marks the bag items worth the least (best of vendor, disenchant and auction
-- house after the cut, for the whole stack), so you know what to destroy when
-- your bags are full. A red X and a red edge on the item, in the default bags.
-- Never marked: items with no known value, quest items, keys, ammo, the
-- hearthstone, soul shards, class reagents, fishing poles and profession tools,
-- and anything in an equipment set.
local _, ns = ...
local U, P, DE = ns.U, ns.P, ns.DE
local B = {}
ns.Bags = B

local CUT = 0.05 -- the auction house's cut of a sale
B.CHOICES = { 0, 1, 3, 5, 10 } -- what the menu cycles through; 0 is off

local KEEP = {
	[6948] = true, -- Hearthstone
	[6265] = true, -- Soul Shard
	-- class reagents
	[5565] = true, [16583] = true, -- Infernal Stone, Demonic Figurine
	[17020] = true, [17031] = true, [17032] = true, -- Arcane Powder, Runes of Teleportation/Portals
	[17056] = true, [17028] = true, [17029] = true, -- Light Feather, Holy/Sacred Candle
	[21177] = true, [17033] = true, -- Symbol of Kings, Symbol of Divinity
	[17030] = true, [17026] = true, -- Ankh, Wild Thornroot
	[17034] = true, [17035] = true, [17036] = true, [17037] = true, [17038] = true, -- druid seeds
	[5140] = true, [5530] = true, [8924] = true, [8925] = true, -- Flash/Blinding Powder, poison reagents
	-- profession tools
	[2901] = true, [5956] = true, [7005] = true, [6219] = true, [4471] = true, [10498] = true,
	[6218] = true, [6339] = true, [11130] = true, [11145] = true, [16207] = true, -- enchanting rods
}
local SKIP_CLASS = { [6] = true, [12] = true, [13] = true } -- ammo, quest, key

local function NumSlots(bag)
	if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
	return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- { id, count, bound, locked } for a bag slot, or nil when it is empty.
local function SlotInfo(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local i = C_Container.GetContainerItemInfo(bag, slot)
		if not i or not i.itemID then return nil end
		local bound = i.isBound
		if bound == nil and C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot then
			local ok, b = pcall(C_Item.IsBound, ItemLocation:CreateFromBagAndSlot(bag, slot))
			bound = ok and b or false
		end
		return i.itemID, i.stackCount or 1, bound, i.isLocked
	end
	if GetContainerItemInfo then
		local _, count, locked, _, _, _, link = GetContainerItemInfo(bag, slot)
		local id = link and tonumber(link:match("item:(%d+)"))
		if id then return id, count or 1, false, locked end
	end
end

local function SetItems()
	local ids = {}
	local E = C_EquipmentSet
	if not (E and E.GetEquipmentSetIDs and E.GetItemIDs) then return ids end
	local ok, sets = pcall(E.GetEquipmentSetIDs)
	for _, setID in ipairs(ok and sets or {}) do
		local ok2, items = pcall(E.GetItemIDs, setID)
		for _, id in pairs(ok2 and items or {}) do
			if type(id) == "number" and id > 0 then ids[id] = true end
		end
	end
	return ids
end

-- What a stack is worth at best, in copper; nil when nothing is known or it must be kept.
-- The second value is true while the game is still loading the item.
function B.Value(id, count, bound)
	if KEEP[id] then return nil end
	local _, _, quality, _, _, _, _, _, _, _, sell, classID, subclassID = U.GetItemInfo(id)
	if not quality then return nil, true end
	if SKIP_CLASS[classID] then return nil end
	if classID == 2 and subclassID == 20 then return nil end -- fishing poles
	local best, known = 0, false
	if sell and sell > 0 then best, known = sell * count, true end
	if not bound then
		local ah = P.Last(id)
		if ah then best, known = math.max(best, math.floor(ah.min * (1 - CUT)) * count), true end
	end
	local de
	if not (ns.char and ns.char.de == false) then de = select(2, DE.Materials(id)) end
	if de then best, known = math.max(best, de), true end
	if not known then return nil end
	return best, false, quality
end

-- The cheapest bag slots: marked["bag:slot"] = true, and markedIDs[itemID] = true for tooltips.
B.marked, B.markedIDs = {}, {}
local loading = false

function B.Pick()
	local n = ns.db.settings.markCount or 0
	local list, keep = {}, SetItems()
	loading = false
	if n > 0 then
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, NumSlots(bag) do
				local id, count, bound, locked = SlotInfo(bag, slot)
				if id and not locked and not keep[id] and not (BagPalAPI and BagPalAPI.IsLocked(id)) then
					local v, wait, q = B.Value(id, count, bound)
					if wait then loading = true end
					if v then list[#list + 1] = { key = bag .. ":" .. slot, id = id, v = v, q = q } end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		if a.v ~= b.v then return a.v < b.v end
		if a.q ~= b.q then return a.q < b.q end
		return a.key < b.key
	end)
	local marked, ids = {}, {}
	for i = 1, math.min(n, #list) do
		marked[list[i].key] = true
		ids[list[i].id] = true
	end
	B.marked, B.markedIDs = marked, ids
	return list
end

---------------------------------------------------------------------------
-- Drawing on the default bag buttons
---------------------------------------------------------------------------

local function Mark(button)
	local m = button.cashPalMark
	if m then return m end
	m = CreateFrame("Frame", nil, button)
	m:SetAllPoints()
	m:SetFrameLevel((button:GetFrameLevel() or 1) + 5)
	local function Edge(a, b, w, h)
		local t = m:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(1, 0.15, 0.1, 0.9)
		t:SetPoint(a); t:SetPoint(b)
		if w then t:SetWidth(w) else t:SetHeight(h) end
	end
	Edge("TOPLEFT", "TOPRIGHT", nil, 2)
	Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 2)
	Edge("TOPLEFT", "BOTTOMLEFT", 2, nil)
	Edge("TOPRIGHT", "BOTTOMRIGHT", 2, nil)
	local x = m:CreateTexture(nil, "OVERLAY")
	x:SetSize(14, 14)
	x:SetPoint("TOPLEFT", 1, -1)
	x:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	m:Hide()
	button.cashPalMark = m
	return m
end

local function Frames()
	local out = {}
	if ContainerFrameCombinedBags then out[#out + 1] = ContainerFrameCombinedBags end
	for i = 1, NUM_CONTAINER_FRAMES or 13 do
		local f = _G["ContainerFrame" .. i]
		if f then out[#out + 1] = f end
	end
	return out
end

local function EachButton(fn)
	for _, f in ipairs(Frames()) do
		if f:IsShown() then
			if f.EnumerateValidItems then
				for _, b in f:EnumerateValidItems() do
					local bag = b.GetBagID and b:GetBagID() or (b:GetParent() and b:GetParent():GetID())
					fn(b, bag, b:GetID())
				end
			else
				local name, bag = f:GetName(), f:GetID()
				for j = 1, 36 do
					local b = name and _G[name .. "Item" .. j]
					if b and b:IsShown() then fn(b, bag, b:GetID()) end
				end
			end
		end
	end
end

function B.Update()
	B.Pick()
	local marked = B.marked
	EachButton(function(b, bag, slot)
		local key = bag and slot and (bag .. ":" .. slot)
		if key and marked[key] then Mark(b):Show()
		elseif b.cashPalMark then b.cashPalMark:Hide() end
	end)
	for _, fn in ipairs(B.listeners) do U.Guard("telling another bag addon about marks", fn) end
end

-- For other bag addons (BagPal): which slots are marked, and a call when that changes.
B.listeners = {}
CashPalBags = {
	IsMarked = function(bag, slot) return B.marked[bag .. ":" .. slot] == true end,
	OnChange = function(fn) B.listeners[#B.listeners + 1] = fn end,
	Refresh = function() B.Schedule() end,
}

local pending = false
function B.Schedule()
	if pending or not ns.db then return end
	pending = true
	C_Timer.After(0.1, function()
		pending = false
		U.Guard("marking cheap bag items", B.Update)
	end)
end

function B.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "EQUIPMENT_SETS_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, e, _, ok)
		if e == "GET_ITEM_INFO_RECEIVED" and (not loading or PalTip.Failed(ok)) then return end
		B.Schedule()
	end)
	for _, f in ipairs(Frames()) do
		if f.HookScript then f:HookScript("OnShow", B.Schedule) end
	end
	if hooksecurefunc then
		for _, fn in ipairs({ "ContainerFrame_Update", "ContainerFrame_GenerateFrame", "ToggleBackpack", "OpenAllBags" }) do
			if type(_G[fn]) == "function" then hooksecurefunc(fn, B.Schedule) end
		end
	end
	B.Schedule()
end
