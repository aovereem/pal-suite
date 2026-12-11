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
		end
		if s and s.pct then list[#list + 1] = s end
	end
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

local function Line(tip, s)
	local name, place = T.Describe(s)
	local left = ns.Kit.Tex(T.Pic(s), 0) .. " " .. name
	if place ~= "" then left = left .. " |cff808080" .. place .. "|r" end
	if s.quest then left = left .. " " .. QUEST end
	local right = "|cffffd100" .. T.Pct(s.pct) .. "|r"
	if s.seen then
		right = ("|cff808080%d %s|r  %s"):format(s.seen, s.kind == "o" and "opened" or "kills", right)
	end
	tip:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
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
	local more = IsShiftKeyDown and IsShiftKeyDown()
	local max = (more or set.many) and 4 or 1
	-- Never redraw the tooltip ourselves: calling a button's OnEnter from addon
	-- code taints secure action buttons. Hold Shift before hovering instead.
	local hint = (#shown > max and set.shiftHint ~= false) and ("Shift: %d more"):format(math.min(#shown, 4) - max) or ""
	ns.Kit.TipHead(tip, (#shown > 1 and max > 1) and "Drops from" or "Best drop", hint)
	for i = 1, math.min(max, #shown) do Line(tip, shown[i]) end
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
end
