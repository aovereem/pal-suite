-- Every item tooltip: who drops the item best, where they are, and the chance.
-- One line for the best source; hold Shift for the next ones.
local _, ns = ...
local U = ns.U
local T = {}
ns.Tooltip = T

local function S() return ns.db and ns.db.settings or {} end

-- "u639:20:q:n43" -> { kind = "u", id = 639, pct = 20, quest = true, seen = 43 }
-- "w10-25:0.01"   -> { kind = "w", lo = 10, hi = 25, pct = 0.01 }
local cache = {}
function T.ClearCache() cache = {} end
function T.Sources(id)
	local c = cache[id]
	if c ~= nil then return c or nil end
	local raw = ns.items and ns.items[id]
	if not raw then cache[id] = false; return nil end
	local list = {}
	for part in raw:gmatch("[^;]+") do
		local kind = part:sub(1, 1)
		local s
		if kind == "w" then
			local lo, hi, pct = part:match("^w(%d+)%-(%d+):([%d%.e%-]+)")
			s = { kind = "w", lo = tonumber(lo), hi = tonumber(hi), pct = tonumber(pct) }
		else
			local sid, pct, rest = part:match("^%a(%d+):([%d%.e%-]+)(.*)$")
			s = { kind = kind, id = tonumber(sid), pct = tonumber(pct) }
			s.quest = rest:find(":q", 1, true) ~= nil
			s.seen = tonumber(rest:match(":n(%d+)"))
			-- seen dropping, chance unknown: your guild's pooled kills may know it
			if s.pct and s.pct < 0 and kind == "u" and ns.GuildLoot then
				local c, k = ns.GuildLoot.Chance(s.id, id)
				if c then s.pct, s.seen, s.guild = c, k, true end
			end
		end
		if s and s.pct then list[#list + 1] = s end
		if s and s.guild then list.guild = true end
	end
	if list.guild then table.sort(list, function(a, b) return a.pct > b.pct end) end
	cache[id] = list
	return list
end

local function ZoneName(z)
	if not z or z == "" then return nil end
	local map = z:match("^m(%d+)$")
	if map then
		local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(tonumber(map))
		return info and info.name
	end
	return ns.zones and ns.zones[tonumber(z)]
end

local RANK = { e = "elite", R = "elite", b = "elite", r = "rare" }

-- name, place ("The Deadmines, level 21 elite") for one source
function T.Describe(s)
	if s.kind == "u" then
		local raw = ns.npcs and ns.npcs[s.id]
		if not raw then return "creature " .. s.id end
		local name, z, lv, rk = raw:match("^([^|]*)|([^|]*)|([^|]*)|([^|]*)$")
		local bits = {}
		local zone = ZoneName(z)
		if zone then bits[#bits + 1] = zone end
		if lv and lv ~= "" then
			local lo, hi = lv:match("(%d+)%-(%d+)")
			local l = (lo == hi) and lo or lv
			bits[#bits + 1] = "level " .. l .. (RANK[rk] and (" " .. RANK[rk]) or "")
		elseif RANK[rk] then
			bits[#bits + 1] = RANK[rk]
		end
		return name or ("creature " .. s.id), table.concat(bits, ", ")
	elseif s.kind == "o" then
		local raw = ns.objects and ns.objects[s.id]
		local name, z = (raw or ""):match("^([^|]*)|([^|]*)$")
		return name or ("object " .. s.id), ZoneName(z) or ""
	elseif s.kind == "e" then
		return (ns.encounters and ns.encounters[s.id]) or "a boss", "dungeon boss"
	elseif s.kind == "w" then
		return "Any creature", (s.lo == s.hi) and ("level " .. s.lo) or ("levels " .. s.lo .. "-" .. s.hi)
	end
	return "?", ""
end

function T.Pct(p)
	if p < 0 then return "chance unknown" end -- seen dropping on Forever, chance not known yet
	if p >= 99.95 then return "100%" end
	if p >= 10 then return ("%d%%"):format(math.floor(p + 0.5)) end
	if p >= 1 then return ("%.1f%%"):format(p) end
	if p >= 0.01 then return ("%.2f%%"):format(p) end
	if p >= 0.001 then return ("%.3f%%"):format(p) end
	return "<0.001%"
end

-- A small picture for the kind of source: creature, elite/boss, chest or node, world drop.
local PIC = {
	u = "Interface\\Icons\\Ability_Hunter_Pet_Wolf",
	elite = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
	o = "Interface\\Icons\\INV_Box_01",
	e = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
	w = "Interface\\Icons\\INV_Misc_Map_01",
}
local QUEST = "|TInterface\\GossipFrame\\AvailableQuestIcon:0|t"

function T.Pic(s)
	if s.kind == "u" then
		local raw = ns.npcs and ns.npcs[s.id]
		local rk = raw and raw:match("|([^|]*)$")
		if rk and RANK[rk] then return PIC.elite end
	end
	return PIC[s.kind] or PIC.u
end

-- left: picture, name, place; right: the chance, in a column. With Shift, how
-- many kills players logged sits in its own column left of it.
local function Line(tip, s, shift, seenW, pctW)
	local name, place = T.Describe(s)
	local left = ns.Kit.Tex(T.Pic(s), 0) .. " " .. name
	if place ~= "" then left = left .. " |cff808080" .. place .. "|r" end
	if s.quest then left = left .. " " .. QUEST end
	local right = "|cffffd100" .. PalTip.Pad(T.Pct(s.pct), pctW) .. "|r"
	if shift and seenW then
		right = "|cff808080" .. PalTip.Pad(T.Seen(s), seenW) .. "|r  " .. right
	end
	tip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
end

function T.Seen(s)
	if not s.seen then return "" end
	return ("%d %s"):format(s.seen, s.kind == "o" and "opened" or (s.guild and "guild kills" or "kills"))
end

function T.Fill(tip, id)
	if not id or not ns.db or tip.dropPalFor == id then return end -- some tooltips fire twice
	local set = S()
	if set.tip == false then return end
	tip.dropPalFor = id
	local list = T.Sources(id)
	if not list or #list == 0 then return end
	local shown = {}
	for _, s in ipairs(list) do
		if s.kind == "w" then
			if set.world ~= false then shown[#shown + 1] = s end
		elseif not (s.quest and set.quest == false) then
			shown[#shown + 1] = s
		end
	end
	if #shown == 0 then return end
	local more = PalTip.Shift()
	local max = (more or set.many) and 4 or 1
	local count = math.min(max, #shown)
	local pcts, seens, anySeen = {}, {}, false
	for i = 1, math.min(4, #shown) do
		pcts[#pcts + 1] = T.Pct(shown[i].pct)
		seens[#seens + 1] = T.Seen(shown[i])
		if shown[i].seen then anySeen = true end
	end
	local pctW = PalTip.MaxWidth(pcts)
	local seenW = anySeen and (PalTip.MaxWidth(seens) or 1) or nil
	-- More behind Shift: the next sources, and how many kills players logged.
	if not more and set.shiftHint ~= false and (#shown > max or anySeen) then
		PalTip.More(tip, #shown > max and ("%d more drop%s"):format(math.min(#shown, 4) - max, math.min(#shown, 4) - max == 1 and "" or "s") or "drop details")
	end
	ns.Kit.TipHead(tip, (#shown > 1 and max > 1) and "Drops from" or "Best drop")
	for i = 1, count do Line(tip, shown[i], more, seenW, pctW) end
	tip:Show()
end

local function OnItem(tip, data)
	local id = data and data.id
	if not id and tip.GetItem then
		local _, link = tip:GetItem()
		id = link and tonumber(link:match("item:(%d+)"))
	end
	U.Guard("the item tooltip", T.Fill, tip, id)
end

function T.Init()
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
			if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", function(self) OnItem(self, nil) end) end
		end
	end
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.dropPalFor = nil end) end
	end
	PalTip.Track("dropPalFor")
end
