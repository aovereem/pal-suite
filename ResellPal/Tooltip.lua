-- Item tooltips: how many sell a day, the usual price, and what to list one at now.
-- With CashPal installed this only shows when CashPal says the auction house is the
-- best way to turn the item into gold (Shift shows it always).
local _, ns = ...
local U, F, S = ns.U, ns.F, ns.Scan
local T = {}
ns.Tooltip = T

local function IdFrom(tip, data)
	local id = data and data.id
	if not id and tip.GetItem then
		local _, link = tip:GetItem()
		id = link and tonumber(link:match("item:(%d+)"))
	end
	return id
end

-- While a scan is being read, numbers can move from one hover to the next: say so.
local function Busy(tip)
	if S.progress and PalTip.Shift() then
		tip:AddLine(("   |cff9d9d9dUpdating from your scan... %d%%|r"):format(math.floor((S.progress or 0) * 100)))
	end
end

-- CashPal (when installed) picks vendor, disenchant or auction house per item.
-- No CashPal, or CashPal has no verdict: show as usual.
local function AHLoses(tip, id)
	local api = rawget(_G, "CashPalAPI")
	if not (api and type(api.Best) == "function") then return false end
	local ok, best = pcall(api.Best, tip, id)
	return ok and best ~= nil and best ~= "ah"
end

local function OnItem(tip, data)
	if not (ns.db and ns.db.settings.tooltip) then return end
	if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end
	local id = IdFrom(tip, data)
	if not id or tip.resellPalFor == id then return end
	local shift = PalTip.Shift()
	if not shift and AHLoses(tip, id) then return end
	-- a suffix item: what this exact suffix sells for (the game's suggestion may follow a cheaper one)
	local link = tip.GetItem and select(2, tip:GetItem())
	local key = F.VariantKey(link)
	local v = key and F.Variant(key)
	if v then
		tip.resellPalFor = id
		ns.Kit.TipHead(tip, "ResellPal", ("this suffix: %d sold this week"):format(v.sold))
		tip:AddDoubleLine("   Usual price", PalTip.Money(v.usual), 0.85, 0.85, 0.85, 1, 1, 1)
		Busy(tip)
		tip:Show()
		return
	end
	local st = F.Stats(id)
	if not st then return end
	tip.resellPalFor = id
	local ladder, _, middle = S.Ladder(id, st)
	ns.Kit.TipHead(tip, "ResellPal", ("sells %.0f a day"):format(st.perDay))
	local falling = F.Falling(st, middle) and ("  " .. ns.Kit.Badge("down", "falling")) or ""
	-- short form: what to list it at; Shift adds the usual price
	if shift then
		tip:AddDoubleLine("   Usual price" .. falling, PalTip.Money(st.usual), 0.85, 0.85, 0.85, 1, 1, 1)
		falling = ""
	else
		PalTip.More(tip, "price details")
	end
	tip:AddDoubleLine("   List one at" .. falling, PalTip.Money(F.RelistPrice(ladder, st.usual)), 0.85, 0.85, 0.85, 1, 1, 1)
	Busy(tip)
	tip:Show()
end

T.OnItem = OnItem

function T.Init()
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) U.Guard("the tooltip", OnItem, tip, data) end)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
			if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", function(self) U.Guard("the tooltip", OnItem, self, nil) end) end
		end
	end
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.resellPalFor = nil end) end
	end
	PalTip.Track("resellPalFor")
end
