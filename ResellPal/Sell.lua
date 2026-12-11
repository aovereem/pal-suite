-- Selling help at the auction house's Sell tab: when you put an item in, ResellPal
-- shows what to post it at, why, and a button that fills in that price. Nothing is
-- posted for you: you still press the game's own button.
-- Also remembers what you paid for things bought here, so selling can warn you when
-- a price is under your break-even.
local _, ns = ...
local U, F, S = ns.U, ns.F, ns.Scan
local Sell = {}
ns.Sell = Sell

local hints = {}
Sell.hints = hints

local function Where(sf)
	local loc = sf.GetItem and sf:GetItem()
	if not loc then return nil end
	local ok, link = pcall(C_Item.GetItemLink, loc)
	local ok2, id = pcall(C_Item.GetItemID, loc)
	if not (ok and ok2 and id) then return nil end
	return id, link
end

local function Paint(h)
	local sf = h.sf
	local id, link = Where(sf)
	h.row = nil
	if not id then h:Hide(); return end
	local key = F.VariantBases()[id] and F.VariantKey(link)
	if key and not F.Variant(key) then key = nil end
	local count = U.Count(id)
	local r = ns.Window.SellRow(id, key, math.max(1, count), link)
	if not (r and r.price) then
		h.text:SetText("|cffffd100ResellPal:|r no sales seen for this yet, so no price to suggest.")
		h.use:Hide()
		h:Show()
		return
	end
	h.row = r
	local color = r.word == "Post" and "|cff40ff40" or (r.word == "Vendor" and "|cffffd100" or "|cffffa040")
	local lines = { ("|cffffd100ResellPal:|r post at %s  %s(%s)|r"):format(U.Money(r.price), color, r.word:lower()) }
	lines[#lines + 1] = ("Lowest now %s, usually sells for %s, about %s a day.")
		:format(U.Money(r.low), U.Money(r.usual), r.perDay and (r.perDay < 1 and "under 1" or ("%.0f"):format(r.perDay)) or "?")
	for i = 1, math.min(2, #r.a.notes) do
		local n = r.a.notes[i]
		lines[#lines + 1] = (n.good and "|cff40ff40" or "|cffffa040") .. n.text .. "|r"
	end
	h.text:SetText(table.concat(lines, "\n"))
	h.use:Show()
	h:Show()
end

local function SetPrice(sf, copper)
	local input = sf.PriceInput
	if input and input.SetAmount then return pcall(input.SetAmount, input, copper) end
	if sf.SetPrice then return pcall(sf.SetPrice, sf, copper) end
	return false
end

local function Hint(sf)
	if hints[sf] then return hints[sf] end
	local h = CreateFrame("Frame", nil, sf)
	h:SetSize(300, 90)
	local anchor = sf.PostButton or sf
	if sf.PostButton then h:SetPoint("TOP", anchor, "BOTTOM", 0, -10) else h:SetPoint("BOTTOM", sf, "BOTTOM", 0, 12) end
	h.sf = sf
	h.text = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	h.text:SetPoint("TOPLEFT")
	h.text:SetWidth(300)
	h.text:SetJustifyH("LEFT")
	h.text:SetSpacing(2)
	h.use = CreateFrame("Button", nil, h, "UIPanelButtonTemplate")
	h.use:SetSize(150, 22)
	h.use:SetText("Use this price")
	h.use:SetPoint("TOPLEFT", h.text, "BOTTOMLEFT", 0, -6)
	h.use:SetScript("OnClick", function()
		if h.row and h.row.price and not SetPrice(sf, h.row.price) then
			U.Print("couldn't fill in the price here: type " .. U.Money(h.row.price):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. " yourself")
		end
	end)
	h.use:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Use this price", 1, 1, 1)
		GameTooltip:AddLine("Fills in ResellPal's price. You still post with the game's own button.", nil, nil, nil, true)
		if h.row then for _, n in ipairs(h.row.a.notes) do GameTooltip:AddLine((n.good and "+ " or "- ") .. n.text, n.good and 0.25 or 1, n.good and 1 or 0.63, 0.25, true) end end
		GameTooltip:Show()
	end)
	h.use:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- listings arrive a moment after the item goes in: keep it current while shown
	h:SetScript("OnUpdate", function(self, el)
		self.t = (self.t or 0) + el
		if self.t > 0.5 then self.t = 0; U.Guard("the sell price", Paint, self) end
	end)
	h:Hide()
	hints[sf] = h
	return h
end

local hooked = false
function Sell.Hook()
	if hooked or not (AuctionHouseFrame and hooksecurefunc) then return end
	for _, name in ipairs({ "CommoditiesSellFrame", "ItemSellFrame" }) do
		local sf = AuctionHouseFrame[name]
		if sf and sf.SetItem then
			hooked = true
			local h = Hint(sf)
			hooksecurefunc(sf, "SetItem", function() U.Guard("the sell price", Paint, h) end)
		end
	end
end

-- What you paid: the cheapest listings at the moment you confirm a commodity purchase.
function Sell.HookPurchases()
	if not (hooksecurefunc and C_AuctionHouse and C_AuctionHouse.ConfirmCommoditiesPurchase) then return end
	hooksecurefunc(C_AuctionHouse, "ConfirmCommoditiesPurchase", function(id, qty)
		U.Guard("remembering what you paid", function()
			local f = S.fresh[id]
			if not (f and qty and qty > 0) then return end
			local left, cost = qty, 0
			for _, l in ipairs(f.ladder) do
				local take = math.min(left, l[2])
				cost, left = cost + take * l[1], left - take
				if left <= 0 then break end
			end
			if left > 0 then return end
			ns.db.paid = ns.db.paid or {}
			local p = ns.db.paid[id]
			local now = U.Now()
			if p and now - p.t < 14 * 86400 then
				p.avg = math.floor((p.avg * p.qty + cost) / (p.qty + qty) + 0.5); p.qty = p.qty + qty; p.t = now
			else
				ns.db.paid[id] = { avg = math.floor(cost / qty + 0.5), qty = qty, t = now }
			end
		end)
	end)
end
