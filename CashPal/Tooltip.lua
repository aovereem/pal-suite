-- Every item tooltip: which is worth most for this item (vendor, disenchant or the
-- auction house) and its value. Hold Shift for all three and the details.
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

local Kit = ns.Kit
local GREY = "|cff808080"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t "

-- A material's chance ("75%") and how many ("1-2"); the price goes on the right.
local function MatPct(m) return m[4] and ("%d%%"):format(math.floor(m[4] * 100 + 0.5)) or "" end
local function MatCount(m)
	return "x" .. ((m[5] and m[6] and m[5] ~= m[6]) and (m[5] .. "-" .. m[6]) or tostring(m[5] or 1))
end

-- Who a price came from: your scan, the hourly update on your PC, or a guildie by name.
function T.Who(ah)
	if ah.src == "s" then return "your own scan" end
	if ah.src == "f" then return "the hourly update" end
	return "|cff40ff40" .. tostring(ah.src) .. "|r (guild)"
end

-- What CashPal knows about one item on this tooltip, and which way is worth most
-- ("vendor", "ah" or "de"; nil when there is nothing to compare).
function T.Judge(tip, id, data)
	local r = {}
	r.n = On("stack") and T.StackCount(tip, data, id) or 1
	local _, _, _, _, _, _, _, _, _, _, sell = U.GetItemInfo(id)
	r.sell = (On("vendor") and sell and sell > 0) and sell or nil
	local ah = On("ah") and P.Last(id) or nil
	-- random-suffix gear: the item's lowest price is whichever suffix is cheapest, which
	-- can be a tenth of what this suffix sells for. Use this suffix's own price, or say so.
	if ah and U.IsGear(id) and tip.GetItem then
		local _, link = tip:GetItem()
		if U.SuffixKey(link) then
			local sp = P.Suffix(link)
			if sp and sp.min then ah = sp
			else r.anySuffix, r.suffixNone, ah = ah, sp and sp.none, nil end
		end
	end
	r.ah = ah
	if On("de") then r.mats, r.de = DE.Materials(id) end
	r.marked = On("destroy") and ns.Bags and ns.Bags.markedIDs[id]
	r.bound = IsSoulbound(tip)
	r.ahNet = (ah and not r.bound) and math.floor(ah.min * (1 - CUT)) or nil
	local best, bestV = nil, 0
	if r.ahNet and r.ahNet > bestV then best, bestV = "ah", r.ahNet end
	if r.sell and r.sell > bestV then best, bestV = "vendor", r.sell end
	if r.de and r.de > bestV then best, bestV = "de", r.de end
	r.best = On("best") and best or nil
	return r
end

-- For other Pals (ResellPal shows its lines only when the auction house wins).
CashPalAPI = CashPalAPI or {}
function CashPalAPI.Best(tip, id)
	if not (tip and id and ns.db) then return nil end
	local ok, r = pcall(T.Judge, tip, id, nil)
	return ok and r and r.best or nil
end

-- Laid out like the game's own tooltips. Without Shift: only the best way to turn
-- the item into gold (green, with a tick) and its value. Shift shows every line.
function T.Fill(tip, id, data)
	if not id or not ns.db or tip.cashPalFor == id then return end -- some tooltips fire twice
	if not On("tip") then return end
	tip.cashPalFor = id
	local r = T.Judge(tip, id, data)
	local n, sell, ah, anySuffix, mats, de, marked = r.n, r.sell, r.ah, r.anySuffix, r.mats, r.de, r.marked
	if not (sell or ah or anySuffix or mats or marked) then return end
	local bound, ahNet, best = r.bound, r.ahNet, r.best

	local PT = PalTip
	local M, shift = PT.Money, PT.Shift()
	-- the short form needs a winner; with nothing to compare, show everything
	local full = shift or not best
	local mains = {}
	for _, v in ipairs({ sell or false, ah and ah.min or false, de or false, (shift and ahNet) or false }) do
		if v then mains[#mains + 1] = v end
	end
	-- A stack in your bags: "each" and the whole stack in two lined-up columns.
	local eachW, allW
	if n > 1 then
		local each, all = { "each" }, { ("stack of %d"):format(n) }
		for _, v in ipairs(mains) do each[#each + 1] = M(v); all[#all + 1] = M(v * n) end
		eachW, allW = PT.MaxWidth(each), PT.MaxWidth(all)
	end
	local function Val(v)
		if n <= 1 then return M(v) end
		return PT.Pad(M(v), eachW) .. "   " .. PT.Pad(M(v * n), allW)
	end

	local hidden = false
	-- label, value, is it the best one
	local function Main(key, label, value)
		if best == key then
			tip:AddDoubleLine(CHECK .. label, value, 0.3, 1, 0.3, 0.3, 1, 0.3)
		elseif full then
			tip:AddDoubleLine(label, value, 0.85, 0.85, 0.85, 1, 1, 1)
		else
			hidden = true
		end
	end
	local function Sub(left, right)
		if not full then hidden = true; return end
		tip:AddDoubleLine("   " .. left, right or "", 0.55, 0.55, 0.55, 0.75, 0.75, 0.75)
	end

	Kit.TipHead(tip, "CashPal", n > 1 and (PT.Pad("each", eachW) .. "   " .. PT.Pad(("stack of %d"):format(n), allW)) or nil)
	if sell then Main("vendor", "Vendor", Val(sell)) end

	if ah then
		Main("ah", bound and "Auction house (soulbound)" or (ah.suffix and "Auction house (this suffix)" or "Auction house"), Val(ah.min))
		if On("ahInfo") then Sub(("%d listed, %s"):format(ah.qty, U.Ago(P.Now() - ah.t))) end
		if shift then -- what a sale really pays, who the price came from, when it last moved
			if ahNet then Sub("After the 5% cut", Val(ahNet)) end
			Sub("From", T.Who(ah))
			if ah.c and ah.c < ah.t then Sub("Price last moved", U.Ago(P.Now() - ah.c)) end
		else
			hidden = true
		end
	elseif anySuffix then -- never the best choice: it's another suffix's price
		if full then
			tip:AddDoubleLine("Auction house", GREY .. "?|r", 0.85, 0.85, 0.85)
			Sub(r.suffixNone and "None with this suffix at your last scan" or "This suffix's price isn't known yet: scan at the AH")
			Sub("Cheapest of any suffix", M(anySuffix.min))
		else
			hidden = true
		end
	elseif On("ah") and (P.ScanTime() or P.ApiTime()) then
		if full then tip:AddDoubleLine("Auction house", GREY .. "none listed|r", 0.85, 0.85, 0.85) else hidden = true end
	end

	if mats then
		Main("de", "Disenchant", de and ("~" .. Val(de)) or (GREY .. "no prices yet|r"))
		if On("mats") then
			if full then
				-- name | chance | (Shift) how many, each in its own column; one price on the right
				local names, pcts = {}, {}
				for i, m in ipairs(mats) do names[i] = Kit.ItemText(m[1], U.ItemName(m[1])); pcts[i] = MatPct(m) end
				local nameW, pctW = PT.MaxWidth(names), PT.MaxWidth(pcts)
				for i, m in ipairs(mats) do
					local left = PT.PadRight(names[i], nameW) .. "  |cffffd100" .. PT.Pad(pcts[i], pctW) .. "|r"
					if shift then left = left .. "  " .. MatCount(m) end
					Sub(left, m[3] and M(m[3]) or (GREY .. "no price|r"))
				end
				if not shift then hidden = true end
			else
				hidden = true
			end
		end
	end

	-- prices can move from one hover to the next while they're coming in: say why
	if full then
		if P.busy then
			tip:AddLine(("   %sUpdating prices from your scan... %d%%|r"):format(GREY, math.floor((P.progress or 0) * 100)))
		elseif ns.Share and ns.Share.Incoming then
			local who, frac = ns.Share.Incoming()
			if who then tip:AddLine(("   %sGetting guild prices from %s... %d%%|r"):format(GREY, who, math.floor(frac * 100))) end
		end
	end

	if marked then
		tip:AddLine(Kit.Tex("Interface\\Buttons\\UI-GroupLoot-Pass-Up", 0) .. " Among the cheapest in your bags: safe to destroy", 1, 0.35, 0.3)
	end
	if hidden and not shift then PT.More(tip, "price details") end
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
	PalTip.Track("cashPalFor")
end
