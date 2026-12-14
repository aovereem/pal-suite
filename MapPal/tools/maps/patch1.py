p='/mnt/project-files/AddOns/MapPal/DungeonMap.lua'; s=open(p).read()

# 1) constants + data: gates, BRD order
old='local ROUTE_PREFIX = "MapPalD"'
assert old in s
s=s.replace(old, old+r'''
local GATE = "Interface\\AddOns\\MapPal\\Maps\\Gate"
local QUEST = "Interface\\GossipFrame\\AvailableQuestIcon"
-- doors and gates you can't just walk through: where they stand (CMaNGOS classic-db gameobjects) and what opens them
-- (warcraft.wiki.gg "Blackrock Depths Regions", icy-veins / expcarry WoW Forever BRD guides, Dec 2026)
DM.GATES = {
	[230] = {
		{ 496.4, 16.0, -70.3, "Shadowforge Gate", "Locked. The Shadowforge Key opens it (Dark Iron Legacy: kill Fineous Darkvire for Ironfel), or a rogue with 250 lockpicking. No key? Go through the Ring of Law." },
		{ 569.6, -9.4, -70.3, "Shadowforge Gate", "Locked. The Shadowforge Key or 250 lockpicking opens it. No key? Go through the Ring of Law." },
		{ 607.7, -229.7, -52.9, "Ring of Law", "Stand in the middle to start the arena. The gates close until the last fighter dies, then the way up opens." },
		{ 870.7, -228.9, -43.8, "Grim Guzzler back door", "Can't be picked. Give Private Rocknot 6 Dark Iron Ale Mugs (from Plugger) and Phalanx breaks it, or finish The Love Potion and Nagmara opens it. Killing a patron makes the bar hostile and a patrol bashes it." },
		{ 1230.3, -205.2, -85.7, "Summoners' Tomb door", "Opens when the Seven are dead (talk to Doom'rel to start)." },
		{ 1262.8, -293.8, -78.2, "Summoners' Tomb door", "Opens when the Seven are dead (talk to Doom'rel to start)." },
		{ 1311.5, -343.1, -92.0, "The Lyceum", "Opens when the Seven are dead." },
		{ 1380.1, -555.9, -92.0, "Iron Hall doors", "Locked, can't be picked. Loot a Shadowforge Torch from a Flamekeeper and light both braziers (each guarded by a fire elemental)." },
		{ 1380.1, -710.5, -92.0, "Imperial Seat doors", "Open once Magmus is dead." },
		{ 412.2, -202.4, -65.0, "Prison cells", "The Prison Cell Key from High Interrogator Gerstahn opens the cells (Commander Gor'shak, Kharan Mighthammer)." },
	},
}
-- a checked order for a full run (names; bosses not listed follow in map order)
local ORDER = {
	[230] = { "High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar", "Bael'Gar", "Pyromancer Loregrain", "Fineous Darkvire", "Lord Incendius",
		"Warder Stilgiss", "Verek", "General Angerforge", "Golem Lord Argelmach", "Hurley Blackbreath", "Phalanx", "Plugger Spazzring", "Ribbly Screwspigot",
		"Ambassador Flamelash", "Doom'rel", "Magmus", "Princess Moira Bronzebeard", "Emperor Dagran Thaurissan" },
}''',1)

# 2) suggested order + route default
old='''	else
		for i, b in ipairs(all) do if not b[1].rare then sel[#sel + 1] = i end end
	end
	return sel, all, r and r.from
end'''
new='''	else
		sel = DM.Suggested(id)
	end
	return sel, all, r and r.from
end
-- every boss but the rares, in the checked order where we have one (else map order)
function DM.Suggested(id)
	local all, sel = DM.Bosses(id), {}
	for i, b in ipairs(all) do if not b[1].rare then sel[#sel + 1] = i end end
	local o = ORDER[id]
	if o then
		local rank = {}
		for k, nm in ipairs(o) do rank[nm] = k end
		table.sort(sel, function(a, b) return (rank[all[a][1][1]] or 1000 + a) < (rank[all[b][1][1]] or 1000 + b) end)
	end
	return sel
end
-- move a boss one place earlier (-1) or later (+1) in your route
function DM.MoveInRoute(id, idx, dir)
	local sel, _, from = DM.Route(id)
	local cur = {}
	for k, i in ipairs(sel) do cur[k] = i end
	for k, i in ipairs(cur) do
		if i == idx then
			local j = k + dir
			if j >= 1 and j <= #cur then cur[k], cur[j] = cur[j], cur[k]; DM.SetRoute(id, cur, from) end
			return
		end
	end
end
-- doors on the way: gates within 8 yd of the route's walking paths
function DM.GatesOnRoute(id)
	local gates = DM.GATES[id]
	if not gates then return {} end
	local sel = DM.Route(id)
	local stops = { 0 }
	for _, i in ipairs(sel) do stops[#stops + 1] = i end
	local hit, out = {}, {}
	for k = 2, #stops do
		local pts = DM.Leg(id, stops[k - 1], stops[k])
		for _, p in ipairs(pts or {}) do
			for gi, g in ipairs(gates) do
				if not hit[gi] and (p[1] - g[1]) ^ 2 + (p[2] - g[2]) ^ 2 < 64 and math.abs((p[3] or g[3]) - g[3]) < 8 then
					hit[gi] = true; out[#out + 1] = g
				end
			end
		end
	end
	return out
end'''
assert old in s; s=s.replace(old,new,1)

# 3) row click appends instead of sorting
old='''				if add then
					keep[#keep + 1] = self.idx
					table.sort(keep) -- bosses stay in the suggested order
				end'''
assert old in s
s=s.replace(old,'''				if add then keep[#keep + 1] = self.idx end -- joins at the end; the arrows move it''',1)

# 4) panel rows in route order with up/down arrows
old='''	for r, b in ipairs(all) do
		local row = f.rows[r]'''
new='''	local rowsOrder = {}
	for _, i in ipairs(sel) do rowsOrder[#rowsOrder + 1] = i end
	for i = 1, #all do if not on[i] then rowsOrder[#rowsOrder + 1] = i end end
	for r, bi in ipairs(rowsOrder) do
		local b = all[bi]
		local row = f.rows[r]'''
assert old in s; s=s.replace(old,new,1)
old='''			f.rows[r] = row
		end
		row.idx = r
		row:SetChecked(on[r] and true or false)
		local page = multi and DM.Pages(DM.MAPS[id])[b[2]].name or nil
		local label = (on[r] and (order[r] .. ". ") or "") .. b[1][1]'''
new=r'''			for k, dir in ipairs({ -1, 1 }) do
				local a = CreateFrame("Button", nil, row)
				a:SetSize(14, 14)
				a:SetPoint("LEFT", row, "RIGHT", 174 + (k - 1) * 14, 0)
				a:SetNormalTexture(dir < 0 and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up")
				a:SetPushedTexture(dir < 0 and "Interface\\Buttons\\Arrow-Up-Down" or "Interface\\Buttons\\Arrow-Down-Down")
				a:SetScript("OnClick", function() U.Guard("moving a boss in the route", DM.MoveInRoute, shownID, row.idx, dir) end)
				a:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(dir < 0 and "Do this boss earlier" or "Do this boss later"); GameTooltip:Show() end)
				a:SetScript("OnLeave", function() GameTooltip:Hide() end)
				if dir < 0 then row.up = a else row.down = a end
			end
			f.rows[r] = row
		end
		row.idx = bi
		row:SetChecked(on[bi] and true or false)
		row.up:SetShown(on[bi] and order[bi] > 1 or false)
		row.down:SetShown(on[bi] and order[bi] < #sel or false)
		local page = multi and DM.Pages(DM.MAPS[id])[b[2]].name or nil
		local label = (on[bi] and (order[bi] .. ". ") or "") .. b[1][1]'''
assert old in s; s=s.replace(old,new,1)
s=s.replace("	for r = #all + 1, #f.rows do f.rows[r]:Hide() end","	for r = #rowsOrder + 1, #f.rows do f.rows[r]:Hide() end",1)
old='''	f:SetHeight(math.max(140, 34 + #all * 18 + 66))
	f.status:SetText(from and ("Shared by " .. from) or (S().dungeonRoute and S().dungeonRoute[id]) and "Your pick" or "Suggested: every boss except rares")'''
new='''	local gates = DM.GatesOnRoute(id)
	local gl = {}
	for _, g in ipairs(gates) do gl[#gl + 1] = g[4] end
	f.gates:SetText(#gl > 0 and ("Doors on the way (hover them on the map): " .. table.concat(gl, ", ")) or "")
	local gh = #gl > 0 and ((f.gates:GetStringHeight() or 24) + 6) or 0
	if type(gh) ~= "number" then gh = 30 end
	f:SetHeight(math.max(140, 34 + #all * 18 + 66 + gh))
	f.status:SetText(from and ("Shared by " .. from) or (S().dungeonRoute and S().dungeonRoute[id]) and "Your pick" or
		(ORDER[id] and "Suggested: a checked order for a full run, rares left out" or "Suggested: every boss except rares, in map order"))'''
assert old in s; s=s.replace(old,new,1)
old='''		f.status:SetPoint("BOTTOMLEFT", 14, 40)'''
new='''		f.status:SetPoint("BOTTOMLEFT", 14, 40)
		f.gates = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		f.gates:SetPoint("BOTTOMLEFT", f.status, "TOPLEFT", 0, 6)
		f.gates:SetWidth(222); f.gates:SetJustifyH("LEFT")'''
assert old in s; s=s.replace(old,new,1)
s=s.replace('f:SetWidth(220)\n\t\tf:SetPoint("TOPLEFT", frame, "TOPRIGHT", -4, 0)','f:SetWidth(250)\n\t\tf:SetPoint("TOPLEFT", frame, "TOPRIGHT", -4, 0)',1)
s=s.replace('"Go back to the suggested route: every boss except rares."','"Go back to the suggested route: every boss except rares, in a checked order where MapPal has one."',1)
open(p,'w').write(s)
print("ok")
