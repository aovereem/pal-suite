-- Loot roll help: on every group loot roll, a small panel says whether the item is an upgrade for you,
-- who else in the party it fits, and what it's worth. It only advises; you still click Need/Greed/Pass.
local _, ns = ...
local L = {}
ns.Loot = L
local D = ns.Data

local function S() return ns.db.settings end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Ret(ok, ...)
	if not ok or Secret((...)) then return nil end
	return ...
end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Ret(pcall(fn, ...))
end
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GREEN, GREY, GOLD, RED = "|cff55ff55", "|cff9d9d9d", "|cffffd100", "|cffff7070"

local function ItemLevel(link)
	local f = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
	local lvl = Safe(f, link)
	if lvl then return lvl end
	local _, _, _, l = Safe(GetInfo, link)
	return l
end

-- Can a class at a level use (and should it Need) an item? returns usable, fits
function L.Fits(class, level, equipLoc, classID, sub)
	if not class then return false, false end
	if D.ANYONE[equipLoc] then return true, true end
	if classID == 4 then
		if sub == 0 then return true, true end
		local special = D.ARMOR_SPECIAL[sub]
		if special then local u = special[class] and true or false; return u, u end
		local best = D.BestArmor(class, level)
		return sub <= best, sub == best
	elseif classID == 2 then
		local u = D.WEAPONS[class] and D.WEAPONS[class][sub] or false
		return u, u
	end
	return false, false
end

-- Lowest item level you wear in the item's slot(s); 0 for an empty slot.
function L.Equipped(equipLoc)
	local slots = D.SLOTS[equipLoc]
	if not slots then return nil end
	local low, slot
	for _, s in ipairs(slots) do
		local link = Safe(GetInventoryItemLink, "player", s)
		local lvl = link and ItemLevel(link) or 0
		if not low or lvl < low then low, slot = lvl, s end
	end
	return low, slot
end

-- The advice for one item: { link, name, icon, quality, advice, lines = { ... } }
function L.Advise(link)
	local name, _, quality, _, reqLevel, _, _, _, equipLoc, icon, sell, classID, sub, bindType = Safe(GetInfo, link)
	local r = { link = link, name = name or "item", icon = icon, quality = quality, lines = {} }
	local function Line(t) r.lines[#r.lines + 1] = t end
	local _, myClass = Safe(UnitClass, "player")
	local myLevel = Safe(UnitLevel, "player") or 60
	local ilvl = ItemLevel(link)
	local upgrade, mineFits = false, false

	if equipLoc and equipLoc ~= "" and D.SLOTS[equipLoc] then
		local usable, fits = L.Fits(myClass, myLevel, equipLoc, classID, sub)
		mineFits = fits
		local have, slot = L.Equipped(equipLoc)
		if not usable then
			Line(GREY .. "You can't use it" .. (D.ARMOR_NAMES[sub] and classID == 4 and (" (" .. D.ARMOR_NAMES[sub] .. ")") or "") .. "|r")
		elseif reqLevel and reqLevel > myLevel then
			Line(GOLD .. ("Needs level %d (you're %d)"):format(reqLevel, myLevel) .. "|r")
		elseif ilvl and have then
			if ilvl > have then
				upgrade = fits
				Line((fits and GREEN or GOLD) .. ("Item level %d vs your %s %d"):format(ilvl, D.SLOT_NAMES[slot] or "", have) .. "|r"
					.. (fits and "" or (GREY .. " (not your best armor type)|r")))
			else
				Line(GREY .. ("Not an upgrade: your %s is item level %d"):format(D.SLOT_NAMES[slot] or "", have) .. "|r")
			end
		end
		local others = {}
		for _, unit in ipairs(ns.Party.Units()) do
			if unit ~= "player" then
				local _, c = Safe(UnitClass, unit)
				local _, f = L.Fits(c, Safe(UnitLevel, unit) or myLevel, equipLoc, classID, sub)
				if f then others[#others + 1] = D.ClassText(Safe(UnitName, unit) or "?", c) end
			end
		end
		if D.ANYONE[equipLoc] then Line(GREY .. "Anyone can wear it|r")
		elseif #others > 0 then Line("Fits " .. table.concat(others, ", ")) end
		r.others = #others
	end

	local worth = {}
	if sell and sell > 0 then worth[#worth + 1] = "vendor " .. ns.U.Money(sell) end
	local api = rawget(_G, "CashPalAPI")
	if type(api) == "table" and type(api.AuctionPrice) == "function" and bindType ~= 1 then
		local id = tonumber(tostring(link):match("item:(%d+)"))
		local okA, v = pcall(api.AuctionPrice, id)
		if okA and tonumber(v) and v > 0 then worth[#worth + 1] = "auction " .. ns.U.Money(v) end
	end
	if #worth > 0 then Line(GREY .. "Worth: " .. table.concat(worth, ", ") .. "|r") end
	if bindType == 2 then Line(GREY .. "Binds when equipped: sellable if you win it|r") end

	if upgrade then r.advice = GREEN .. "Need|r: upgrade for you"
	elseif r.others and r.others > 0 and not mineFits then r.advice = GOLD .. "Greed|r: let them Need"
	else r.advice = GOLD .. "Greed|r" end
	return r
end

---------------------------------------------------------------------------
-- The roll panel
---------------------------------------------------------------------------
local active = {}   -- rollID -> advice
local order = {}
local panel

local function Build()
	local f = CreateFrame("Frame", "GroupPalRollPanel", UIParent, "BackdropTemplate")
	f:SetSize(300, 60)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		ns.db.rollPos = { p, rp, x, y }
	end)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0, 0, 0, 0.85)
	end
	local pos = ns.db.rollPos
	if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.title:SetPoint("TOPLEFT", 10, -8)
	f.title:SetText(ns.Kit.Tex(ns.Kit.ICON, 0) .. " GroupPal roll help")
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() f:Hide() end)
	if UISpecialFrames then table.insert(UISpecialFrames, "GroupPalRollPanel") end -- Esc closes it
	f.rows = {}
	f:Hide()
	return f
end

local function Row(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel)
	r:SetWidth(280)
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.text:SetPoint("TOPLEFT", 0, 0)
	r.text:SetWidth(280)
	r.text:SetJustifyH("LEFT")
	r:SetScript("OnEnter", function(self)
		if not self.link then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
		GameTooltip:Show()
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	panel.rows[i] = r
	return r
end

function L.Text(a)
	local out = { ns.Kit.ItemText(nil, a.name, a.quality, a.icon) .. "  " .. a.advice }
	for _, l in ipairs(a.lines) do out[#out + 1] = "   " .. l end
	return table.concat(out, "\n")
end

function L.Paint()
	if not panel then return end
	local y, n = -26, 0
	for _, id in ipairs(order) do
		local a = active[id]
		if a then
			n = n + 1
			local r = Row(n)
			r.link = a.link
			r.text:SetText(L.Text(a))
			local h = 14 * (1 + #a.lines)
			r:SetHeight(h)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 10, y)
			r:Show()
			y = y - h - 6
		end
	end
	for i = n + 1, #panel.rows do panel.rows[i]:Hide() end
	panel:SetHeight(-y + 4)
	panel:SetShown(n > 0)
end

local function Forget(id)
	active[id] = nil
	for i = #order, 1, -1 do if order[i] == id then table.remove(order, i) end end
end

function L.OnRoll(rollID, rollTime)
	if S().rollHelp == false then return end
	local link = Safe(GetLootRollItemLink, rollID)
	if not link then return end
	local _, _, quality = Safe(GetInfo, link)
	if quality and quality < (S().minQuality or 2) then return end
	local a = L.Advise(link)
	active[rollID] = a
	order[#order + 1] = rollID
	local hist = ns.db.history
	table.insert(hist, 1, { link = link, name = a.name, quality = a.quality, icon = a.icon, advice = a.advice, lines = a.lines, t = time() })
	while #hist > 30 do table.remove(hist) end
	panel = panel or Build()
	L.Paint()
	if ns.Window and ns.Window.Refresh then ns.Window.Refresh() end
	local secs = (tonumber(rollTime) or 60000) / 1000
	C_Timer.After(secs + 1, function() Forget(rollID); L.Paint() end)
end

function L.Init()
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("START_LOOT_ROLL")
	ev:RegisterEvent("CANCEL_LOOT_ROLL")
	ev:SetScript("OnEvent", function(_, event, rollID, rollTime)
		if event == "START_LOOT_ROLL" then ns.U.Guard("roll help", L.OnRoll, rollID, rollTime)
		else Forget(rollID); L.Paint() end
	end)
end
