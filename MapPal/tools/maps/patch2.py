p='/mnt/project-files/AddOns/MapPal/DungeonMap.lua'; s=open(p).read()

# layers
old='DM.LAYERS = { { "boss", "Bosses" }, { "door", "Entrances" }, { "link", "Ways to other floors" }, { "stairs", "Stairs on the same floor" }, { "route", "Boss route" } }'
new='DM.LAYERS = { { "boss", "Bosses" }, { "quest", "Your quest targets" }, { "gate", "Doors and gates" }, { "door", "Entrances" }, { "link", "Ways to other floors" }, { "stairs", "Stairs on the same floor" }, { "route", "Boss route" } }'
assert old in s; s=s.replace(old,new,1)

# quest targets logic, placed before the frame locals
old='local frame, view, canvas, tex, arrow, spotPool, shownID, shownPage = nil, nil, nil, nil, nil, {}, nil, 1'
new=r'''---------------------------------------------------------------------------
-- Quest targets inside a dungeon: who to kill, what to loot (and from whom), what to click,
-- for quests in your log, gone once the game says that part is done. Data: DungeonQuests.lua.
---------------------------------------------------------------------------
local function QL() return rawget(_G, "C_QuestLog") end
-- nil when the quest isn't in your log; else { complete = bool, objs = { {text, finished} } }
function DM.QuestState(q)
	local C = QL()
	local inLog = false
	if C and C.IsOnQuest then local ok, v = pcall(C.IsOnQuest, q); inLog = ok and v and true or false end
	if not inLog and C and C.GetLogIndexForQuestID then local ok, v = pcall(C.GetLogIndexForQuestID, q); inLog = ok and v and v > 0 or false end
	if not inLog and GetQuestLogIndexByID then local ok, v = pcall(GetQuestLogIndexByID, q); inLog = ok and v and v > 0 or false end
	if not inLog then return nil end
	local st = { complete = false, objs = {} }
	if C and C.IsComplete then local ok, v = pcall(C.IsComplete, q); st.complete = ok and v and true or false end
	if C and C.GetQuestObjectives then
		local ok, list = pcall(C.GetQuestObjectives, q)
		if ok and type(list) == "table" then
			for _, o in ipairs(list) do st.objs[#st.objs + 1] = { type(o.text) == "string" and o.text or "", o.finished and true or false } end
		end
	end
	return st
end
local function ObjName(o)
	if o.item then return o.t or ItemName(o.item) end
	return o.who ~= "?" and o.who or o.t
end
-- has the game marked this part done? (matched by name in the objective text)
local function PartDone(st, o)
	local nm = ObjName(o)
	if not nm then return false end
	nm = nm:lower()
	for _, g in ipairs(st.objs) do
		if g[1]:lower():find(nm, 1, true) then return g[2] end
	end
	return false
end
function DM.QuestLine(e, o)
	local what = ObjName(o) or "?"
	if o.k == "kill" then return ("Kill %s"):format(o.who ~= "?" and o.who or what), e.n end
	if o.k == "loot" then return ("Loot %s from %s"):format(what, o.who), e.n end
	if o.item then return ("Take %s from the %s"):format(what, o.who), e.n end
	return ("Click the %s"):format(o.who), e.n
end
-- what your log needs here: { { x, y, z, who, lines = { "Kill X (Quest)" } } }, merged by place
function DM.QuestTargets(id)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not list then return {} end
	local out, byKey = {}, {}
	for _, e in ipairs(list) do
		local st = DM.QuestState(e.q)
		if st and not st.complete then
			for _, o in ipairs(e.o) do
				if not PartDone(st, o) then
					local line, qn = DM.QuestLine(e, o)
					local text = line .. " |cffbbbbbb(" .. qn .. ")|r"
					for x, y, z in (o.at or ""):gmatch("([^,;]+),([^,;]+),([^,;]+),[^;]*") do
						x, y, z = tonumber(x), tonumber(y), tonumber(z)
						local key = math.floor(x / 12) .. ":" .. math.floor(y / 12) .. ":" .. math.floor(z / 10)
						local t = byKey[key]
						if not t then t = { x, y, z, o.who, lines = {}, seen = {}, quests = {} }; byKey[key] = t; out[#out + 1] = t end
						if not t.seen[text] then t.seen[text] = true; t.lines[#t.lines + 1] = text end
						t.quests[e.q] = true
					end
				end
			end
		end
	end
	return out
end
-- by name, for reminders: what a target (npc or object name) still gives your quests
function DM.NeedsFrom(id, name)
	local list = DM.QUESTS and DM.QUESTS[id]
	if not (list and name) then return {} end
	local out = {}
	for _, e in ipairs(list) do
		local st
		for _, o in ipairs(e.o) do
			if o.who == name and o.k ~= "kill" then
				st = st or DM.QuestState(e.q) or false
				if st and not st.complete and not PartDone(st, o) then out[#out + 1] = { o = o, quest = e.n, q = e.q } end
			end
		end
	end
	return out
end

local frame, view, canvas, tex, arrow, spotPool, shownID, shownPage = nil, nil, nil, nil, nil, {}, nil, 1'''
assert old in s; s=s.replace(old,new,1)

# tooltip: extra lines
old='''		if self.spot and self.spot.to then GameTooltip:AddLine("Click to see that floor.", 0.6, 0.8, 1) end'''
new='''		if self.spot and self.spot.to then GameTooltip:AddLine("Click to see that floor.", 0.6, 0.8, 1) end
		if self.note then GameTooltip:AddLine(self.note, 0.9, 0.9, 0.9, true) end
		for _, l in ipairs(self.qlines or {}) do GameTooltip:AddLine(l, 1, 0.82, 0, true) end'''
assert old in s; s=s.replace(old,new,1)

# Show: bosses get quest lines; then gates and quest marks
old='''	for _, s in ipairs(m.spots) do
		local u, v = DM.ToImage(m, s[2], s[3])
		local kind = DM.Kind(s)'''
new='''	local targets = DM.LayerOn("quest") and DM.QuestTargets(id) or {}
	local onBoss = {}
	for _, s in ipairs(m.spots) do if DM.Kind(s) == "boss" then onBoss[s[1]] = s end end
	local bossLines = {}
	for _, t in ipairs(targets) do
		local bs = onBoss[t[4]]
		if bs and (bs[2] - t[1]) ^ 2 + (bs[3] - t[2]) ^ 2 < 900 then
			t.onBoss = true
			bossLines[bs] = bossLines[bs] or {}
			for _, l in ipairs(t.lines) do bossLines[bs][#bossLines[bs] + 1] = l end
		end
	end
	for _, s in ipairs(m.spots) do
		local u, v = DM.ToImage(m, s[2], s[3])
		local kind = DM.Kind(s)'''
assert old in s; s=s.replace(old,new,1)
old='''			b.name, b.spot = s[1], s'''
new='''			b.name, b.spot, b.note, b.qlines = s[1], s, nil, bossLines[s]'''
assert old in s; s=s.replace(old,new,1)
old='''			elseif notes and notes.quest then b.badge:SetTexture("Interface\\\\GossipFrame\\\\AvailableQuestIcon"); b.badge:Show()'''
new='''			elseif (notes and notes.quest) or bossLines[s] then b.badge:SetTexture(QUEST); b.badge:Show()'''
assert old in s, "badge"
s=s.replace(old,new,1)
old='''	for i = n + 1, #spotPool do spotPool[i]:Hide() end
	DM.DrawRoute(id, page)'''
new='''	local function Extra(x, y, z, name, icon, size, note, qlines, label)
		if not OnPageZ(m, z) then return end
		local u, v = DM.ToImage(m, x, y)
		if u < 0 or u > 1 or v < 0 or v > 1 then return end
		n = n + 1
		local b = Spot(n)
		b.name, b.spot, b.note, b.qlines, b.height = name, nil, note, qlines, nil
		b.icon:SetTexture(icon); b.icon:SetDesaturated(false)
		b:SetSize(size, size)
		b.badge:Hide()
		b.label:SetText(label or "")
		b.u, b.v = u, v
		b:Show()
	end
	if DM.LayerOn("gate") then
		for _, g in ipairs(DM.GATES[id] or {}) do Extra(g[1], g[2], g[3], g[4], GATE, 14, g[5]) end
	end
	for _, t in ipairs(targets) do
		if not t.onBoss then Extra(t[1], t[2], t[3], t[4], QUEST, 16, nil, t.lines) end
	end
	for i = n + 1, #spotPool do spotPool[i]:Hide() end
	DM.DrawRoute(id, page)'''
assert old in s; s=s.replace(old,new,1)
# OnPageZ helper near top of Show: define before DM.Show
old='function DM.Show(id, page)'
new='''local function OnPageZ(m, z)
	if not (m.floor and z) then return true end
	return z >= m.floor[1] - 2 and z <= m.floor[2] + 2
end
function DM.Show(id, page)'''
assert old in s; s=s.replace(old,new,1)
open(p,'w').write(s)
print('ok')
