-- Character sheet for every class (moved from WarlockPal, a player 2026-12-16): your gear down
-- both sides of your model, weapons underneath, a stats column for your role on the right, and
-- beside every slot the best-in-slot pick for it (Plan.lua) with how much it beats what you wear.
-- Tabs: Character, Best in slot (opens the ClassPal list), Reputation, Skills, PvP, Currency
-- (SheetTabs.lua) and Statistics. With "Open with C" on (default), the C key and the character
-- button open this window instead of the game's Character tab.
local _, ns = ...
local U = ns.U
local M = {}
ns.Sheet = M

-- Looks like the game's own windows (the Pal kit in PalKit.lua): the game's framed window with
-- the round portrait, tabs along the bottom, gold headings, grey sunken panels.
local Kit = ns.Kit
local W, H = 860, 580
local TOP = -66          -- where the gear starts, under the portrait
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
	{ 16, "Main hand", "MainHandSlot" }, { 17, "Off hand", "SecondaryHandSlot" }, { 18, "Ranged", "RangedSlot" },
}
M.SLOTS = { LEFT = LEFT, RIGHT = RIGHT, BOTTOM = BOTTOM }

local frame, cells, statRows = nil, {}, {}
local BuildToggle
local passthrough = false

local function DB()
	ns.db.sheet = ns.db.sheet or {}
	local s = ns.db.sheet
	if s.replace == nil then s.replace = true end
	if s.bis == nil then s.bis = true end
	s.tab = s.tab or "char"
	return s
end
M.DB = DB

local function Report(what, err)
	if geterrorhandler then geterrorhandler()("ClassPal (" .. what .. "): " .. tostring(err)) end
end
M.Report = Report

local function Say(msg)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage("ClassPal: " .. msg, 1, 0.82, 0) end
end

local function Tip(owner, title, text)
	owner:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title, 1, 1, 1)
		if text then GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true) end
		GameTooltip:Show()
	end)
	owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
M.Tip = Tip

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

-- All results of a game call, or nothing if it errors or any is secret.
local function Pass(ok, ...)
	if not ok then return end
	for i = 1, select("#", ...) do
		if U.Secret((select(i, ...))) then return end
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

-- The game's item-button border, tinted by quality (like bags and the
-- game's own character window) instead of a flat 1px line.
local function IconFrame(f)
	local t = f:CreateTexture(nil, "OVERLAY")
	t:SetTexture("Interface\\Common\\WhiteIconFrame")
	t:SetAllPoints()
	f.iconFrame = t
	function f:SetBorder(r, g, b, a) self.iconFrame:SetVertexColor(r, g, b, a or 1) end
	f:SetBorder(0.5, 0.5, 0.5, 1)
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
	if d and d.pick and DB().bis then
		GameTooltip:AddLine(" ")
		local it = d.pick.item
		local q = QUALITY[it.quality] or QUALITY[1]
		if d.isWorn then
			GameTooltip:AddLine("Best in slot: you're wearing it", 0.2, 1, 0.2)
		else
			GameTooltip:AddLine((d.pick.pinned and "Your goal: " or "Best in slot: ") .. (ns.Plan.Label(it.id)), q[1], q[2], q[3])
			GameTooltip:AddLine("Where: " .. (d.pick.source or "?"), 0.8, 0.8, 0.8, true)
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

-- the badge's tooltip: the pick, where it comes from, how much it beats yours
local function BadgeTip(self)
	local d = self.data
	if not (d and d.pick) then return end
	local e = d.pick
	GameTooltip:SetOwner(self, "ANCHOR_NONE")
	GameTooltip:ClearAllPoints()
	GameTooltip:SetPoint("TOPLEFT", self, "BOTTOMRIGHT", 2, -2)
	local okL = pcall(GameTooltip.SetItemByID, GameTooltip, e.id)
	if not okL then GameTooltip:SetText(ns.Plan.Label(e.id), 1, 1, 1) end
	GameTooltip:AddLine(" ")
	local spec = ns.Weights.For(U.Class(), ns.Profile())
	if e.pinned then GameTooltip:AddLine("Your goal for this slot (set in the Best in slot list)", 1, 0.82, 0, true)
	else GameTooltip:AddLine(("Best in slot for %s"):format(spec and spec.label or "you"), 1, 0.82, 0) end
	if d.isWorn then GameTooltip:AddLine("You're wearing it.", 0.2, 1, 0.2)
	elseif (d.gain or 0) > 0 then GameTooltip:AddLine(("%d%% better than yours"):format(math.floor((d.pct or 0) + 0.5)), 0.2, 1, 0.2) end
	if e.set then GameTooltip:AddLine(("Part of %s (picked with %d pieces)"):format(e.set.name or "a set", e.setN or 2), 0.2, 1, 0.6, true) end
	GameTooltip:AddLine("Where: " .. (e.source or "?"), 0.8, 0.8, 0.8, true)
	if not d.isWorn then
		GameTooltip:AddLine(ns.ToNotePal.Has(e.id) and "Alt+click: take it off your NotePal list" or "Alt+click: put it on your NotePal list", 0.6, 0.6, 0.6, true)
	end
	GameTooltip:Show()
end

local function BadgeClick(self)
	local d = self.data
	if not (d and d.pick) then return end
	if IsAltKeyDown and IsAltKeyDown() and not d.isWorn then
		ns.ToNotePal.Toggle(d.pick)
		if self:IsMouseOver() then BadgeTip(self) end
		return
	end
	if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
		local _, link = Safe((C_Item and C_Item.GetItemInfo) or GetItemInfo, d.pick.id)
		if link then ChatEdit_InsertLink(link) end
	end
end
M.BadgeClick, M.BadgeTip = BadgeClick, BadgeTip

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
	IconFrame(box)
	c.box = box
	c.icon = box:CreateTexture(nil, "ARTWORK")
	c.icon:SetPoint("TOPLEFT", 1, -1)
	c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	c:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local hl = c:GetHighlightTexture()
	if hl then hl:ClearAllPoints(); hl:SetAllPoints(box) end

	c.name = Text(c, "GameFontHighlightSmall")
	c.name:SetWidth(width - 112)
	c.name:SetWordWrap(false)
	c.sub = Text(c, "GameFontHighlightSmall")
	Kit.Paint(c.sub, "grey")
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
	IconFrame(b)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 1, -1)
	b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.gain = Text(b, "GameFontHighlightSmall", 9)
	b.gain:SetPoint("TOP", b, "BOTTOM", 0, -1)
	b.gain:SetJustifyH("CENTER")
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b:SetScript("OnEnter", BadgeTip)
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
		c.box:SetBorder(0.4, 0.4, 0.4, 1)
		c.sub:SetText("empty")
	end

	local b = c.badge
	local d = info and info[c.slot]
	b.data = d
	if not (DB().bis and d and d.pick) then
		b:Hide()
		return
	end
	local e = d.pick
	local q = QUALITY[e.quality or 1] or QUALITY[1]
	b.icon:SetTexture(M.Icon(e.id))
	b:SetBorder(q[1], q[2], q[3], 1)
	local gain = d.gain or 0
	if d.isWorn then
		b.gain:SetText(Kit.Badge("best"))
		b.icon:SetAlpha(1)
	elseif gain > 0.05 then
		b.gain:SetText(Kit.Badge("up", ("%d%%"):format(math.floor((d.pct or 0) + 0.5))))
		b.icon:SetAlpha(1)
	else
		b.gain:SetText("")   -- what you wear is fine: say nothing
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
	local cr = CR_HIT_SPELL or 8
	local rating = cr and Safe(GetCombatRatingBonus, cr)
	if rating and rating > (v or 0) then v = rating end
	return v
end

local function Haste()
	local v = Safe(UnitSpellHaste, "player")
	if v then return v end
	local cr = CR_HASTE_SPELL or 20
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

-- spell schools each class cares about (GetSpellBonusDamage school ids)
local SCHOOLS = { MAGE = { { "Fire", 3 }, { "Frost", 5 }, { "Arcane", 7 } }, WARLOCK = { { "Shadow", 6 }, { "Fire", 3 } },
	PRIEST = { { "Holy", 2 }, { "Shadow", 6 } }, SHAMAN = { { "Nature", 4 }, { "Fire", 3 } }, DRUID = { { "Nature", 4 }, { "Arcane", 7 } },
	PALADIN = { { "Holy", 2 } } }
local MANA_CLASS = { MAGE = true, WARLOCK = true, PRIEST = true, SHAMAN = true, DRUID = true, PALADIN = true, HUNTER = true }

local function MeleeHit()
	local v = Safe(GetHitModifier)
	if v and v > 0 and v < 1 then v = v * 100 end
	local rating = Safe(GetCombatRatingBonus, CR_HIT_MELEE or 6)
	if rating and rating > (v or 0) then v = rating end
	return v
end
local function AP(ranged)
	local base, plus, minus = Safe(ranged and UnitRangedAttackPower or UnitAttackPower, "player")
	if not base then return nil end
	return base + (plus or 0) + (minus or 0)
end
local function Skill() local b, m = Safe(UnitDefense, "player"); return b and (b + (m or 0)) end

-- the stats column for your class and spec: { { heading, { { label, getter, tip }, ... } }, ... }
function M.Sections()
	local class = U.Class() or "WARLOCK"
	local W = ns.Weights.For(class, ns.Profile())
	local kind = ns.Tuning.HitKind(class, W)
	local tank = W and (W.w.def or 0) >= 1
	local out = { { "Attributes", {
		{ "Strength", function() return Stat(1) end },
		{ "Agility", function() return Stat(2) end },
		{ "Stamina", function() return Stat(3) end },
		{ "Intellect", function() return Stat(4) end },
		{ "Spirit", function() return Stat(5) end },
	} } }
	local cap = ns.Tuning.HIT_CAP
	if tank then
		out[#out + 1] = { "Tanking", {
			{ "Defense", function() return Num(Skill()) end, ("Bosses can't crit you at %d defense (5 per level + 140)."):format(U.Level() * 5 + 140) },
			{ "Dodge", function() return Pct(Safe(GetDodgeChance)) end },
			{ "Parry", function() return Pct(Safe(GetParryChance)) end },
			{ "Block", function() return Pct(Safe(GetBlockChance)) end },
			{ "Hit chance", function() return Pct(MeleeHit()) end, ("Melee hit from gear and talents. Bosses need %d%%."):format(cap.melee) },
			{ "Attack power", function() return Num(AP()) end },
		} }
	elseif kind == "spell" then
		local rows = {}
		for _, sc in ipairs(SCHOOLS[class] or {}) do
			rows[#rows + 1] = { sc[1] .. " damage", function() return Num(Safe(GetSpellBonusDamage, sc[2])) end }
		end
		if (W and (W.w.heal or 0) > 0) then rows[#rows + 1] = { "Healing", function() return Num(Safe(GetSpellBonusHealing)) end } end
		local school = (SCHOOLS[class] and SCHOOLS[class][1] and SCHOOLS[class][1][2]) or 6
		rows[#rows + 1] = { "Crit chance", function() return Pct(Safe(GetSpellCritChance, school)) end }
		rows[#rows + 1] = { "Hit chance", function() return Pct(SpellHit()) end, ("Spell hit from gear and talents. Most bosses need %d%% at level 60."):format(cap.spell) }
		rows[#rows + 1] = { "Haste", function() return Pct(Haste()) end }
		rows[#rows + 1] = { "Mana regen", Regen, "Mana every 5 seconds: out of the five-second rule / while casting." }
		out[#out + 1] = { "Spell", rows }
	elseif kind == "ranged" then
		out[#out + 1] = { "Ranged", {
			{ "Attack power", function() return Num(AP(true)) end },
			{ "Crit chance", function() return Pct(Safe(GetRangedCritChance)) end },
			{ "Hit chance", function() return Pct(MeleeHit()) end, ("Hit from gear and talents. Bosses need %d%%."):format(cap.ranged) },
			{ "Haste", function() return Pct(Safe(GetRangedHaste)) end },
			{ "Mana regen", Regen, "Mana every 5 seconds: out of the five-second rule / while casting." },
		} }
	else
		out[#out + 1] = { "Melee", {
			{ "Attack power", function() return Num(AP()) end },
			{ "Crit chance", function() return Pct(Safe(GetCritChance)) end },
			{ "Hit chance", function() return Pct(MeleeHit()) end, ("Melee hit from gear and talents. Bosses need %d%%."):format(cap.melee) },
			{ "Haste", function() return Pct(Safe(GetMeleeHaste)) end },
			{ "Dodge", function() return Pct(Safe(GetDodgeChance)) end },
		} }
	end
	local def = {
		{ "Health", function() return Num(Safe(UnitHealthMax, "player")) end },
		{ "Armor", function() local _, eff = Safe(UnitArmor, "player"); return Num(eff) end },
	}
	if MANA_CLASS[class] then table.insert(def, 2, { "Mana", function() return Num(Safe(UnitPowerMax, "player", 0)) end }) end
	for _, r in ipairs({ { "Shadow", 5 }, { "Fire", 2 }, { "Frost", 4 }, { "Nature", 3 }, { "Arcane", 6 } }) do
		def[#def + 1] = { r[1] .. " resist", function() return Resist(r[2]) end }
	end
	out[#out + 1] = { "Defense", def }
	return out
end

-- rows are pooled and laid out again whenever your spec changes
local statPanel, statHeads = nil, {}
local function LayoutStats()
	local p = statPanel
	local y, nr, nh = -8, 0, 0
	for _, sec in ipairs(M.Sections()) do
		nh = nh + 1
		local head = statHeads[nh]
		if not head then head = Kit.Section(p, "", 196); statHeads[nh] = head end
		head:ClearAllPoints(); head:SetPoint("TOPLEFT", 9, y)
		if head.SetText then head:SetText(sec[1]) elseif head.text then head.text:SetText(sec[1]) end
		head:Show()
		y = y - 24
		for _, def in ipairs(sec[2]) do
			nr = nr + 1
			local row = statRows[nr]
			if not row then row = Kit.Row(p, 200); statRows[nr] = row end
			row:ClearAllPoints(); row:SetPoint("TOPLEFT", 7, y)
			row:Set(def[1], "")
			row.tip = def[3] and { def[1], def[3] } or nil
			row.get = def[2]
			row:Show()
			y = y - 16
		end
		y = y - 8
	end
	for i = nh + 1, #statHeads do statHeads[i]:Hide() end
	for i = nr + 1, #statRows do statRows[i]:Hide(); statRows[i].get = nil end
end

local function BuildStats(parent)
	local p = Kit.Inset(parent)
	p:SetPoint("TOPRIGHT", -10, TOP)
	p:SetSize(214, 448)
	statPanel = p
	LayoutStats()
	return p
end

---------------------------------------------------------------------------
-- Model
---------------------------------------------------------------------------

local function BuildModel(parent)
	local m = CreateFrame("PlayerModel", nil, parent)
	m:SetPoint("TOPLEFT", 246, TOP)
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
	local name = Safe(UnitName, "player") or ""
	local level = U.Number(UnitLevel, "player") or ""
	local race = Safe(UnitRace, "player") or ""
	local class = Safe(UnitClass, "player") or ""
	frame.title:SetText(name)
	frame.sub:SetText(("Level %s %s %s"):format(level, race, class))
	Kit.Portrait(frame, "player")
	for _, p in ipairs(M.PANELS) do
		if p.frame and p.frame:IsShown() then
			local ok, err = pcall(p.paint, p.frame)
			if not ok then Report("Character sheet " .. p.label, err) end
		end
	end
	if not frame.char:IsShown() then return end
	frame.legend:SetShown(DB().bis)

	local info, picks
	if DB().bis then
		local ok, a = pcall(M.SlotInfo)
		if ok then info = a else Report("Character sheet", a) end
	end
	M.LastInfo = info
	for _, c in ipairs(cells) do
		local ok, err = pcall(ShowCell, c, info)
		if not ok then Report("Character sheet slot", err) end
	end
	local spec = ns.stamp
	if statPanel and statPanel.stamp ~= spec then statPanel.stamp = spec; LayoutStats() end
	for _, row in ipairs(statRows) do
		if row.get then
			local ok, v = pcall(row.get)
			row.value:SetText(ok and v or "?")
		end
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
	if avg then parts[#parts + 1] = Kit.Fact("Item level", ("%.1f"):format(avg)) end
	local low
	for _, c in ipairs(cells) do
		local cur, max = Safe(GetInventoryItemDurability, c.slot)
		if cur and max and max > 0 then low = math.min(low or 1, cur / max) end
	end
	if low then
		local col = low < 0.25 and "ff3333" or (low < 0.6 and "ffd100" or "ffffff")
		parts[#parts + 1] = "Durability" .. (" |cff%s%d%%|r"):format(col, math.floor(low * 100 + 0.5))
	end
	if info then
		local have, best, up = 0, 0, 0
		for _, d in pairs(info) do
			if d.pick then
				local w = d.worn or 0
				best = best + d.pick.score
				have = have + math.min(w, d.pick.score)
				if not d.isWorn and (d.gain or 0) > 0.05 then up = up + 1 end
			end
		end
		if best > 0 then
			parts[#parts + 1] = Kit.Fact("Best in slot", ("%d%%"):format(math.floor(have / best * 100 + 0.5)))
			if up > 0 then
				parts[#parts + 1] = Kit.Color("good", ("%d upgrade%s"):format(up, up == 1 and "" or "s"))
			end
		end
	end
	frame.footer:SetText(table.concat(parts, "      "))
	local m = frame.model
	if m.dirty and m.SetUnit then
		m.dirty = false
		pcall(m.SetUnit, m, "player")
		pcall(m.SetFacing, m, m.facing)
	end
end
M.Refresh = Refresh

local function SelectTab(key)
	if InCombatLockdown() and (key == "char" or frame.char:IsShown()) then
		-- the Character tab holds secure slot buttons: it can't be shown or
		-- hidden mid-fight (the other tabs can switch among themselves)
		key = frame.char:IsShown() and "char" or DB().tab
	else
		if not InCombatLockdown() then frame.char:SetShown(key == "char") end
		for _, p in ipairs(M.PANELS) do
			if p.frame then p.frame:SetShown(key == p.key) end
		end
	end
	DB().tab = key
	if frame.SelectTab then frame:SelectTab(key) end
	local ok, err = pcall(Refresh)
	if not ok then Report("Character sheet", err) end
end

-- Our own versions of the game's tabs (SheetTabs.lua adds Reputation,
-- Skills, PvP, Currency): def = { key, label, build(frame), paint(frame),
-- game = the game's subframe it replaces }. A game tab without one of ours
-- still opens the game's window (or StatsPal for Statistics, if loaded).
M.PANELS = {}
function M:AddPanel(def)
	self.PANELS[#self.PANELS + 1] = def
end
local function PanelFor(sub)
	for _, p in ipairs(M.PANELS) do
		if p.game == sub then return p end
	end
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
	if sub == "StatisticsFrame" and type(rawget(_G, "StatsPal_ShowBeside")) == "function" then
		-- our own StatsPal is the statistics window when it's installed: docked beside the sheet,
		-- always your own stats, the sheet stays open (StatsPal 0.8.0+; click again to close it)
		local ok, err = pcall(StatsPal_ShowBeside, frame)
		if not ok then Report("Character sheet tab", err) end
		return
	end
	if sub == "StatisticsFrame" and type(rawget(_G, "StatsPal_OnAddonCompartmentClick")) == "function" then
		-- older StatsPal without docking
		frame:Hide()
		local ok, err = pcall(StatsPal_OnAddonCompartmentClick, nil, "RightButton")
		if not ok then Report("Character sheet tab", err) end
		return
	end
	if InCombatLockdown() then
		Say("the game doesn't let addons open its character window in combat")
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
	if not ok then Report("Character sheet tab", err) end
end
M.OpenGameTab = OpenGameTab

-- Tabs along the bottom like the game's own character window: Character,
-- Best in slot, then the game's tabs (which open the game's window there).
local function BuildTabs()
	local list = { { "char", "Character" }, { "bis", "Best in slot" } }
	for k, t in ipairs(GAME_TABS) do
		local p = PanelFor(t[2])
		list[#list + 1] = { p and p.key or ("game" .. k), t[1] }
	end
	Kit.AddTabs(frame, "ClassPalSheet", list, function(key)
		local k = key:match("^game(%d+)$")
		if k then OpenGameTab(GAME_TABS[tonumber(k)][2])
		elseif key == "bis" then
			-- the full list lives in the ClassPal window (Gear tab)
			if ns.Window then ns.Window.tab = "gear"; ns.Window.OpenBeside(frame) end
			if frame.SelectTab then frame:SelectTab(DB().tab) end
		else SelectTab(key) end
	end)
	for i, b in ipairs(frame.kitTabs or {}) do
		local k = b.key:match("^game(%d+)$")
		if k then
			local sub = GAME_TABS[tonumber(k)][2]
			Tip(b, GAME_TABS[tonumber(k)][1], sub == "StatisticsFrame"
				and "Your statistics, beside this sheet (StatsPal if it's installed, else the game's own window). Click again to close."
				or "Opens the game's own character window on this tab. Its Character tab brings you back here.")
		elseif b.key == "bis" then
			Tip(b, "Best in slot", "Your whole best-in-slot list, in the ClassPal window.")
		end
	end
end

---------------------------------------------------------------------------
-- Opening in combat. The slots are secure buttons, so addon code can't show
-- or hide the sheet mid-fight; secure snippets can. The C key(s) are
-- override-bound to ClassPalSheetToggle, whose snippet shows or hides the
-- sheet, in or out of combat. While the sheet is open, Esc is bound (by a
-- snippet too) to the secure close button.
---------------------------------------------------------------------------

local toggle, keyOwner

BuildToggle = function(f)
	toggle = CreateFrame("Button", "ClassPalSheetToggle", UIParent, "SecureHandlerClickTemplate")
	toggle:RegisterForClicks("AnyDown", "AnyUp")
	toggle:SetFrameRef("sheet", f)
	toggle:SetAttribute("_onclick", [[
		if not down then return end
		local sheet = self:GetFrameRef("sheet")
		if sheet:IsShown() then sheet:Hide() else sheet:Show() end
	]])
	local wrapped = SecureHandlerWrapScript and pcall(function()
		SecureHandlerWrapScript(f, "OnShow", toggle, [[
			owner:SetBindingClick(true, "ESCAPE", "ClassPalSheetClose")
		]])
		SecureHandlerWrapScript(f, "OnHide", toggle, [[
			owner:ClearBinding("ESCAPE")
		]])
	end)
	-- A snippet only runs when the sheet is shown by secure code (the C key).
	-- Shown by addon code (character button, settings), set Esc from here too,
	-- on the same owner so the hide snippet clears it even in combat.
	f:HookScript("OnShow", function()
		if not InCombatLockdown() and SetOverrideBindingClick then
			pcall(SetOverrideBindingClick, toggle, true, "ESCAPE", "ClassPalSheetClose", "LeftButton")
		end
	end)
	f:HookScript("OnHide", function()
		if not InCombatLockdown() and SetOverrideBinding then
			pcall(SetOverrideBinding, toggle, true, "ESCAPE", nil)
		end
	end)
	if not wrapped and UISpecialFrames then
		table.insert(UISpecialFrames, "ClassPalSheet")
	end
	keyOwner = CreateFrame("Frame")
end

local boundKeys
-- Points the game's Character keys (C by default) at our toggle. Out of
-- combat only; asked again after combat if needed.
function M:ApplyKeys()
	if not keyOwner then return end
	if InCombatLockdown() then
		M.keysPending = true
		return
	end
	M.keysPending = false
	local keys = {}
	if DB().replace and GetBindingKey then
		keys = { GetBindingKey("TOGGLECHARACTER0") }
	end
	local sig = table.concat(keys, ",")
	if sig == boundKeys then return end -- binding changes fire UPDATE_BINDINGS again
	boundKeys = sig
	if ClearOverrideBindings then ClearOverrideBindings(keyOwner) end
	for _, key in ipairs(keys) do
		if SetOverrideBindingClick then SetOverrideBindingClick(keyOwner, false, key, "ClassPalSheetToggle", "LeftButton") end
	end
end

local function Build()
	-- the game's framed window (portrait, title bar); a plain frame if this
	-- game version has no ButtonFrameTemplate
	local ok, f = pcall(CreateFrame, "Frame", "ClassPalSheet", UIParent, "ButtonFrameTemplate")
	if not (ok and f) then
		f = CreateFrame("Frame", "ClassPalSheet", UIParent, "BackdropTemplate")
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24,
				insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		end
	end
	if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
	if type(rawget(f, "Inset")) == "table" then f.Inset:Hide() end
	-- the template's X hides through HideUIPanel (blocked in combat): ours below is secure
	local gameClose = rawget(f, "CloseButton") or rawget(_G, "ClassPalSheetCloseButton")
	if type(gameClose) == "table" and gameClose.Hide then gameClose:Hide() end
	f:SetSize(W, H)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	-- the sheet holds secure buttons: stop only a move we started, and if combat began mid-drag,
	-- finish it when combat ends (the game blocks it in combat)
	local function Finish(self)
		self.moving = nil
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		if p then DB().pos = { p, rp, x, y } end
	end
	f:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self.moving = true; self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		if not self.moving then return end
		if InCombatLockdown() then
			ns.On("PLAYER_REGEN_ENABLED", function() if self.moving then Finish(self) end end)
			return
		end
		Finish(self)
	end)
	frame = f

	-- The window's border and title bar are child frames drawn above the
	-- window itself, so the name, X and gear go on a layer above them.
	local top = CreateFrame("Frame", nil, f)
	top:SetAllPoints()
	local lvl = f:GetFrameLevel() or 1
	for _, k in ipairs({ "NineSlice", "TitleContainer", "PortraitContainer", "CloseButton", "TopTileStreaks" }) do
		local c = rawget(f, k)
		if type(c) == "table" and c.GetFrameLevel then lvl = math.max(lvl, c:GetFrameLevel() or 0) end
	end
	if type(gameClose) == "table" and gameClose.GetFrameLevel then lvl = math.max(lvl, gameClose:GetFrameLevel() or 0) end
	top:SetFrameLevel(lvl + 5)
	f.top = top

	-- name in the title bar, level/race/class under it beside the portrait
	f.title = Text(top, "GameFontNormal")
	f.title:SetPoint("TOP", 0, -5)
	f.title:SetJustifyH("CENTER")
	f.sub = Text(f, "GameFontHighlightSmall")
	f.sub:SetPoint("TOPLEFT", 66, -32)
	Kit.Paint(f.sub, "label")

	-- secure, so it also closes the sheet in combat
	local close = CreateFrame("Button", "ClassPalSheetClose", f, "SecureHandlerClickTemplate")
	close:SetFrameLevel(lvl + 6)
	close:SetSize(24, 24)
	close:SetPoint("TOPRIGHT", 2, 1)
	close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
	close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
	close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
	close:RegisterForClicks("AnyUp")
	close:SetFrameRef("sheet", f)
	close:SetAttribute("_onclick", [[ self:GetFrameRef("sheet"):Hide() ]])
	f.close = close
	local gear = CreateFrame("Button", nil, top)
	gear:SetSize(16, 16)
	gear:SetPoint("TOPRIGHT", -24, -3)
	gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	gear:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
	gear:SetScript("OnClick", function(self) if ns.Minimap then ns.Minimap.ToggleMenu(self) end end)
	Tip(gear, "Settings", "ClassPal settings, character sheet ones included.")

	-- Character tab
	f.char = CreateFrame("Frame", nil, f)
	f.char:SetAllPoints()
	for i, def in ipairs(LEFT) do BuildCell(f.char, def, "left", 12, TOP - (i - 1) * 46) end
	for i, def in ipairs(RIGHT) do BuildCell(f.char, def, "right", 398, TOP - (i - 1) * 46) end
	for i, def in ipairs(BOTTOM) do BuildCell(f.char, def, i == 3 and "right" or "left", 12 + (i - 1) * 208, TOP - 374, 200) end
	f.model = BuildModel(f.char)
	BuildStats(f.char)
	local legend = Kit.Note(f.char, "Small icon beside a slot: the best pick for it. " .. Kit.Badge("up", "N%") .. Kit.Color("grey", " = N% better, ")
		.. Kit.Badge("best") .. Kit.Color("grey", " = you wear it. Hover for where it drops, Alt+click to add it to NotePal."), 610)
	legend:SetPoint("TOPLEFT", 14, TOP - 426)
	f.legend = legend

	-- our Reputation, Skills, PvP and Currency tabs
	for _, pdef in ipairs(M.PANELS) do
		local pf = Kit.Inset(f)
		pf:SetPoint("TOPLEFT", 12, TOP + 6)
		pf:SetPoint("BOTTOMRIGHT", -12, 34)
		pf:Hide()
		pdef.frame = pf
		local ok, err = pcall(pdef.build, pf)
		if not ok then Report("Character sheet " .. pdef.label, err) end
	end

	-- footer
	f.footer = Kit.Footer(f, 16)

	BuildTabs()
	local pos = DB().pos
	if pos then f:ClearAllPoints(); f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end
	-- guarded: an error here would stop the hooks after it (Esc to close is one of them)
	f:SetScript("OnShow", function()
		f.model.dirty = true
		local t = DB().tab
		local known = t == "char"
		for _, p in ipairs(M.PANELS) do known = known or p.key == t end
		local ok, err = pcall(SelectTab, known and t or "char")
		if not ok then Report("Character sheet", err) end
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
	end)
	f:SetScript("OnHide", function()
		if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
	end)
	f:Hide()
	BuildToggle(f)
end

-- The slots are secure buttons, so the window can't be shown, hidden or
-- moved in combat: it closes as combat starts and opens again after.
local function CombatRefuse()
	if not InCombatLockdown() then return false end
	Say("in combat the character sheet opens with C only")
	return true
end

function M.Toggle()
	if not frame or CombatRefuse() then return end
	frame:SetShown(not frame:IsShown())
end

function M.Open(tab)
	if not frame or CombatRefuse() then return end
	if tab then DB().tab = tab end
	if frame:IsShown() then SelectTab(DB().tab) else frame:Show() end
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
	if passthrough or not DB().replace or InCombatLockdown() then return end
	if not (CharacterFrame and CharacterFrame:IsShown()) then return end
	if PaperDollFrame and not PaperDollFrame:IsShown() then return end
	local wasOpen = frame:IsShown()
	if HideUIPanel then pcall(HideUIPanel, CharacterFrame) else CharacterFrame:Hide() end
	frame:SetShown(not wasOpen)
end

local checking = false
local function TakeOver()
	if passthrough or checking or not DB().replace then return end
	checking = true -- both hooks fire on one open
	local function go()
		checking = false
		local ok, err = pcall(Check)
		if not ok then Report("Character sheet", err) end
	end
	if C_Timer and C_Timer.After then C_Timer.After(0, go) else go() end
end
M.TakeOver = TakeOver

-- what each worn slot could be: { [invSlot] = { pick = entry, worn = score, gain, pct, isWorn } }
-- Two rings / trinkets: a top pick you wear stays in its slot, the others fill the rest in order.
function M.SlotInfo()
	local plan = ns.Plan.Build()
	if not plan.class then return {} end
	local out = {}
	for _, row in ipairs(plan.rows) do
		if not row.covered then
			local cands = {}
			if row.pinned then cands[1] = row.pinned end
			for i = 1, math.max(1, row.n) do
				local p = row.picks[i]
				if #cands < math.max(1, row.n) and p and p.e and not (row.pinned and p.e.id == row.pinned.id) then
					cands[#cands + 1] = p.e
				end
			end
			local wornIn, free = {}, {}
			for _, slot in ipairs(row.slots) do
				local score, id = ns.Gear.Worn(slot, plan.w)
				wornIn[slot] = { score = score or 0, id = id }
			end
			local used = {}
			for _, slot in ipairs(row.slots) do
				for ci, e in ipairs(cands) do
					if not used[ci] and wornIn[slot].id == e.id then
						used[ci] = true
						out[slot] = { pick = e, worn = wornIn[slot].score, gain = 0, pct = 0, isWorn = true }
					end
				end
				if not out[slot] then free[#free + 1] = slot end
			end
			for _, slot in ipairs(free) do
				for ci, e in ipairs(cands) do
					if not used[ci] then
						used[ci] = true
						local w = wornIn[slot].score
						if row.group == "mh" and plan.twoHand then w = w + (ns.Gear.Worn(17, plan.w) or 0) end
						local gain = math.max(0, e.score - w)
						out[slot] = { pick = e, worn = w, gain = gain, pct = w > 0 and gain / w * 100 or (gain > 0 and 100 or 0), isWorn = false }
						break
					end
				end
			end
		end
	end
	return out
end

-- an item's icon, without loading the item (GetItemInfoInstant is cached)
function M.Icon(id)
	if C_Item and C_Item.GetItemIconByID then
		local ok, tex = pcall(C_Item.GetItemIconByID, id)
		if ok and tex then return tex end
	end
	if GetItemInfoInstant then
		local ok, _, _, _, _, tex = pcall(GetItemInfoInstant, id)
		if ok and tex then return tex end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- WarlockPal (Warlock extras) had this sheet first: while it still does, its sheet stands
-- down when ClassPal's is there (WarlockPal 0.29+); ClassPal's is the one source.
function M:Init()
	Build()
	if CharacterFrame and CharacterFrame.HookScript then
		CharacterFrame:HookScript("OnShow", TakeOver)
	end
	if PaperDollFrame and PaperDollFrame.HookScript then
		PaperDollFrame:HookScript("OnShow", TakeOver)
	end
	ns.OnChange(function() M:Soon() end)
	M:ApplyKeys()
	ns.On("UPDATE_BINDINGS", function() M:ApplyKeys() end)
	ns.On("PLAYER_REGEN_ENABLED", function() if M.keysPending then M:ApplyKeys() end end)
	for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "UNIT_STATS", "UNIT_AURA",
		"UNIT_RESISTANCES", "UNIT_MAXHEALTH", "UNIT_MAXPOWER", "PLAYER_LEVEL_UP", "UPDATE_INVENTORY_DURABILITY",
		"GET_ITEM_INFO_RECEIVED", "COMBAT_RATING_UPDATE", "SPELL_POWER_CHANGED", "PLAYER_REGEN_ENABLED" }) do
		ns.On(e, function(unit, ok)
			local pt = rawget(_G, "PalTip")
			if e == "GET_ITEM_INFO_RECEIVED" and type(pt) == "table" and type(pt.Failed) == "function" and pt.Failed(ok) then return end
			if e == "PLAYER_EQUIPMENT_CHANGED" and frame then frame.model.dirty = true end
			if unit and type(unit) == "string" and unit:match("^%a") and unit ~= "player"
				and e:sub(1, 5) == "UNIT_" then return end
			M:Soon()
		end)
	end
end
function M.Frame() return frame end

local pending
function M:Soon()
	if pending or not (frame and frame:IsShown()) then return end
	pending = true
	local function go() pending = false; Refresh() end
	if C_Timer and C_Timer.After then C_Timer.After(0.2, go) else go() end
end

