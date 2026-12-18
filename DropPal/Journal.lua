-- The DropPal journal: search creatures and items on the left, read a page on the right.
--   Creature page: level, type, where, health, armor, hit, gold per kill and per hour, a 3D model, drops (your
--   own loot counts next to the chances), abilities, immunities.
--   Item page: what it's worth and every creature that drops it.
-- Left-click the minimap button opens it on your target creature; it follows your target while open.
-- Other Pals: DropPalAPI.ShowEnemy(npcId or name), DropPalAPI.ShowItem(itemID).
local _, ns = ...
local W = {}
ns.Window = W

local Kit = ns.Kit
local wipe = wipe or function(t) for k in pairs(t) do t[k] = nil end return t end
local function E() return ns.Enemy end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local GREY, GREEN, WHITE = "|cff9d9d9d", "|cff1eff00", "|cffffffff"

local WIN_W, WIN_H = 880, 580
local LEFT_W = 250
local ROW = 18
local LIST_ROWS = 26
local PAGE_W = WIN_W - LEFT_W - 34

local win
local page = {}       -- what's shown: { kind = "npc"/"item", id, why, unit, info }
local back, fwd = {}, {}
local listOffset = 0
local listItems = {}

local function Icon(name) return "Interface\\Icons\\" .. name end
local function Money(c) return E().Money(c) end

---------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------

local npcNames, itemNames   -- { { id, name, lower }, ... }
local function Index()
	if npcNames then return end
	npcNames, itemNames = {}, {}
	for id, raw in pairs(ns.enemies or {}) do
		local n = raw:match("^([^|]*)")
		if n and n ~= "" then npcNames[#npcNames + 1] = { id = id, name = n, lower = n:lower() } end
	end
	for id, n in pairs(ns.itemNames or {}) do itemNames[#itemNames + 1] = { id = id, name = n, lower = n:lower() } end
	local function byName(a, b) if a.name ~= b.name then return a.name < b.name end return a.id < b.id end
	table.sort(npcNames, byName)
	table.sort(itemNames, byName)
end

-- names starting with the text first, then names containing it; at most `max`
local function Find(list, q, max)
	local starts, contains = {}, {}
	for _, e in ipairs(list) do
		local at = e.lower:find(q, 1, true)
		if at == 1 then starts[#starts + 1] = e elseif at then contains[#contains + 1] = e end
	end
	local out = {}
	for _, t in ipairs({ starts, contains }) do
		for _, e in ipairs(t) do
			if #out >= max then return out, #starts + #contains end
			out[#out + 1] = e
		end
	end
	return out, #starts + #contains
end

local function LevelText(d)
	if not d or not d.level then return "" end
	return "level " .. d.level
end

---------------------------------------------------------------------------
-- Dungeons hide who your target is (name and ID are secret there). We still know which dungeon you're in,
-- and the game still shares some of the target's details, so offer that dungeon's creatures that fit.
---------------------------------------------------------------------------

local RANKS_FOR = { normal = { [0] = true }, minus = { [0] = true }, trivial = { [0] = true },
	elite = { [1] = true, [3] = true }, worldboss = { [1] = true, [3] = true },
	rare = { [2] = true, [4] = true }, rareelite = { [2] = true, [4] = true } }
local encounter       -- the boss fight going on, when the game shares its name
local byZone          -- zone field -> { npc ids }

local function Readable(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok and v ~= nil and not Secret(v) then return v end
end

-- the dungeon you're in, as a zone field of Enemies.lua ("59"), plus its name
local function DungeonZone()
	local okI, name, itype, _, _, _, _, _, mapID = pcall(GetInstanceInfo)
	if not okI or not (itype == "party" or itype == "raid") then return nil end
	-- Forever's own dungeons: by the game's map id, which doesn't depend on how the name is written
	local fz = ns.foreverZones and type(mapID) == "number" and not Secret(mapID) and ns.foreverZones[mapID]
	if fz then return tostring(fz), ns.enemyZones[fz] end
	if not name or Secret(name) then return nil end
	local names = { name, Readable(GetRealZoneText) }
	for _, want in ipairs(names) do
		for i, z in ipairs(ns.enemyZones or {}) do if z == want then return tostring(i), z end end
		local a = ns.enemyZoneAlias and ns.enemyZoneAlias[want]
		if a then return tostring(a), ns.enemyZones[a] end
	end
	return nil, name
end

local function ZoneList(zone)
	if not byZone then
		byZone = {}
		local pat = "^" .. ("[^|]*|"):rep(11) .. "([^|]*)"
		for id, raw in pairs(ns.enemies or {}) do
			local z = raw:match(pat)
			if z and z ~= "" then
				byZone[z] = byZone[z] or {}
				table.insert(byZone[z], id)
			end
		end
	end
	return byZone[zone] or {}
end

local function Levels(d)
	local lo, hi = (d.level or ""):match("^(%d+)%-(%d+)$")
	lo = tonumber(lo or d.level); hi = tonumber(hi or d.level) or lo
	return lo, hi
end

-- the creature of your dungeon with this name (a boss fight's name), or nil
function W.FindBoss(name)
	if type(name) ~= "string" or Secret(name) or name == "" then return nil end
	local zone = DungeonZone()
	if not zone then return nil end
	local best
	for _, id in ipairs(ZoneList(zone)) do
		local d = E().Get(id)
		if d and d.name == name and (not best or (d.rank or 0) > (E().Get(best).rank or 0)) then best = id end
	end
	return best
end

-- creatures of your dungeon that fit what the game still says about `unit`; nil when you're not in a known dungeon
function W.Candidates(unit)
	local zone, zname = DungeonZone()
	if not zone then return nil, zname end
	local class = Readable(UnitClassification, unit)
	local lv = Readable(UnitLevel, unit)
	local ctype = Readable(UnitCreatureType, unit)
	local ranks = class and RANKS_FOR[class]
	local out = {}
	for _, id in ipairs(ZoneList(zone)) do
		local d = E().Get(id)
		local fits = d ~= nil
		if fits and ranks and not ranks[d.rank or 0] then fits = false end
		if fits and type(lv) == "number" and lv > 0 then
			local lo, hi = Levels(d)
			if lo and (lv < lo - 1 or lv > hi + 1) then fits = false end -- Forever may shift a level
		end
		if fits and type(ctype) == "string" and d.ctype and E().TYPES[d.ctype] and E().TYPES[d.ctype] ~= ctype then fits = false end
		if fits then out[#out + 1] = d end
	end
	table.sort(out, function(a, b)
		local ea, eb = a.name == encounter, b.name == encounter
		if ea ~= eb then return ea end
		local na, nb = not (a.level or ""):find("-", 1, true), not (b.level or ""):find("-", 1, true) -- one level = a named creature
		if na ~= nb then return na end
		local la, lb = Levels(a), Levels(b)
		if (la or 0) ~= (lb or 0) then return (la or 0) > (lb or 0) end
		return a.name < b.name
	end)
	return out, zname
end

---------------------------------------------------------------------------
-- Telling a hidden target apart by its model. The name and ID are secret in dungeons, but the game still
-- draws the creature, so an invisible model frame can ask which display (look) it has. Displays.lua maps
-- display IDs to creatures; what you pick (or see in the open world) is remembered per model too.
---------------------------------------------------------------------------

local probe
local function Probe()
	if probe then return probe end
	probe = CreateFrame("PlayerModel", nil, UIParent)
	probe:SetSize(2, 2)
	probe:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -50, -50)
	probe:SetAlpha(0)
	probe:Show()
	return probe
end

-- what the game says about the target's look: display ID and model file, each nil when hidden or not loaded yet
W.Probe = function() return Probe() end
function W.ReadLook(unit)
	local m = Probe()
	if not (m.SetUnit and pcall(m.SetUnit, m, unit)) then return nil end
	local display = Readable(m.GetDisplayInfo, m)
	local file = Readable(m.GetModelFileID, m)
	if type(display) ~= "number" or display <= 0 then display = nil end
	if type(file) ~= "number" or file <= 0 then file = nil end
	if ns.db then -- what Forever lets addons read in here, for checking later
		local okI, iname = pcall(GetInstanceInfo)
		ns.db.probe = { display = display or false, file = file or false, at = okI and not Secret(iname) and iname or "?",
			time = time and time() or 0 }
	end
	return display, file
end

local function Remembered(file)
	local t = file and ns.db and ns.db.byModel
	return t and t[file]
end

function W.LearnLook(file, id)
	if not (file and id and ns.db) then return end
	ns.db.byModel = ns.db.byModel or {}
	ns.db.byModel[file] = id
end

-- narrow `list` (creatures that fit) by the target's look; returns the narrowed list and how it was decided
function W.ByLook(list, unit)
	local display, file = W.ReadLook(unit)
	local known = Remembered(file)
	if known then
		for _, d in ipairs(list) do if d.id == known then return { d }, "remembered" end end
	end
	local ids = display and ns.displays and ns.displays[display]
	if ids then
		local set = {}
		for x in ids:gmatch("%d+") do set[tonumber(x)] = true end
		local out = {}
		for _, d in ipairs(list) do if set[d.id] then out[#out + 1] = d end end
		if #out > 0 then return out, "look" end
	end
	return list, (display or file) and "nolook" or "unreadable"
end

function W.SetEncounter(name) encounter = (name and not Secret(name)) and name or nil end

local function ItemLabel(id)
	local name, _, quality, icon = E().ItemInfo(id)
	name = name or (ns.itemNames and ns.itemNames[id]) or ("item " .. id)
	return E().QualityHex(quality) .. name .. "|r", icon
end

-- the rows of the left list
local function BuildList()
	wipe(listItems)
	local q = win.search:GetText() or ""
	q = q:lower():gsub("^%s+", ""):gsub("%s+$", "")
	local function Add(r) listItems[#listItems + 1] = r end
	if #q < 2 then
		if UnitExists("target") and not UnitIsPlayer("target") then
			local id, why = E().Identify("target")
			if id then
				Add({ header = "Your target" })
				local d = E().Get(id)
				Add({ kind = "npc", id = id, text = d and d.name or UnitName("target"), right = LevelText(d) })
			elseif why == "hidden" then
				local list, zname = W.Candidates("target")
				if list and #list > 1 then list = W.ByLook(list, "target") end
				if list and #list > 0 then
					Add({ header = "Who is it? " .. zname, right = #list .. " fit" })
					for _, d in ipairs(list) do
						Add({ kind = "npc", id = d.id, pick = true, text = d.name, right = d.name == encounter and "fighting now" or LevelText(d) })
					end
				end
			end
		end
		local recent = ns.db and ns.db.recent or {}
		if #recent > 0 then
			Add({ header = "Recently viewed" })
			for _, r in ipairs(recent) do
				if r.kind == "npc" then
					local d = E().Get(r.id)
					Add({ kind = "npc", id = r.id, text = d and d.name or ("creature " .. r.id), right = LevelText(d) })
				else
					local text, icon = ItemLabel(r.id)
					Add({ kind = "item", id = r.id, text = text, icon = icon })
				end
			end
		end
		if #listItems == 0 then Add({ note = "Type a creature or item name above, or target a creature." }) end
		return
	end
	Index()
	local npcs, nn = Find(npcNames, q, 40)
	if nn > 0 then
		Add({ header = "Creatures", right = nn .. " found" })
		for _, e in ipairs(npcs) do Add({ kind = "npc", id = e.id, text = e.name, right = LevelText(E().Get(e.id)) }) end
	end
	local items, ni = Find(itemNames, q, 30)
	if ni > 0 then
		Add({ header = "Items", right = ni .. " found" })
		for _, e in ipairs(items) do
			local text, icon = ItemLabel(e.id)
			local by = E().DroppedBy(e.id)
			Add({ kind = "item", id = e.id, text = text, icon = icon, right = #by > 0 and "Dropped by" or "" })
			for k = 1, math.min(2, #by) do
				local d = E().Get(by[k].id)
				Add({ kind = "npc", id = by[k].id, child = true, text = d and d.name or "?", right = E().Pct(by[k].pct) })
			end
		end
	end
	if #listItems == 0 then Add({ note = "Nothing called that. Try part of the name." }) end
end

local function PaintList()
	local l = win.list
	listOffset = math.max(0, math.min(listOffset, #listItems - LIST_ROWS))
	for r = 1, LIST_ROWS do
		local row, it = l.rows[r], listItems[listOffset + r]
		row.it = it
		if not it then
			row:Hide()
		else
			row:Show()
			row.icon:Hide()
			row.text:ClearAllPoints()
			row.bg:SetColorTexture(1, 1, 1, 0)
			row:UnlockHighlight()
			if it.header then
				row.text:SetPoint("LEFT", 4, 0)
				row.text:SetText(it.header)
				Kit.Paint(row.text, "gold")
				row.right:SetText(it.right and (GREY .. it.right .. "|r") or "")
				row.bg:SetColorTexture(1, 0.82, 0, 0.08)
			elseif it.note then
				row.text:SetPoint("LEFT", 4, 0)
				row.text:SetText(GREY .. it.note .. "|r")
				row.right:SetText("")
			else
				local x = it.child and 22 or 4
				row.icon:SetPoint("LEFT", x, 0)
				local icon = it.icon
				if it.kind == "npc" then icon = it.child and "Interface\\Buttons\\UI-MicroStream-Yellow" or "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" end
				row.icon:SetTexture(icon or 134400)
				row.icon:Show()
				row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
				row.text:SetText(it.kind == "npc" and ((it.child and "|cffffd100" or WHITE) .. (it.text or "?") .. "|r") or it.text)
				row.right:SetText(it.right and (GREY .. it.right .. "|r") or "")
				if page.kind == it.kind and page.id == it.id then row:LockHighlight() end
			end
		end
	end
	l.more:SetText(#listItems > LIST_ROWS and (GREY .. ("%d-%d of %d, scroll for more"):format(listOffset + 1,
		math.min(listOffset + LIST_ROWS, #listItems), #listItems) .. "|r") or "")
end

function W.RefreshList()
	if not win then return end
	BuildList()
	PaintList()
end

---------------------------------------------------------------------------
-- Pages
---------------------------------------------------------------------------

local Show   -- forward

local function Remember(kind, id)
	if not ns.db or not id then return end
	ns.db.recent = ns.db.recent or {}
	local r = ns.db.recent
	for i = #r, 1, -1 do if r[i].kind == kind and r[i].id == id then table.remove(r, i) end end
	table.insert(r, 1, { kind = kind, id = id })
	while #r > 12 do table.remove(r) end
end

-- a row that can be hovered (spell/item tooltip) and clicked (open a page, shift-click links)
local function PageRow(parent, w, cols)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(w, ROW)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 2, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.cols = {}
	local x = 0
	for i = #cols, 1, -1 do
		local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetJustifyH("RIGHT")
		fs:SetWidth(cols[i])
		fs:SetPoint("RIGHT", -4 - x, 0)
		x = x + cols[i] + 6
		row.cols[i] = fs
	end
	row.name:SetWidth(w - 30 - x)
	row:SetScript("OnEnter", function(self)
		if not self.kind then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.kind == "spell" then
			if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.id) then GameTooltip:SetText("Spell " .. self.id) end
		elseif self.kind == "item" then
			if not pcall(GameTooltip.SetItemByID, GameTooltip, self.id) then GameTooltip:SetText("Item " .. self.id) end
			GameTooltip:AddLine("Click: what drops it. Shift-click: link it.", 0.5, 0.5, 0.5)
		elseif self.kind == "npc" then
			GameTooltip:SetText(self.name:GetText() or "", 1, 1, 1)
			GameTooltip:AddLine("Click: open its page.", 0.5, 0.5, 0.5)
		end
		if self.note then GameTooltip:AddLine(self.note, 0.62, 0.62, 0.62, true) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnClick", function(self)
		if self.link and IsModifiedClick and IsModifiedClick("CHATLINK") then
			if ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
			return
		end
		if self.kind == "item" or self.kind == "npc" then Show(self.kind, self.id) end
	end)
	return row
end

local function Rows(parent, n, w, cols)
	local t = {}
	for i = 1, n do t[i] = PageRow(parent, w, cols) end
	return t
end

local function Header(parent, w, labels, cols)
	local h = CreateFrame("Frame", nil, parent)
	h:SetSize(w, 14)
	local first = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	first:SetPoint("LEFT", 24, 0)
	first:SetText(labels[1])
	local x = 0
	for i = #cols, 1, -1 do
		local fs = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetJustifyH("RIGHT"); fs:SetWidth(cols[i])
		fs:SetPoint("RIGHT", -4 - x, 0)
		fs:SetText(labels[i + 1])
		x = x + cols[i] + 6
	end
	return h
end

local STATS = {
	{ "level", "Level", "Spell_Holy_InnerFire" },
	{ "type", "Type", "Ability_Hunter_BeastTaming" },
	{ "zone", "Location", "INV_Misc_Map_01" },
	{ "health", "Health", "Spell_Holy_SealOfSacrifice" },
	{ "armor", "Armor", "INV_Shield_06" },
	{ "hit", "Melee hit", "INV_Sword_04" },
	{ "speed", "Attack speed", "Ability_Rogue_Sprint" },
	{ "coin", "Coin per kill", "INV_Misc_Coin_01" },
	{ "value", "Worth per kill", "INV_Misc_Coin_02" },
	{ "gph", "Per hour", "INV_Misc_PocketWatch_01" },
	{ "you", "You looted", "INV_Misc_Bag_08" },
}

local DROP_COLS = { 34, 44 }          -- looted, rate
local NPC_COLS = { 120, 44, 44 }      -- location, level, rate

local function BuildPages(f)
	-- title, sub line and back/forward, above the scrolling page
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	f.title:SetPoint("TOPLEFT", LEFT_W + 22, -34)
	f.title:SetJustifyH("LEFT")
	f.title:SetWidth(PAGE_W - 90)
	f.title:SetWordWrap(false)
	f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
	Kit.Paint(f.sub, "grey")
	local function Nav(dir, x)
		local b = CreateFrame("Button", nil, f)
		b:SetSize(28, 28)
		b:SetPoint("TOPRIGHT", x, -30)
		local tex = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
		b:SetNormalTexture(tex .. "Up"); b:SetPushedTexture(tex .. "Down"); b:SetDisabledTexture(tex .. "Disabled")
		b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
		b:SetScript("OnClick", function() W.Go(dir) end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText(dir < 0 and "Back" or "Forward", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return b
	end
	f.back = Nav(-1, -44)
	f.fwd = Nav(1, -14)

	local inset = Kit.Inset(f)
	inset:SetPoint("TOPLEFT", LEFT_W + 14, -76)
	inset:SetPoint("BOTTOMRIGHT", -10, 12)
	local ok, scroll = pcall(CreateFrame, "ScrollFrame", "DropPalJournalScroll", inset, "UIPanelScrollFrameTemplate")
	if not ok or not scroll then scroll = CreateFrame("ScrollFrame", nil, inset) end
	scroll:SetPoint("TOPLEFT", 6, -6)
	scroll:SetPoint("BOTTOMRIGHT", -26, 6)
	local c = CreateFrame("Frame", nil, scroll)
	c:SetSize(PAGE_W - 40, 900)
	scroll:SetScrollChild(c)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local max = math.max(0, c:GetHeight() - self:GetHeight())
		local v = math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 40))
		self:SetVerticalScroll(v)
	end)
	f.scroll, f.content = scroll, c
	local CW = PAGE_W - 40

	-- creature page
	local n = CreateFrame("Frame", nil, c)
	n:SetAllPoints()
	f.npc = n
	n.stats = {}
	for i, s in ipairs(STATS) do
		local r = Kit.Row(n, 330)
		r:SetPoint("TOPLEFT", 0, -(i - 1) * 18)
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(14, 14)
		r.icon:SetPoint("LEFT", 2, 0)
		r.icon:SetTexture(Icon(s[3]))
		r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		r.label:ClearAllPoints()
		r.label:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
		local bg = r:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
		n.stats[s[1]] = r
		r.key, r.labelText = s[1], s[2]
	end
	-- the creature itself, turning slowly
	local mbox = Kit.Inset(n)
	mbox:SetSize(CW - 346, 198)
	mbox:SetPoint("TOPRIGHT", 0, 0)
	local okM, model = pcall(CreateFrame, "PlayerModel", nil, mbox)
	if okM and model then
		model:SetPoint("TOPLEFT", 4, -4)
		model:SetPoint("BOTTOMRIGHT", -4, 4)
		model:SetScript("OnUpdate", function(self, el)
			self.turn = ((self.turn or 0) + (el or 0) * 0.4) % (2 * math.pi)
			if self.SetFacing then self:SetFacing(self.turn) end
		end)
	end
	n.model = model
	n.noModel = mbox:CreateTexture(nil, "ARTWORK")
	n.noModel:SetSize(64, 64)
	n.noModel:SetPoint("CENTER")
	n.noModel:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
	n.modelNote = mbox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	n.modelNote:SetPoint("BOTTOM", 0, 8)
	n.modelNote:SetWidth(CW - 360)
	Kit.Paint(n.modelNote, "grey")

	local y = -214
	n.dropHead = Kit.Section(n, "Drops", CW, Icon("INV_Misc_Bag_10"))
	n.dropHead:SetPoint("TOPLEFT", 0, y)
	n.valueTip = CreateFrame("Button", nil, n)
	n.valueTip:SetSize(240, 18)
	n.valueTip:SetPoint("TOPRIGHT", 0, y)
	n.valueText = n.valueTip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	n.valueText:SetPoint("RIGHT", -2, 1)
	n.valueTip:SetScript("OnEnter", function(self) W.ValueTip(self) end)
	n.valueTip:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local half = math.floor((CW - 12) / 2)
	n.dropCols = {}
	for col = 1, 2 do
		local h = Header(n, half, { "Item", "Looted", "Rate" }, DROP_COLS)
		h:SetPoint("TOPLEFT", (col - 1) * (half + 12), y - 24)
		n.dropCols[col] = h
	end
	n.drops = {}
	for i = 1, 20 do
		local col = (i <= 10) and 1 or 2
		local r = PageRow(n, half, DROP_COLS)
		r:SetPoint("TOPLEFT", (col - 1) * (half + 12), y - 40 - ((i - 1) % 10) * ROW)
		r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
		n.drops[i] = r
	end
	n.dropNote = Kit.Note(n, "", CW)
	n.spellHead = Kit.Section(n, "Abilities", CW, Icon("Spell_Shadow_ShadowBolt"))
	n.spells = {}
	for i = 1, 16 do
		local r = PageRow(n, half, { 90 })
		r.bg:SetColorTexture(1, 1, 1, (math.ceil(i / 2) % 2 == 0) and 0.04 or 0)
		n.spells[i] = r
	end
	n.spellNote = Kit.Note(n, "", CW)
	n.immHead = Kit.Section(n, "Immune & resists", CW, Icon("Spell_Holy_SealOfProtection"))
	n.immune = n:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	n.immune:SetWidth(CW - 8)
	n.immune:SetJustifyH("LEFT")
	n.immune:SetSpacing(3)
	n.source = Kit.Note(n, "", CW)
	n.empty = Kit.Empty(n, "", "")

	-- item page
	local it = CreateFrame("Frame", nil, c)
	it:SetAllPoints()
	f.item = it
	it.stats = {}
	for i, s in ipairs({ { "vendor", "Vendor price" }, { "ah", "Auction price" }, { "best", "Best drop" }, { "yours", "You looted" } }) do
		local r = Kit.Row(it, 330)
		r:SetPoint("TOPLEFT", 0, -(i - 1) * 18)
		it.stats[s[1]] = r
		r.labelText = s[2]
	end
	it.bigIcon = it:CreateTexture(nil, "ARTWORK")
	it.bigIcon:SetSize(56, 56)
	it.bigIcon:SetPoint("TOPRIGHT", -20, -6)
	it.byHead = Kit.Section(it, "Dropped by", CW, Icon("Ability_DualWield"))
	it.byHead:SetPoint("TOPLEFT", 0, -88)
	local h = Header(it, CW, { "Creature", "Location", "Level", "Rate" }, NPC_COLS)
	h:SetPoint("TOPLEFT", 0, -112)
	it.by = {}
	for i = 1, 30 do
		local r = PageRow(it, CW, NPC_COLS)
		r:SetPoint("TOPLEFT", 0, -128 - (i - 1) * ROW)
		r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0)
		it.by[i] = r
	end
	it.byNote = Kit.Note(it, "", CW)
	it.empty = Kit.Empty(it, "", "")
end

local function HideRows(t) for _, r in ipairs(t) do r:Hide(); r.kind, r.id, r.link, r.note = nil, nil, nil, nil end end

local CLASS = { elite = "Elite", rareelite = "Rare Elite", rare = "Rare", worldboss = "Boss" }

local function PaintNpc()
	local f, n = win, win.npc
	local id = page.id
	local d = id and E().Get(id)
	local info = page.info or {}
	f.title:SetText(info.name or (d and d.name) or "?")
	local rank = (info.class and CLASS[info.class]) or (d and E().RANKS[d.rank or 0])
	local ctype = info.ctype or (d and d.ctype and E().TYPES[d.ctype])
	local sub = (table.concat({ rank or "", ctype or "" }, " "):gsub("^ ", ""))
	if page.why == "picked" then sub = sub .. GREY .. "  (you picked it: the game hides its name here)|r"
	elseif page.why == "guess" then sub = sub .. GREY .. "  (" .. (info.guess or "best guess") .. ")|r" end
	f.sub:SetText(sub)

	-- the model: SetCreature needs the game to know the creature; otherwise a skull
	local shown = false
	if n.model then
		n.model:Show()
		if page.unit and UnitExists(page.unit) and n.model.SetUnit and page.why ~= "map" then
			shown = pcall(n.model.SetUnit, n.model, page.unit)
		elseif id and n.model.SetCreature then
			shown = pcall(n.model.SetCreature, n.model, id)
		end
		if shown and n.model.GetModelFileID and not page.unit then
			local okF, fid = pcall(n.model.GetModelFileID, n.model)
			if okF and not fid then shown = false end
		end
		if not shown then n.model:Hide() end
	end
	n.noModel:SetShown(not shown)
	n.modelNote:SetText(shown and "" or "No picture until you've seen it in game.")

	local spells = id and E().Spells(d, id) or {}
	if not d and #spells == 0 then
		for _, r in pairs(n.stats) do r:Hide() end
		HideRows(n.drops); HideRows(n.spells)
		for _, x in ipairs({ n.dropHead, n.valueTip, n.dropCols[1], n.dropCols[2], n.spellHead, n.immHead }) do x:Hide() end
		n.dropNote:SetText(""); n.spellNote:SetText(""); n.immune:SetText(""); n.source:SetText("")
		n.empty:ClearAllPoints(); n.empty:SetPoint("TOPLEFT", 0, -220); n.empty:SetPoint("TOPRIGHT", -0, -220)
		if page.why == "hidden" then
			local list, zname = W.Candidates("target")
			if list and #list > 0 then
				n.empty:Set("The game hides this creature's name here", ("Pick it from the %d %s creatures on the left that fit, or search for it by name."):format(#list, zname))
			else
				n.empty:Set("The game hides this creature here", "Dungeons and raids keep creature names and IDs from addons. Search for it by name on the left.")
			end
		else
			n.empty:Set("Nothing known about it yet", "Abilities it casts while you fight it, and what you loot from it, show up here.")
		end
		n.empty:Show()
		f.content:SetHeight(300)
		return
	end
	n.empty:Hide()
	for _, x in ipairs({ n.dropHead, n.valueTip, n.dropCols[1], n.dropCols[2], n.spellHead, n.immHead }) do x:Show() end

	-- facts
	local kills, looted = E().Looted(id)
	local total, coin, parts, loading = E().Value(d)
	local pace = E().Pace()
	local level = info.level and (info.level < 0 and "??" or tostring(info.level)) or (d and d.level)
	local function S(key, value, kind, tip)
		local r = n.stats[key]
		if value == nil or value == "" then r:Hide(); return end
		r:Show(); r:Set(r.labelText, value, kind, tip)
	end
	local function Est(v)
		if not v then return nil end
		if v:sub(1, 1) == "~" then return "~" .. (v:sub(2):gsub("%-", " - ")), true end
		return (v:gsub("%-", " - ")), false
	end
	local hp, hpEst = Est(d and d.health)
	local hit, hitEst = Est(d and d.hit)
	S("level", level and (tostring(level):gsub("%-", " - ")) or nil)
	S("type", d and d.ctype and E().TYPES[d.ctype] or ctype)
	S("zone", d and E().ZoneName(d.zone))
	S("health", hp, nil, { "Health", hpEst and "Estimated: the classic number scaled up the way Forever's creatures of this level are." or "What players saw on Forever." })
	S("armor", d and d.armor and tostring(d.armor) or nil, nil, { "Armor", "From the classic database." })
	S("hit", hit, nil, { "Melee hit", hitEst and "Estimated: the classic number scaled up the way Forever's creatures of this level hit." or "Before your armor, as players saw it on Forever." })
	S("speed", d and d.speed and ("%.1f s"):format(d.speed / 1000) or nil)
	S("coin", d and d.coin > 0 and Money(d.coin) or nil)
	S("value", total > 0 and Money(total) or nil, "white", function(tip) W.FillValueTip(tip) end)
	if total > 0 then
		S("gph", pace and (Money(total * pace) .. GREY .. " at your pace|r") or (Money(total * 60) .. GREY .. " at a kill a minute|r"), nil,
			{ "Gold per hour", pace and "From the kills you looted in the last 30 minutes." or "Loot 3 kills and this uses your own pace." })
	else
		S("gph", nil)
	end
	S("you", kills > 0 and (kills .. (kills == 1 and " kill" or " kills")) or nil, nil, { "You looted", "Corpses of this creature you've looted, on every character." })
	local y = 0
	for _, s in ipairs(STATS) do
		local r = n.stats[s[1]]
		if r:IsShown() then r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); y = y - 18 end
	end
	y = math.min(y, -198) - 16

	-- drops
	n.dropHead:ClearAllPoints(); n.dropHead:SetPoint("TOPLEFT", 0, y)
	n.valueTip:ClearAllPoints(); n.valueTip:SetPoint("TOPRIGHT", 0, y)
	n.valueText:SetText(total > 0 and ("~" .. Money(total) .. " per kill") or "")
	E().tipData = { total = total, coin = coin, parts = parts, loading = loading, world = d and d.world }
	local half = math.floor((PAGE_W - 40 - 12) / 2)
	n.dropCols[1]:ClearAllPoints(); n.dropCols[1]:SetPoint("TOPLEFT", 0, y - 24)
	n.dropCols[2]:ClearAllPoints(); n.dropCols[2]:SetPoint("TOPLEFT", half + 12, y - 24)
	HideRows(n.drops)
	local drops = d and d.drops or {}
	local perCol = math.max(1, math.ceil(math.min(#drops, 20) / 2))
	n.dropCols[2]:SetShown(#drops > 1)
	for i, dr in ipairs(drops) do
		local r = n.drops[i]
		if not r then break end
		local col = (i <= perCol) and 1 or 2
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", (col - 1) * (half + 12), y - 40 - ((i - 1) % perCol) * ROW)
		local name, link, quality, icon = E().ItemInfo(dr.id)
		name = name or (ns.itemNames and ns.itemNames[dr.id])
		r.kind, r.id, r.link = "item", dr.id, link
		r.icon:SetTexture(icon or 134400)
		r.name:SetText(name and (E().QualityHex(quality) .. name .. "|r") or (GREY .. "item " .. dr.id .. "|r"))
		local mine = looted[dr.id]
		r.cols[1]:SetText(mine and tostring(mine) or (GREY .. "-|r"))
		r.cols[2]:SetText((dr.quest and (GREY .. "q |r") or "") .. E().Pct(dr.pct))
		r.note = dr.guild and ("Chance from %d kills your guild looted."):format(dr.guild)
			or (dr.pct < 0 and "Seen dropping on Forever; the chance isn't known yet. Guildies who run DropPal fill it in as you all loot it.")
			or dr.kills and ("Chance from %d kills on Forever."):format(dr.kills)
			or (dr.quest and "Quest item: only drops while you're on its quest." or "Chance from the classic loot tables.")
		r:Show()
	end
	y = y - 44 - perCol * ROW
	local notes = {}
	if #drops == 0 then notes[#notes + 1] = "No drops on record." end
	if d and d.world then notes[#notes + 1] = "Also random world drops (greens, blues, recipes) for its level." end
	n.dropNote:ClearAllPoints(); n.dropNote:SetPoint("TOPLEFT", 4, y)
	n.dropNote:SetText(table.concat(notes, " "))
	if #notes > 0 then y = y - 18 end

	-- abilities, two columns
	y = y - 8
	n.spellHead:ClearAllPoints(); n.spellHead:SetPoint("TOPLEFT", 0, y)
	HideRows(n.spells)
	local shownS, names, extra = 0, {}, 0
	for _, s in ipairs(spells) do
		local name, icon = E().SpellInfo(s.id)
		if name and not Secret(name) and not names[name] then
			names[name] = true
			if shownS >= #n.spells then
				extra = extra + 1
			else
				shownS = shownS + 1
				local r = n.spells[shownS]
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", ((shownS - 1) % 2) * (half + 12), y - 24 - math.floor((shownS - 1) / 2) * ROW)
				r.kind, r.id = "spell", s.id
				r.icon:SetTexture(icon or 134400)
				r.name:SetText(name)
				r.cols[1]:SetText(s.you and (GREEN .. "you saw it|r") or (s.forever and (GREEN .. "seen on Forever|r") or ""))
				r.note = s.you and "You saw this creature cast it." or (s.forever and "Players saw this creature cast it on Forever."
					or "From the classic creature database; Forever may differ.")
				r:Show()
			end
		end
	end
	y = y - 24 - math.ceil(shownS / 2) * ROW
	n.spellNote:ClearAllPoints(); n.spellNote:SetPoint("TOPLEFT", 4, y - 2)
	n.spellNote:SetText(shownS == 0 and "No known abilities: it just hits you." or (extra > 0 and ("+%d more"):format(extra) or ""))
	if shownS == 0 or extra > 0 then y = y - 18 end

	-- immunities
	y = y - 8
	n.immHead:ClearAllPoints(); n.immHead:SetPoint("TOPLEFT", 0, y)
	local lines = {}
	if d and #d.immune > 0 then lines[#lines + 1] = Kit.Color("bad", "Immune: ") .. table.concat(d.immune, ", ") end
	if d and #d.resists > 0 then lines[#lines + 1] = Kit.Color("gold", "Resists: ") .. table.concat(d.resists, ", ") end
	n.immune:ClearAllPoints(); n.immune:SetPoint("TOPLEFT", 4, y - 26)
	n.immune:SetText(#lines > 0 and table.concat(lines, "\n") or (GREY .. "No immunities or resistances on record.|r"))
	y = y - 26 - math.max(1, #lines) * 16

	n.source:ClearAllPoints(); n.source:SetPoint("TOPLEFT", 4, y - 10)
	n.source:SetText(("Chances are per kill. Sources: classic creature database, Forever players' logs from Efficient Games (efficient.games, CC BY 4.0). Built %s.")
		:format(ns.ENEMIES_BUILT or "?"))
	f.content:SetHeight(-y + 40)
end

local function PaintItem()
	local f, it = win, win.item
	local id = page.id
	local name, link, quality, icon = E().ItemInfo(id)
	name = name or (ns.itemNames and ns.itemNames[id]) or ("item " .. id)
	f.title:SetText(E().QualityHex(quality) .. name .. "|r")
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local okI, _, _, _, ilvl, req, typ, sub = pcall(fn, id)
	local bits = {}
	if okI and type(typ) == "string" then bits[#bits + 1] = (sub and sub ~= typ) and sub or typ end
	if okI and tonumber(ilvl) and ilvl > 1 then bits[#bits + 1] = "item level " .. ilvl end
	if okI and tonumber(req) and req > 1 then bits[#bits + 1] = "requires level " .. req end
	f.sub:SetText(table.concat(bits, ", "))
	it.bigIcon:SetTexture(icon or 134400)
	it.link = link

	local okV, _, _, _, _, _, _, _, _, _, _, sell = pcall(fn, id)
	sell = okV and tonumber(sell) or nil
	local ah
	if CashPalAPI and CashPalAPI.AuctionPrice then
		local okA, v = pcall(CashPalAPI.AuctionPrice, id)
		if okA then ah = tonumber(v) end
	end
	it.stats.vendor:Set("Vendor price", sell and sell > 0 and Money(sell) or GREY .. "can't sell|r")
	it.stats.ah:Set("Auction price", ah and Money(ah) or (GREY .. (CashPalAPI and "not seen listed" or "needs CashPal") .. "|r"), nil,
		{ "Auction price", "The lowest price CashPal last saw on the auction house." })
	local by = E().DroppedBy(id)
	local best = by[1]
	local bd = best and E().Get(best.id)
	it.stats.best:Set("Best drop", best and (E().Pct(best.pct) .. GREY .. " from " .. (bd and bd.name or "?") .. "|r") or (GREY .. "none known|r"))
	local mine = 0
	for _, b in ipairs(by) do local _, l = E().Looted(b.id); mine = mine + (l[id] or 0) end
	it.stats.yours:Set("You looted", mine > 0 and tostring(mine) or (GREY .. "none yet|r"))

	HideRows(it.by)
	for i, b in ipairs(by) do
		local r = it.by[i]
		if not r then break end
		local d = E().Get(b.id)
		r.kind, r.id = "npc", b.id
		r.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
		local rank = d and d.rank and E().RANKS[d.rank]
		r.name:SetText(WHITE .. (d and d.name or "?") .. "|r" .. (rank and (GREY .. " " .. rank:lower() .. "|r") or ""))
		r.cols[1]:SetText(GREY .. (d and E().ZoneName(d.zone) or "") .. "|r")
		r.cols[2]:SetText(d and d.level or "")
		r.cols[3]:SetText((b.quest and (GREY .. "q |r") or "") .. E().Pct(b.pct))
		r.note = b.kills and ("Chance from %d kills on Forever."):format(b.kills) or nil
		r:Show()
	end
	local shown = math.min(#by, #it.by)
	local notes = {}
	if #by == 0 then notes[#notes + 1] = "No creature is known to drop it. It may come from a chest, a quest, a vendor or a random world drop." end
	if #by > #it.by then notes[#notes + 1] = ("+%d more creatures with lower chances."):format(#by - #it.by) end
	it.byNote:ClearAllPoints(); it.byNote:SetPoint("TOPLEFT", 4, -132 - shown * ROW)
	it.byNote:SetText(table.concat(notes, " "))
	f.content:SetHeight(160 + shown * ROW)
end

local function Paint()
	if not (win and win:IsShown()) then return end
	win.back:SetEnabled(#back > 0)
	win.fwd:SetEnabled(#fwd > 0)
	win.npc:SetShown(page.kind == "npc")
	win.item:SetShown(page.kind == "item")
	if page.kind == "npc" then
		PaintNpc()
	elseif page.kind == "item" then
		PaintItem()
	else
		win.title:SetText("DropPal journal")
		win.sub:SetText("Search on the left, or target a creature.")
		win.npc:Hide(); win.item:Hide()
	end
	PaintList()
end
W.Paint = Paint

-- open a page; `info` and `unit` come with a live target
function Show(kind, id, opts)
	opts = opts or {}
	if page.kind and not (page.kind == kind and page.id == id) and not opts.nav then
		back[#back + 1] = { kind = page.kind, id = page.id, why = page.why, info = page.info }
		while #back > 30 do table.remove(back, 1) end
		wipe(fwd)
	end
	page = { kind = kind, id = id, why = opts.why, unit = opts.unit, info = opts.info }
	if id then Remember(kind, id) end
	if win and win.scroll then pcall(win.scroll.SetVerticalScroll, win.scroll, 0) end
	BuildList()
	Paint()
end

function W.Go(dir)
	local from, to = dir < 0 and back or fwd, dir < 0 and fwd or back
	local p = table.remove(from)
	if not p then return end
	to[#to + 1] = { kind = page.kind, id = page.id, why = page.why, info = page.info }
	Show(p.kind, p.id, { nav = true, why = p.why, info = p.info })
end

---------------------------------------------------------------------------
-- Gold per kill tooltip
---------------------------------------------------------------------------

function W.FillValueTip(tip)
	local t = E().tipData
	if not t then return end
	tip:SetText("Worth per kill (estimate)", 1, 1, 1)
	tip:AddDoubleLine("Coin", Money(t.coin), 0.8, 0.8, 0.8, 1, 1, 1)
	for i, part in ipairs(t.parts) do
		if i > 6 then break end
		local name = E().ItemInfo(part.id) or (ns.itemNames and ns.itemNames[part.id]) or ("item " .. part.id)
		tip:AddDoubleLine(name, Money(part.value), 0.8, 0.8, 0.8, 1, 1, 1)
	end
	if #t.parts > 6 then tip:AddLine(("+ %d smaller drops"):format(#t.parts - 6), 0.6, 0.6, 0.6) end
	tip:AddLine(" ")
	tip:AddLine("Each drop's chance x its price: AH (after the cut) or vendor, whichever pays more. Soulbound items count at vendor price.", 0.6, 0.6, 0.6, true)
	if not (CashPalAPI and CashPalAPI.AuctionPrice) then tip:AddLine("CashPal isn't loaded, so only vendor prices count.", 1, 0.5, 0.3, true) end
	tip:AddLine("Not counted: quest items" .. (t.world and ", random world drops" or "") .. ", skinning.", 0.6, 0.6, 0.6, true)
	if t.loading > 0 then tip:AddLine(t.loading .. " items still loading.", 1, 0.5, 0.3) end
end

function W.ValueTip(owner)
	if not E().tipData then return end
	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
	W.FillValueTip(GameTooltip)
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local function Build()
	local f = Kit.Window({ name = "DropPalEnemyFrame", title = "DropPal", width = WIN_W, height = WIN_H,
		pos = function() return ns.db end })

	-- left: search and results
	local left = Kit.Inset(f)
	left:SetPoint("TOPLEFT", 10, -28)
	left:SetPoint("BOTTOMLEFT", 10, 12)
	left:SetWidth(LEFT_W)
	local okS, box = pcall(CreateFrame, "EditBox", "DropPalJournalSearch", left, "SearchBoxTemplate")
	if not okS or not box then box = CreateFrame("EditBox", "DropPalJournalSearch", left, "InputBoxTemplate") end
	box:SetSize(LEFT_W - 24, 20)
	box:SetPoint("TOPLEFT", 14, -8)
	box:SetAutoFocus(false)
	local hint = rawget(box, "Instructions")
	if type(hint) == "table" and hint.SetText then hint:SetText("Search creatures and items") end
	box:HookScript("OnTextChanged", function()
		listOffset = 0
		W.RefreshList()
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		for _, it in ipairs(listItems) do
			if it.kind then Show(it.kind, it.id); return end
		end
	end)
	f.search = box

	local l = CreateFrame("Frame", nil, left)
	l:SetPoint("TOPLEFT", 4, -34)
	l:SetPoint("BOTTOMRIGHT", -4, 4)
	l.rows = {}
	for r = 1, LIST_ROWS do
		local row = CreateFrame("Button", nil, l)
		row:SetSize(LEFT_W - 8, ROW)
		row:SetPoint("TOPLEFT", 0, -(r - 1) * ROW)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(14, 14)
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.text:SetJustifyH("LEFT")
		row.text:SetWordWrap(false)
		row.text:SetWidth(LEFT_W - 100)
		row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.right:SetPoint("RIGHT", -4, 0)
		row.right:SetJustifyH("RIGHT")
		row:SetScript("OnClick", function(self)
			local it = self.it
			if it and it.pick then W.Pick(it.id); return end
			if it and it.kind then Show(it.kind, it.id) end
		end)
		row:SetScript("OnEnter", function(self)
			local it = self.it
			if it and it.pick then
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(it.text or "", 1, 1, 1)
				GameTooltip:AddLine("Click if this is your target: shows its page.", 0.5, 0.5, 0.5)
				GameTooltip:Show()
				return
			end
			if not (it and it.kind == "item") then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if not pcall(GameTooltip.SetItemByID, GameTooltip, it.id) then GameTooltip:SetText(it.text or "") end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		l.rows[r] = row
	end
	l.more = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	l.more:SetPoint("BOTTOMLEFT", 4, 2)
	l:EnableMouseWheel(true)
	l:SetScript("OnMouseWheel", function(_, delta)
		listOffset = listOffset - delta * 3
		PaintList()
	end)
	f.list = l

	BuildPages(f)
	f:Hide()
	return f
end

---------------------------------------------------------------------------
-- Opening it
---------------------------------------------------------------------------

local function TargetIsCreature()
	return UnitExists("target") and not UnitIsPlayer("target")
end

local function TargetInfo(d)
	local okC, class = pcall(UnitClassification, "target")
	local okT, ctype = pcall(UnitCreatureType, "target")
	local level = UnitLevel("target")
	return { name = d and d.name or "?", level = (not Secret(level) and level) or nil,
		class = okC and not Secret(class) and class or nil, ctype = okT and not Secret(ctype) and ctype or nil }
end

-- the player says which creature their hidden target is
function W.Pick(id)
	local _, file = W.ReadLook("target")
	W.LearnLook(file, id)
	Show("npc", id, { why = "picked", unit = "target", info = TargetInfo(E().Get(id)) })
end

local ShowTarget_retry
local function ShowTarget()
	local id, why = E().Identify("target")
	if not id and why == "hidden" then
		-- the boss you're fighting, the creature with this look, or the only one that fits: show it straight away
		local list = W.Candidates("target")
		local how
		if list and #list > 1 and not (encounter and list[1] and list[1].name == encounter) then list, how = W.ByLook(list, "target") end
		local d = list and ((#list == 1 and list[1]) or (encounter and list[1] and list[1].name == encounter and list[1]))
		if d then
			local info = TargetInfo(d)
			info.guess = (encounter and d.name == encounter and "the boss you're fighting")
				or (how == "remembered" and "you picked it for this look before")
				or (how == "look" and "known by its look") or "the only one here that fits"
			Show("npc", d.id, { why = "guess", unit = "target", info = info })
			return
		end
		-- the model may still be loading: look again shortly
		if how == "unreadable" and C_Timer and not ShowTarget_retry then
			ShowTarget_retry = true
			C_Timer.After(0.4, function()
				ShowTarget_retry = nil
				if win and win:IsShown() and TargetIsCreature() and page.why == "hidden" then ns.U.Guard("reading your target", W.ShowTarget) end
			end)
		end
	elseif id then
		local _, file = W.ReadLook("target")
		W.LearnLook(file, id)
	end
	local d = id and E().Get(id)
	local name, level = UnitName("target"), UnitLevel("target")
	local okC, class = pcall(UnitClassification, "target")
	local okT, ctype = pcall(UnitCreatureType, "target")
	Show("npc", id, { why = why, unit = "target", info = {
		name = (not Secret(name) and name) or (d and d.name) or "?",
		level = (not Secret(level) and level) or nil,
		class = okC and not Secret(class) and class or nil,
		ctype = okT and not Secret(ctype) and ctype or nil } })
end

W.ShowTarget = function() ShowTarget() end

function W.Open()
	win = win or Build()
	win:Show()
	if TargetIsCreature() then ShowTarget() else BuildList(); Paint() end
end

function W.Toggle()
	if win and win:IsShown() then win:Hide(); return end
	W.Open()
end

-- open on a creature you aren't targeting (e.g. a boss clicked on MapPal's dungeon map): npc id or name
function W.OpenFor(who)
	local id = type(who) == "number" and who or E().IdByName(who)
	if not id and type(who) == "string" then id = E().IdByName((who:match("/%s*(.-)%s*$"))) end -- "Dathrohan / Balnazzar"
	local d = id and E().Get(id)
	win = win or Build()
	win:Show(); win:Raise()
	Show("npc", id, { why = id and "map" or "unknown", info = { name = (d and d.name) or (type(who) == "string" and who) or "?" } })
	return id ~= nil
end

function W.OpenItem(id)
	win = win or Build()
	win:Show()
	Show("item", id)
	return true
end

-- for other Pals
DropPalAPI = DropPalAPI or {}
DropPalAPI.version = 8
-- (8) creature types ("Demon", "Undead"...) the unit could be, from your dungeon's creature list when the game
-- hides the type: { [type] = true }, or nil when you're not in a known dungeon or nothing fits
DropPalAPI.UnitTypes = function(unit)
	local ok, list = pcall(W.Candidates, unit)
	if not ok or type(list) ~= "table" or #list == 0 then return nil end
	local out, any = {}, false
	for _, d in ipairs(list) do
		local t = d.ctype and E().TYPES[d.ctype]
		if not t then return nil end -- a creature of unknown type: can't rule anything out
		out[t] = true; any = true
	end
	return any and out or nil
end
-- (3) every creature that drops an item, best chance first: { { npc, pct (0-100), quest = true if only on a quest, name } }
DropPalAPI.DroppedBy = function(itemID)
	itemID = tonumber(itemID)
	if not (itemID and ns.Enemy and ns.Enemy.DroppedBy) then return {} end
	local out = {}
	for _, e in ipairs(ns.Enemy.DroppedBy(itemID)) do
		local raw = ns.enemies and ns.enemies[e.id]
		out[#out + 1] = { npc = e.id, pct = e.pct, quest = e.quest, name = raw and raw:match("^([^|]*)") }
	end
	return out
end
-- (3) an item's id and proper name by its name (any case), from DropPal's item list
local byLower
DropPalAPI.FindItem = function(name)
	if type(name) ~= "string" then return nil end
	if not byLower then
		byLower = {}
		for id, n in pairs(ns.itemNames or {}) do
			local l = n:lower()
			if not byLower[l] or id < byLower[l] then byLower[l] = id end
		end
	end
	local l = name:lower():gsub("^%s+", ""):gsub("%s+$", "")
	local id = byLower[l] or (l:find("s$") and byLower[l:sub(1, -2)]) or (l:find("es$") and byLower[l:sub(1, -3)])
	return id, id and ns.itemNames[id]
end
DropPalAPI.ItemName = function(id) return ns.itemNames and ns.itemNames[tonumber(id)] end
DropPalAPI.ShowEnemy = function(who)
	local ok, res = pcall(W.OpenFor, who)
	return ok and res or false
end
-- (4) a boss's short card for another Pal's panel (MapPal's dungeon map): the loot worth knowing (no quest-only,
-- no grey/white items; best quality, then best chance) and its abilities. who = npc id or name.
-- { id, name, drops = { {id, pct, name, quality, icon, link} }, moreDrops, spells = { {id, name, icon} }, moreSpells,
--   immune = "Fear, Stun" or nil, loading = items still coming from the server }
DropPalAPI.Boss = function(who, maxDrops, maxSpells)
	local id = type(who) == "number" and who or E().IdByName(who)
	if not id and type(who) == "string" then id = E().IdByName((who:match("/%s*(.-)%s*$"))) end
	local d = id and E().Get(id)
	if not d then return nil end
	maxDrops, maxSpells = maxDrops or 8, maxSpells or 6
	local out = { id = id, name = d.name, drops = {}, spells = {}, moreDrops = 0, moreSpells = 0, loading = 0 }
	local list = {}
	for _, dr in ipairs(d.drops) do
		if not dr.quest then
			local name, link, quality, icon = E().ItemInfo(dr.id)
			if not name then out.loading = out.loading + 1 end
			if quality == nil or quality >= 2 then
				list[#list + 1] = { id = dr.id, pct = dr.pct, name = name or (ns.itemNames and ns.itemNames[dr.id]), quality = quality, icon = icon, link = link }
			end
		end
	end
	table.sort(list, function(a, b)
		local qa, qb = a.quality or 2, b.quality or 2
		if qa ~= qb then return qa > qb end
		if a.pct ~= b.pct then return a.pct > b.pct end
		return a.id < b.id
	end)
	for i, it in ipairs(list) do
		if i <= maxDrops then out.drops[#out.drops + 1] = it else out.moreDrops = out.moreDrops + 1 end
	end
	local seen = {}
	for _, s in ipairs(E().Spells(d, id)) do
		local name, icon = E().SpellInfo(s.id)
		if name and not Secret(name) and not seen[name] then
			seen[name] = true
			if #out.spells < maxSpells then out.spells[#out.spells + 1] = { id = s.id, name = name, icon = icon }
			else out.moreSpells = out.moreSpells + 1 end
		end
	end
	if d.immune and #d.immune > 0 then out.immune = table.concat(d.immune, ", ") end
	return out
end
-- (5) every creature of a dungeon, for another Pal's run plan (GroupPal's run coach). name = the dungeon's name
-- (nil = the dungeon you're in). { name = dungeon, { id, name, level, rank, named = one level (a boss or a
-- named mob), spells = { {id, name} }, immune = { "Fear", ... }, drops = { {id, pct} } (no quest-only items), questDrops = { {id, pct} } (v7) } }
-- or nil when DropPal doesn't know the dungeon.
DropPalAPI.Dungeon = function(name)
	local zone, zname
	if name then
		for i, z in ipairs(ns.enemyZones or {}) do if z == name then zone, zname = tostring(i), z end end
		local a = not zone and ns.enemyZoneAlias and ns.enemyZoneAlias[name]
		if a then zone, zname = tostring(a), ns.enemyZones[a] end
	else
		zone, zname = DungeonZone()
	end
	if not zone then return nil end
	local out = { name = zname }
	for _, id in ipairs(ZoneList(zone)) do
		local d = E().Get(id)
		if d then
			local spells, seen = {}, {}
			for _, s in ipairs(E().Spells(d, id)) do
				local sn = E().SpellInfo(s.id)
				if sn and not Secret(sn) and not seen[sn] then seen[sn] = true; spells[#spells + 1] = { id = s.id, name = sn } end
			end
			local drops = {}
			local questDrops = {}
			for _, dr in ipairs(d.drops) do
				if dr.quest then questDrops[#questDrops + 1] = { id = dr.id, pct = dr.pct }
				else drops[#drops + 1] = { id = dr.id, pct = dr.pct } end
			end
			-- named: one level (a boss or named mob). Forever's own dungeons have no levels here, so a creature
			-- with a real boss drop (5%+, or seen with no chance yet) counts as named
			local named = d.level ~= nil and not d.level:find("-", 1, true)
			if d.level == nil then
				for _, dr in ipairs(drops) do if dr.pct < 0 or dr.pct >= 5 then named = true end end
			end
			out[#out + 1] = { id = id, name = d.name, level = d.level, rank = d.rank, named = named,
				spells = spells, immune = d.immune, drops = drops, questDrops = questDrops }
		end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end
DropPalAPI.ShowItem = function(id)
	local ok, res = pcall(W.OpenItem, tonumber(id))
	return ok and res or false
end

local queued
local function PaintSoon()
	if queued then return end
	queued = true
	C_Timer.After(0.3, function() queued = nil; Paint() end)
end

function W.Init()
	ns.Enemy.onLearn = function(id) if page.id == id then PaintSoon() end end
	ns.Enemy.onKill = function() PaintSoon() end
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_TARGET_CHANGED")
	ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	pcall(ev.RegisterEvent, ev, "ENCOUNTER_START")
	pcall(ev.RegisterEvent, ev, "ENCOUNTER_END")
	ev:SetScript("OnEvent", function(_, event, a1, ok, ...)
		if event == "ENCOUNTER_START" then W.SetEncounter(ok); return end -- (encounterID, encounterName, ...)
		if event == "ENCOUNTER_END" then -- (encounterID, encounterName, difficultyID, groupSize, success)
			local success = select(3, ...)
			W.SetEncounter(nil)
			if success == 1 or success == true then ns.U.Guard("noting the boss you killed", function() E().SetBoss(W.FindBoss(ok)) end) end
			return
		end
		if not (win and win:IsShown()) then return end
		if event == "GET_ITEM_INFO_RECEIVED" and PalTip.Failed(ok) then return end -- nothing new to show
		if event == "PLAYER_TARGET_CHANGED" then
			if TargetIsCreature() then ns.U.Guard("reading your target", ShowTarget) end
		else
			PaintSoon()
		end
	end)
end
