p='/mnt/project-files/AddOns/MapPal/DungeonMap.lua'; s=open(p).read()
old='''function DM.OnEnterWorld()
	if not ns.db then return end
	DM.InitShare()'''
new=r'''---------------------------------------------------------------------------
-- Reminders: a quest boss you just killed still has something your quests need ("Loot it"),
-- and a quest object under your mouse gets a line + a nudge ("Click it"). Setting dungeonQuestTips.
-- Names of enemies can be hidden from addons inside dungeons (secret values): every read is guarded.
---------------------------------------------------------------------------
local said = {}
local function Readable(v)
	if v == nil then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	local ok, plain = pcall(function() return v .. "" end)
	return ok and plain or nil
end
local function Nudge(key, text)
	local t = GetTime and GetTime() or 0
	if said[key] and t - said[key] < 90 then return false end
	said[key] = t
	if ns.Pins and ns.Pins.Splash then pcall(ns.Pins.Splash, text, QUEST) end
	U.Print(text)
	return true
end
-- the target died: anything to loot from it for your quests?
function DM.CheckDeadTarget()
	if S().dungeonQuestTips == false then return end
	local id = DM.InstanceID()
	if not (id and DM.QUESTS and DM.QUESTS[id]) then return end
	local okd, dead = pcall(UnitIsDead, "target")
	if not (okd and dead) then return end
	local okn, raw = pcall(UnitName, "target")
	local name = okn and Readable(raw)
	if not name then return end
	local need = DM.NeedsFrom(id, name)
	if #need == 0 then return end
	local parts, seen = {}, {}
	for _, n in ipairs(need) do
		local what = n.o.item and (n.o.t or ItemName(n.o.item)) or n.o.who
		if not seen[what] then seen[what] = true; parts[#parts + 1] = what .. " (" .. n.quest .. ")" end
	end
	return Nudge("loot:" .. name, ("Loot %s: %s"):format(name, table.concat(parts, ", ")))
end
-- a quest object under the mouse (tooltip line 1 is its name)
function DM.CheckTooltip(tip)
	if S().dungeonQuestTips == false then return end
	local id = DM.InstanceID()
	if not (id and DM.QUESTS and DM.QUESTS[id] and tip) then return end
	local line = rawget(_G, (tip.GetName and tip:GetName() or "GameTooltip") .. "TextLeft1")
	local name = line and line.GetText and Readable(line:GetText())
	if not name then return end
	local any = false
	for _, n in ipairs(DM.NeedsFrom(id, name)) do
		if n.o.k == "use" then
			local what = n.o.item and (n.o.t or ItemName(n.o.item))
			tip:AddLine((what and ("Quest: click to take %s (%s)"):format(what, n.quest)) or ("Quest: click it (%s)"):format(n.quest), 1, 0.82, 0)
			any = true
		end
	end
	if any then
		tip:Show()
		Nudge("use:" .. name, ("Click the %s for your quest."):format(name))
	end
	return any
end
function DM.InitQuestTips()
	if DM.questTipsReady then return end
	DM.questTipsReady = true
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_TARGET_CHANGED")
	pcall(f.RegisterUnitEvent or f.RegisterEvent, f, "UNIT_HEALTH", "target")
	f:SetScript("OnEvent", function() U.Guard("checking a quest target", DM.CheckDeadTarget) end)
	if GameTooltip and GameTooltip.HookScript then
		GameTooltip:HookScript("OnShow", function(tip)
			if tip.GetUnit then local ok, u = pcall(tip.GetUnit, tip); if ok and u then return end end -- units: the game's own quest lines cover them
			U.Guard("reading a quest object", DM.CheckTooltip, tip)
		end)
	end
end
-- your quests here, for the chat line on entering
function DM.QuestSummary(id)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not list then return nil end
	local names = {}
	for _, e in ipairs(list) do
		local st = DM.QuestState(e.q)
		if st and not st.complete then names[#names + 1] = e.n end
	end
	if #names == 0 then return nil end
	return ("%d of your quests have targets here: %s. They're marked on the dungeon map."):format(#names, table.concat(names, ", "))
end

function DM.OnEnterWorld()
	if not ns.db then return end
	DM.InitShare()
	DM.InitQuestTips()'''
assert old in s; s=s.replace(old,new,1)
old='''			local say = DM.EnterSummary(id)
			if say then U.Print(say) end'''
new='''			local say = DM.EnterSummary(id)
			if say then U.Print(say) end
			local qs = DM.QuestSummary(id)
			if qs then U.Print(qs) end'''
assert old in s; s=s.replace(old,new,1)
open(p,'w').write(s); print('ok')
