-- DropPal enemy window contents: with a creature targeted, what it casts, what it's immune to and what it drops.
-- Data: Enemies.lua (CMaNGOS classic-db + EG Link Forever logs, built by tools/build_enemies.py), plus spells you've
-- seen it cast yourself (learned live from UNIT_SPELLCAST_* on your target and nameplates, saved per creature in DropPalDB.seen).
-- The game gives addons no spell list or loot table for a creature, so everything here comes from that data.
local _, ns = ...
local E = {}
ns.Enemy = E

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end
local function Bit(mask, n) return math.floor((mask or 0) / 2 ^ n) % 2 == 1 end

---------------------------------------------------------------------------
-- Which creature is this unit?
---------------------------------------------------------------------------

-- "Creature-0-5250-1-37-7118-0000123456" -> 7118. Nil for players, pets, or when the game hides the GUID.
function E.NpcId(unit)
	local ok, guid = Call(UnitGUID, unit)
	if not ok or type(guid) ~= "string" or Secret(guid) then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end

local byName
local function IdFromName(name)
	if type(name) ~= "string" or Secret(name) or not ns.enemies then return nil end
	if not byName then
		byName = {}
		for id, raw in pairs(ns.enemies) do
			local n = raw:match("^([^|]*)")
			-- several creatures share a name: keep the one with the most data
			if n ~= "" and (not byName[n] or #raw > #ns.enemies[byName[n]]) then byName[n] = id end
		end
	end
	return byName[name]
end

-- id, how it was found ("guid" / "name"), or nil + reason
function E.Identify(unit)
	local id = E.NpcId(unit)
	if id then return id, "guid" end
	local name = UnitName(unit)
	if Secret(name) then return nil, "hidden" end
	id = IdFromName(name)
	if id then return id, "name" end
	return nil, "unknown"
end

---------------------------------------------------------------------------
-- Reading the data line
---------------------------------------------------------------------------

local SCHOOLS = { [0] = "Physical", "Holy", "Fire", "Nature", "Frost", "Shadow", "Arcane" }
-- bit n-1 of the mechanic mask = mechanic n; only the ones a player can act on
local MECHANICS = { [1] = "Charm", [2] = "Disorient", [3] = "Disarm", [5] = "Fear", [7] = "Root", [9] = "Silence",
	[10] = "Sleep", [11] = "Snare", [12] = "Stun", [13] = "Freeze", [14] = "Incapacitate", [15] = "Bleed",
	[17] = "Polymorph", [18] = "Banish", [23] = "Horror", [25] = "Interrupt", [26] = "Daze", [29] = "Sap" }
local RESISTS = { "Fire", "Nature", "Frost", "Shadow", "Arcane", "Holy" }

local cache = {}
function E.Get(id)
	if cache[id] ~= nil then return cache[id] or nil end
	local raw = ns.enemies and ns.enemies[id]
	if not raw then cache[id] = false; return nil end
	local name, sp, dr, w, school, mech, res, coin = raw:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|?([^|]*)$")
	local d = { id = id, name = name, spells = {}, drops = {}, world = w == "w", coin = tonumber(coin) or 0 }
	for s in (sp or ""):gmatch("[^,]+") do
		local sid, f = s:match("^(%d+)(f?)$")
		if sid then d.spells[#d.spells + 1] = { id = tonumber(sid), forever = f == "f" } end
	end
	for s in (dr or ""):gmatch("[^,]+") do
		local it, pct, rest = s:match("^(%d+):([%d%.e%-]+)(.*)$")
		if it then
			d.drops[#d.drops + 1] = { id = tonumber(it), pct = tonumber(pct), quest = rest:find(":q", 1, true) ~= nil,
				kills = tonumber(rest:match(":n(%d+)")), count = tonumber(rest:match(":x([%d%.]+)")) or 1 }
		end
	end
	local immune = {}
	school = tonumber(school)
	if school then for b = 0, 6 do if Bit(school, b) then immune[#immune + 1] = SCHOOLS[b] end end end
	mech = tonumber(mech)
	if mech then for m = 1, 29 do if MECHANICS[m] and Bit(mech, m - 1) then immune[#immune + 1] = MECHANICS[m] end end end
	d.immune = immune
	d.resists = {}
	local i = 0
	for v in (res or ""):gmatch("[^,]+") do
		i = i + 1
		local n = tonumber(v)
		if n and n > 0 and RESISTS[i] then d.resists[#d.resists + 1] = RESISTS[i] .. " " .. n end
	end
	cache[id] = d
	return d
end

---------------------------------------------------------------------------
-- Learning what creatures cast (your target and nameplates)
---------------------------------------------------------------------------

local function Learn(unit, spellID)
	if type(unit) ~= "string" or not (unit == "target" or unit == "focus" or unit:find("^nameplate")) then return end
	if spellID == nil or Secret(spellID) or type(spellID) ~= "number" then return end
	local okP, isPlayer = Call(UnitPlayerControlled, unit)
	if not okP or Secret(isPlayer) or isPlayer then return end
	local id = E.NpcId(unit)
	if not id or not ns.db then return end
	ns.db.seen = ns.db.seen or {}
	local t = ns.db.seen[id] or {}
	ns.db.seen[id] = t
	if not t[spellID] then
		local n = 0
		for _ in pairs(t) do n = n + 1 end
		if n >= 24 then return end
		t[spellID] = true
		if E.onLearn then E.onLearn(id) end
	end
end

local learner = CreateFrame("Frame")
for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START" }) do
	pcall(learner.RegisterEvent, learner, ev)
end
learner:SetScript("OnEvent", function(_, _, unit, _, spellID)
	local ok, err = pcall(Learn, unit, spellID)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end)

-- the data's spells, then ones you saw that the data doesn't have
function E.Spells(d, id)
	local list, have = {}, {}
	for _, s in ipairs(d and d.spells or {}) do list[#list + 1] = s; have[s.id] = true end
	local seen = ns.db and ns.db.seen and ns.db.seen[id]
	if seen then
		local extra = {}
		for sid in pairs(seen) do
			if have[sid] then
				for _, s in ipairs(list) do if s.id == sid then s.you = true end end
			else
				extra[#extra + 1] = { id = sid, you = true }
			end
		end
		table.sort(extra, function(a, b) return a.id < b.id end)
		for _, s in ipairs(extra) do list[#list + 1] = s end
	end
	return list
end

---------------------------------------------------------------------------
-- Game lookups
---------------------------------------------------------------------------

local function SpellInfo(id)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, id)
		if ok and type(info) == "table" then return info.name, info.iconID end
	end
	if GetSpellInfo then
		local ok, name, _, icon = pcall(GetSpellInfo, id)
		if ok then return name, icon end
	end
end

local function ItemInfo(id)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name, link, quality, _, _, _, _, _, _, icon = Call(fn, id)
	if not ok or not name then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		local okI, ic = Call((C_Item and C_Item.GetItemIconByID) or GetItemIcon, id)
		return nil, nil, nil, okI and ic or 134400
	end
	return name, link, quality, icon
end

local function QualityHex(q)
	local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
	if c and c.hex then return c.hex end
	return "|cffffffff"
end

function E.Pct(p)
	if p >= 99.95 then return "100%" end
	if p >= 10 then return ("%d%%"):format(math.floor(p + 0.5)) end
	if p >= 1 then return ("%.1f%%"):format(p) end
	return ("%.2f%%"):format(p)
end

---------------------------------------------------------------------------
-- Gold per kill and per hour
---------------------------------------------------------------------------

local AH_CUT = 0.95   -- the auction house keeps 5% of a sale

-- what one of an item is worth to you, and where that number comes from
function E.ItemValue(id)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name, _, _, _, _, _, _, _, _, _, sell, _, _, bind = Call(fn, id)
	if not ok or not name then return nil end
	sell = (type(sell) == "number" and sell > 0) and sell or 0
	local ah
	if bind ~= 1 and CashPalAPI and CashPalAPI.AuctionPrice then
		local okA, v = pcall(CashPalAPI.AuctionPrice, id)
		if okA and type(v) == "number" and v > 0 then ah = math.floor(v * AH_CUT) end
	end
	if ah and ah > sell then return ah, "auction" end
	return sell, sell > 0 and "vendor" or "none"
end

-- expected copper per kill: coin + every listed drop's chance x average stack x value.
-- Quest items and random world drops aren't counted. Returns total, coin, { {id, value} ... }, items still loading
function E.Value(d)
	if not d then return 0, 0, {}, 0 end
	local parts, loading, total = {}, 0, d.coin or 0
	for _, it in ipairs(d.drops) do
		if not it.quest then
			local v = E.ItemValue(it.id)
			if v == nil then
				loading = loading + 1
			elseif v > 0 then
				local ev = it.pct / 100 * (it.count or 1) * v
				total = total + ev
				parts[#parts + 1] = { id = it.id, value = ev }
			end
		end
	end
	table.sort(parts, function(a, b) return a.value > b.value end)
	return total, d.coin or 0, parts, loading
end

-- your kill pace, from the corpses you loot (the game's combat log is closed to addons on Forever)
local kills = {}   -- times of looted kills, last 30 minutes
local counted = {} -- corpse GUIDs already counted
local WINDOW = 30 * 60

local function Looted()
	local now = GetTime()
	local n, guids = 0, {}
	local slots = (GetNumLootItems and GetNumLootItems()) or 0
	for slot = 1, slots do
		local info = { pcall(GetLootSourceInfo, slot) }
		for i = 2, #info, 2 do
			local g = info[i]
			if type(g) == "string" and not Secret(g) and (g:find("^Creature") or g:find("^Vehicle")) and not counted[g] then
				counted[g] = true; guids[#guids + 1] = g
			end
		end
	end
	n = #guids
	if slots > 0 and n == 0 then
		-- the game hid who the loot came from: count the window unless it's a chest, node or fish
		local okS, src = pcall(GetLootSourceInfo, 1)
		if not okS or src == nil or Secret(src) then n = 1 end
	end
	for _ = 1, n do kills[#kills + 1] = now end
	while kills[1] and now - kills[1] > WINDOW do table.remove(kills, 1) end
	if n > 0 and E.onKill then E.onKill() end
end

local looter = CreateFrame("Frame")
pcall(looter.RegisterEvent, looter, "LOOT_OPENED")
looter:SetScript("OnEvent", function()
	local ok, err = pcall(Looted)
	if not ok and geterrorhandler then geterrorhandler()(err) end
end)

-- kills per hour and how many kills that's from; nil until there are 3 in the last 30 minutes
function E.Pace()
	local now = GetTime()
	while kills[1] and now - kills[1] > WINDOW do table.remove(kills, 1) end
	if #kills < 3 then return nil, #kills end
	local span = math.max(now - kills[1], 60)
	return #kills * 3600 / span, #kills, span
end

local function Money(c)
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(c or 0, true) end
	c = math.floor((c or 0) + 0.5)
	local g, s, cc = math.floor(c / 10000), math.floor((c % 10000) / 100), c % 100
	local out = {}
	if g > 0 then out[#out + 1] = ("|cffffd100%dg|r"):format(g) end
	if s > 0 then out[#out + 1] = ("|cffc7c7cf%ds|r"):format(s) end
	if (cc > 0 and g == 0) or #out == 0 then out[#out + 1] = ("|cffeda55f%dc|r"):format(cc) end
	return table.concat(out, " ")
end
E.Money = Money

---------------------------------------------------------------------------
-- The view (lives inside DropPal's enemy window, Window.lua)
---------------------------------------------------------------------------

local ROW = 18
local SPELL_ROWS, DROP_ROWS = 12, 16

local function Section(parent, x, y, w, icon, title)
	local ic = parent:CreateTexture(nil, "ARTWORK")
	ic:SetSize(18, 18)
	ic:SetPoint("TOPLEFT", x, y)
	ic:SetTexture("Interface\\Icons\\" .. icon)
	ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local t = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	t:SetPoint("LEFT", ic, "RIGHT", 6, 0)
	t:SetText(title)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.35)
	line:SetPoint("TOPLEFT", x, y - 21)
	line:SetSize(w, 1)
	return t
end

local function Rows(parent, x, y, w, n, kind)
	local rows = {}
	for r = 1, n do
		local row = CreateFrame("Button", nil, parent)
		row:SetSize(w, ROW)
		row:SetPoint("TOPLEFT", x, y - (r - 1) * ROW)
		local bg = row:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(1, 1, 1, (r % 2 == 0) and 0.03 or 0)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(16, 16)
		row.icon:SetPoint("LEFT", 2, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		row.name:SetWidth(w - 110)
		row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.right:SetPoint("RIGHT", -4, 0)
		row.right:SetJustifyH("RIGHT")
		row:SetScript("OnEnter", function(self)
			if not self.id then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if kind == "spell" then
				if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.id) then GameTooltip:SetText("Spell " .. self.id) end
				if self.note then GameTooltip:AddLine(self.note, 0.6, 0.6, 0.6, true) end
			else
				if not pcall(GameTooltip.SetItemByID, GameTooltip, self.id) then GameTooltip:SetText("Item " .. self.id) end
				if self.note then GameTooltip:AddLine(self.note, 0.6, 0.6, 0.6, true) end
				GameTooltip:AddLine("Shift-click to link it in chat.", 0.5, 0.5, 0.5)
			end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row:SetScript("OnClick", function(self)
			if not (self.link and IsModifiedClick and IsModifiedClick("CHATLINK")) then return end
			if ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
		end)
		rows[r] = row
	end
	return rows
end

function E.Build(p, top)
	local f = CreateFrame("Frame", nil, p)
	f:SetPoint("TOPLEFT", 20, top or -94)
	f:SetPoint("BOTTOMRIGHT", -20, 16)
	local lw, rw, gap = 300, 340, 20
	Section(f, 0, 0, lw, "Spell_Shadow_ShadowBolt", "Abilities")
	f.spells = Rows(f, 0, -26, lw, SPELL_ROWS, "spell")
	f.spellMore = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.spellMore:SetPoint("TOPLEFT", 4, -30 - SPELL_ROWS * ROW)
	f.spellMore:SetWidth(lw - 8)
	f.spellMore:SetJustifyH("LEFT")

	local iy = -48 - SPELL_ROWS * ROW
	Section(f, 0, iy, lw, "Spell_Holy_SealOfProtection", "Immune & resists")
	f.immune = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.immune:SetPoint("TOPLEFT", 4, iy - 28)
	f.immune:SetWidth(lw - 8)
	f.immune:SetJustifyH("LEFT")
	f.immune:SetSpacing(3)

	Section(f, lw + gap, 0, rw, "INV_Misc_Bag_10", "Drops")
	f.drops = Rows(f, lw + gap, -26, rw, DROP_ROWS, "item")
	f.dropMore = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.dropMore:SetPoint("TOPLEFT", lw + gap + 4, -30 - DROP_ROWS * ROW)
	f.dropMore:SetWidth(rw - 8)
	f.dropMore:SetJustifyH("LEFT")
	f.dropMore:SetSpacing(3)

	-- gold per kill, right of the Drops title; hover for the breakdown
	f.valueBtn = CreateFrame("Button", nil, f)
	f.valueBtn:SetSize(220, 20)
	f.valueBtn:SetPoint("TOPRIGHT", 0, 0)
	f.value = f.valueBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.value:SetPoint("RIGHT", -2, 0)
	f.value:SetJustifyH("RIGHT")
	f.valueBtn:SetScript("OnEnter", function(self) if E.ValueTip then E.ValueTip(self) end end)
	f.valueBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.gph = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.gph:SetPoint("TOPLEFT", f.dropMore, "BOTTOMLEFT", 0, -8)
	f.gph:SetWidth(rw - 8)
	f.gph:SetJustifyH("LEFT")

	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.empty:SetPoint("CENTER", 0, 20)
	f.empty:SetWidth(520)
	f.empty:SetTextColor(0.8, 0.8, 0.8)

	f.source = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.source:SetPoint("BOTTOMLEFT", 0, 0)
	f.source:SetWidth(660)
	f.source:SetJustifyH("LEFT")
	f:Hide()
	p.enemy = f
	return f
end

local GREY = "|cff8c8c8c"
local GREEN = "|cff66dd66"

-- target = { id = npcId or nil, why = "hidden"/"unknown" }
function E.ValueTip(owner)
	local t = E.tipData
	if not t then return end
	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
	GameTooltip:SetText("Gold per kill (estimate)", 1, 1, 1)
	GameTooltip:AddDoubleLine("Coin", Money(t.coin), 0.8, 0.8, 0.8, 1, 1, 1)
	for i, part in ipairs(t.parts) do
		if i > 6 then break end
		local name = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(part.id) or ("item " .. part.id)
		GameTooltip:AddDoubleLine(name, Money(part.value), 0.8, 0.8, 0.8, 1, 1, 1)
	end
	if #t.parts > 6 then GameTooltip:AddLine(("+ %d smaller drops"):format(#t.parts - 6), 0.6, 0.6, 0.6) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Each drop's chance x how many drop x its price: the auction price CashPal last saw (less the 5% cut) or the vendor price, whichever is higher. Soulbound items count at vendor price.", 0.6, 0.6, 0.6, true)
	if not (CashPalAPI and CashPalAPI.AuctionPrice) then GameTooltip:AddLine("CashPal isn't loaded, so only vendor prices count.", 1, 0.5, 0.3, true) end
	GameTooltip:AddLine("Not counted: quest items" .. (t.world and ", random world drops" or "") .. ", skinning.", 0.6, 0.6, 0.6, true)
	if t.loading > 0 then GameTooltip:AddLine(t.loading .. " items still loading.", 1, 0.5, 0.3) end
	GameTooltip:Show()
end

function E.Paint(p, target)
	local f = p.enemy
	local d = target.id and E.Get(target.id)
	local spells = target.id and E.Spells(d, target.id) or {}
	local hasAny = d or #spells > 0
	for _, r in ipairs(f.spells) do r:Hide() end
	for _, r in ipairs(f.drops) do r:Hide() end
	f.spellMore:SetText(""); f.dropMore:SetText(""); f.immune:SetText(""); f.empty:SetText(""); f.source:SetText("")
	f.value:SetText(""); f.gph:SetText(""); E.tipData = nil
	if not hasAny then
		if target.why == "hidden" then
			f.empty:SetText("The game hides this creature's name and ID here (dungeons and raids), so DropPal can't look it up. Target it outside, or before the pull.")
		else
			f.empty:SetText("DropPal has no abilities or drops for this creature yet. Abilities it casts while you fight it are learned and show here next time.")
		end
		return
	end

	-- abilities
	local shown, names, extra = 0, {}, 0
	for _, s in ipairs(spells) do
		local name, icon = SpellInfo(s.id)
		if name and not Secret(name) and names[name] then
			-- another rank of one already listed (two Fireballs): show it once
		elseif name and not Secret(name) and shown >= SPELL_ROWS then
			names[name] = true; extra = extra + 1
		elseif name and not Secret(name) then
			names[name] = true
			shown = shown + 1
			local row = f.spells[shown]
			row.id, row.link = s.id, nil
			row.icon:SetTexture(icon or 134400)
			row.name:SetText(name)
			if s.you then
				row.right:SetText(GREEN .. "you saw it|r"); row.note = "You saw this creature cast it."
			elseif s.forever then
				row.right:SetText(GREEN .. "seen on Forever|r"); row.note = "Players saw this creature cast it on Forever (EG Link logs)."
			else
				row.right:SetText(""); row.note = "From the classic creature database; Forever may differ."
			end
			row:Show()
		end
	end
	if shown == 0 then
		f.spellMore:SetText("No known abilities: it just hits you.")
	elseif extra > 0 then
		f.spellMore:SetText(("+%d more"):format(extra))
	end

	-- immunities
	local lines = {}
	if d and #d.immune > 0 then lines[#lines + 1] = "|cffff7373Immune:|r " .. table.concat(d.immune, ", ") end
	if d and #d.resists > 0 then lines[#lines + 1] = "|cffffd100Resists:|r " .. table.concat(d.resists, ", ") end
	f.immune:SetText(#lines > 0 and table.concat(lines, "\n") or (GREY .. "No immunities or resistances on record.|r"))

	-- drops
	local drops = d and d.drops or {}
	local forever = 0
	for i, it in ipairs(drops) do
		local row = f.drops[i]
		if not row then break end
		local name, link, quality, icon = ItemInfo(it.id)
		row.id, row.link = it.id, link
		row.icon:SetTexture(icon or 134400)
		row.name:SetText(name and (QualityHex(quality) .. name .. "|r") or (GREY .. "Item " .. it.id .. " (loading)|r"))
		row.right:SetText((it.quest and (GREY .. "quest  |r") or "") .. E.Pct(it.pct))
		if it.kills then
			forever = forever + 1
			row.note = ("Chance from %d kills on Forever (EG Link logs)."):format(it.kills)
		else
			row.note = it.quest and "Only drops while you're on the quest that needs it." or "Chance from the classic loot tables."
		end
		row:Show()
	end
	local more = {}
	if #drops == 0 then more[#more + 1] = "No drops on record." end
	if d and d.world then more[#more + 1] = "Plus random world drops (greens, blues, recipes) for its level." end
	f.dropMore:SetText(table.concat(more, "\n"))

	-- gold per kill and per hour
	local total, coin, parts, loading = E.Value(d)
	if total > 0 then
		f.value:SetText("~" .. Money(total) .. " per kill")
		local pace, n = E.Pace()
		if pace then
			f.gph:SetText(("~%s per hour at your pace|n%s(%d kills looted in the last %d min)|r"):format(Money(total * pace), GREY, n,
				math.floor((select(3, E.Pace()) or 60) / 60 + 0.5)))
		else
			f.gph:SetText(("~%s per hour at a kill a minute|n%s(loot 3 kills and it uses your own pace)|r"):format(Money(total * 60), GREY))
		end
	end
	E.tipData = { total = total, coin = coin, parts = parts, loading = loading, world = d and d.world }

	f.source:SetText(("Chances are per kill. Sources: classic creature database%s; Efficient Games (efficient.games), CC BY 4.0. Built %s.")
		:format(forever > 0 and ", Forever kills where marked" or "", ns.ENEMIES_BUILT or "?"))
end
