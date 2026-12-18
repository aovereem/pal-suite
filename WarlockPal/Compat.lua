-- API shims. The beta client may expose either the classic globals or the
-- newer C_* namespaces, so every lookup tries both.
local _, ns = ...
local C = {}
ns.C = C

local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0
C.MANA = MANA

-- In combat the game hands addons "secret" values: they can be shown on
-- widgets (StatusBar:SetValue, SetText) but not compared or used in math.
function C.IsSecret(...)
	local issecretvalue = _G.issecretvalue
	if not issecretvalue then return false end
	for i = 1, select("#", ...) do
		if issecretvalue((select(i, ...))) then return true end
	end
	return false
end

-- Some tables the game hands back can't be read by addon code at all
-- (nameplates in battlegrounds and raids, item stats or spell costs in
-- combat). Even looping over one throws "attempted to iterate a table that
-- cannot be accessed while tainted", hundreds of times a minute in a busy
-- battleground. C.Copy returns a plain copy that is safe to loop over, or nil
-- when the table is off limits. all = copy every key (pairs), else 1..n.
local function CopyInto(t, out, all)
	if all then
		for k, v in pairs(t) do out[k] = v end
	else
		for i, v in ipairs(t) do out[i] = v end
	end
end

function C.Copy(t, all)
	if type(t) ~= "table" or C.IsSecret(t) then return nil end
	local can = _G.canaccesstable
	if can then
		local ok, yes = pcall(can, t)
		if ok and yes == false then return nil end
	end
	local out = {}
	if not pcall(CopyInto, t, out, all) then return nil end
	return out
end

-- A field of a game table, or nil when it can't be read.
local function Index(t, k) return t[k] end
function C.Field(t, k)
	if type(t) ~= "table" then return nil end
	local ok, v = pcall(Index, t, k)
	if ok and not C.IsSecret(v) then return v end
end

function C.SpellName(spell)
	if C_Spell and C_Spell.GetSpellName then
		local name = C_Spell.GetSpellName(spell)
		if name then return name end
	end
	if GetSpellInfo then return (GetSpellInfo(spell)) end
end

function C.SpellIcon(spell)
	if C_Spell and C_Spell.GetSpellTexture then
		local tex = C_Spell.GetSpellTexture(spell)
		if tex then return tex end
	end
	if GetSpellTexture then
		local tex = GetSpellTexture(spell)
		if tex then return tex end
	end
	if GetSpellInfo then return (select(3, GetSpellInfo(spell))) end
end

-- True if the player has this spell. Looking a spell up by name only
-- succeeds for spells in the player's spellbook.
function C.KnownByName(name)
	if not name then return false end
	if C_Spell and C_Spell.GetSpellInfo then
		return C_Spell.GetSpellInfo(name) ~= nil
	end
	if GetSpellInfo then return GetSpellInfo(name) ~= nil end
	return false
end

function C.KnownByID(id)
	if IsPlayerSpell and IsPlayerSpell(id) then return true end
	if IsSpellKnown and IsSpellKnown(id) then return true end
	if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(id) then return true end
	return false
end

local scanTip
-- Tooltip/description text of a spell, used to read heal amounts.
function C.SpellText(id)
	local desc
	if C_Spell and C_Spell.GetSpellDescription then
		desc = C_Spell.GetSpellDescription(id)
	elseif GetSpellDescription then
		desc = GetSpellDescription(id)
	end
	if desc and desc ~= "" then return desc end

	if C_TooltipInfo and C_TooltipInfo.GetSpellByID then
		local data = C_TooltipInfo.GetSpellByID(id)
		local lines = C.Copy(C.Field(data, "lines"))
		if lines then
			local out = {}
			for _, line in ipairs(lines) do
				local text = C.Field(line, "leftText")
				if type(text) == "string" then out[#out + 1] = text end
			end
			return table.concat(out, "\n")
		end
	end

	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "WarlockPalScanTip", nil, "GameTooltipTemplate")
	end
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	scanTip:SetSpellByID(id)
	local out = {}
	for i = 1, scanTip:NumLines() do
		local fs = _G["WarlockPalScanTipTextLeft" .. i]
		local text = fs and fs:GetText()
		if text then out[#out + 1] = text end
	end
	scanTip:Hide()
	return table.concat(out, "\n")
end

-- Text lines of an equipped item's tooltip (e.g. slot 16 = main hand),
-- or nil if the game won't say.
function C.InventoryLines(slot)
	if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
		local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
		local lines = ok and C.Copy(C.Field(data, "lines"))
		if lines then
			local out = {}
			for _, line in ipairs(lines) do
				local text = C.Field(line, "leftText")
				if type(text) == "string" and not C.IsSecret(text) then out[#out + 1] = text end
			end
			if #out > 0 then return out end
		end
	end
	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "WarlockPalScanTip", nil, "GameTooltipTemplate")
	end
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	local ok = pcall(scanTip.SetInventoryItem, scanTip, "player", slot)
	local out = {}
	if ok then
		for i = 1, scanTip:NumLines() do
			local fs = _G["WarlockPalScanTipTextLeft" .. i]
			local text = fs and fs:GetText()
			if type(text) == "string" and not C.IsSecret(text) then out[#out + 1] = text end
		end
	end
	scanTip:Hide()
	return #out > 0 and out or nil
end

local HIDDEN = { hidden = true }

local function Record(name, icon, duration, expires, spellId)
	if C.IsSecret(name, expires) then return HIDDEN end
	return { name = name, icon = icon, duration = duration, expires = expires, spellId = spellId }
end

local function ReadAuraData(a)
	return Record(a.name, a.icon, a.duration, a.expirationTime, a.spellId)
end

local function ReadUnitAura(unit, i, filter)
	local name, icon, _, _, duration, expires, _, _, _, spellId = UnitAura(unit, i, filter)
	if name == nil then return nil end
	return Record(name, icon, duration, expires, spellId)
end

-- True if reading this aura would give secret values. In combat the game
-- doesn't just hide those: GetAuraDataByIndex throws for addon code, so ask
-- first (C_Secrets, per this client's API docs).
local function AuraIsSecret(unit, i, filter)
	if not (C_Secrets and C_Secrets.ShouldUnitAuraIndexBeSecret) then return false end
	local ok, secret = pcall(C_Secrets.ShouldUnitAuraIndexBeSecret, unit, i, filter)
	if not ok or C.IsSecret(secret) then return true end
	return secret == true
end

local function AurasMayBeSecret()
	if not (C_Secrets and C_Secrets.ShouldAurasBeSecret) then return true end
	local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
	return not ok or C.IsSecret(secret) or secret == true
end

-- Calls fn(aura) for each aura until fn returns true. aura has name, icon,
-- duration, expires, spellId -- or just hidden = true when the game hides
-- that aura's details from addons (combat).
function C.ForEachAura(unit, filter, fn)
	if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
		local careful = AurasMayBeSecret()
		for i = 1, 40 do
			if careful and AuraIsSecret(unit, i, filter) then
				if fn(HIDDEN) then return end
			else
				local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
				if not ok then
					-- Refused anyway: treat the rest as hidden.
					fn(HIDDEN)
					return
				end
				if not a then return end
				local ok2, rec = pcall(ReadAuraData, a)
				if fn(ok2 and rec or HIDDEN) then return end
			end
		end
	elseif UnitAura then
		for i = 1, 40 do
			local ok, rec = pcall(ReadUnitAura, unit, i, filter)
			if ok and rec == nil then return end
			if fn(ok and rec or HIDDEN) then return end
		end
	end
end

-- Calls fn(name, subName, spellID) for every spell in the player's spellbook.
function C.ForEachBookSpell(fn)
	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
		for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
			local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
			if info then
				for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
					local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
					if item and item.spellID then fn(item.name, item.subName, item.spellID) end
				end
			end
		end
	elseif GetNumSpellTabs then
		local book = BOOKTYPE_SPELL or "spell"
		for tab = 1, GetNumSpellTabs() do
			local _, _, offset, count = GetSpellTabInfo(tab)
			for i = offset + 1, offset + count do
				local name, sub, id = GetSpellBookItemName(i, book)
				if not id and GetSpellBookItemInfo then
					id = select(2, GetSpellBookItemInfo(i, book))
				end
				if name and id then fn(name, sub, id) end
			end
		end
	end
end

-- Calls a yes/no unit function safely: false if it errors or the answer is
-- secret (some, like UnitInRaid or UnitIsUnit, are for some units in combat).
function C.Test(fn, ...)
	if not fn then return false end
	local ok, answer = pcall(fn, ...)
	if not ok or C.IsSecret(answer) then return false end
	return answer and true or false
end

-- Colours a texture lighter at the top and darker at the bottom (flat:
-- just the colour).
function C.Shade(tex, r, g, b, a, flat)
	if not tex then return end
	tex:SetVertexColor(r, g, b, a)
	if flat then return end
	local tr, tg, tb = math.min(1, r * 1.15 + 0.12), math.min(1, g * 1.15 + 0.12), math.min(1, b * 1.15 + 0.12)
	local br, bg, bb = r * 0.55, g * 0.55, b * 0.55
	if CreateColor and tex.SetGradient then
		pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(br, bg, bb, a), CreateColor(tr, tg, tb, a))
	elseif tex.SetGradientAlpha then
		pcall(tex.SetGradientAlpha, tex, "VERTICAL", br, bg, bb, a, tr, tg, tb, a)
	end
end

-- A unit's GUID, or nil if there's no such unit or the game hides it.
function C.GUID(unit)
	if not UnitGUID then return nil end
	local ok, guid = pcall(UnitGUID, unit)
	if not ok or C.IsSecret(guid) or type(guid) ~= "string" then return nil end
	return guid
end

-- A unit's name, or nil if hidden.
function C.Name(unit)
	local ok, name = pcall(UnitName, unit)
	if not ok or C.IsSecret(name) or type(name) ~= "string" then return nil end
	return name
end

-- A number from a game call, or nil if it errors or is secret.
function C.Number(fn, ...)
	if not fn then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or C.IsSecret(v) or type(v) ~= "number" then return nil end
	return v
end

-- The raid icon index on a unit (1-8), or nil.
function C.RaidIcon(unit)
	return C.Number(GetRaidTargetIndex, unit)
end

-- Bags (0 = backpack, 1-4 = bags).
function C.BagSlots(bag)
	local fn = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	return (fn and C.Number(fn, bag)) or 0
end

-- itemID, link of what's in a slot, or nil.
function C.BagItem(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
		if ok and type(info) == "table" then return info.itemID, info.hyperlink, info.isLocked end
		return nil
	end
	if GetContainerItemInfo then
		local ok, _, _, locked, _, _, _, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
		if ok and link then return id, link, locked end
	end
end

-- The bag's family bits (4 = soul bag), 0 for a normal bag.
function C.BagFamily(bag)
	if bag == 0 then return 0 end
	local fn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	if not fn then return 0 end
	local ok, _, family = pcall(fn, bag)
	if not ok or type(family) ~= "number" then return 0 end
	return family
end

function C.Pickup(bag, slot)
	local fn = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
	if fn then fn(bag, slot) end
end

-- Name of an item from its link ("[Major Healthstone]" -> "Major Healthstone").
function C.LinkName(link)
	return type(link) == "string" and link:match("%[(.-)%]") or nil
end

-- Percent (0-100) of a unit's health or mana, or nil if hidden.
function C.Pct(fn, maxFn, unit, ...)
	local v, m = C.Number(fn, unit, ...), C.Number(maxFn, unit, ...)
	if not v or not m or m <= 0 then return nil end
	return v / m * 100
end
