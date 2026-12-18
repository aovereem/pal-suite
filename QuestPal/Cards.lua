-- Picture cards: a small crop of the zone map around a quest's giver, its
-- mobs / objects / place to explore, or whoever takes the turn-in, with the
-- spot circled, plus a portrait of the NPC or mob. Shown in the QuestPal
-- window under the quest's status, and under the tooltip when you hover a quest.
-- The map picture is the game's own world map art (C_Map art layers), cropped.
local _, ns = ...
local U, C = ns.U, ns.Chain
local K = {}
ns.Cards = K

local function S() return ns.db and ns.db.settings or {} end

local ICONS = {
	giver = "Interface\\GossipFrame\\AvailableQuestIcon",
	turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
	mob = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
	object = "Interface\\Icons\\INV_Misc_Gear_01",
	explore = "Interface\\Icons\\INV_Misc_Spyglass_02",
	area = "Interface\\Icons\\INV_Misc_Spyglass_02",
	item = "Interface\\Icons\\INV_Misc_Note_01",
}
local ROLE = { area = "Quest area", giver = "Quest giver", turnin = "Turn in", mob = "Kill / collect", object = "Use / collect", explore = "Explore" }
local RING = { 0.85, 0.1, 0.1 }

local function Spot(role, kind, id, e)
	if not e then return nil end
	local zone, mapID = C.ZoneInfo(e[2])
	return { role = role, kind = kind, id = id, name = e[1], title = (e[5] and e[5] ~= "") and e[5] or nil,
		zone = zone, mapID = mapID, x = e[3], y = e[4], r = e[6], minLv = e[7], maxLv = e[8] }
end

-- Where the game itself marks a quest in your log (the quest area / blob on
-- its map): C_QuestLog.GetNextWaypoint, else the quest's spot from
-- C_QuestLog.GetQuestsOnMap on the maps it's likely on. nil if the game
-- doesn't say.
local function GameMarker(id, maps)
	local found
	pcall(function()
		if C_QuestLog and C_QuestLog.GetNextWaypoint then
			local m, x, y = C_QuestLog.GetNextWaypoint(id)
			if m and x and y and x > 0 then found = { mapID = m, x = x * 100, y = y * 100 } return end
		end
		if not (C_QuestLog and C_QuestLog.GetQuestsOnMap) then return end
		for _, m in ipairs(maps) do
			for _, e in ipairs(C_QuestLog.GetQuestsOnMap(m) or {}) do
				if e.questID == id and e.x and e.y and e.x > 0 then found = { mapID = m, x = e.x * 100, y = e.y * 100 } return end
			end
		end
	end)
	if not found then return nil end
	local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(found.mapID)
	return { role = "area", kind = "place", name = (C.Get(id) and C.Get(id).name or "Quest area"), zone = info and info.name,
		mapID = found.mapID, x = found.x, y = found.y, r = 4 }
end

-- Every place a quest sends you, in the order you'll need them:
-- not taken yet: giver, objectives, turn-in; in your log: objectives then
-- turn-in (turn-in first once it's complete).
function K.Spots(id)
	local q = C.Get(id)
	if not q then return {} end
	local r = ns.data[id] or {}
	local giver, objs, fin = {}, {}, {}
	if q.npc > 0 then giver[#giver + 1] = Spot("giver", "npc", q.npc, ns.npcs[q.npc])
	elseif q.obj > 0 then giver[#giver + 1] = Spot("giver", "object", q.obj, ns.objects[q.obj]) end
	for _, m in ipairs(r[24] or {}) do objs[#objs + 1] = Spot("mob", "npc", m, ns.npcs[m]) end
	for _, o in ipairs(r[25] or {}) do objs[#objs + 1] = Spot("object", "object", o, ns.objects[o]) end
	local t = r[26]
	if t and t[1] then
		local zone, mapID = C.ZoneInfo(t[1])
		objs[#objs + 1] = { role = "explore", kind = "place", name = "Place to explore", zone = zone, mapID = mapID, x = t[2], y = t[3], r = 3 }
	end
	if q.finNpc > 0 then fin[#fin + 1] = Spot("turnin", "npc", q.finNpc, ns.npcs[q.finNpc])
	elseif q.finObj > 0 then fin[#fin + 1] = Spot("turnin", "object", q.finObj, ns.objects[q.finObj]) end
	local order
	if C.InLog(id) then
		local complete = C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id)
		if not complete then
			-- the game's own marker for where to do it goes first
			local maps, seenMap = {}, {}
			local function addMap(m) if m and not seenMap[m] then seenMap[m] = true; maps[#maps + 1] = m end end
			for _, s in ipairs(objs) do addMap(s.mapID) end
			addMap(select(2, C.ZoneInfo(q.zoneSort)))
			addMap(select(2, ns.Guide.CurrentZone()))
			local g = GameMarker(id, maps)
			if g then table.insert(objs, 1, g) end
		end
		order = complete and { fin, objs } or { objs, fin }
	else
		order = { giver, objs, fin }
	end
	local out, seen = {}, {}
	for _, list in ipairs(order) do
		for _, s in ipairs(list) do
			local key = s.role .. ":" .. (s.id or s.name)
			if (s.x or (s.zone and s.role ~= "giver" and s.role ~= "turnin")) and not seen[key] then seen[key] = true; out[#out + 1] = s end
		end
	end
	return out
end

-- Where a quest takes place: the zone most of its mobs / objects / explore
-- spot are in (instances count, even without map positions), else the
-- quest's own zone. nil if unknown.
function K.QuestZone(id)
	local q = C.Get(id)
	if not q then return nil end
	if q.dungeon or q.raid then
		local name = C.ZoneInfo(q.zoneSort)
		if name then return name end
	end
	local r = ns.data[id] or {}
	local count, best, bestN = {}, nil, 0
	local function add(areaID)
		local name = areaID and C.ZoneInfo(areaID)
		if not name then return end
		count[name] = (count[name] or 0) + 1
		if count[name] > bestN then best, bestN = name, count[name] end
	end
	for _, m in ipairs(r[24] or {}) do local e = ns.npcs[m]; add(e and e[2]) end
	for _, o in ipairs(r[25] or {}) do local e = ns.objects[o]; add(e and e[2]) end
	if r[26] and r[26][1] then add(r[26][1]) end
	if best then return best end
	return q.zoneSort > 0 and C.ZoneInfo(q.zoneSort) or nil
end

-- One line naming a spot: "Kill / loot: Mottled Boar (lvl 1-2), Durotar 44, 65"
function K.SpotText(s, short)
	local lv = s.minLv and (s.minLv == s.maxLv and (" (level %d)"):format(s.minLv) or (" (level %d-%d)"):format(s.minLv, s.maxLv)) or ""
	local at = s.zone and (s.x and (", %s %d, %d"):format(s.zone, math.floor(s.x + 0.5), math.floor(s.y + 0.5)) or (", in " .. s.zone)) or ""
	if short then return ROLE[s.role] .. ": " .. s.name .. lv end
	return ROLE[s.role] .. ": " .. s.name .. lv .. at
end

---------------------------------------------------------------------------
-- The map art for a zone: layer size, tile size and tile files.
---------------------------------------------------------------------------
local art = {}
local function MapArt(mapID)
	if not mapID then return nil end
	if art[mapID] then return art[mapID] end
	local a
	if C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures then
		local ok, layers = pcall(C_Map.GetMapArtLayers, mapID)
		local L = ok and type(layers) == "table" and layers[1]
		if L and L.layerWidth and L.tileWidth and L.layerWidth > 0 and L.tileWidth > 0 then
			local ok2, tex = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
			if ok2 and type(tex) == "table" and #tex > 0 then
				a = { w = L.layerWidth, h = L.layerHeight, tw = L.tileWidth, th = L.tileHeight, tex = tex,
					cols = math.ceil(L.layerWidth / L.tileWidth), rows = math.ceil(L.layerHeight / L.tileHeight) }
			end
		end
	end
	art[mapID] = a
	return a
end
K.MapArt = MapArt

-- The explored parts of a zone, drawn on top of the bare map the way the
-- world map does it: each piece is a grid of 256 px tiles at offsetX/Y in
-- the same pixel space as the map art. Fresh each time (you explore).
local function Explored(mapID)
	if not (mapID and C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures) then return {} end
	local ok, list = pcall(C_MapExplorationInfo.GetExploredMapTextures, mapID)
	return ok and type(list) == "table" and list or {}
end
local function Pow2(n) local p = 16 while p < n do p = p * 2 end return p end

---------------------------------------------------------------------------
-- A card frame: header (portrait, name, line under it) and the map crop.
---------------------------------------------------------------------------
local DOTS = 28

function K.Create(parent, w, mapH)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	f:SetSize(w, mapH + 46)
	if f.SetBackdrop then
		f:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		f:SetBackdropColor(0.08, 0.06, 0.03, 0.95)
		f:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
	end
	local st = {}
	f.st = st
	-- portrait: the NPC's 3D head if the game has it, else an icon
	st.face = CreateFrame("Frame", nil, f, "BackdropTemplate")
	st.face:SetSize(34, 34)
	st.face:SetPoint("TOPLEFT", 6, -6)
	if st.face.SetBackdrop then
		st.face:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
		st.face:SetBackdropColor(0, 0, 0, 1)
		st.face:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
	end
	st.icon = st.face:CreateTexture(nil, "ARTWORK")
	st.icon:SetPoint("TOPLEFT", 3, -3)
	st.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	local okModel, model = pcall(CreateFrame, "PlayerModel", nil, st.face)
	if okModel and model then
		model:SetPoint("TOPLEFT", 3, -3)
		model:SetPoint("BOTTOMRIGHT", -3, 3)
		st.model = model
	end
	st.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	st.name:SetPoint("TOPLEFT", st.face, "TOPRIGHT", 6, -1)
	st.name:SetPoint("RIGHT", f, "RIGHT", -6, 0)
	st.name:SetJustifyH("LEFT")
	st.name:SetWordWrap(false)
	st.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	st.sub:SetPoint("TOPLEFT", st.name, "BOTTOMLEFT", 0, -2)
	st.sub:SetPoint("RIGHT", f, "RIGHT", -6, 0)
	st.sub:SetJustifyH("LEFT")
	st.sub:SetWordWrap(false)
	-- the map crop
	st.map = CreateFrame("Frame", nil, f)
	st.map:SetPoint("TOPLEFT", 5, -43)
	st.map:SetPoint("BOTTOMRIGHT", -5, 5)
	if st.map.SetClipsChildren then st.map:SetClipsChildren(true) end
	st.mapW, st.mapH = w - 10, mapH - 2
	st.canvas = CreateFrame("Frame", nil, st.map)
	st.tiles = {}
	st.ov = {}
	st.top = CreateFrame("Frame", nil, st.map)
	st.top:SetAllPoints()
	st.top:SetFrameLevel((st.canvas:GetFrameLevel() or 1) + 2)
	st.dots = {}
	for i = 1, DOTS do
		local d = st.top:CreateTexture(nil, "OVERLAY")
		d:SetColorTexture(RING[1], RING[2], RING[3], 0.95)
		d:SetSize(3, 3)
		st.dots[i] = d
	end
	st.mark = st.top:CreateTexture(nil, "OVERLAY", nil, 2)
	st.mark:SetSize(16, 16)
	st.me = st.top:CreateTexture(nil, "OVERLAY", nil, 3)
	st.me:SetSize(7, 7)
	st.me:SetColorTexture(0.2, 1, 0.3, 1)
	st.meRim = st.top:CreateTexture(nil, "OVERLAY", nil, 1)
	st.meRim:SetSize(9, 9)
	st.meRim:SetColorTexture(0, 0, 0, 1)
	st.compass = st.top:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	st.compass:SetPoint("TOP", 0, -2)
	st.compass:SetText("N")
	st.none = st.map:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	st.none:SetPoint("CENTER")
	st.none:SetText("No map picture for this place.")
	st.bg = st.map:CreateTexture(nil, "BACKGROUND")
	st.bg:SetAllPoints()
	st.bg:SetColorTexture(0.25, 0.2, 0.12, 1)
	return f
end

local function SetPortrait(st, s)
	st.icon:SetTexture(ICONS[s.role] or ICONS.item)
	st.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	st.icon:Show()
	local m = st.model
	if not m then return end
	m:Hide()
	if s.kind ~= "npc" or not s.id or not m.SetCreature then return end
	st.npcShown = s.id
	local ok = pcall(m.SetCreature, m, s.id)
	if not ok then return end
	if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 1) end
	if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, 1) end
	m:Show()
	-- the game may not have the model; fall back to the icon if nothing loaded
	if C_Timer and C_Timer.After then
		C_Timer.After(0.4, function()
			if st.npcShown ~= s.id then return end
			local fid = m.GetModelFileID and select(2, pcall(m.GetModelFileID, m))
			if type(fid) == "number" and fid > 0 then st.icon:Hide() else m:Hide() end
		end)
	end
end

local function Ring(st, cx, cy, rad)
	for i, d in ipairs(st.dots) do
		local a = (i / #st.dots) * 2 * math.pi
		d:ClearAllPoints()
		d:SetPoint("CENTER", st.top, "TOPLEFT", cx + math.cos(a) * rad, -(cy + math.sin(a) * rad))
		d:Show()
	end
end

-- Draw spot `s` on card `f`.
function K.Draw(f, s)
	local st = f.st
	st.spot = s
	if not s then f:Hide() return end
	st.name:SetText(s.name)
	local lv = s.minLv and (s.minLv == s.maxLv and ("Level %d"):format(s.minLv) or ("Level %d-%d"):format(s.minLv, s.maxLv))
	local parts = { "|cffffd200" .. ROLE[s.role] .. "|r" }
	if s.title then parts[#parts + 1] = s.title end
	if lv then parts[#parts + 1] = lv end
	if s.zone then parts[#parts + 1] = s.x and ("%s %d, %d"):format(s.zone, math.floor(s.x + 0.5), math.floor(s.y + 0.5)) or ("in " .. s.zone) end
	st.sub:SetText(table.concat(parts, "  |cff999999·|r  "))
	SetPortrait(st, s)

	local a = MapArt(s.mapID)
	for _, d in ipairs(st.dots) do d:Hide() end
	st.mark:Hide(); st.me:Hide(); st.meRim:Hide()
	for _, t in pairs(st.tiles) do t:Hide() end
	for _, t in ipairs(st.ov) do t:Hide() end
	if not a or not s.x then
		st.none:SetText(s.x and "No map picture for this place." or ("No map position: it's inside " .. (s.zone or "an instance") .. "."))
		st.none:Show(); st.compass:Hide(); f:Show(); return
	end
	st.none:Hide(); st.compass:Show()
	local W, H = st.mapW, st.mapH
	-- show about a third of the zone, more if the mobs are spread wide
	local spread = (s.r or 0) / 100 * a.w
	local cw = math.min(a.w, math.max(a.w * 0.34, spread * 3.2))
	local scale = W / cw
	local ch = H / scale
	if ch > a.h then ch = a.h; scale = H / ch; cw = W / scale end
	local px, py = s.x / 100 * a.w, s.y / 100 * a.h
	local left = math.max(0, math.min(a.w - cw, px - cw / 2))
	local top = math.max(0, math.min(a.h - ch, py - ch / 2))
	st.canvas:ClearAllPoints()
	st.canvas:SetSize(a.w * scale, a.h * scale)
	st.canvas:SetPoint("TOPLEFT", st.map, "TOPLEFT", -left * scale, top * scale)
	for row = 1, a.rows do
		for col = 1, a.cols do
			local x0, y0 = (col - 1) * a.tw, (row - 1) * a.th
			if x0 < left + cw and x0 + a.tw > left and y0 < top + ch and y0 + a.th > top then
				local i = (row - 1) * a.cols + col
				local t = st.tiles[i]
				if not t then t = st.canvas:CreateTexture(nil, "ARTWORK"); st.tiles[i] = t end
				t:ClearAllPoints()
				t:SetSize(a.tw * scale, a.th * scale)
				t:SetPoint("TOPLEFT", st.canvas, "TOPLEFT", x0 * scale, -y0 * scale)
				t:SetTexture(a.tex[i])
				t:Show()
			end
		end
	end
	-- explored overlays
	local n = 0
	for _, info in ipairs(Explored(s.mapID)) do
		local ids = info.fileDataIDs
		if type(ids) == "table" and not info.isShownByMouseOver and info.textureWidth and info.textureHeight then
			local wide = math.ceil(info.textureWidth / 256)
			local tall = math.ceil(info.textureHeight / 256)
			for j = 1, tall do
				local ph = (j < tall) and 256 or (info.textureHeight - 256 * (tall - 1))
				local fh = (j < tall) and 256 or Pow2(ph)
				for k = 1, wide do
					local pw = (k < wide) and 256 or (info.textureWidth - 256 * (wide - 1))
					local fw = (k < wide) and 256 or Pow2(pw)
					local x0, y0 = (info.offsetX or 0) + 256 * (k - 1), (info.offsetY or 0) + 256 * (j - 1)
					local fid = ids[(j - 1) * wide + k]
					if fid and x0 < left + cw and x0 + pw > left and y0 < top + ch and y0 + ph > top then
						n = n + 1
						local t = st.ov[n]
						if not t then t = st.canvas:CreateTexture(nil, "ARTWORK", nil, 2); st.ov[n] = t end
						t:ClearAllPoints()
						t:SetSize(pw * scale, ph * scale)
						t:SetPoint("TOPLEFT", st.canvas, "TOPLEFT", x0 * scale, -y0 * scale)
						t:SetTexture(fid)
						pcall(t.SetTexCoord, t, 0, pw / fw, 0, ph / fh)
						t:Show()
					end
				end
			end
		end
	end
	local cx, cy = (px - left) * scale, (py - top) * scale
	local rad = math.max(11, spread * scale)
	Ring(st, cx, cy, rad)
	st.mark:SetTexture(ICONS[s.role] or ICONS.item)
	st.mark:ClearAllPoints()
	st.mark:SetPoint("CENTER", st.top, "TOPLEFT", cx, -cy)
	st.mark:Show()
	-- you, if you're on this map
	-- (pcall: your position can be a secret value in instances)
	pcall(function()
		if not (C_Map and C_Map.GetPlayerMapPosition) then return end
		local pos = C_Map.GetPlayerMapPosition(s.mapID, "player")
		if not (pos and pos.GetXY) then return end
		local mx, my = pos:GetXY()
		if type(mx) ~= "number" or type(my) ~= "number" or (mx <= 0 and my <= 0) then return end
		local ux, uy = (mx * a.w - left) * scale, (my * a.h - top) * scale
		if ux >= 0 and ux <= W and uy >= 0 and uy <= H then
			st.me:ClearAllPoints(); st.me:SetPoint("CENTER", st.top, "TOPLEFT", ux, -uy); st.me:Show()
			st.meRim:ClearAllPoints(); st.meRim:SetPoint("CENTER", st.me); st.meRim:Show()
		end
	end)
	f:Show()
end

---------------------------------------------------------------------------
-- Under the tooltip: the card for the first place the quest sends you.
---------------------------------------------------------------------------
local tipCard
function K.Tip(id, tooltip)
	tooltip = tooltip or GameTooltip
	if S().cardsHover == false or not id then return end
	local s = K.Spots(id)[1]
	if not s then return end
	if not tipCard then
		tipCard = K.Create(UIParent, 250, 140)
		tipCard:SetFrameStrata("TOOLTIP")
		tipCard:Hide()
	end
	if not tipCard.hooked or tipCard.hooked ~= tooltip then
		tipCard.hooked = tooltip
		tooltip:HookScript("OnHide", function() if tipCard then tipCard:Hide() end end)
	end
	tipCard:ClearAllPoints()
	tipCard:SetPoint("TOPLEFT", tooltip, "BOTTOMLEFT", 0, -2)
	K.Draw(tipCard, s)
end
function K.HideTip() if tipCard then tipCard:Hide() end end

-- Ctrl+Alt+click: put a quest (or one of its places) on your NotePal list, so
-- Alt+click on that task routes there later. Works only when NotePal is loaded.
function K.SaveKeys() return IsAltKeyDown and IsAltKeyDown() and IsControlKeyDown and IsControlKeyDown() end
function K.ToNotePal(id, spot)
	local q = C.Get(id)
	if not q then return false end
	local api = rawget(_G, "NotePalAPI")
	if type(api) ~= "table" or type(api.Set) ~= "function" then
		U.Print("NotePal isn't loaded, so there's no list to add this quest to.")
		return false
	end
	local inLog = C.InLog(id)
	local key, text, where = "q:" .. id
	if spot then
		key = key .. ":" .. spot.role .. ":" .. tostring(spot.id or spot.name)
		text = ("%s: %s (%s)"):format(ROLE[spot.role] or "Go to", spot.name or "?", q.name)
		where = spot
	elseif inLog then
		text = "Quest: " .. q.name
		-- the game's own marker follows your progress; give a fixed spot only when it has none
		local first = K.Spots(id)[1]
		if first and first.role ~= "area" and first.x then where = first end
	else
		text = "Accept " .. q.name
		local first = K.Spots(id)[1]
		if first and first.x then where = first end
	end
	local f = { text = text, group = "Quests" }
	if inLog then f.questID = id end
	if where and where.mapID and where.x then
		f.map = { mapID = where.mapID, x = where.x / 100, y = where.y / 100, name = where.name }
		f.note = K.SpotText(where)
	end
	local ok, res = pcall(api.Set, "QuestPal", key, f)
	if ok and res ~= false then
		U.Print(("Added to NotePal: %s. Alt+click it there to go."):format(text))
		return true
	end
	U.Print("NotePal couldn't add that quest.")
	return false
end
