-- Item scores on tooltips: each item's stats times the warlock stat weights
-- for your spec (ns.PROFILES), and how it compares to what you have on.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Weights", "gear")

local floor = math.floor

---------------------------------------------------------------------------
-- Spec / profile
---------------------------------------------------------------------------

local SPEC_BY_TAB = { "affliction", "demonology", "destruction" }
local SPEC_BY_NAME = { Affliction = "affliction", Demonology = "demonology", Destruction = "destruction" }

local specCache

-- Talent tree with the most points, or nil. Handles both the classic return
-- order (name, icon, points) and the newer one (id, name, desc, icon, points).
local function DetectTalentSpec()
	if not GetTalentTabInfo then return nil end
	local best, bestPoints = nil, 0
	for i = 1, 3 do
		local r = { pcall(GetTalentTabInfo, i) }
		if r[1] then
			local name, points
			if type(r[2]) == "number" and type(r[3]) == "string" then
				name, points = r[3], r[6]
			else
				name, points = r[2], r[4]
			end
			if C.IsSecret(points) or type(points) ~= "number" then points = 0 end
			if points > bestPoints then
				bestPoints = points
				best = (not C.IsSecret(name) and SPEC_BY_NAME[name]) or SPEC_BY_TAB[i]
			end
		end
	end
	return best
end

function M:Profile()
	local p = ns.db.profile
	if p ~= "auto" and ns.PROFILES[p] then return p end
	if not specCache then
		-- your talents decide; before you have any, the general leveling set
		specCache = DetectTalentSpec() or (M:IsLeveling() and "leveling") or "affliction"
	end
	return specCache
end

function M:IsLeveling()
	if ns.db.levelingAdjust == false then return false end
	local level = C.Number(UnitLevel, "player") or 60
	local maxLevel = (GetMaxPlayerLevel and C.Number(GetMaxPlayerLevel)) or 60
	return level < maxLevel
end

-- True when the leveling adjustments apply on top of this profile.
local function Adjusted(profile)
	return profile ~= "leveling" and profile ~= "pvp" and M:IsLeveling()
end

function M:ProfileLabel()
	local p = self:Profile()
	return ns.PROFILES[p].label .. (Adjusted(p) and ", leveling" or "")
end

-- level: score as if you were that level (the Best in slot page); default yours.
function M:Weight(stat, profile, level)
	profile = profile or self:Profile()
	local over = ns.db.weights[profile]
	if over and over[stat] ~= nil then return over[stat] end
	local adjusted
	if level then
		local maxLevel = (GetMaxPlayerLevel and C.Number(GetMaxPlayerLevel)) or 60
		adjusted = profile ~= "leveling" and profile ~= "pvp" and ns.db.levelingAdjust ~= false and level < maxLevel
	else
		adjusted = Adjusted(profile)
	end
	if adjusted and ns.LEVELING_ADJUST[stat] then return ns.LEVELING_ADJUST[stat] end
	return ns.PROFILES[profile].w[stat] or 0
end

---------------------------------------------------------------------------
-- Rating -> percent, and how much hit you still need
---------------------------------------------------------------------------

local ratingPerPct, hitFromGear = {}, nil

local function RatingPerPct(stat)
	if ratingPerPct[stat] then return ratingPerPct[stat] end
	local per = ns.RATING_PER_PCT[stat]
	local cr = ns.CR[stat]
	if GetCombatRating and GetCombatRatingBonus and cr then
		local rating = C.Number(GetCombatRating, cr)
		local bonus = C.Number(GetCombatRatingBonus, cr)
		if rating and bonus and rating > 0 and bonus > 0 then per = rating / bonus end
	end
	ratingPerPct[stat] = per
	return per
end

M.RatingPerPct = function(_, stat) return RatingPerPct(stat) end

local function HitFromGear()
	if hitFromGear == nil then
		hitFromGear = C.Number(GetSpellHitModifier) or false
		-- Some clients answer as a fraction (0.03 = 3%).
		if hitFromGear and hitFromGear > 0 and hitFromGear < 1 then hitFromGear = hitFromGear * 100 end
	end
	return hitFromGear or 0
end

function M:Changed()
	specCache = nil
	wipe(ratingPerPct)
	hitFromGear = nil
	self.scores = {}
end

---------------------------------------------------------------------------
-- Item stats and score
---------------------------------------------------------------------------

local PCT = { crit = true, hit = true, haste = true }

local function MapStat(key)
	local s = ns.ITEM_STAT[key]
	if s then return s end
	if key:find("TAKEN") or key:find("MELEE") or key:find("RANGED") then return nil end
	if key:find("SHADOW_DAMAGE") then return "shadow" end
	if key:find("FIRE_DAMAGE") then return "fire" end
	if key:find("SPELL_DAMAGE") or key:find("SPELL_POWER") then return "sp" end
	if key:find("CRIT") then return "crit" end
	if key:find("HASTE") then return "haste" end
	if key:find("HIT") then return "hit" end
	if key:find("PENETRATION") then return "pen" end
	return nil
end

local statCache = {}

-- Our stats for an item link: { sp = 20, crit = 1, ... } (percent stats in
-- percent), or nil if the game hasn't loaded the item yet.
function M:Stats(link)
	if statCache[link] then return statCache[link] end
	local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
	if not fn then return nil end
	local ok, raw = pcall(fn, link)
	-- an empty answer means the item isn't loaded yet: don't remember it
	if not ok or type(raw) ~= "table" or next(raw) == nil then return nil end
	local out = {}
	for key, value in pairs(raw) do
		if type(key) == "string" and type(value) == "number" and not C.IsSecret(value) then
			local s = MapStat(key)
			if s then
				if PCT[s] and value > ns.PERCENT_MAX then value = value / RatingPerPct(s) end
				out[s] = (out[s] or 0) + value
			end
		end
	end
	statCache[link] = out
	return out
end

-- Score of an item link, and its per-stat parts.
function M:Score(link, isWand)
	local stats = self:Stats(link)
	if not stats then return nil end
	return self:ScoreStats(stats, isWand)
end

-- Score of a stat table like Stats() returns. level: see Weight().
function M:ScoreStats(stats, isWand, level)
	local profile = self:Profile()
	local total, parts = 0, {}
	for stat, value in pairs(stats) do
		if stat ~= "wand" or isWand then
			local w = self:Weight(stat, profile, level)
			if stat == "hit" and HitFromGear() >= ns.db.hitCap then w = 0 end
			local v = value * w
			if v ~= 0 then
				total = total + v
				parts[#parts + 1] = { stat = stat, value = value, score = v }
			end
		end
	end
	table.sort(parts, function(a, b) return a.score > b.score end)
	return total, parts
end

---------------------------------------------------------------------------
-- What a warlock can use, and what it replaces
---------------------------------------------------------------------------

local ARMOR, WEAPON = 4, 2
local ARMOR_OK = { [0] = true, [1] = true }                         -- misc (rings, trinkets...), cloth
local WEAPON_OK = { [7] = true, [10] = true, [15] = true, [19] = true } -- 1h sword, staff, dagger, wand
local WAND = 19

local SLOTS = {
	INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
	INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
	INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
	INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
	INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
	INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
	INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}

local function ItemInfo(link)
	local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not fn then return nil end
	local ok, _, _, _, equipLoc, _, classID, subclassID = pcall(fn, link)
	if not ok then return nil end
	return equipLoc, classID, subclassID
end

local function Equipped(slot)
	local ok, link = pcall(GetInventoryItemLink, "player", slot)
	if ok and type(link) == "string" and not C.IsSecret(link) then return link end
end

local function EquippedScore(slot)
	local link = Equipped(slot)
	if not link then return 0, nil end
	local _, classID, subclassID = ItemInfo(link)
	local s = M:Score(link, classID == WEAPON and subclassID == WAND)
	return s or 0, link
end
M.EquippedScore = function(_, slot) return EquippedScore(slot) end

-- Score of what this item would replace, and a label for it.
local function Replaces(link, equipLoc)
	local slots = SLOTS[equipLoc]
	if not slots then return nil end
	-- The same item as one you have on (by item ID: the "Equipped" comparison
	-- tooltip's link isn't always written the same as your slot's link).
	local id = link:match("item:(%d+)")
	for _, slot in ipairs(slots) do
		local on = Equipped(slot)
		if on and (on == link or (id and on:match("item:(%d+)") == id)) then return nil, "equipped" end
	end
	if equipLoc == "INVTYPE_2HWEAPON" then
		local mh = EquippedScore(16)
		local oh = EquippedScore(17)
		return mh + oh, "main + off hand"
	end
	if #slots == 2 then
		-- rings and trinkets replace the weaker of the two
		local a = EquippedScore(slots[1])
		local b = EquippedScore(slots[2])
		return math.min(a, b), "weaker equipped"
	end
	if slots[1] == 17 then
		-- an off-hand can't go with a two-hander; compare against the off-hand slot anyway
		return (EquippedScore(17)), "equipped"
	end
	return (EquippedScore(slots[1])), "equipped"
end

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------

local LABEL = {}
for _, s in ipairs(ns.STATS) do LABEL[s.key] = s.label end

local function Fmt(v)
	if math.abs(v) >= 10 then return ("%d"):format(floor(v + 0.5)) end
	return ("%.1f"):format(v)
end

function M:Fill(tip, link)
	if not ns.db.tooltip or not link then return end
	if tip.warlockPalFor == link then return end
	local equipLoc, classID, subclassID = ItemInfo(link)
	if not equipLoc or equipLoc == "" or not SLOTS[equipLoc] then return end
	tip.warlockPalFor = link

	if (classID == ARMOR and not ARMOR_OK[subclassID]) or (classID == WEAPON and not WEAPON_OK[subclassID]) then
		tip:AddLine("WarlockPal: warlocks can't use this", 0.5, 0.5, 0.5)
		tip:Show()
		return
	end

	local score, parts = self:Score(link, classID == WEAPON and subclassID == WAND)
	if not score then return end
	tip:AddDoubleLine(("WarlockPal (%s)"):format(self:ProfileLabel()), Fmt(score), 0.58, 0.51, 0.79, 1, 1, 1)

	local other, what = Replaces(link, equipLoc)
	if other then
		local d = score - other
		if math.abs(d) < 0.05 then
			tip:AddDoubleLine("  vs " .. what, "same", 0.6, 0.6, 0.6, 0.8, 0.8, 0.8)
		elseif d > 0 then
			local pct = other > 0 and (" (+%d%%)"):format(floor(d / other * 100 + 0.5)) or ""
			tip:AddDoubleLine("  vs " .. what, "+" .. Fmt(d) .. pct, 0.6, 0.6, 0.6, 0.2, 1, 0.2)
		else
			local pct = other > 0 and (" (%d%%)"):format(floor(d / other * 100 - 0.5)) or ""
			tip:AddDoubleLine("  vs " .. what, Fmt(d) .. pct, 0.6, 0.6, 0.6, 1, 0.3, 0.3)
		end
	elseif what then
		tip:AddLine("  (equipped)", 0.6, 0.6, 0.6)
	end

	if IsShiftKeyDown() then
		for _, p in ipairs(parts) do
			local amount = PCT[p.stat] and ("%.2g%%"):format(p.value) or Fmt(p.value)
			tip:AddDoubleLine(("    %s %s"):format(amount, LABEL[p.stat] or p.stat), Fmt(p.score),
				0.7, 0.7, 0.7, 0.8, 0.8, 0.8)
		end
		if HitFromGear() >= ns.db.hitCap then
			tip:AddLine(("    hit ignored: you have %g%% (cap %g%%)"):format(HitFromGear(), ns.db.hitCap), 0.6, 0.6, 0.6)
		end
	elseif #parts > 0 then
		tip:AddLine("    shift: breakdown", 0.45, 0.45, 0.45)
	end
	tip:Show()
end

local function OnItem(tip, data)
	if not ns.db or not tip then return end
	local link
	if tip.GetItem then
		local ok, _, l = pcall(tip.GetItem, tip)
		if ok and type(l) == "string" and not C.IsSecret(l) then link = l end
	end
	if not link and data and data.hyperlink then link = data.hyperlink end
	if not link and data and type(data.id) == "number" then link = "item:" .. data.id end
	local ok, err = pcall(M.Fill, M, tip, link)
	if not ok then ns:Report("the item tooltip", err) end
end

function M:Init()
	self.scores = {}
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
			if tip and tip.HookScript then
				tip:HookScript("OnTooltipSetItem", function(self) OnItem(self, nil) end)
			end
		end
	end
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
		if tip and tip.HookScript then
			tip:HookScript("OnTooltipCleared", function(self) self.warlockPalFor = nil end)
		end
	end
	local function changed() M:Changed() end
	for _, e in ipairs({ "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE",
		"PLAYER_EQUIPMENT_CHANGED", "COMBAT_RATING_UPDATE" }) do
		ns:On(e, changed)
	end
	-- Shift for the breakdown: redraw the tooltip when it's pressed.
	ns:On("MODIFIER_STATE_CHANGED", function()
		if GameTooltip and GameTooltip:IsShown() and GameTooltip.warlockPalFor and not InCombatLockdown() then
			local owner = GameTooltip:GetOwner()
			local onEnter = owner and owner.GetScript and owner:GetScript("OnEnter")
			local protected = owner and owner.IsProtected and owner:IsProtected()
			if onEnter and not protected and owner:IsMouseOver() then pcall(onEnter, owner) end
		end
	end)
end

---------------------------------------------------------------------------
-- /wlp weights, /wlp weight
---------------------------------------------------------------------------

function M:PrintWeights()
	local profile = self:Profile()
	ns:Print(("weights for %s%s (1 spell power = 1):"):format(self:ProfileLabel(),
		ns.db.profile == "auto" and " (auto)" or ""))
	for _, s in ipairs(ns.STATS) do
		local w = self:Weight(s.key, profile)
		local over = ns.db.weights[profile] and ns.db.weights[profile][s.key] ~= nil
		print(("  %-7s %-18s %g%s"):format(s.key, s.label, w, over and "  (yours)" or ""))
	end
	print(("  hit from gear now: %g%%, cap %g%%"):format(HitFromGear(), ns.db.hitCap))
end

function M:SetWeight(arg)
	local profile = self:Profile()
	if arg == "reset" then
		ns.db.weights[profile] = nil
		self:Changed()
		return ns:Print("weights reset for " .. ns.PROFILES[profile].label)
	end
	local stat, value = arg:match("^(%S+)%s+(%S+)$")
	value = tonumber(value)
	if not stat or not value or not LABEL[stat] then
		return ns:Print("usage: /wlp weight <stat> <value>, stats: sp shadow fire crit hit haste int stam spirit mp5 pen wand")
	end
	ns.db.weights[profile] = ns.db.weights[profile] or {}
	ns.db.weights[profile][stat] = value
	self:Changed()
	ns:Print(("%s: %s = %g"):format(ns.PROFILES[profile].label, LABEL[stat], value))
end
