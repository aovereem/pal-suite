# patch5: Stratholme live/dead side presets, second way in (door 2) with its own paths ("d2>i"), middle gate
import sys
p = sys.argv[1]; s = open(p).read()
def rep(a, b, n=1):
    global s
    assert s.count(a) == n, (a[:60], s.count(a)); s = s.replace(a, b)
rep('''		{ 3624.9, -3642.2, 138.4, "Service Entrance",''', '''		{ 3656.0, -3552.7, 137.5, "Elders' Square gate", "The only way between the live side (Festival Lane) and the dead side (Elders' Square). It starts closed. Not confirmed: it's said to open when Magistrate Barthilas runs through it after you pull him from the live side." },
		{ 3624.9, -3642.2, 138.4, "Service Entrance",''')
rep('''} -- boss routes shared with your group''', '''} -- boss routes shared with your group
-- parts of a dungeon people usually run on their own: their own way in (nth entrance spot on the map) and boss order
local PRESETS = {
	[329] = {
		{ name = "Live side", door = 1, tip = "In through the main gate: the Scarlet half, ending at Balnazzar.",
			bosses = { "Skul", "Hearthsinger Forresten", "The Unforgiven", "Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar" } },
		{ name = "Dead side", door = 2, tip = "In through the Service Entrance (Key to the City): the ziggurats, Ramstein and Baron Rivendare.",
			bosses = { "Magistrate Barthilas", "Stonespine", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Ramstein the Gorger", "Baron Rivendare" } },
	},
}
DM.PRESETS = PRESETS
-- a boss spot's name matches a list name (spots can read "Grand Crusader Dathrohan / Balnazzar")
local function NameIs(spotName, want)
	return spotName == want or (spotName and spotName:find(want, 1, true)) and true or false
end''')
rep('''function DM.Route(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	local all = DM.Bosses(id)
	local sel = {}
	if r and r.sel then
		for _, i in ipairs(r.sel) do if all[i] then sel[#sel + 1] = i end end
	else
		sel = DM.Suggested(id)
	end
	return sel, all, r and r.from
end''', '''function DM.Route(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	local all = DM.Bosses(id)
	local sel = {}
	if r and r.sel then
		for _, i in ipairs(r.sel) do if all[i] then sel[#sel + 1] = i end end
	else
		sel = DM.Suggested(id, PRESETS[id] and 1 or nil)
	end
	return sel, all, r and r.from, DM.RouteDoor(id)
end
-- which way in the route starts from (1 = the map's entrance; 2 = its second one, e.g. Stratholme's Service Entrance)
function DM.RouteDoor(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	if r and r.sel then return r.door or 1 end
	return PRESETS[id] and PRESETS[id][1].door or 1
end
-- the preset the route came from, if it's still the untouched preset
function DM.RoutePreset(id)
	local r = S().dungeonRoute and S().dungeonRoute[id]
	if r and r.sel then return r.preset end
	return PRESETS[id] and 1 or nil
end
-- path key of the start: 0 for the entrance, "d2" for the second way in
function DM.StartKey(door) return (door and door > 1) and ("d" .. door) or 0 end
-- the nth entrance spot on the map, and its page
function DM.Door(id, n)
	if not n or n <= 1 then return DM.Entrance(id) end
	local k = 0
	for q, pg in ipairs(DM.Pages(DM.MAPS[id])) do
		for _, s in ipairs(pg.spots or {}) do
			if s[4] == "door" then k = k + 1; if k == n then return s, q end end
		end
	end
	return DM.Entrance(id)
end
function DM.UsePreset(id, k)
	local pr = PRESETS[id] and PRESETS[id][k]
	if not pr then return end
	DM.SetRoute(id, DM.Suggested(id, k), nil, pr.door, k)
end''')
rep('''function DM.Suggested(id)
	if sugCache[id] then local c = {}; for k, v in ipairs(sugCache[id]) do c[k] = v end; return c end
	local all, sel = DM.Bosses(id), {}
	for i, b in ipairs(all) do if not b[1].rare then sel[#sel + 1] = i end end
	local o = ORDER[id]
	if o then
		local rank = {}
		for k, nm in ipairs(o) do rank[nm] = k end
		table.sort(sel, function(a, b) return (rank[all[a][1][1]] or 1000 + a) < (rank[all[b][1][1]] or 1000 + b) end)''', '''function DM.Suggested(id, preset)
	local ck = preset and (id .. ":" .. preset) or id
	if sugCache[ck] then local c = {}; for k, v in ipairs(sugCache[ck]) do c[k] = v end; return c end
	local all, sel = DM.Bosses(id), {}
	for i, b in ipairs(all) do if not b[1].rare then sel[#sel + 1] = i end end
	local pr = preset and PRESETS[id] and PRESETS[id][preset]
	local o = pr and pr.bosses or ORDER[id]
	if o then
		local function rank(i)
			for k, nm in ipairs(o) do if NameIs(all[i][1][1], nm) then return k end end
		end
		if pr then -- a part of the dungeon: only its bosses
			local keep = {}
			for _, i in ipairs(sel) do if rank(i) then keep[#keep + 1] = i end end
			sel = keep
		end
		table.sort(sel, function(a, b) return (rank(a) or 1000 + a) < (rank(b) or 1000 + b) end)''')
rep('''	sugCache[id] = sel
	local c = {}''', '''	sugCache[ck] = sel
	local c = {}''')
rep('''	local sel = DM.Route(id)
	local stops = { 0 }''', '''	local sel = DM.Route(id)
	local stops = { DM.StartKey(DM.RouteDoor(id)) }''')
rep('''function DM.SetRoute(id, sel, from)
	S().dungeonRoute = S().dungeonRoute or {}
	S().dungeonRoute[id] = sel and { sel = sel, from = from } or nil''', '''function DM.SetRoute(id, sel, from, door, preset)
	S().dungeonRoute = S().dungeonRoute or {}
	if sel and not door then door = DM.RouteDoor(id) end -- edits keep the way in
	S().dungeonRoute[id] = sel and { sel = sel, from = from, door = (door and door > 1) and door or nil, preset = preset } or nil''')
rep('''	local sel = DM.Route(id)
	local msg = ("R1:%d:%d:%s"):format(id, #DM.Bosses(id), table.concat(sel, ","))''', '''	local sel = DM.Route(id)
	local door = DM.RouteDoor(id)
	local msg = ("R1:%d:%d:%s"):format(id, #DM.Bosses(id), table.concat(sel, ",")) .. (door > 1 and (":d" .. door) or "")''')
rep('''	local id, count, list = text:match("^R1:(%d+):(%d+):([%d,]*)$")
	id, count = tonumber(id), tonumber(count)''', '''	local id, count, list, door = text:match("^R1:(%d+):(%d+):([%d,]*):?d?(%d*)$")
	id, count, door = tonumber(id), tonumber(count), tonumber(door)''')
rep('''	DM.SetRoute(id, sel, who)
	U.Print(''', '''	DM.SetRoute(id, sel, who, door or 1)
	U.Print(''')
rep('''		local door, dp = DM.Entrance(id)
		if door then stops[1] = { key = 0, x = door[2], y = door[3], page = dp } end''', '''		local dn = DM.RouteDoor(id)
		local door, dp = DM.Door(id, dn)
		if door then stops[1] = { key = DM.StartKey(dn), x = door[2], y = door[3], page = dp } end''')
# panel: preset buttons + status
rep('''	f:SetHeight(math.max(140, 34 + #all * 18 + 66 + gh))
	f.status:SetText(from and ("Shared by " .. from) or (S().dungeonRoute and S().dungeonRoute[id]) and "Your pick" or
		(ORDER[id]''', '''	local prs = PRESETS[id]
	for k, b in ipairs(f.presetBtns) do
		local pr = prs and prs[k]
		b:SetShown(pr and true or false)
		if pr then b:SetText(pr.name); b.tip = pr.tip; b.k = k end
	end
	f.suggest:SetText(prs and "Full run" or "Suggested")
	f.status:ClearAllPoints(); f.status:SetPoint("BOTTOMLEFT", 14, prs and 66 or 40)
	local pk = DM.RoutePreset(id)
	f:SetHeight(math.max(140, 34 + #all * 18 + 66 + gh + (prs and 26 or 0)))
	f.status:SetText(from and ("Shared by " .. from) or (pk and prs and prs[pk]) and ("Suggested: " .. prs[pk].name .. ", rares left out") or (S().dungeonRoute and S().dungeonRoute[id]) and "Your pick" or
		(ORDER[id]''')
rep('''		Btn("Suggested", 12, function() U.Guard("resetting the boss route", DM.SetRoute, shownID, nil) end, "Go back to the suggested route: every boss except rares, in a checked order where MapPal has one.")''', '''		f.suggest = Btn("Suggested", 12, function()
			if PRESETS[shownID] then
				local sel = DM.Suggested(shownID)
				return U.Guard("resetting the boss route", DM.SetRoute, shownID, sel, nil, 1)
			end
			U.Guard("resetting the boss route", DM.SetRoute, shownID, nil)
		end, "Go back to the suggested route: every boss except rares, in a checked order where MapPal has one.")
		f.presetBtns = {}
		for k = 1, 2 do
			local b = Btn("", 12 + (k - 1) * 98, function(self) U.Guard("picking a part of the dungeon", DM.UsePreset, shownID, self.k) end, "")
			b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 12 + (k - 1) * 98, 38)
			b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip or "", 1, 1, 1, 1, true); GameTooltip:Show() end)
			b:Hide()
			f.presetBtns[k] = b
		end''')
open(p, 'w', newline='\n').write(s)
print('ok')
