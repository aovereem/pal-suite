-- Extras drawn on the game's own bags. BagPal never replaces or re-wires the
-- bags: it only adds pictures and text on top, so every click (eating, potions,
-- soulstones, Disenchant, selling) stays the game's own and works in combat.
--   * quest items get a gold border, items that start a quest a "!"
--   * quest items no quest in your log asks for get a small red "?"
--   * locked items get a padlock; while a vendor is open or a spell waits for a
--     target (Disenchant), a click-catcher covers them so they can't be sold or
--     disenchanted. It is never shown in combat.
--   * a free-slot count under the backpack, soul bags counted separately
local _, ns = ...
local U = ns.U
local D = {}
ns.Decor = D

D.lockMode = false

local function S() return ns.db.settings end
local function InCombat() return InCombatLockdown and InCombatLockdown() and true or false end
function D.IsLocked(id) return id ~= nil and ns.db.lockedItems[id] == true end

local function Danger()
	if MerchantFrame and MerchantFrame:IsShown() then return true end
	return SpellIsTargeting and SpellIsTargeting() and true or false
end

---------------------------------------------------------------------------
-- Finding the default bag buttons (same way CashPal does)
---------------------------------------------------------------------------

local function Frames()
	local out = {}
	if ContainerFrameCombinedBags then out[#out + 1] = ContainerFrameCombinedBags end
	for i = 1, NUM_CONTAINER_FRAMES or 13 do
		local f = _G["ContainerFrame" .. i]
		if f then out[#out + 1] = f end
	end
	return out
end
D.Frames = Frames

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

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

-- One plain frame per button holds all of BagPal's pictures, above the icon.
local function Layer(b)
	local l = b.bagPalLayer
	if l then return l end
	l = CreateFrame("Frame", nil, b)
	l:SetAllPoints()
	l:SetFrameLevel((b:GetFrameLevel() or 1) + 4)
	l:EnableMouse(false)
	l.border = l:CreateTexture(nil, "OVERLAY", nil, 2)
	l.border:SetAllPoints()
	l.border:SetTexture("Interface\\ContainerFrame\\UI-Icon-QuestBorder")
	l.bang = l:CreateTexture(nil, "OVERLAY", nil, 3)
	l.bang:SetAllPoints()
	l.bang:SetTexture("Interface\\ContainerFrame\\UI-Icon-QuestBang")
	l.orphan = l:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	l.orphan:SetPoint("TOPRIGHT", -2, -1)
	l.orphan:SetText("|cffff5555?|r")
	l.lock = l:CreateTexture(nil, "OVERLAY", nil, 7)
	l.lock:SetSize(22, 22)
	l.lock:SetPoint("BOTTOMLEFT", 1, 1)
	l.lock:SetTexture("Interface\\Buttons\\LockButton-Locked-Up")
	b.bagPalLayer = l
	return l
end

-- The click-catcher over a locked item at a vendor, or over every item in lock mode.
local function Guard(b)
	local g = b.bagPalGuard
	if g then return g end
	g = CreateFrame("Button", nil, b)
	g:SetAllPoints()
	g:SetFrameLevel((b:GetFrameLevel() or 1) + 8)
	g:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	g:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	g:SetScript("OnClick", function(self)
		local id = self.itemID
		if not id then return end
		if D.lockMode then
			ns.db.lockedItems[id] = (not D.IsLocked(id)) or nil
			if CashPalBags and CashPalBags.Refresh then CashPalBags.Refresh() end
			D.Paint()
		elseif UIErrorsFrame then
			UIErrorsFrame:AddMessage("That item is locked by BagPal.", 1, 0.3, 0.3)
		end
	end)
	g:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetBagItem(self.bag, self.slot)
		if D.lockMode then
			GameTooltip:AddLine(D.IsLocked(self.itemID) and "Click to unlock" or "Click to lock", 0.5, 0.8, 1)
		else
			GameTooltip:AddLine("Locked by BagPal: can't be sold or disenchanted.", 1, 0.3, 0.3, true)
		end
		GameTooltip:Show()
	end)
	g:SetScript("OnLeave", function() GameTooltip:Hide() end)
	g:Hide()
	b.bagPalGuard = g
	return g
end

local function PaintButton(b, bag, slot)
	if not (bag and slot) then return end
	local it = U.SlotInfo(bag, slot)
	local s = S()
	local quest, starter, orphan, locked = false, false, false, false
	if it then
		local isQuest
		isQuest, starter = U.IsQuestItem(bag, slot)
		if not isQuest then isQuest = select(6, U.GetItemInfoInstant(it.id)) == 12 end
		quest = isQuest and not starter
		local name = it.link and it.link:match("%[(.-)%]")
		orphan = quest and not ns.Quests.For(name, it.id)
		locked = D.IsLocked(it.id)
	end
	local need = (s.questMarks and (quest or starter)) or locked
	if need or b.bagPalLayer then
		local l = Layer(b)
		l.border:SetShown(s.questMarks and quest or false)
		l.bang:SetShown(s.questMarks and starter or false)
		l.orphan:SetShown(s.questMarks and s.orphanMark and orphan or false)
		l.lock:SetShown(locked)
	end
	-- click-catcher: never in combat, so the game's own clicks are always untouched there
	local guard = it and not InCombat() and (D.lockMode or (locked and Danger()))
	if guard then
		local g = Guard(b)
		g.bag, g.slot, g.itemID = bag, slot, it.id
		g:Show()
	elseif b.bagPalGuard then
		b.bagPalGuard:Hide()
	end
end

D.PaintButton = PaintButton

---------------------------------------------------------------------------
-- Free-slot count under the backpack
---------------------------------------------------------------------------

-- The backpack often sits at the very bottom of the screen, so "under the
-- backpack" can be off screen. Use below when there is room, else above.
local function RoomBelow(host)
	local b = host.GetBottom and host:GetBottom()
	return b == nil or b > 26
end

local function Host()
	for _, f in ipairs(Frames()) do
		if f:IsShown() and (f == ContainerFrameCombinedBags or f:GetID() == 0) then return f end
	end
end
D.Host = Host

local freeText
function D.FreeText()
	local free, cap = {}, {}
	for bag = 0, U.LastBag() do
		local n = U.NumSlots(bag)
		if n > 0 then
			local f, fam = U.FreeSlots(bag)
			cap[fam] = (cap[fam] or 0) + n
			free[fam] = (free[fam] or 0) + f
		end
	end
	local fams = {}
	for fam in pairs(cap) do fams[#fams + 1] = fam end
	table.sort(fams)
	local parts = {}
	for _, fam in ipairs(fams) do
		if fam == 0 then parts[#parts + 1] = ("%d/%d free"):format(free[fam], cap[fam])
		else parts[#parts + 1] = ("|cffb48cff%s %d/%d|r"):format(U.FamilyName(fam), free[fam], cap[fam]) end
	end
	return table.concat(parts, "   ")
end

local function PaintFree()
	local host = Host()
	if not freeText then
		freeText = UIParent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	end
	if not (host and S().freeCount) then freeText:Hide(); return end
	freeText:SetParent(host)
	freeText:ClearAllPoints()
	if RoomBelow(host) then
		freeText:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 8, -2)
	else
		freeText:SetPoint("BOTTOMLEFT", host, "TOPLEFT", 60, 2)
	end
	freeText:SetText(D.FreeText())
	freeText:Show()
end

---------------------------------------------------------------------------
-- Lock-mode button on the backpack
---------------------------------------------------------------------------

local lockButton
local function SearchBox(host)
	local sb = host.SearchBox or BagItemSearchBox
	if type(sb) == "table" and sb.IsShown and sb:IsShown() and sb.GetParent and sb:GetParent() == host then return sb end
end

local function PaintLockButton()
	local host = Host()
	if not lockButton then
		local b = CreateFrame("Button", "BagPalLockButton", UIParent)
		b:SetSize(28, 28)
		b:SetFrameStrata("HIGH")
		b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		b:SetScript("OnClick", function() D.ToggleLockMode() end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:SetText(D.lockMode and "Lock mode is on" or "Lock items", 1, 1, 1)
			GameTooltip:AddLine(D.lockMode and "Click items to lock or unlock them. Click here again when done."
				or "Click here, then click items to lock or unlock them. Locked items get a padlock and can't be sold or disenchanted.", nil, nil, nil, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		lockButton = b
	end
	lockButton:SetNormalTexture(D.lockMode and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up")
	if not (host and S().lockButton) then lockButton:Hide(); return end
	lockButton:ClearAllPoints()
	local sb = SearchBox(host)
	if sb then
		lockButton:SetPoint("RIGHT", sb, "LEFT", -8, 0)          -- inside the bag, beside Search
	elseif RoomBelow(host) then
		lockButton:SetPoint("TOPRIGHT", host, "BOTTOMRIGHT", -6, -1)
	else
		lockButton:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -30, 2)
	end
	lockButton:Show()
end

function D.ToggleLockMode()
	if InCombat() then return end
	D.lockMode = not D.lockMode
	D.Paint()
end

---------------------------------------------------------------------------
-- Updating
---------------------------------------------------------------------------

function D.Paint()
	local anyOpen = false
	for _, f in ipairs(Frames()) do if f:IsShown() then anyOpen = true end end
	if not anyOpen and D.lockMode then D.lockMode = false end
	EachButton(PaintButton)
	if ns.Bank and ns.Bank.Schedule then ns.Bank.Schedule() end
	PaintFree()
	PaintLockButton()
end

local pending = false
function D.Schedule()
	if pending then return end
	pending = true
	C_Timer.After(0.05, function()
		pending = false
		U.Guard("drawing on the bags", D.Paint)
	end)
end

function D.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "MERCHANT_SHOW", "MERCHANT_CLOSED",
		"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "QUEST_LOG_UPDATE", "ITEM_LOCK_CHANGED" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, e)
		if e == "PLAYER_REGEN_DISABLED" then
			-- hide every click-catcher now, before combat starts
			D.lockMode = false
			U.Guard("drawing on the bags", D.Paint)
		else
			D.Schedule()
		end
	end)
	for _, f in ipairs(Frames()) do
		if f.HookScript then
			f:HookScript("OnShow", D.Schedule)
			f:HookScript("OnHide", D.Schedule)
		end
	end
	if hooksecurefunc then
		for _, fn in ipairs({ "ContainerFrame_Update", "ContainerFrame_GenerateFrame", "ToggleBackpack", "OpenAllBags" }) do
			if type(_G[fn]) == "function" then hooksecurefunc(fn, D.Schedule) end
		end
	end
	-- a waiting spell (Disenchant) has no event of its own: watch it, out of combat only
	local watch, was = CreateFrame("Frame"), nil
	watch:SetScript("OnUpdate", function()
		if InCombat() then return end
		local t = SpellIsTargeting and SpellIsTargeting() or false
		if t ~= was then was = t; D.Schedule() end
	end)
	D.Schedule()
end

-- For other addons (CashPal): items the player locked.
BagPalAPI = { IsLocked = function(id) return ns.db ~= nil and D.IsLocked(id) end }
