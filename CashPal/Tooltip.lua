-- Every item tooltip: what a vendor pays, what disenchanting gives (and into
-- what), the last auction house price, and which of the three is worth most.
local _, ns = ...
local U, P, DE = ns.U, ns.P, ns.DE
local T = {}
ns.Tooltip = T

-- Which parts of the tooltip show; each is a switch in the menu, per character.
ns.TIP_DEFAULTS = { tip = true, vendor = true, de = true, ah = true, ahInfo = true, best = true, stack = true, destroy = true }
local function On(k) return not ns.char or ns.char[k] ~= false end
T.On = On

local CUT = 0.05 -- the auction house's cut of a sale (faction house)

local function IsSoulbound(tip)
	local name = tip.GetName and tip:GetName()
	if not name then return false end
	for i = 2, math.min(tip:NumLines() or 0, 6) do
		local fs = _G[name .. "TextLeft" .. i]
		local text = fs and fs:GetText()
		if text and (text == ITEM_SOULBOUND or text == ITEM_BIND_QUEST) then return true end
	end
	return false
end

local function Add(tip, left, right, r, g, b)
	tip:AddDoubleLine(left, right, r or 0.6, g or 0.6, b or 0.6, 1, 1, 1)
end

-- How many are in the stack under the mouse: 1 when it isn't a stack in your
-- bags or bank (a chat link, a vendor's list...).
local function FromBag(bag, slot, id)
	if not (bag and slot and C_Container and C_Container.GetContainerItemInfo) then return nil end
	local i = C_Container.GetContainerItemInfo(bag, slot)
	if i and i.itemID == id then return i.stackCount end
end

function T.StackCount(tip, data, id)
	-- the tooltip knows which bag slot it is showing
	local info = tip.GetPrimaryTooltipInfo and tip:GetPrimaryTooltipInfo()
	local args = info and info.getterName == "GetBagItem" and info.getterArgs
	local n = args and FromBag(args[1], args[2], id)
	-- the item's own id in the world
	if not n and data and data.guid and C_Item and C_Item.GetItemLocation and C_Item.GetStackCount then
		local ok, loc = pcall(C_Item.GetItemLocation, data.guid)
		if ok and loc then
			local ok2, c = pcall(C_Item.GetStackCount, loc)
			if ok2 then n = c end
		end
	end
	-- the button under the mouse
	local owner = not n and tip.GetOwner and tip:GetOwner()
	if owner then
		if owner.GetBagID then
			n = FromBag(owner:GetBagID(), owner:GetID(), id)
		elseif owner.GetParent and owner:GetParent() and owner:GetParent().GetID then
			local pname = owner:GetParent().GetName and owner:GetParent():GetName()
			if pname and pname:find("^ContainerFrame") then n = FromBag(owner:GetParent():GetID(), owner:GetID(), id) end
		end
		if not n and type(owner.count) == "number" then n = owner.count end
	end
	return (type(n) == "number" and n > 1) and n or 1
end

-- "5s" for one, "5s  /  1g" for one and the whole stack.
local function Val(v, n)
	if n <= 1 then return U.Money(v) end
	return U.Money(v) .. "  |cff808080/|r  " .. U.Money(v * n)
end

local Kit = ns.Kit
local GREY = "|cff808080"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "

-- "75%  4-6 x 1s 63c": chance, how many, price of one
local function MatRight(m)
	local count = (m[5] and m[6] and m[5] ~= m[6]) and (m[5] .. "-" .. m[6]) or tostring(m[5] or 1)
	local pct = m[4] and ("%d%%"):format(math.floor(m[4] * 100 + 0.5)) or ""
	local price = m[3] and U.Money(m[3]) or (GREY .. "no price|r")
	return ("|cffffd100%s|r  %s x %s"):format(pct, count, price)
end

-- Who a price came from: your scan, the hourly update on your PC, or a guildie by name.
function T.Who(ah)
	if ah.src == "s" then return "your own scan" end
	if ah.src == "f" then return "the hourly update" end
	return "|cff40ff40" .. tostring(ah.src) .. "|r (guild)"
end

-- Laid out like the game's own tooltips: a line per source, value on the right,
-- the best one in green with a tick; details small and grey under their line.
function T.Fill(tip, id, data)
	if not id or not ns.db or tip.cashPalFor == id then return end -- some tooltips fire twice
	if not On("tip") then return end
	tip.cashPalFor = id
	local n = On("stack") and T.StackCount(tip, data, id) or 1
	local _, _, _, _, _, _, _, _, _, _, sell = U.GetItemInfo(id)
	sell = (On("vendor") and sell and sell > 0) and sell or nil
	local ah = On("ah") and P.Last(id) or nil
	local mats, de
	if On("de") then mats, de = DE.Materials(id) end
	local marked = On("destroy") and ns.Bags and ns.Bags.markedIDs[id]
	if not (sell or ah or mats or marked) then return end

	local bound = IsSoulbound(tip)
	local ahNet = (ah and not bound) and math.floor(ah.min * (1 - CUT)) or nil
	local best, bestV = nil, 0
	if ahNet and ahNet > bestV then best, bestV = "ah", ahNet end
	if sell and sell > bestV then best, bestV = "vendor", sell end
	if de and de > bestV then best, bestV = "de", de end
	if not On("best") then best = nil end

	-- label, value, is it the best one
	local function Main(key, label, value)
		if best == key then
			tip:AddDoubleLine(CHECK .. label, value, 0.3, 1, 0.3, 0.3, 1, 0.3)
		else
			tip:AddDoubleLine(label, value, 0.85, 0.85, 0.85, 1, 1, 1)
		end
	end
	local function Sub(left, right)
		tip:AddDoubleLine("   " .. left, right or "", 0.55, 0.55, 0.55, 0.75, 0.75, 0.75)
	end

	Kit.TipHead(tip, "CashPal", n > 1 and ("one  /  stack of %d"):format(n) or nil)
	if sell then Main("vendor", "Vendor", Val(sell, n)) end

	if ah then
		Main("ah", bound and "Auction house (soulbound)" or "Auction house", Val(ah.min, n))
		local shift = IsShiftKeyDown and IsShiftKeyDown()
		if On("ahInfo") or shift then
			local info = ("%d listed, %s"):format(ah.qty, U.Ago(P.Now() - ah.t))
			Sub(info, ahNet and (GREY .. "after cut|r " .. U.Money(ahNet)) or nil)
		end
		if shift then -- who the price came from, and when it last moved
			Sub("From", T.Who(ah))
			if ah.c and ah.c < ah.t then Sub("Price last moved", U.Ago(P.Now() - ah.c)) end
		elseif On("ahInfo") then
			Sub(GREY .. "Shift: where this price came from|r")
		end
	elseif On("ah") and (P.ScanTime() or P.ApiTime()) then
		tip:AddDoubleLine("Auction house", GREY .. "none listed|r", 0.85, 0.85, 0.85)
	end

	if mats then
		Main("de", "Disenchant", de and ("~" .. U.Money(de)) or (GREY .. "no prices yet|r"))
		if On("mats") then
			for _, m in ipairs(mats) do
				Sub(Kit.ItemText(m[1], U.ItemName(m[1])), MatRight(m))
			end
		end
	end

	if marked then
		tip:AddLine(Kit.Tex("Interface\\Buttons\\UI-GroupLoot-Pass-Up", 0) .. " Among the cheapest in your bags: safe to destroy", 1, 0.35, 0.3)
	end
	tip:Show()
end

local function OnItem(tip, data)
	local id = data and data.id
	if not id and tip.GetItem then
		local _, link = tip:GetItem()
		id = link and tonumber(link:match("item:(%d+)"))
	end
	U.Guard("the item tooltip", T.Fill, tip, id, data)
end

function T.Init()
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
			if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", function(self) OnItem(self, nil) end) end
		end
	end
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.cashPalFor = nil end) end
	end
	-- Shift pressed or let go over an item: redraw so the source lines come and go.
	local f = CreateFrame("Frame")
	f:RegisterEvent("MODIFIER_STATE_CHANGED")
	f:SetScript("OnEvent", function(_, _, key)
		if key ~= "LSHIFT" and key ~= "RSHIFT" then return end
		local tip = GameTooltip
		if not (tip and tip.IsShown and tip:IsShown() and tip.cashPalFor) then return end
		U.Guard("redrawing the tooltip", function()
			tip.cashPalFor = nil
			if tip.RefreshData then tip:RefreshData() end
		end)
	end)
end
