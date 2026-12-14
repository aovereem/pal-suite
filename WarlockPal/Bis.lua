-- Best in slot: for a level (yours by default), the best warlock item for
-- each slot from BisData.lua, scored with the same weights as the item
-- tooltips (your spec, the leveling adjustments, your own overrides), and
-- how much it beats what you have on.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Bis")
local Shell = ns.Shell
local ui = Shell.ui

local MAX_LEVEL = 60
local unpack = unpack or table.unpack
local ICON_UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"

local CODES = {
	sp = "sp", sh = "shadow", fi = "fire", cr = "crit", hi = "hit", ha = "haste",
	["in"] = "int", st = "stam", spi = "spirit", mp5 = "mp5", pen = "pen", dps = "wand",
}
local RATING = { crit = true, hit = true, haste = true }
local QUALITY = {
	[0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000",
}

-- Rows of the page: label, data slot, which of the top picks, worn slots.
local ROWS = {
	{ "Head", "head", 1, { 1 } }, { "Neck", "neck", 1, { 2 } },
	{ "Shoulders", "shoulder", 1, { 3 } }, { "Back", "back", 1, { 15 } },
	{ "Chest", "chest", 1, { 5 } }, { "Wrists", "wrist", 1, { 9 } },
	{ "Hands", "hands", 1, { 10 } }, { "Waist", "waist", 1, { 6 } },
	{ "Legs", "legs", 1, { 7 } }, { "Feet", "feet", 1, { 8 } },
	{ "Ring", "finger", 1, { 11, 12 } }, { "Ring", "finger", 2, { 11, 12 } },
	{ "Trinket", "trinket", 1, { 13, 14 } }, { "Trinket", "trinket", 2, { 13, 14 } },
	{ "Main hand", "mainhand", 1, { 16 } }, { "Off hand", "offhand", 1, { 17 } },
	{ "Wand", "wand", 1, { 18 } },
}
M.ROWS = ROWS

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local items -- parsed BIS_ITEMS

local function ParseStats(text)
	local stats = {}
	for token in text:gmatch("%S+") do
		local code, value
		if token:sub(1, 3) == "mp5" then
			code, value = "mp5", tonumber(token:sub(4))
		else
			code, value = token:match("^(%a+)([%d%.]+)$")
			value = tonumber(value)
		end
		if CODES[code] and value then stats[CODES[code]] = value end
	end
	return stats
end

local function Items()
	if items then return items end
	items = {}
	for _, e in ipairs(ns.BIS_ITEMS or {}) do
		items[#items + 1] = {
			id = e[1], name = e[2], quality = e[3], slot = e[4], req = e[5],
			raw = ParseStats(e[6]), source = e[7], tag = e[8],
		}
	end
	return items
end

---------------------------------------------------------------------------
-- Scoring
---------------------------------------------------------------------------

function M:Level()
	local mine = C.Number(UnitLevel, "player") or MAX_LEVEL
	local lvl = ns.db.bisLevel
	if not lvl or lvl == mine then return mine, true end
	return lvl, false
end

local function PerPct(stat, mine)
	-- Your own level: what the game says. Another level: the known Forever rates.
	if mine then return ns.Weights:RatingPerPct(stat) end
	return ns.RATING_PER_PCT[stat]
end

-- Raw item stats (ratings) to the percent stats the weights use.
local function Convert(raw, mine)
	local out = {}
	for stat, v in pairs(raw) do
		if RATING[stat] then
			local per = PerPct(stat, mine)
			out[stat] = (per and per > 0) and v / per or 0
		else
			out[stat] = v
		end
	end
	return out
end

local function Allowed(it, level)
	if it.req > level then return false end
	if it.tag == "P" then return ns.db.bisPvP end
	if it.tag == "R" or it.tag == "E" then return ns.db.bisRaid end
	return true
end

-- Every allowed item of a slot, best first: { item, score }.
local function Ranked(slot, level, mine)
	local list = {}
	for _, it in ipairs(Items()) do
		if it.slot == slot and Allowed(it, level) then
			local s = ns.Weights:ScoreStats(Convert(it.raw, mine), slot == "wand", level)
			if s and s > 0 then list[#list + 1] = { item = it, score = s } end
		end
	end
	table.sort(list, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.item.id < b.item.id
	end)
	-- the same item can't be worn twice (unique rings and trinkets)
	local seen, out = {}, {}
	for _, r in ipairs(list) do
		if not seen[r.item.name] then
			seen[r.item.name] = true
			out[#out + 1] = r
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Set bonuses (SetData.lua). A set's pieces go in when the bonus they earn
-- beats what the pieces give up against the best single items for those
-- slots. Pieces BisData doesn't have are read from the game (stats, slot,
-- level), so the first look may come before the game has loaded them.
---------------------------------------------------------------------------

local EQUIP = {
	INVTYPE_HEAD = "head", INVTYPE_NECK = "neck", INVTYPE_SHOULDER = "shoulder", INVTYPE_CLOAK = "back",
	INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_WRIST = "wrist", INVTYPE_HAND = "hands",
	INVTYPE_WAIST = "waist", INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet", INVTYPE_FINGER = "finger",
	INVTYPE_TRINKET = "trinket",
}
local SET_SLOTS = { head = true, neck = true, shoulder = true, back = true, chest = true, wrist = true,
	hands = true, waist = true, legs = true, feet = true, finger = true, trinket = true }
local SP_PER_DMG_PCT = 9 -- spell power worth 1% more damage, at level 60

local byID, setsOf, gameItems
local function Index()
	if byID then return end
	byID, setsOf, gameItems = {}, {}, {}
	for _, it in ipairs(Items()) do byID[it.id] = it end
	for _, set in ipairs(ns.BIS_SETS or {}) do
		if set.level and set.match then
			for _, it in ipairs(Items()) do
				if it.name:find(set.match) and it.req < set.level then
					it.req = set.level
					it.source = it.source .. " (level " .. set.level .. " quest line)"
				end
			end
		end
	end
	for _, set in ipairs(ns.BIS_SETS or {}) do
		for _, id in ipairs(set.pieces) do
			setsOf[id] = setsOf[id] or {}
			table.insert(setsOf[id], set)
			-- a set only obtainable at some level (quest line): its pieces too
			if set.level and byID[id] and byID[id].req < set.level then
				byID[id].req = set.level
				byID[id].source = byID[id].source .. " (level " .. set.level .. " quest line)"
			end
		end
	end
end

-- A set piece as an item: from BisData, or from the game.
local function Piece(id, set)
	Index()
	if byID[id] then return byID[id] end
	local it = gameItems[id]
	if it then return it end
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local ok, name, link, quality, _, minLevel, _, _, _, equipLoc = pcall(fn, id)
	if not ok or not name or C.IsSecret(name) then
		PalTip.Ask(id)
		return nil
	end
	local stats = ns.Weights:Stats(link)
	if not stats then return nil end
	it = { id = id, name = name, quality = quality or 4, slot = EQUIP[equipLoc], req = minLevel or 1,
		stats = stats, source = set.name .. " (set piece)", tag = set.tag, fromGame = true }
	if set.level and it.req < set.level then it.req = set.level end
	gameItems[id] = it
	return it
end

local function ItemScore(it, level, mine)
	local stats = it.stats or Convert(it.raw, mine)
	return ns.Weights:ScoreStats(stats, it.slot == "wand", level) or 0
end

-- Score of a set's bonuses with n pieces on.
local function BonusScore(set, n, level)
	local total = 0
	for _, b in ipairs(set.bonus) do
		if b.n <= n and next(b.s) then
			local st = {}
			for k, v in pairs(b.s) do
				if k == "dmg" then st.sp = (st.sp or 0) + v * SP_PER_DMG_PCT * math.min(level, MAX_LEVEL) / MAX_LEVEL
				else st[k] = (st[k] or 0) + v end
			end
			total = total + (ns.Weights:ScoreStats(st, false, level) or 0)
		end
	end
	return total
end
M.BonusScore = BonusScore
M.Piece = function(_, id, set) return Piece(id, set) end

-- Puts the worthwhile set pieces at the top of their slots' lists.
local function ApplySets(picks, level, mine)
	local used, chosen = {}, {}
	for _ = 1, 4 do -- at most a few sets fit at once
		local best
		for _, set in ipairs(ns.BIS_SETS or {}) do
			local bySlot = {}
			if chosen[set] then set = { pieces = {}, bonus = {} } end
			for _, id in ipairs(set.pieces) do
				local it = Piece(id, set)
				if it and it.slot and SET_SLOTS[it.slot] and not used[it.slot] and Allowed(it, level) then
					local ps = ItemScore(it, level, mine)
					if not bySlot[it.slot] or ps > bySlot[it.slot].ps then bySlot[it.slot] = { it = it, ps = ps } end
				end
			end
			local cand = {}
			for slot, c in pairs(bySlot) do
				local list = picks[slot] or {}
				-- a set ring or trinket takes the place of the weaker of the two
				local base = (slot == "finger" or slot == "trinket") and (list[2] or list[1]) or list[1]
				c.slot, c.loss = slot, (base and base.score or 0) - c.ps
				if base and base.item.id == c.it.id then c.loss = 0 end
				cand[#cand + 1] = c
			end
			table.sort(cand, function(a, b) return a.loss < b.loss end)
			local lost = 0
			for n = 1, #cand do
				lost = lost + cand[n].loss
				local bonus = n >= 2 and BonusScore(set, n, level) or 0
				local net = bonus - lost
				if bonus > 0 and net > 0.05 and (not best or net > best.net) then
					best = { set = set, n = n, bonus = bonus, net = net, cand = { unpack(cand, 1, n) } }
				end
			end
		end
		if not best then break end
		chosen[best.set] = true
		for _, c in ipairs(best.cand) do
			used[c.slot] = true
			local list = picks[c.slot] or {}
			for i = #list, 1, -1 do
				if list[i].item.id == c.it.id or list[i].item.name == c.it.name then table.remove(list, i) end
			end
			table.insert(list, 1, { item = c.it, score = c.ps + best.bonus / best.n, own = c.ps,
				set = best.set, setN = best.n, setBonus = best.bonus })
			picks[c.slot] = list
		end
		picks.sets = picks.sets or {}
		table.insert(picks.sets, { set = best.set, n = best.n, bonus = best.bonus, net = best.net })
	end
end

-- Worn set pieces get their share of the bonus you have on now.
local wornShare, wornKey
local function WornShares(level)
	local key = level .. ":" .. tostring(GetTime and GetTime() or 0)
	if wornKey == key then return wornShare end
	Index()
	wornKey, wornShare = key, {}
	local count, ids = {}, {}
	for slot = 1, 19 do
		local ok, link = pcall(GetInventoryItemLink, "player", slot)
		local id = ok and type(link) == "string" and not C.IsSecret(link) and tonumber(link:match("item:(%d+)"))
		if id and setsOf[id] then
			ids[#ids + 1] = id
			for _, set in ipairs(setsOf[id]) do count[set] = (count[set] or 0) + 1 end
		end
	end
	for _, id in ipairs(ids) do
		for _, set in ipairs(setsOf[id]) do
			local n = count[set]
			if n >= 2 then wornShare[id] = (wornShare[id] or 0) + BonusScore(set, n, level) / n end
		end
	end
	return wornShare
end

-- The picks for a level: slot -> ranked list. "mainhand" is the best
-- two-hander or one-hander, and "offhand" is empty when a two-hander wins.
function M:Compute(level)
	local mine
	if level then
		mine = level == (C.Number(UnitLevel, "player") or MAX_LEVEL)
	else
		level, mine = self:Level()
	end
	Index() -- applies set level limits before ranking
	local picks = {}
	for _, slot in ipairs({ "head", "neck", "shoulder", "back", "chest", "wrist", "hands",
		"waist", "legs", "feet", "finger", "trinket", "wand" }) do
		picks[slot] = Ranked(slot, level, mine)
	end
	local one, off, two = Ranked("onehand", level, mine), Ranked("offhand", level, mine), Ranked("twohand", level, mine)
	local pair = (one[1] and one[1].score or 0) + (off[1] and off[1].score or 0)
	local twoScore = two[1] and two[1].score or 0
	if twoScore > pair then
		picks.mainhand, picks.offhand, picks.twoHander = two, {}, true
	else
		picks.mainhand, picks.offhand = one, off
	end
	local ok, err = pcall(ApplySets, picks, level, mine)
	if not ok and ns.Report then ns:Report("Best in slot sets", err) end
	picks.level, picks.mine = level, mine
	return picks
end

local function ItemID(link)
	return link and tonumber(link:match("item:(%d+)"))
end

-- What you have on in a slot: score (at the page's level), item ID, link.
local function Worn(slot, level)
	local ok, link = pcall(GetInventoryItemLink, "player", slot)
	if not ok or type(link) ~= "string" or C.IsSecret(link) then return 0, nil end
	local stats = ns.Weights:Stats(link)
	local s = stats and ns.Weights:ScoreStats(stats, slot == 18, level) or 0
	local id = ItemID(link)
	local okS, shares = pcall(WornShares, level)
	if okS and id and shares[id] then s = (s or 0) + shares[id] end
	return s or 0, id, link
end
M.Worn = Worn

-- For one page row: the pick, its score, what you wear there, and its score.
-- Rings and trinkets: the better pick is set against your better one.
function M:Row(picks, row)
	local slot, n, slots = row[2], row[3], row[4]
	local pick = picks[slot] and picks[slot][n]
	local worn = {}
	for _, s in ipairs(slots) do
		local score, id, link = Worn(s, picks.level)
		worn[#worn + 1] = { score = score, id = id, link = link }
	end
	if slot == "mainhand" and picks.twoHander then
		-- a two-hander replaces both hands
		local off = Worn(17, picks.level)
		worn[1].score = worn[1].score + off
	end
	table.sort(worn, function(a, b) return a.score > b.score end)
	local w = worn[n] or worn[1]
	local isWorn = false
	if pick then
		for _, x in ipairs(worn) do
			if x.id == pick.item.id then isWorn = true end
		end
	end
	return pick, w, isWorn
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------

local function Icon(id)
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local ok, icon = false, nil
	if fn then ok, icon = pcall(fn, id) end
	if not (ok and icon) and GetItemInfoInstant then
		local ok2, _, _, _, _, tex = pcall(GetItemInfoInstant, id)
		if ok2 then icon = tex end
	end
	return icon or ICON_UNKNOWN
end

local function Fmt(v)
	if v >= 100 then return ("%d"):format(math.floor(v + 0.5)) end
	return ("%.1f"):format(v)
end

local SOURCE_TAG = { P = "PvP", R = "Raid", E = "Endgame" }

local function ShowTip(rowFrame)
	local d = rowFrame.data
	if not d or not d.pick then return end
	local it = d.pick.item
	GameTooltip:SetOwner(rowFrame, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then
		GameTooltip:SetItemByID(it.id)
	else
		GameTooltip:SetHyperlink("item:" .. it.id)
	end
	GameTooltip:AddLine(" ")
	if ns.Kit and ns.Kit.TipHead then
		ns.Kit.TipHead(GameTooltip, "WarlockPal best in slot")
	else
		GameTooltip:AddLine("WarlockPal best in slot", 1, 0.82, 0)
	end
	GameTooltip:AddLine("Where: " .. it.source .. (SOURCE_TAG[it.tag] and (" (" .. SOURCE_TAG[it.tag] .. ")") or ""), 1, 1, 1, true)
	GameTooltip:AddLine(("Score %s at level %d, needs level %d"):format(Fmt(d.pick.score), d.level, it.req), 0.8, 0.8, 0.8)
	if d.pick.set then
		local set, est = d.pick.set, false
		GameTooltip:AddLine(("Part of %s: picked with %d pieces for their set bonus (+%s, shared by the pieces; this one alone %s)"):format(
			set.name, d.pick.setN, Fmt(d.pick.setBonus), Fmt(d.pick.own or 0)), 0.2, 1, 0.6, true)
		for _, b in ipairs(set.bonus) do
			local on = b.n <= d.pick.setN
			if b.est then est = true end
			GameTooltip:AddLine(("  (%d) %s%s"):format(b.n, b.text, b.est and " *" or ""), on and 0.2 or 0.5, on and 1 or 0.5, on and 0.6 or 0.5, true)
		end
		if est then GameTooltip:AddLine("  * an effect, scored as an estimate", 0.6, 0.6, 0.6) end
	end
	if d.worn and d.worn.link then
		GameTooltip:AddLine(("You wear: %s (%s)"):format(d.worn.link, Fmt(d.worn.score)), 0.8, 0.8, 0.8)
	end
	if ns.BisNote and not d.isWorn then
		local on = ns.BisNote.Has(it)
		GameTooltip:AddLine(on and "On your NotePal list. Alt+click to take it off." or ns.BisNote.HINT, 0.5, 0.8, 1, true)
	end
	if d.alts and #d.alts > 0 then
		GameTooltip:AddLine("Next best:", 0.8, 0.8, 0.8)
		for _, a in ipairs(d.alts) do
			GameTooltip:AddDoubleLine(("|cff%s%s|r  (lvl %d)"):format(QUALITY[a.item.quality] or "ffffff", a.item.name, a.item.req),
				Fmt(a.score), 1, 1, 1, 0.8, 0.8, 0.8)
		end
	end
	GameTooltip:Show()
end

local function BuildRow(f, i, y)
	local r = CreateFrame("Button", nil, f)
	r:SetSize(470, 22)
	r:SetPoint("TOPLEFT", 4, y)
	r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	r.label = ui.Label(r, "", "GameFontNormalSmall")
	r.label:SetPoint("LEFT", 4, 0)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(20, 20)
	r.icon:SetPoint("LEFT", 68, 0)
	r.name = ui.Label(r, "", "GameFontHighlightSmall")
	r.name:SetPoint("LEFT", 92, 0)
	r.name:SetWidth(250)
	r.name:SetWordWrap(false)
	r.score = ui.Label(r, "", "GameFontHighlightSmall")
	r.score:SetPoint("LEFT", 346, 0)
	r.score:SetWidth(44)
	r.score:SetJustifyH("RIGHT")
	r.delta = ui.Label(r, "", "GameFontHighlightSmall")
	r.delta:SetPoint("LEFT", 400, 0)
	r.delta:SetWidth(66)
	r:SetScript("OnEnter", ShowTip)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	r:RegisterForClicks("LeftButtonUp")
	r:SetScript("OnClick", function(self)
		-- shift-click puts the item in chat, like a bag item
		local d = self.data
		if d and d.pick and ns.BisNote and ns.BisNote.Click(d.pick) then
			if self:IsMouseOver() then ShowTip(self) end
			return
		end
		if d and d.pick and IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink and GetItemInfo then
			local _, link = GetItemInfo(d.pick.item.id)
			if link then ChatEdit_InsertLink(link) end
		end
	end)
	return r
end

function M:Render(rowsUI, info)
	local picks = self:Compute()
	for i, row in ipairs(ROWS) do
		local r = rowsUI[i]
		local pick, worn, isWorn = self:Row(picks, row)
		local alts = {}
		local list = picks[row[2]] or {}
		for k = row[3] + 1, math.min(#list, row[3] + 3) do alts[#alts + 1] = list[k] end
		r.data = { pick = pick, worn = worn, isWorn = isWorn, level = picks.level, alts = alts }
		r.label:SetText(row[1])
		if pick then
			local it = pick.item
			r.icon:SetTexture(Icon(it.id))
			r.icon:Show()
			r.name:SetText(("|cff%s%s|r%s"):format(QUALITY[it.quality] or "ffffff", it.name, pick.set and "  |cff33ff99(set)|r" or ""))
			r.score:SetText(Fmt(pick.score))
			local d = pick.score - (worn and worn.score or 0)
			if isWorn then
				r.delta:SetText("|cff33ff33worn|r")
			elseif d > 0.05 then
				r.delta:SetText(("|cff33ff33+%s|r"):format(Fmt(d)))
			else
				r.delta:SetText("|cff888888ok|r")
			end
		else
			r.icon:Hide()
			r.name:SetText(row[2] == "offhand" and picks.twoHander and "|cff888888(two-hander above)|r"
				or "|cff888888nothing at this level|r")
			r.score:SetText("")
			r.delta:SetText("")
		end
	end
	info:SetText(("Level %d%s, scored with %s weights"):format(picks.level,
		picks.mine and " (yours)" or "", ns.PROFILES[ns.Weights:Profile()].label
		.. ((ns.Weights:Weight("stam", nil, picks.level) ~= ns.Weights:Weight("stam", nil, MAX_LEVEL)) and ", leveling" or "")))
end

M.ShowTip, M.Icon, M.Fmt, M.QUALITY = ShowTip, Icon, Fmt, QUALITY

-- What to show beside each worn slot on the character sheet:
-- inventory slot -> { pick, worn, isWorn, alts, level } (pick nil = nothing).
-- Rings and trinkets: the better pick goes on the slot holding your better
-- one, the second pick on the other.
function M:SlotInfo(picks)
	picks = picks or self:Compute()
	local out = {}
	for _, row in ipairs(ROWS) do
		local pick, worn, isWorn = self:Row(picks, row)
		local list = picks[row[2]] or {}
		local alts = {}
		for k = row[3] + 1, math.min(#list, row[3] + 3) do alts[#alts + 1] = list[k] end
		local slots = row[4]
		local slot = slots[1]
		if #slots > 1 then
			local order = { slots[1], slots[2] }
			local a, b = Worn(slots[1], picks.level), Worn(slots[2], picks.level)
			if b > a then order = { slots[2], slots[1] } end
			slot = order[row[3]]
		end
		out[slot] = { pick = pick, worn = worn, isWorn = isWorn, alts = alts, level = picks.level,
			twoHander = row[2] == "offhand" and picks.twoHander or nil }
	end
	return out, picks
end

-- The ranked list with its level arrows and PvP/Raid boxes, built into any
-- frame (the options page and the character sheet's Best in slot tab).
local views = {}

function M:BuildList(f, y)
	local view = {}
	local function redraw()
		local level, mine = M:Level()
		view.lvl:SetText(("Level %d"):format(level))
		view.mineBtn:SetEnabled(not mine)
		view.pvp:SetChecked(ns.db.bisPvP and true or false)
		view.raid:SetChecked(ns.db.bisRaid and true or false)
		if view.rows[1]:IsVisible() then M:Render(view.rows, view.info) end
	end
	view.redraw = redraw
	local function setLevel(v)
		local mine = C.Number(UnitLevel, "player") or MAX_LEVEL
		v = math.max(1, math.min(MAX_LEVEL, v))
		ns.db.bisLevel = (v ~= mine) and v or nil
		M:RedrawAll()
	end
	local down = ui.Button(f, "<", 24, function() setLevel(M:Level() - 1) end)
	down:SetPoint("TOPLEFT", 8, y)
	view.lvl = ui.Label(f, "", "GameFontNormal")
	view.lvl:SetPoint("LEFT", down, "RIGHT", 6, 0)
	view.lvl:SetWidth(64)
	view.lvl:SetJustifyH("CENTER")
	local up = ui.Button(f, ">", 24, function() setLevel(M:Level() + 1) end)
	up:SetPoint("LEFT", view.lvl, "RIGHT", 6, 0)
	view.mineBtn = ui.Button(f, "My level", 70, function() ns.db.bisLevel = nil; M:RedrawAll() end)
	view.mineBtn:SetPoint("LEFT", up, "RIGHT", 6, 0)
	view.pvp = ui.Check(f, "PvP", 240, y + 1, function() return ns.db.bisPvP end,
		function(v) ns.db.bisPvP = v; M:RedrawAll() end, "Include PvP rank vendor gear.")
	view.raid = ui.Check(f, "Raid", 300, y + 1, function() return ns.db.bisRaid end,
		function(v) ns.db.bisRaid = v; M:RedrawAll() end, "Include raid gear and the level 60 Heretic set.")
	view.info = ui.Note(f, "", 8, y - 28, 460)
	ui.Note(f, "Slot", 8, y - 46, 60)
	ui.Note(f, "Item", 96, y - 46, 200)
	local h3 = ui.Note(f, "Score", 350, y - 46, 44)
	h3:SetJustifyH("RIGHT")
	ui.Note(f, "vs worn", 404, y - 46, 66)
	view.rows = {}
	for i = 1, #ROWS do view.rows[i] = BuildRow(f, i, y - 62 - (i - 1) * 23) end
	views[#views + 1] = view
	if not M.rowsUI then M.rowsUI, M.info = view.rows, view.info end
	ui.OnRefresh(redraw)
	f:HookScript("OnShow", redraw)
	return view
end

function M:RedrawAll()
	for _, v in ipairs(views) do v.redraw() end
	if self.OnChanged then pcall(self.OnChanged) end
end

Shell:AddPage({
	key = "bis", label = "Best in slot", order = 11,
	desc = "The best warlock item for each slot at a level, scored with the Item scores weights. Hover a row for the item and where it drops, shift-click to link it. The character sheet shows these beside your gear too.",
	build = function(f) M:BuildList(f, -58) end,
})

-- Redraw when your gear or level changes while a list is open.
function M:Redraw()
	for _, v in ipairs(views) do
		if v.rows[1]:IsVisible() then M:Render(v.rows, v.info) end
	end
	if self.OnChanged then pcall(self.OnChanged) end
end

local pending
local function Soon()
	if pending then return end
	pending = true
	local function go() pending = false; M:Redraw() end
	if C_Timer and C_Timer.After then C_Timer.After(0.3, go) else go() end
end
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED" }) do
	ns:On(e, function(event, _, ok)
		if event == "GET_ITEM_INFO_RECEIVED" and PalTip.Failed(ok) then return end -- nothing new to show
		if event ~= "GET_ITEM_INFO_RECEIVED" then ns.Weights:Changed() end
		Soon()
	end)
end
