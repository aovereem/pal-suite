-- Enemy tooltips: which quests a mob counts for, so you can pick the mobs
-- that help most. Hovering an enemy adds, under the game's lines:
--   Quests in your log it helps (kill it, or it drops an item you still
--   need): quest name, your progress, and the drop chance when DropPal is on.
--   Quests you haven't taken that want it ("not taken"): up to 2 names.
-- Nothing is added for mobs no quest of yours wants, finished objectives, or
-- completed quests. Dungeon mobs on Forever hide who they are, so nothing
-- shows there. Data: MobQuests.lua (tools/gen_mobs.py).
local _, ns = ...
local U = ns.U
local T = {}
ns.MobTips = T

local MAX_AVAILABLE = 2
local GOLD, DIM, WHITE, GREEN = { 1, 0.82, 0 }, { 0.7, 0.7, 0.7 }, { 1, 1, 1 }, { 0.55, 0.85, 0.45 }

local function S() return ns.db and ns.db.settings or {} end

-- "1824,7119;5146" -> { {q=1824, item=7119}, {q=5146} }, parsed once per mob
local parsed = {}
function T.Entries(npc)
	local e = parsed[npc]
	if e then return e end
	local raw = ns.mobQuests and ns.mobQuests[npc]
	if not raw then return nil end
	e = {}
	for part in raw:gmatch("[^;]+") do
		local q, item = part:match("^(%d+),?(%d*)$")
		if q then e[#e + 1] = { q = tonumber(q), item = tonumber(item) } end
	end
	parsed[npc] = e
	return e
end

-- Creature ID from a unit GUID ("Creature-0-1-2-3-<id>-<spawn>"). Forever
-- hides GUIDs in dungeons (secret values): then nil.
function T.NpcID(guid)
	if guid == nil then return nil end
	if issecretvalue and issecretvalue(guid) then return nil end
	if type(guid) ~= "string" then return nil end
	local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
	if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
	return tonumber(id)
end

function T.InLog(id)
	if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
		local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, id)
		if ok and i and i > 0 then return true end
	end
	if GetQuestLogIndexByID then
		local ok, i = pcall(GetQuestLogIndexByID, id)
		if ok and i and i > 0 then return true end
	end
	return ns.Chain.InLog(id)
end

local function Objectives(id)
	local ok, list = pcall(function() return C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id) end)
	return ok and type(list) == "table" and list or {}
end

local function Has(text, what)
	return type(text) == "string" and type(what) == "string" and what ~= "" and text:lower():find(what:lower(), 1, true) ~= nil
end

-- The log objective this mob helps with. For a drop: the one naming the
-- item. For a kill: the one naming the mob, else the only unfinished kill.
function T.Match(objs, item, mobName)
	local want = item and ns.questItems and ns.questItems[item]
	if want then
		for _, o in ipairs(objs) do if Has(o.text, want) then return o end end
		return nil
	end
	for _, o in ipairs(objs) do if Has(o.text, mobName) then return o end end
	local only
	for _, o in ipairs(objs) do
		if o.type == "monster" and not o.finished then
			if only then return nil end
			only = o
		end
	end
	return only
end

local function Progress(o)
	if not o then return nil end
	if o.numRequired and o.numRequired > 0 then return ("%d/%d"):format(o.numFulfilled or 0, o.numRequired) end
	return o.text and o.text:match("(%d+%s*/%s*%d+)")
end

-- Drop chance (0-100) of an item from this mob, from DropPal if it's on.
local chanceCache = {}
function T.Chance(item, npc)
	local api = rawget(_G, "DropPalAPI")
	if not item or type(api) ~= "table" or type(api.DroppedBy) ~= "function" then return nil end
	local byNpc = chanceCache[item]
	if not byNpc then
		byNpc = {}
		local ok, list = pcall(api.DroppedBy, item)
		if ok and type(list) == "table" then
			for _, d in ipairs(list) do if d.npc and d.pct then byNpc[d.npc] = d.pct end end
		end
		chanceCache[item] = byNpc
	end
	return byNpc[npc]
end

local function Pct(p)
	if not p then return nil end
	if p >= 10 then return ("%d%%"):format(math.floor(p + 0.5)) end
	if p >= 1 then return ("%.1f%%"):format(p) end
	return "<1%"
end

-- What to add for this mob: { {left, right, leftColor, rightColor}, ... }
function T.Lines(npc, mobName, shown)
	local entries = T.Entries(npc)
	if not entries then return {} end
	local lines, avail, seen = {}, {}, {}
	local level = ns.Chain.PlayerLevel()
	for _, e in ipairs(entries) do
		local key = e.q .. ":" .. (e.item or 0)
		local q = ns.Chain.Get(e.q)
		if q and not q.order and not seen[key] then
			seen[key] = true
			if T.InLog(e.q) then
				local o = T.Match(Objectives(e.q), e.item, mobName)
				local complete = C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(e.q)
				if not complete and not (o and o.finished) then
					local right = Progress(o)
					local pct = Pct(T.Chance(e.item, npc))
					if pct then right = right and (right .. "  " .. pct) or pct end
					if shown and shown[q.name] then
						-- the game already lists this quest: only add the drop chance
						if pct then lines[#lines + 1] = { "  Drop chance", pct, DIM, WHITE } end
					else
						lines[#lines + 1] = { q.name, right or "", GOLD, WHITE }
					end
				end
			elseif not seen[e.q] then
				local st = ns.Chain.Status(e.q, level)
				if (st == "ready" or st == "repeatable") and (S().showGrey or not ns.Chain.IsGrey(q, level)) then
					avail[#avail + 1] = q.name
				end
			end
			seen[e.q] = true
		end
	end
	for i = 1, math.min(#avail, MAX_AVAILABLE) do
		lines[#lines + 1] = { avail[i], "not taken", GREEN, DIM }
	end
	if #avail > MAX_AVAILABLE then
		lines[#lines + 1] = { ("+%d more quests not taken"):format(#avail - MAX_AVAILABLE), "", DIM, DIM }
	end
	return lines
end

-- Left-hand texts already on the tooltip (the game may list quest goals itself).
local function ShownTexts(tip)
	local shown = {}
	local name = tip.GetName and tip:GetName()
	if not name or not tip.NumLines then return shown end
	for i = 2, tip:NumLines() do
		local fs = _G[name .. "TextLeft" .. i]
		local t = fs and fs.GetText and fs:GetText()
		if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then
			shown[(t:gsub("^%s+", ""))] = true
		end
	end
	return shown
end

function T.OnUnit(tip)
	if tip ~= GameTooltip or not S().enemyTips then return end
	local _, unit = tip:GetUnit()
	-- Forever hides the unit itself in some places (secret value): then the
	-- game won't let addons ask anything about it, so add nothing.
	if not unit or (issecretvalue and issecretvalue(unit)) then return end
	local okP, isPlayer = pcall(UnitIsPlayer, unit)
	if not okP or (isPlayer and not (issecretvalue and issecretvalue(isPlayer))) then return end
	local okG, guid = pcall(UnitGUID, unit)
	if not okG then return end
	local npc = T.NpcID(guid)
	if not npc or not (ns.mobQuests and ns.mobQuests[npc]) then return end
	local okN, mobName = pcall(UnitName, unit)
	if not okN then mobName = nil end
	if issecretvalue and issecretvalue(mobName) then mobName = nil end
	local lines = T.Lines(npc, mobName, ShownTexts(tip))
	if #lines == 0 then return end
	for _, l in ipairs(lines) do
		local a, b = l[3], l[4]
		tip:AddDoubleLine(l[1], l[2], a[1], a[2], a[3], b[1], b[2], b[3])
	end
	tip:Show()
end

-- Bag items: which quests want this item and where you stand with each.
local STATUS_TEXT = { done = "completed", ready = "not taken", repeatable = "not taken (repeatable)",
	skipped = "no longer available", notforme = "not for your class or race", event = "holiday event",
	profession = "needs a profession", order = "crafting order", unknown = "quest giver unknown" }
local STILL_TO_DO = { log = true, ready = true, repeatable = true, locked = true, level = true, event = true, profession = true, unknown = true }
function T.ItemQuests(item)
	local raw = item and ns.itemQuests and ns.itemQuests[item]
	if not raw then return nil end
	local out, level = { keep = false }, ns.Chain.PlayerLevel()
	for qs in raw:gmatch("%d+") do
		local id = tonumber(qs)
		local q = ns.Chain.Get(id)
		if q then
			local st, arg
			if T.InLog(id) then st = "log" else st, arg = ns.Chain.Status(id, level) end
			if q.repeatable and (st == "done" or st == "repeatable") then
				-- repeatable quests can be done again, once what they require is done
				st = "repeatable"
				local missing
				for _, p in ipairs(q.preAll) do if not ns.Chain.IsDone(p) then missing = p break end end
				if not missing and #q.preOne > 0 then
					missing = q.preOne[1]
					for _, p in ipairs(q.preOne) do if ns.Chain.IsDone(p) then missing = nil break end end
				end
				if missing then st, arg = "locked", { missing } end
			end
			local text = STATUS_TEXT[st]
			if st == "log" then text = "in your log"
			elseif st == "level" then text = "not taken, needs level " .. tostring(arg)
			elseif st == "locked" then
				local need = type(arg) == "table" and arg[1] and ns.Chain.Get(arg[1])
				text = need and ("requires " .. need.name) or "requires another quest first"
			end
			out[#out + 1] = { id = id, name = q.name, status = st, text = text or st, repeatable = q.repeatable }
			if STILL_TO_DO[st] then out.keep = true end
		end
	end
	if #out == 0 then return nil end
	-- in your log first, then still to do, then the rest
	local rank = function(x) return x.status == "log" and 0 or STILL_TO_DO[x.status] and 1 or 2 end
	table.sort(out, function(a, b) if rank(a) ~= rank(b) then return rank(a) < rank(b) end return a.name < b.name end)
	return out
end

function T.Init()
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tip) U.Guard("enemy tooltips", T.OnUnit, tip) end)
	elseif GameTooltip and GameTooltip.HookScript then
		GameTooltip:HookScript("OnTooltipSetUnit", function(tip) U.Guard("enemy tooltips", T.OnUnit, tip) end)
	end
end
