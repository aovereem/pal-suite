-- Healthstone button on the trade window: click it and your best Healthstone
-- goes into the trade. With none in your bags, the click casts Create
-- Healthstone (a secure cast), and the new stone goes in once it's made.
-- (Idea from Warlock Kit; our own code.)
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Trade", "trade")

local function db() return ns.db.trade end

-- Best first: the bigger the stone, the earlier in this list.
local RANKS = { "Major", "Greater", "", "Lesser", "Minor" }

local btn
M.wantPut = false

local function Trading() return TradeFrame and TradeFrame:IsShown() end

-- bag, slot, name of the best Healthstone you carry.
function M:FindStone()
	local best, bestRank
	for bag = 0, 4 do
		for slot = 1, C.BagSlots(bag) do
			local _, link, locked = C.BagItem(bag, slot)
			local name = C.LinkName(link)
			if name and not locked and name:find("Healthstone") then
				local rank = #RANKS + 1
				for i, r in ipairs(RANKS) do
					if name == (r == "" and "Healthstone" or (r .. " Healthstone")) then rank = i break end
				end
				if not bestRank or rank < bestRank then best, bestRank = { bag, slot, name }, rank end
			end
		end
	end
	if best then return best[1], best[2], best[3] end
end

local function TradeHasStone()
	if not GetTradePlayerItemInfo then return false end
	for i = 1, 6 do
		local name = GetTradePlayerItemInfo(i)
		if type(name) == "string" and not C.IsSecret(name) and name:find("Healthstone") then return true end
	end
	return false
end

local function EmptyTradeSlot()
	if not GetTradePlayerItemInfo then return 1 end
	for i = 1, 6 do
		if not GetTradePlayerItemInfo(i) then return i end
	end
end

-- Puts the best stone in the trade. Returns true when it went in.
function M:Put(quiet)
	if not Trading() or TradeHasStone() then return false end
	if CursorHasItem and CursorHasItem() then
		if not quiet then ns:Print("put down what's on your cursor first") end
		return false
	end
	local bag, slot = self:FindStone()
	if not bag then return false end
	local to = EmptyTradeSlot()
	if not to then
		if not quiet then ns:Print("the trade is full") end
		return false
	end
	C.Pickup(bag, slot)
	if ClickTradeButton then ClickTradeButton(to) end
	if CursorHasItem and CursorHasItem() and ClearCursor then ClearCursor() end
	return true
end

-- "add" (you carry one), "make" (you can make one), "in" (already in the
-- trade) or "none".
function M:Mode()
	if TradeHasStone() then return "in" end
	if self:FindStone() then return "add" end
	if ns:BookSpell(C.SpellName(6201) or "Create Healthstone") then return "make" end
	return "none"
end

-- Out of combat: a click either casts Create Healthstone (secure macro) or
-- does nothing secure and lets OnClick put the stone in.
function M:Paint()
	if not btn then return end
	local show = db().show and Trading()
	if InCombatLockdown() then return end
	local mode = show and self:Mode() or "none"
	btn.mode = mode
	if mode == "make" then
		btn:SetSpell(ns:BookSpell(C.SpellName(6201) or "Create Healthstone"))
	else
		btn:SetSpell(nil, "")
	end
	btn.icon:SetTexture(C.SpellIcon(6201) or "Interface\\Icons\\INV_Stone_04")
	btn.icon:SetDesaturated(mode == "in")
	btn:SetBright(mode == "add" or mode == "make")
	btn:SetShown(show and mode ~= "none")
end

local function Tooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Healthstone")
	local _, _, name = M:FindStone()
	if self.mode == "in" then GameTooltip:AddLine("Already in the trade.", 0.8, 0.8, 0.8)
	elseif self.mode == "add" then GameTooltip:AddLine("Click: put " .. (name or "it") .. " in the trade", 0.8, 0.8, 0.8)
	elseif self.mode == "make" then GameTooltip:AddLine("Click: make one (1 Soul Shard), then it goes in", 0.8, 0.8, 0.8) end
	GameTooltip:Show()
end

function M:Init()
	btn = ns:SpellButton("WarlockPalTradeStone", TradeFrame or UIParent, 36)
	if TradeFrame then
		btn:SetPoint("TOPLEFT", TradeFrame, "TOPRIGHT", 4, -40)
	else
		btn:SetPoint("CENTER")
	end
	btn:HookScript("OnClick", function(self, _, down)
		if down then return end -- (the button hears both press and release)
		if self.mode == "add" then M:Put(false)
		elseif self.mode == "make" then M.wantPut = true end
	end)
	btn:SetScript("OnEnter", Tooltip)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	btn:Hide()
	ns:On("TRADE_SHOW", function() M.wantPut = false; M:Paint() end)
	ns:On("TRADE_CLOSED", function() M.wantPut = false; M:Paint() end)
	ns:On("TRADE_PLAYER_ITEM_CHANGED", function() M:Paint() end)
	ns:On("BAG_UPDATE_DELAYED", function()
		if M.wantPut and Trading() and M:FindStone() then
			M.wantPut = false
			M:Put(true)
		end
		M:Paint()
	end)
	ns:On("UNIT_SPELLCAST_FAILED", function(_, unit) if unit == "player" then M.wantPut = false end end)
	ns:On("UNIT_SPELLCAST_INTERRUPTED", function(_, unit) if unit == "player" then M.wantPut = false end end)
end

ns.Shell:AddPage({
	key = "trade", label = "Trade Healthstone", tool = true, order = 82,
	short = "Healthstone button on the trade window",
	desc = "While you trade, a Healthstone button sits next to the trade window. Click it and your best Healthstone goes in. "
		.. "With none in your bags, the click makes one (1 Soul Shard) and puts it in once it's made.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the button while trading", x, y, function() return db().show end,
			function(v) db().show = v; M:Paint() end, nil, true)
	end,
})
