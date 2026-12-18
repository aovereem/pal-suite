-- Item tooltips: "Guild crafters: Bob, Alice +3" for anything a guildie can make.
local _, ns = ...
local U, D = ns.U, ns.Data
local T = {}
ns.Tooltip = T

local SHOW = 4

-- "Materials 1g 20s · buying 2g · crafting saves 80s" when the reagents are known.
local function CostLine(tip, id)
	if not ns.db.settings.tooltipCost or not ns.Mats.HavePrices() then return end
	local cost = ns.Mats.Cost("i" .. id)
	if not cost or cost.missingPrices > 0 then return end
	-- short form: only which is cheaper, crafting or buying; Shift adds what the materials cost
	if PalTip.Shift() then
		tip:AddDoubleLine("   Materials" .. (cost.made > 1 and " (each)" or ""), PalTip.Money(cost.total / cost.made), 0.85, 0.85, 0.85, 1, 1, 1)
	else
		PalTip.More(tip, "price details")
	end
	if cost.saving then
		if cost.saving >= 0 then
			tip:AddDoubleLine("   Crafting saves", PalTip.Money(cost.saving / cost.made), 0.3, 1, 0.3, 0.3, 1, 0.3)
		else
			tip:AddDoubleLine("   Buying saves", PalTip.Money(-cost.saving / cost.made), 1, 0.5, 0.5, 1, 0.5, 0.5)
		end
	end
end

function T.Fill(tip, id)
	if not id or not ns.db or not ns.db.settings.tooltip or tip.craftPalFor == id then return end
	tip.craftPalFor = id
	local list = D.Crafters("i", id)
	if not list or #list == 0 then return end

	local seen, online, offline = {}, {}, {}
	for _, c in ipairs(list) do
		if not seen[c.who] then
			seen[c.who] = true
			if D.Online(c.who) then online[#online + 1] = c.who else offline[#offline + 1] = c.who end
		end
	end
	table.sort(online); table.sort(offline)
	local names = {}
	local show = PalTip.Shift() and 20 or SHOW
	for _, who in ipairs(online) do
		if #names < show then names[#names + 1] = "|cff55ff55" .. U.Short(who) .. "|r" end
	end
	for _, who in ipairs(offline) do
		if #names < show then names[#names + 1] = "|cff999999" .. U.Short(who) .. "|r" end
	end
	local more = #online + #offline - #names
	if more > 0 then PalTip.More(tip, "all crafters") end
	local text = table.concat(names, ", ") .. (more > 0 and (" +" .. more) or "")
	ns.Kit.TipHead(tip, "CraftPal")
	tip:AddDoubleLine("   Guild crafters", text, 0.85, 0.85, 0.85, 1, 1, 1)
	U.Guard("the tooltip cost", CostLine, tip, id)
	tip:Show()
end

local function OnItem(tip, data)
	local id = data and U.Clean(data.id)
	if not id and tip.GetItem then
		local _, link = tip:GetItem()
		link = U.Clean(link)
		id = link and tonumber(link:match("item:(%d+)"))
	end
	U.Guard("the item tooltip", T.Fill, tip, id)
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
		if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.craftPalFor = nil end) end
	end
	PalTip.Track("craftPalFor")
end
