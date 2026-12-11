-- Character sheet: our own character window. Gear down both sides of your
-- model, weapons underneath, a stats column on the right, and beside every
-- slot the best-in-slot pick for it (Bis.lua) with how much it beats what
-- you wear. Tabs: Character, Best in slot (the full list), and the game's
-- own character window tabs (Reputation, Skills, ...), which open the game's
-- window on that tab. With "replace" on (default), the C key and the
-- character button open this window instead of the game's Character tab.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Sheet", "sheet")
local Shell = ns.Shell
local ui = Shell.ui

local W, H = 860, 560
local PURPLE = { 0.58, 0.51, 0.79 }
local FLAT = "Interface\\Buttons\\WHITE8X8"
local QUALITY = {
	[0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
	[4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 }, [6] = { 0.9, 0.8, 0.5 }, [7] = { 0, 0.8, 1 },
}

-- inventory slot, label, the game's slot name (for the empty-slot picture)
local LEFT = {
	{ 1, "Head", "HeadSlot" }, { 2, "Neck", "NeckSlot" }, { 3, "Shoulders", "ShoulderSlot" },
	{ 15, "Back", "BackSlot" }, { 5, "Chest", "ChestSlot" }, { 4, "Shirt", "ShirtSlot" },
	{ 19, "Tabard", "TabardSlot" }, { 9, "Wrists", "WristSlot" },
}
local RIGHT = {
	{ 10, "Hands", "HandsSlot" }, { 6, "Waist", "WaistSlot" }, { 7, "Legs", "LegsSlot" },
	{ 8, "Feet", "FeetSlot" }, { 11, "Ring", "Finger0Slot" }, { 12, "Ring", "Finger1Slot" },
	{ 13, "Trinket", "Trinket0Slot" }, { 14, "Trinket", "Trinket1Slot" },
}
local BOTTOM = {
	{ 16, "Main hand", "MainHandSlot" }, { 17, "Off hand", "SecondaryHandSlot" }, { 18, "Wand", "RangedSlot" },
}
M.SLOTS = { LEFT = LEFT, RIGHT = RIGHT, BOTTOM = BOTTOM }

local frame, cells, statRows, tabs = nil, {}, {}, {}
local passthrough = false

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

-- All results of a game call, or nothing if it errors or any is secret.
local function Pass(ok, ...)
	if not ok then return end
	for i = 1, select("#", ...) do
		if C.IsSecret((select(i, ...))) then return end
	end
	return ...
end

local function Safe(fn, ...)
	if not fn then return end
	return Pass(pcall(fn, ...))
end

local function Fill(tex, r, g, b, a)
	tex:SetTexture(FLAT)
	tex:SetVertexColor(r, g, b, a or 1)
end

-- A 1px border round a frame, coloured later with SetBorder.
local function AddBorder(f)
	f.edges = {}
	for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
		{ "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
		local t = f:CreateTexture(nil, "OVERLAY")
		t:SetTexture(FLAT)
		t:SetPoint(p[1])
		t:SetPoint(p[2])
		if p[3] then t:SetWidth(p[3]) else t:SetHeight(p[4]) end
		f.edges[i] = t
	end
	function f:SetBorder(r, g, b, a)
		for _, t in ipairs(self.edges) do t:SetVertexColor(r, g, b, a or 1) end
	end
	f:SetBorder(0.25, 0.25, 0.3, 1)
end

local function Panel(parent)
	local p = CreateFrame("Frame", nil, parent)
	p.bg = p:CreateTexture(nil, "BACKGROUND")
	p.bg:SetAllPoints()
	Fill(p.bg, 0, 0, 0, 0.35)
	AddBorder(p)
	return p
end

local function Text(parent, template, size)
	local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
	fs:SetJustifyH("LEFT")
	if size and fs.GetFont then
		local font, _, flags = fs:GetFont()
		if font then pcall(fs.SetFont, fs, font, size, flags) end
	end
	return fs
end

local function ItemInfo(link)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if not (fn and link) then return end
	local name, _, quality, ilvl = Safe(fn, link)
	return name, quality, ilvl
end

local function SlotTexture(slotName)
	local _, tex = Safe(GetInventorySlotInfo, slotName)
	return tex or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Chest"
end

---------------------------------------------------------------------------
-- Gear cells: icon, name and item level, and the best-in-slot badge
---------------------------------------------------------------------------

-- The game adds its "Equipped" compare tooltips to any item tooltip when
-- compare is always on; for the item you wear that compares it with itself.
local function HideCompare()
	for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ShoppingTooltip3" }) do
		local t = _G[name]
		if t and t.IsShown and t:IsShown() then t:Hide() end
	end
end

local function SlotTip(self)
	GameTooltip:SetOwner(self, self.side == "right" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
	local has = Safe(GameTooltip.SetInventoryItem, GameTooltip, "player", self.slot)
	if not has then GameTooltip:SetText(self.label) end
	local d = self.badge.data
	if d and d.pick and ns.db.sheet.bis then
		GameTooltip:AddLine(" ")
		local it = d.pick.item
		local q = QUALITY[it.quality] or QUALITY[1]
		if d.isWorn then
			GameTooltip:AddLine("Best in slot: you're wearing it", 0.2, 1, 0.2)
		else
			GameTooltip:AddLine("Best in slot: " .. it.name, q[1], q[2], q[3])
			GameTooltip:AddLine("Where: " .. it.source, 0.8, 0.8, 0.8, true)
		end
	end
	GameTooltip:Show()
	HideCompare()
end

-- Only used if the game's own slot button can't be found. Picking up,
-- equipping and putting an enchant or stone on a worn item are protected on
-- Forever, so normally the slot is a secure button that clicks the game's
-- own slot button (CharacterMainHandSlot...) and the game does all of it.
local function SlotClick(self, button)
	if InCombatLockdown() then return end
	local link = Safe(GetInventoryItemLink, "player", self.slot)
	if IsModifiedClick and IsModifiedClick("CHATLINK") and link and ChatEdit_InsertLink then
		ChatEdit_InsertLink(link)
	elseif CursorHasItem and CursorHasItem() then
		Safe(EquipCursorItem, self.slot)
	elseif button == "LeftButton" then
		Safe(PickupInventoryItem, self.slot)
	end
end

local function BadgeClick(self)
	local d = self.data
	if d and d.pick and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
		local _, link = Safe((C_Item and C_Item.GetItemInfo) or GetItemInfo, d.pick.item.id)
		if link then ChatEdit_InsertLink(link) end
	end
end

-- side: "left" (text right of the icon) or "right" (mirrored).
local function BuildCell(parent, def, side, x, y, width)
	local game = _G["Character" .. def[3]]
	local c = CreateFrame("Button", nil, parent, game and "SecureActionButtonTemplate" or nil)
	width = width or 230
	c:SetSize(width, 44)
	c:SetPoint("TOPLEFT", x, y)
	c.slot, c.label, c.slotName, c.side = def[1], def[2], def[3], side
	if game then
		-- one half of the click only (the game's own clicks act on key down
		-- or up per the ActionButtonUseKeyDown setting), so it isn't run twice
		local down = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
		c:RegisterForClicks(down and "AnyDown" or "AnyUp")
		c:SetAttribute("type", "click")
		c:SetAttribute("clickbutton", game)
		c.secure = true
	else
		c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		c:SetScript("OnClick", SlotClick)
	end

	local box = CreateFrame("Frame", nil, c)
	box:SetSize(40, 40)
	box:SetPoint(side == "right" and "RIGHT" or "LEFT", 0, 0)
	box.bg = box:CreateTexture(nil, "BACKGROUND")
	box.bg:SetAllPoints()
	Fill(box.bg, 0, 0, 0, 0.6)
	AddBorder(box)
	c.box = box
	c.icon = box:CreateTexture(nil, "ARTWORK")
	c.icon:SetPoint("TOPLEFT", 2, -2)
	c.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local hl = c:GetHighlightTexture()
	if hl then hl:ClearAllPoints(); hl:SetAllPoints(box) end

	c.name = Text(c, "GameFontHighlightSmall")
	c.name:SetWidth(width - 112)
	c.name:SetWordWrap(false)
	c.sub = Text(c, "GameFontDisableSmall")
	c.sub:SetWidth(width - 112)
	if side == "right" then
		c.name:SetPoint("TOPRIGHT", box, "TOPLEFT", -6, -4)
		c.sub:SetPoint("TOPRIGHT", c.name, "BOTTOMRIGHT", 0, -3)
		c.name:SetJustifyH("RIGHT")
		c.sub:SetJustifyH("RIGHT")
	else
		c.name:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, -4)
		c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
	end

	-- best-in-slot badge: small icon of the pick, gain underneath
	local b = CreateFrame("Button", nil, c)
	b:SetSize(26, 26)
	if side == "right" then b:SetPoint("LEFT", c, "LEFT", 0, 5) else b:SetPoint("RIGHT", c, "RIGHT", 0, 5) end
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	Fill(b.bg, 0, 0, 0, 0.6)
	AddBorder(b)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.gain = Text(b, "GameFontHighlightSmall", 9)
	b.gain:SetPoint("TOP", b, "BOTTOM", 0, -1)
	b.gain:SetJustifyH("CENTER")
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnEnter", function(self) if self.data and self.data.pick then ns.Bis.ShowTip(self) end end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnClick", BadgeClick)
	c.badge = b

	c:SetScript("OnEnter", function(self)
		SlotTip(self)
		self:SetScript("OnUpdate", HideCompare) -- the game may re-add them a moment later
	end)
	c:SetScript("OnLeave", function(self)
		self:SetScript("OnUpdate", nil)
		GameTooltip:Hide()
	end)
	cells[#cells + 1] = c
	return c
end

local function ShowCell(c, info)
	local link = Safe(GetInventoryItemLink, "player", c.slot)
	if type(link) ~= "string" then link = nil end
	if link then
		local tex = Safe(GetInventoryItemTexture, "player", c.slot)
		c.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
		c.icon:SetDesaturated(false)
		local name, quality, ilvl = ItemInfo(link)
		quality = quality or Safe(GetInventoryItemQuality, "player", c.slot) or 1
		local q = QUALITY[quality] or QUALITY[1]
		c.name:SetText(name or link:match("%[(.-)%]") or c.label)
		c.name:SetTextColor(q[1], q[2], q[3])
		c.box:SetBorder(q[1], q[2], q[3], 0.9)
		local cur, max = Safe(GetInventoryItemDurability, c.slot)
		local broken = cur and max and max > 0 and cur / max < 0.25
		local sub = ilvl and ("Item level " .. ilvl) or c.label
		if broken then sub = sub .. "  |cffff3333damaged|r" end
		c.sub:SetText(sub)
	else
		c.icon:SetTexture(SlotTexture(c.slotName))
		c.icon:SetDesaturated(true)
		c.name:SetText(c.label)
		c.name:SetTextColor(0.5, 0.5, 0.5)
		c.box:SetBorder(0.25, 0.25, 0.3, 1)
		c.sub:SetText("empty")
	end

	local b = c.badge
	local d = info and info[c.slot]
	b.data = d
	if not (ns.db.sheet.bis and d and d.pick) then
		b:Hide()
		return
	end
	local it = d.pick.item
	local q = QUALITY[it.quality] or QUALITY[1]
	b.icon:SetTexture(ns.Bis.Icon(it.id))
	b:SetBorder(q[1], q[2], q[3], 1)
	local gain = d.pick.score - (d.worn and d.worn.score or 0)
	if d.isWorn then
		b.gain:SetText("|cffffd100BiS|r")
		b.icon:SetAlpha(1)
	elseif gain > 0.05 then
		b.gain:SetText("|cff33ff33+" .. ns.Bis.Fmt(gain) .. "|r")
		b.icon:SetAlpha(1)
	else
		b.gain:SetText("|cff888888ok|r")
		b.icon:SetAlpha(0.45)
	end
	b:Show()
end

---------------------------------------------------------------------------
-- Stats column
---------------------------------------------------------------------------

local function Pct(v) return v and ("%.2f%%"):format(v) or "?" end
local function Num(v) return v and ("%d"):format(math.floor(v + 0.5)) or "?" end

local function Stat(i)
	local base, stat, plus, minus = Safe(UnitStat, "player", i)
	if not stat then return "?" end
	local s = Num(stat)
	if (plus or 0) > 0 then return "|cff33ff33" .. s .. "|r" end
	if (minus or 0) < 0 then return "|cffff3333" .. s .. "|r" end
	return s
end

local function SpellHit()
	-- unverified on Forever whether the modifier already counts hit rating,
	-- so take the larger of the two rather than adding them
	local v = Safe(GetSpellHitModifier)
	if v and v > 0 and v < 1 then v = v * 100 end
	local cr = (ns.CR and ns.CR.hit) or CR_HIT_SPELL
	local rating = cr and Safe(GetCombatRatingBonus, cr)
	if rating and rating > (v or 0) then v = rating end
	return v
end

local function Haste()
	local v = Safe(UnitSpellHaste, "player")
	if v then return v end
	local cr = (ns.CR and ns.CR.haste) or CR_HASTE_SPELL
	return cr and Safe(GetCombatRatingBonus, cr)
end

local function Regen()
	local base, casting = Safe(GetManaRegen)
	if not base then return "?" end
	return ("%d / %d"):format(math.floor(base * 5 + 0.5), math.floor((casting or 0) * 5 + 0.5))
end

local function Resist(i)
	local _, total = Safe(UnitResistance, "player", i)
	return Num(total)
end

local SECTIONS = {
	{ "Attributes", {
		{ "Strength", function() return Stat(1) end },
		{ "Agility", function() return Stat(2) end },
		{ "Stamina", function() return Stat(3) end },
		{ "Intellect", function() return Stat(4) end },
		{ "Spirit", function() return Stat(5) end },
	} },
	{ "Spell", {
		{ "Shadow damage", function() return Num(Safe(GetSpellBonusDamage, 6)) end },
		{ "Fire damage", function() return Num(Safe(GetSpellBonusDamage, 3)) end },
		{ "Crit chance", function() return Pct(Safe(GetSpellCritChance, 6)) end },
		{ "Hit chance", function() return Pct(SpellHit()) end, "Spell hit from gear and talents. Most bosses need 16% at level 60." },
		{ "Haste", function() return Pct(Haste()) end },
		{ "Mana regen", Regen, "Mana every 5 seconds: out of the five-second rule / while casting." },
		{ "Penetration", function() return Num(Safe(GetSpellPenetration)) end },
	} },
	{ "Defense", {
		{ "Health", function() return Num(Safe(UnitHealthMax, "player")) end },
		{ "Mana", function() return Num(Safe(UnitPowerMax, "player", C.MANA)) end },
		{ "Armor", function() local _, eff = Safe(UnitArmor, "player"); return Num(eff) end },
		{ "Shadow resist", function() return Resist(5) end },
		{ "Fire resist", function() return Resist(2) end },
		{ "Frost resist", function() return Resist(4) end },
		{ "Nature resist", function() return Resist(3) end },
		{ "Arcane resist", function() return Resist(6) end },
	} },
}
M.SECTIONS = SECTIONS

local function BuildStats(parent)
	local p = Panel(parent)
	p:SetPoint("TOPRIGHT", -8, -58)
	p:SetSize(214, 452)
	local y = -6
	for _, sec in ipairs(SECTIONS) do
		local bar = p:CreateTexture(nil, "ARTWORK")
		bar:SetPoint("TOPLEFT", 4, y)
		bar:SetPoint("TOPRIGHT", -4, y)
		bar:SetHeight(18)
		Fill(bar, PURPLE[1], PURPLE[2], PURPLE[3], 0.28)
		local head = Text(p, "GameFontNormalSmall")
		head:SetPoint("TOPLEFT", 10, y - 3)
		head:SetText(sec[1]:upper())
		y = y - 22
		for _, def in ipairs(sec[2]) do
			local row = CreateFrame("Frame", nil, p)
			row:SetPoint("TOPLEFT", 6, y)
			row:SetSize(202, 17)
			row.label = Text(row, "GameFontHighlightSmall")
			row.label:SetPoint("LEFT", 4, 0)
			row.label:SetText(def[1])
			row.label:SetTextColor(0.8, 0.8, 0.8)
			row.value = Text(row, "GameFontHighlightSmall")
			row.value:SetPoint("RIGHT", -4, 0)
			row.value:SetJustifyH("RIGHT")
			row.get = def[2]
			if def[3] then ui.Tip(row, def[1], def[3]) ; row:EnableMouse(true) end
			statRows[#statRows + 1] = row
			y = y - 17
		end
		y = y - 6
	end
	return p
end

---------------------------------------------------------------------------
-- Model
---------------------------------------------------------------------------

local function BuildModel(parent)
	local m = CreateFrame("PlayerModel", nil, parent)
	m:SetPoint("TOPLEFT", 246, -58)
	m:SetSize(148, 366)
	m.facing = 0
	m:EnableMouse(true)
	m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
	m:SetScript("OnMouseUp", function(self) self.dragX = nil end)
	m:SetScript("OnUpdate", function(self)
		if not self.dragX then return end
		local x = GetCursorPosition()
		self.facing = self.facing + (x - self.dragX) * 0.02
		self.dragX = x
		pcall(self.SetFacing, self, self.facing)
	end)
	m:EnableMouseWheel(true)
	m:SetScript("OnMouseWheel", function(self, delta)
		self.zoom = math.max(0, math.min(0.9, (self.zoom or 0) + delta * 0.1))
		pcall(self.SetPortraitZoom, self, self.zoom)
	end)
	return m
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function Refresh()
	if not (frame and frame:IsShown()) then return end
	local name = C.Name("player") or ""
	local level = C.Number(UnitLevel, "player") or ""
	local race = Safe(UnitRace, "player") or ""
	local class = Safe(UnitClass, "player") or "Warlock"
	frame.title:SetText(name)
	frame.sub:SetText(("Level %s %s %s"):format(level, race, class))
	if SetPortraitTexture then pcall(SetPortraitTexture, frame.portrait, "player") end
	if not frame.char:IsShown() then return end

	local info, picks
	if ns.db.sheet.bis then
		local ok, a, b = pcall(ns.Bis.SlotInfo, ns.Bis)
		if ok then info, picks = a, b else ns:Report("Character sheet", a) end
	end
	for _, c in ipairs(cells) do
		local ok, err = pcall(ShowCell, c, info)
		if not ok then ns:Report("Character sheet slot", err) end
	end
	for _, row in ipairs(statRows) do
		local ok, v = pcall(row.get)
		row.value:SetText(ok and v or "?")
	end

	-- footer: item level, durability, how close to best in slot
	local parts = {}
	local avg = Safe(GetAverageItemLevel)
	if not avg then
		local sum, n = 0, 0
		for _, c in ipairs(cells) do
			if c.slot ~= 4 and c.slot ~= 19 then
				local _, _, ilvl = ItemInfo(Safe(GetInventoryItemLink, "player", c.slot))
				if ilvl then sum, n = sum + ilvl, n + 1 end
			end
		end
		if n > 0 then avg = sum / n end
	end
	if avg then parts[#parts + 1] = ("Item level |cffffffff%.1f|r"):format(avg) end
	local low
	for _, c in ipairs(cells) do
		local cur, max = Safe(GetInventoryItemDurability, c.slot)
		if cur and max and max > 0 then low = math.min(low or 1, cur / max) end
	end
	if low then
		local col = low < 0.25 and "ff3333" or (low < 0.6 and "ffd100" or "ffffff")
		parts[#parts + 1] = ("Durability |cff%s%d%%|r"):format(col, math.floor(low * 100 + 0.5))
	end
	if info then
		local have, best, up = 0, 0, 0
		for _, d in pairs(info) do
			if d.pick then
				local w = d.worn and d.worn.score or 0
				best = best + d.pick.score
				have = have + math.min(w, d.pick.score)
				if not d.isWorn and d.pick.score - w > 0.05 then up = up + 1 end
			end
		end
		if best > 0 then
			parts[#parts + 1] = ("Best in slot |cffffffff%d%%|r, %d upgrade%s (level %d)"):format(
				math.floor(have / best * 100 + 0.5), up, up == 1 and "" or "s", picks.level)
		end
	end
	frame.footer:SetText(table.concat(parts, "     "))
	local m = frame.model
	if m.dirty and m.SetUnit then
		m.dirty = false
		pcall(m.SetUnit, m, "player")
		pcall(m.SetFacing, m, m.facing)
	end
end
M.Refresh = Refresh

local function SelectTab(key)
	ns.db.sheet.tab = key
	frame.char:SetShown(key == "char")
	frame.bis:SetShown(key == "bis")
	for _, t in ipairs(tabs) do
		local on = t.key == key
		t.line:SetShown(on)
		t.text:SetTextColor(on and 1 or 0.7, on and 0.82 or 0.7, on and 0 or 0.7)
	end
	Refresh()
end

-- The game's own character window tabs. On Forever (Camelot UI) they are
-- CharacterFrameModeTab1..6, plain Frames, reached with
-- ToggleCharacter(subframe); there is no CharacterFrameTabN.
local GAME_TABS = {
	{ "Reputation", "ReputationFrame" }, { "Skills", "SkillsFrame" }, { "PvP", "PVPRankFrame" },
	{ "Currency", "TokenFrame" }, { "Statistics", "StatisticsFrame" },
}
M.GAME_TABS = GAME_TABS

-- Opens the game's own character window on one of its tabs.
local function OpenGameTab(sub)
	if InCombatLockdown() then
		ns:Print("the game doesn't let addons open its character window in combat")
		return
	end
	frame:Hide()
	passthrough = true
	local ok, err = pcall(function()
		if ToggleCharacter then
			ToggleCharacter(sub, true)
		elseif ShowUIPanel and CharacterFrame then
			ShowUIPanel(CharacterFrame)
		end
	end)
	passthrough = false
	if not ok then ns:Report("Character sheet tab", err) end
end
M.OpenGameTab = OpenGameTab

local function AddTab(label, key, onClick)
	local t = CreateFrame("Button", nil, frame)
	t.key = key
	t.text = Text(t, "GameFontNormal")
	t.text:SetPoint("CENTER", 0, 1)
	t.text:SetText(label)
	local w = (t.text.GetStringWidth and t.text:GetStringWidth() or 60)
	if type(w) ~= "number" or w < 20 then w = 60 end
	t:SetSize(w + 20, 24)
	t.line = t:CreateTexture(nil, "ARTWORK")
	t.line:SetPoint("BOTTOMLEFT", 4, 0)
	t.line:SetPoint("BOTTOMRIGHT", -4, 0)
	t.line:SetHeight(2)
	Fill(t.line, PURPLE[1], PURPLE[2], PURPLE[3], 1)
	t.line:Hide()
	t:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	t:SetScript("OnClick", onClick)
	tabs[#tabs + 1] = t
	return t
end

-- Right to left from the gear button.
local function LayoutTabs()
	local prev
	for _, t in ipairs(tabs) do
		t:ClearAllPoints()
		if prev then t:SetPoint("RIGHT", prev, "LEFT", -2, 0) else t:SetPoint("TOPRIGHT", -56, -14) end
		prev = t
	end
end

-- Laid out right to left, so the game's tabs go in first (rightmost).
local function BuildTabs()
	for k = #GAME_TABS, 1, -1 do
		local label, sub = GAME_TABS[k][1], GAME_TABS[k][2]
		local t = AddTab(label, "game" .. k, function() OpenGameTab(sub) end)
		ui.Tip(t, label, "Opens the game's own character window on this tab. Its Character tab brings you back here.")
	end
	AddTab("Best in slot", "bis", function() SelectTab("bis") end)
	AddTab("Character", "char", function() SelectTab("char") end)
end

local function Build()
	local f = CreateFrame("Frame", "WarlockPalSheet", UIParent)
	f:SetSize(W, H)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		ns:SavePosition(self, "sheet")
	end)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	Fill(f.bg, 0.04, 0.04, 0.06, 0.95)
	AddBorder(f)
	f:SetBorder(PURPLE[1], PURPLE[2], PURPLE[3], 0.8)
	local headBg = f:CreateTexture(nil, "BORDER")
	headBg:SetPoint("TOPLEFT", 1, -1)
	headBg:SetPoint("TOPRIGHT", -1, -1)
	headBg:SetHeight(46)
	Fill(headBg, PURPLE[1], PURPLE[2], PURPLE[3], 0.12)
	frame = f

	f.portrait = f:CreateTexture(nil, "ARTWORK")
	f.portrait:SetSize(36, 36)
	f.portrait:SetPoint("TOPLEFT", 10, -6)
	ns:Mask(f.portrait)
	f.title = Text(f, "GameFontNormalLarge")
	f.title:SetPoint("TOPLEFT", 54, -9)
	f.sub = Text(f, "GameFontHighlightSmall")
	f.sub:SetPoint("TOPLEFT", 54, -29)
	f.sub:SetTextColor(0.75, 0.75, 0.75)

	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	local gear = CreateFrame("Button", nil, f)
	gear:SetSize(18, 18)
	gear:SetPoint("TOPRIGHT", -34, -17)
	gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	gear:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
	gear:SetScript("OnClick", function() Shell:Open("sheet") end)
	ui.Tip(gear, "Settings", "Character sheet settings in the WarlockPal window.")

	-- Character tab
	f.char = CreateFrame("Frame", nil, f)
	f.char:SetAllPoints()
	for i, def in ipairs(LEFT) do BuildCell(f.char, def, "left", 12, -58 - (i - 1) * 46) end
	for i, def in ipairs(RIGHT) do BuildCell(f.char, def, "right", 398, -58 - (i - 1) * 46) end
	for i, def in ipairs(BOTTOM) do BuildCell(f.char, def, i == 3 and "right" or "left", 12 + (i - 1) * 208, -432, 200) end
	f.model = BuildModel(f.char)
	BuildStats(f.char)
	local legend = Text(f.char, "GameFontDisableSmall")
	legend:SetPoint("TOPLEFT", 14, -484)
	legend:SetWidth(610)
	legend:SetText("Small icons: the best-in-slot pick for each slot (hover for where it drops). |cff33ff33+N|r = score gain, |cffffd100BiS|r = you wear it. Drag the model to turn it.")
	ui.OnRefresh(function() legend:SetShown(ns.db.sheet.bis) end)

	-- Best in slot tab
	f.bis = CreateFrame("Frame", nil, f)
	f.bis:SetPoint("TOPLEFT", 180, -52)
	f.bis:SetSize(480, 460)
	f.bis:Hide()
	ns.Bis:BuildList(f.bis, -4)

	-- footer
	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetPoint("BOTTOMLEFT", 1, 32)
	line:SetPoint("BOTTOMRIGHT", -1, 32)
	line:SetHeight(1)
	Fill(line, PURPLE[1], PURPLE[2], PURPLE[3], 0.4)
	f.footer = Text(f, "GameFontHighlightSmall")
	f.footer:SetPoint("BOTTOMLEFT", 14, 12)
	f.footer:SetTextColor(0.8, 0.8, 0.8)

	BuildTabs()
	ns:RestorePosition(f, "sheet", { "CENTER", "CENTER", 0, 40 }, true)
	f:SetScript("OnShow", function()
		f.model.dirty = true
		pcall(LayoutTabs)
		SelectTab(ns.db.sheet.tab == "bis" and "bis" or "char")
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
	end)
	f:SetScript("OnHide", function()
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
	end)
	f:Hide()
	if UISpecialFrames then table.insert(UISpecialFrames, "WarlockPalSheet") end
end

-- The slots are secure buttons, so the window can't be shown, hidden or
-- moved in combat: it closes as combat starts and opens again after.
local function CombatRefuse()
	if not InCombatLockdown() then return false end
	ns:Print("the character sheet opens after combat (press C for the game's window)")
	return true
end

function M:Toggle()
	if not frame or CombatRefuse() then return end
	frame:SetShown(not frame:IsShown())
end

function M:Open(tab)
	if not frame or CombatRefuse() then return end
	if tab then ns.db.sheet.tab = tab end
	if frame:IsShown() then SelectTab(ns.db.sheet.tab) else frame:Show() end
end

---------------------------------------------------------------------------
-- Taking over the C key: when the game's window opens on its Character tab,
-- close it and toggle ours. Other tabs (Reputation, Skills...) stay the
-- game's. Not in combat: hiding the game's panels from addon code then is
-- asking for trouble, so in combat the game's window opens as usual.
---------------------------------------------------------------------------

-- Decided a moment after the game's window shows: when it opens, the tab
-- it is switching to (U = Reputation...) isn't shown yet.
local function Check()
	if passthrough or not ns.db.sheet.replace or InCombatLockdown() then return end
	if not (CharacterFrame and CharacterFrame:IsShown()) then return end
	if PaperDollFrame and not PaperDollFrame:IsShown() then return end
	local wasOpen = frame:IsShown()
	if HideUIPanel then pcall(HideUIPanel, CharacterFrame) else CharacterFrame:Hide() end
	frame:SetShown(not wasOpen)
end

local checking = false
local function TakeOver()
	if passthrough or checking or not ns.db.sheet.replace then return end
	checking = true -- both hooks fire on one open
	local function go()
		checking = false
		local ok, err = pcall(Check)
		if not ok then ns:Report("Character sheet", err) end
	end
	if C_Timer and C_Timer.After then C_Timer.After(0, go) else go() end
end
M.TakeOver = TakeOver

function M:Init()
	Build()
	if CharacterFrame and CharacterFrame.HookScript then
		CharacterFrame:HookScript("OnShow", TakeOver)
	end
	if PaperDollFrame and PaperDollFrame.HookScript then
		PaperDollFrame:HookScript("OnShow", TakeOver)
	end
	ns.Bis.OnChanged = function() M:Soon() end
	-- fires just before the combat lockdown starts: last chance to hide
	ns:On("PLAYER_REGEN_DISABLED", function()
		if frame:IsShown() then
			M.reopen = true
			frame:Hide()
		end
	end)
	ns:On("PLAYER_REGEN_ENABLED", function()
		if M.reopen then
			M.reopen = false
			frame:Show()
		end
	end)
	for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "UNIT_STATS", "UNIT_AURA",
		"UNIT_RESISTANCES", "UNIT_MAXHEALTH", "UNIT_MAXPOWER", "PLAYER_LEVEL_UP", "UPDATE_INVENTORY_DURABILITY",
		"GET_ITEM_INFO_RECEIVED", "COMBAT_RATING_UPDATE", "SPELL_POWER_CHANGED", "PLAYER_REGEN_ENABLED" }) do
		ns:On(e, function(_, unit)
			if e == "PLAYER_EQUIPMENT_CHANGED" and frame then frame.model.dirty = true end
			if unit and type(unit) == "string" and unit:match("^%a") and unit ~= "player"
				and e:sub(1, 5) == "UNIT_" then return end
			M:Soon()
		end)
	end
end

local pending
function M:Soon()
	if pending or not (frame and frame:IsShown()) then return end
	pending = true
	local function go() pending = false; Refresh() end
	if C_Timer and C_Timer.After then C_Timer.After(0.2, go) else go() end
end

---------------------------------------------------------------------------
-- Settings page
---------------------------------------------------------------------------

Shell:AddPage({
	key = "sheet", label = "Character sheet", tool = true, order = 12,
	short = "your gear, stats and best-in-slot picks in one window",
	desc = "A character window with your gear down both sides of your model, a stats column, and the best-in-slot pick beside every slot.",
	build = function(f)
		local y = -60
		local open = ui.Button(f, "Open character sheet", 170, function() M:Open("char") end)
		open:SetPoint("TOPLEFT", 12, y)
		y = y - 34
		ui.Check(f, "Open it with C and the character button", 8, y, function() return ns.db.sheet.replace end,
			function(v) ns.db.sheet.replace = v end,
			"Instead of the game's Character tab. The game's other tabs (Reputation, Skills...) are tabs at the top of the sheet and still open the game's window. In combat the game's window opens as usual.")
		y = y - 26
		ui.Check(f, "Show best in slot beside each slot", 8, y, function() return ns.db.sheet.bis end,
			function(v) ns.db.sheet.bis = v; Refresh() end,
			"A small icon of the best item for that slot at your level, and how much it beats what you wear. Uses the Best in slot settings (level, PvP, Raid).")
		y = y - 34
		ui.Note(f, "Slots work like the game's own: click to pick up or put on an item, use a stone or enchant and then click the slot to apply it, shift-click to link. The sheet closes during combat and comes back after. Drag the window by its top bar, and the model to turn it. Esc closes it.", 8, y, 440)
	end,
})
