-- Drawing on the world map: layer icons, your pins, the target and the route.
-- Alt+click the map (or press "Add pin" first) to drop a pin there.
local _, ns = ...
local U, Geo, P, L = ns.U, ns.Geo, ns.Pins, ns.Layers
local W = {}
ns.WorldMap = W

local function S() return ns.db.settings end

local canvas, overlay, dotLayer
local pinPool, pinUsed = {}, 0
local dotPool, dotUsed = {}, 0
W.placing = false

local function CanvasScale()
	local s = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
	return (type(s) == "number" and s > 0) and s or 1
end

---------------------------------------------------------------------------
-- Pin buttons
---------------------------------------------------------------------------
local function PinEnter(self)
	local e = self.entry
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(ns.Kit.Tex(e.tex, 0) .. " " .. (e.name or "?"), 1, 1, 1)
	if e.mark then GameTooltip:AddLine("On your route", 0.7, 0.7, 0.7); GameTooltip:Show() return end
	if e.title then GameTooltip:AddLine(e.title, 1, 0.82, 0) end
	for _, l in ipairs(e.lines or {}) do GameTooltip:AddLine(l, 0.9, 0.9, 0.9) end
	local inst, px, py = Geo.Player()
	local ti, tx, ty = Geo.World(e.mapID, e.x, e.y)
	if inst and ti == inst then GameTooltip:AddLine(U.Yards(U.Dist(px, py, tx, ty)) .. " away", 0.7, 0.7, 0.7) end
	if e.dungeons then
		GameTooltip:AddLine("|cffffffffClick:|r open " .. (#e.dungeons > 1 and "one of these maps" or "its map"), 0.8, 0.8, 0.8)
		GameTooltip:AddLine("|cffffffffRight-click:|r " .. (e.isTarget and "stop the route" or "route here"), 0.8, 0.8, 0.8)
		GameTooltip:Show()
		return
	end
	if e.isTarget then
		GameTooltip:AddLine("|cffffffffLeft-click:|r stop the route", 0.8, 0.8, 0.8)
	else
		GameTooltip:AddLine("|cffffffffLeft-click:|r route here", 0.8, 0.8, 0.8)
	end
	if e.pin then GameTooltip:AddLine("|cffffffffRight-click:|r change or delete", 0.8, 0.8, 0.8)
	elseif e.npc or e.layer then GameTooltip:AddLine("|cffffffffRight-click:|r keep as your own pin", 0.8, 0.8, 0.8) end
	GameTooltip:Show()
end

-- open MapPal's map of a dungeon from its entrance, beside the world map (which stays open; a player asked)
function W.OpenDungeon(d)
	local DM = ns.DungeonMap
	if not (DM and DM.OpenAt) then return end
	DM.OpenAt(d.id, d.preset)
	if DM.DockBeside and WorldMapFrame then DM.DockBeside(WorldMapFrame) end
end
local pickMenus = {}
local function PickDungeon(e, anchor)
	if #e.dungeons == 1 then return W.OpenDungeon(e.dungeons[1]) end
	local key = e.name .. #e.dungeons
	local menu = pickMenus[key]
	if not menu then
		local items = { { header = "Open the map of" } }
		for _, d in ipairs(e.dungeons) do
			items[#items + 1] = { d.name, d.raid and function() return "|cff999999raid|r" end or nil, function()
				local f = pickMenus[key].frame
				if f then f:Hide() end
				W.OpenDungeon(d)
			end }
		end
		menu = ns.Kit.Menu({ name = "MapPalEntranceMenu" .. (#pickMenus + 1), title = e.name, width = 220, items = items })
		pickMenus[key] = menu
		pickMenus[#pickMenus + 1] = menu
	end
	menu:Toggle(anchor)
	if menu.frame then menu.frame:SetFrameStrata("FULLSCREEN_DIALOG") end
end

local function PinClick(self, button)
	local e = self.entry
	if e.mark then return end
	if e.dungeons then
		GameTooltip:Hide()
		if button == "RightButton" then
			if e.isTarget then P.ClearTarget() else P.SetTarget(e.srcMap, e.srcX, e.srcY, e.name, e.tex) end
			return W.Redraw()
		end
		return U.Guard("opening a dungeon map", PickDungeon, e, self)
	end
	if button == "RightButton" then
		if e.pin then ns.Editor.Open(e.pin, self)
		elseif e.layer then
			local pin = P.Add(e.mapID, e.x, e.y, 13, e.name)
			ns.Editor.Open(pin, self)
		end
		return
	end
	if e.pin then P.TargetPin(e.pin)
	elseif e.isTarget then P.ClearTarget()
	else P.SetTarget(e.mapID, e.x, e.y, e.name, e.tex) end
	GameTooltip:Hide()
end

local function GetPin()
	pinUsed = pinUsed + 1
	local b = pinPool[pinUsed]
	if not b then
		b = CreateFrame("Button", nil, overlay)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b.bg = b:CreateTexture(nil, "BORDER")
		b.bg:SetPoint("TOPLEFT", -1, 1)
		b.bg:SetPoint("BOTTOMRIGHT", 1, -1)
		b.bg:SetColorTexture(0, 0, 0, 0.85)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.ring = b:CreateTexture(nil, "OVERLAY")
		b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
		b.ring:SetSize(1, 1)
		b.glow = b:CreateTexture(nil, "BACKGROUND")
		b.glow:SetTexture("Interface\\Cooldown\\star4")
		b.glow:SetBlendMode("ADD")
		b.glow:SetPoint("CENTER")
		b:SetScript("OnEnter", PinEnter)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnClick", PinClick)
		pinPool[pinUsed] = b
	end
	return b
end

local function PlacePin(e, size)
	local b = GetPin()
	b.entry = e
	local scale = CanvasScale()
	local s = (S().pinScale or 1) / scale
	b:SetScale(s)
	local plain = e.tex == U.PLAIN
	if plain then size = 10 end
	b:SetSize(size, size)
	b:SetFrameLevel(overlay:GetFrameLevel() + (e.pin and 30 or e.isTarget and 40 or 10))
	ns.SetIcon(b, e.tex)
	-- the minimap-button ring: its art sits off-centre, so line its hole up with the icon
	-- the gold ring marks your own pins (and the target), not the many layer icons
	local isIcon = type(e.tex) == "string" and e.tex:find("^Interface\\Icons\\") and (e.pin or e.isTarget) and true or false
	b.ring:SetShown(isIcon)
	local k = size / 17
	b.ring:SetSize(53 * k, 53 * k)
	b.ring:ClearAllPoints()
	b.ring:SetPoint("TOPLEFT", b, "CENTER", -15.5 * k, 14.5 * k)
	b.glow:SetSize(size * 2.2, size * 2.2)
	b.glow:SetShown(e.isTarget and not plain and true or false)
	b:ClearAllPoints()
	b:SetPoint("CENTER", canvas, "TOPLEFT", e.dx * canvas:GetWidth() / s, -e.dy * canvas:GetHeight() / s)
	b:Show()
end

-- Small textures snap to whole screen pixels by default, which makes a row of
-- dots wobble side to side; turn that off so they sit exactly on the line.
local function NoSnap(t)
	if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
	if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
end
local function Dot(x, y, size, r, g, b, a, noRim)
	dotUsed = dotUsed + 1
	local t = dotPool[dotUsed]
	if not t then
		t = dotLayer:CreateTexture(nil, "OVERLAY", nil, 2)
		t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a soft white circle, tinted below
		-- dark rim under every dot so the line reads on pale maps (Tirisfal, Barrens)
		t.rim = dotLayer:CreateTexture(nil, "OVERLAY", nil, 0)
		t.rim:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		t.rim:SetPoint("CENTER", t, "CENTER")
		NoSnap(t); NoSnap(t.rim)
		dotPool[dotUsed] = t
	end
	t:SetVertexColor(r, g, b, a)
	t:SetSize(size, size)
	t.rim:SetVertexColor(0, 0, 0, a * 0.85)
	t.rim:SetSize(size * 1.6, size * 1.6)
	t:ClearAllPoints()
	t:SetPoint("CENTER", dotLayer, "TOPLEFT", x * canvas:GetWidth(), -y * canvas:GetHeight())
	t:Show()
	if noRim then t.rim:Hide() else t.rim:Show() end
end

-- Where a (map, x, y) point falls on the map being shown.
local function OnThisMap(mapID, x, y, shown)
	if mapID == shown then return x, y end
	local inst, wx, wy = Geo.World(mapID, x, y)
	if not inst then return nil end
	local mx, my = Geo.MapPos(inst, wx, wy, shown)
	if mx and mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then return mx, my end
end

-- Learned roads on the shown map: points worked out once per map and road change.
local roadCache = {}
local function RoadDots(shown)
	local inst = Geo.World(shown, 0.5, 0.5)
	if not inst then return {} end
	local key = shown .. ":" .. ns.Roads.version
	if roadCache.key == key then return roadCache.list end
	-- the walked stretches (pairs of map points), so dots can follow them evenly
	local list = {}
	if ns.Roads.EachLink then
		ns.Roads.EachLink(function(i, ax, ay, bx, by)
			if i ~= inst or #list > 16000 then return end
			local mx, my = Geo.MapPos(inst, ax, ay, shown)
			local nx, ny = Geo.MapPos(inst, bx, by, shown)
			if mx and nx and math.max(mx, nx) >= 0 and math.min(mx, nx) <= 1 and math.max(my, ny) >= 0 and math.min(my, ny) <= 1 then
				list[#list + 1] = mx; list[#list + 1] = my; list[#list + 1] = nx; list[#list + 1] = ny
			end
		end)
	end
	roadCache.key, roadCache.list = key, list
	return list
end

local function DrawDots(shown)
	for i = 1, dotUsed do dotPool[i]:Hide(); dotPool[i].rim:Hide() end
	dotUsed = 0
	local scale = CanvasScale()
	-- learned roads, faint
	-- while following a route, your old trails fade back (or hide) so the route stands out
	local onRoute = P.nav and P.nav.line and true or false
	local mode = S().roadsOnRoute or "dim"
	if S().showRoads and not (onRoute and mode == "hide") then
		local roadA = onRoute and mode == "dim" and 0.22 or 0.7
		local d = RoadDots(shown)
		local step, used = 0.006 / scale, 0
		for i = 1, #d, 4 do
			local ax, ay, bx, by = d[i], d[i + 1], d[i + 2], d[i + 3]
			local n = math.max(1, math.floor(U.Dist(ax, ay, bx, by) / step + 0.5))
			for k = 0, n - 1 do
				local x, y = ax + (bx - ax) * k / n, ay + (by - ay) * k / n
				if x >= 0 and x <= 1 and y >= 0 and y <= 1 and used < 4000 then
					used = used + 1
					Dot(x, y, 2.5 / scale, 0.95, 0.85, 0.6, roadA, true)
				end
			end
		end
	end
	-- farming spot: every spawn of the mobs, the chosen spot ringed
	if ns.Farm and ns.Farm.Draw then ns.Farm.Draw(shown, Dot, canvas:GetWidth(), canvas:GetHeight(), scale) end
	-- the route
	local nav = P.nav
	if nav and nav.line and nav.inst then
		local line = P.DrawLine(nav)
		local step = 0.008 / scale -- even spacing on screen at any zoom
		local last = #line - 3
		-- one dot every `step` along the whole line, carried over the bends so
		-- the spacing never bunches up where two stretches meet
		local carry, count = 0, 0
		-- leave a clear gap in the dots around each stair/lift marker
		local gaps, GAP = {}, 0.022 / scale
		for _, mk in ipairs(nav.marks or {}) do
			local gx, gy = Geo.MapPos(nav.inst, mk.x, mk.y, shown)
			if gx then gaps[#gaps + 1] = gx; gaps[#gaps + 1] = gy end
		end
		local function InGap(x, y)
			for g = 1, #gaps, 2 do if U.Dist(x, y, gaps[g], gaps[g + 1]) < GAP then return true end end
			return false
		end
		for i = 1, last, 2 do
			local ax, ay = Geo.MapPos(nav.inst, line[i], line[i + 1], shown)
			local bx, by = Geo.MapPos(nav.inst, line[i + 2], line[i + 3], shown)
			if ax and bx then
				-- a straight-line guess (no known way): grey and dashed
				local guess = P.IsGuess(nav, i, last)
				local r, g, b, a, size = U.RouteStyle(guess)
				local len = U.Dist(ax, ay, bx, by)
				local d = carry
				while d < len do
					count = count + 1
					if not guess or count % 4 < 2 then
						local x, y = ax + (bx - ax) * d / len, ay + (by - ay) * d / len
						if x >= 0 and x <= 1 and y >= 0 and y <= 1 and not InGap(x, y) then Dot(x, y, size / scale, r, g, b, a) end
					end
					d = d + step
				end
				carry = d - len
			end
		end
	end
end

-- Only the route moves while the map is open; icons are redrawn when something changes.
function W.RedrawDots()
	if not canvas or not WorldMapFrame:IsShown() then return end
	local shown = WorldMapFrame:GetMapID()
	if shown then DrawDots(shown) end
end

function W.Redraw()
	if not canvas or not WorldMapFrame:IsShown() then return end
	W.RefreshStop()
	for i = 1, pinUsed do pinPool[i]:Hide() end
	pinUsed = 0
	local shown = WorldMapFrame:GetMapID()
	if not shown then return end
	-- keep our layers above the map's own (explored areas etc.), whose levels move as the map opens
	local base = canvas:GetFrameLevel() or 1
	dotLayer:SetFrameLevel(math.min(base + 2000, 9000))
	overlay:SetFrameLevel(math.min(base + 2100, 9100))
	local tgt = P.Target()
	DrawDots(shown)

	-- layers (only on the map they belong to)
	for _, e in ipairs(L.ForMap(shown)) do
		e.mapID, e.dx, e.dy = shown, e.x, e.y
		e.isTarget = tgt and tgt.mapID == shown and math.abs(tgt.x - e.x) < 1e-4 and math.abs(tgt.y - e.y) < 1e-4
		PlacePin(e, e.dungeons and 18 or e.quest and 13 or 12)
	end

	-- quest run stops still to come, numbered
	local targetDrawn = false
	if ns.Trip and ns.Trip.Active() then
		local stops, cur = ns.Trip.Stops(), ns.Trip.Index()
		for k = cur, #stops do
			local st = stops[k]
			local x, y = OnThisMap(st.mapID, st.x / 100, st.y / 100, shown)
			if x then
				local isT = k == cur
				targetDrawn = targetDrawn or isT
				PlacePin({ tex = st.icon or "Interface\\GossipFrame\\ActiveQuestIcon", name = ns.Trip.Label(st, k, #stops), mapID = st.mapID,
					x = st.x / 100, y = st.y / 100, dx = x, dy = y, isTarget = isT, tripStop = k }, isT and 16 or 13)
			end
		end
	end
	-- where the route goes up or down (stairs, lifts) inside a city
	local nav = P.nav
	if nav and nav.marks and nav.inst and ns.Indoor then
		for _, mk in ipairs(nav.marks) do
			local x, y = Geo.MapPos(nav.inst, mk.x, mk.y, shown)
			if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				local up = mk.up or mk.kind == "up"
				PlacePin({ mark = true, tex = up and 293773 or 293770, name = ns.Indoor.Say(mk), dx = x, dy = y }, 20)
			end
		end
	end
	-- your pins
	if S().showPins then
		for _, pin in ipairs(P.All()) do
			local x, y = OnThisMap(pin.mapID, pin.x, pin.y, shown)
			if x then
				local isT = P.IsTarget(pin)
				targetDrawn = targetDrawn or isT
				PlacePin({ pin = pin, tex = P.Tex(pin.icon), name = P.Label(pin), mapID = pin.mapID, x = pin.x, y = pin.y,
					dx = x, dy = y, isTarget = isT }, 16)
			end
		end
	end
	-- a target that isn't one of your pins or on a layer here
	if tgt and not targetDrawn then
		local x, y = OnThisMap(tgt.mapID, tgt.x, tgt.y, shown)
		if x then
			PlacePin({ tex = U.TargetTex(tgt.tex), name = tgt.name, mapID = tgt.mapID, x = tgt.x, y = tgt.y,
				dx = x, dy = y, isTarget = true }, 16)
		end
	end
end

---------------------------------------------------------------------------
-- Dropping pins
---------------------------------------------------------------------------
local function CursorOnMap()
	local sc = WorldMapFrame.ScrollContainer
	if sc and sc.GetNormalizedCursorPosition then
		local ok, x, y = pcall(sc.GetNormalizedCursorPosition, sc)
		if ok and x then return x, y end
	end
	if not canvas then return end
	local cx, cy = GetCursorPosition()
	local s = canvas:GetEffectiveScale()
	local l, t = canvas:GetLeft(), canvas:GetTop()
	if not l then return end
	return (cx / s - l) / canvas:GetWidth(), (t - cy / s) / canvas:GetHeight()
end

function W.SetPlacing(on)
	W.placing = on and true or false
	if W.addButton then W.addButton:SetText(W.placing and "Click the map..." or "Add pin") end
end

---------------------------------------------------------------------------
-- The game's own quest icons on the map: Alt+click one to route there.
---------------------------------------------------------------------------
local questHooked = setmetatable({}, { __mode = "k" })
local lastQuestClick = -1
local function QuestPins()
	local out = {}
	local pools = WorldMapFrame.pinPools
	if type(pools) ~= "table" then return out end
	for tpl, pool in pairs(pools) do
		if type(tpl) == "string" and tpl:find("Quest") and not tpl:find("Blob") and type(pool) == "table" and pool.EnumerateActive then
			for pin in pool:EnumerateActive() do out[#out + 1] = pin end
		end
	end
	return out
end
local function QuestName(id)
	local t = id and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
	if (not t or t == "") and id and C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetInfo then
		local i = C_QuestLog.GetLogIndexForQuestID(id)
		local info = i and C_QuestLog.GetInfo(i)
		t = info and info.title
	end
	return (t and t ~= "") and t or "Quest"
end
function W.RouteToQuestPin(pin)
	local x, y = pin:GetPosition()
	local mapID = WorldMapFrame:GetMapID()
	if not (x and y and mapID) then return false end
	local id = pin.questID
	local inLog = id and C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
	-- "?" for a quest you have (go and finish it / hand it in), "!" for one on offer
	P.SetTarget(mapID, x, y, QuestName(id), inLog and 132048 or 132049)
	lastQuestClick = GetTime and GetTime() or 0
	return true
end
function W.HookQuestPins()
	if U.InCombat() then return end -- the game's pins are secure; hook them after combat (next map open)
	for _, pin in ipairs(QuestPins()) do
		if not questHooked[pin] and pin.HookScript then
			questHooked[pin] = true
			pin:HookScript("OnMouseUp", function(self, button)
				if button == "LeftButton" and IsAltKeyDown and IsAltKeyDown() then U.Guard("routing to a quest", W.RouteToQuestPin, self) end
			end)
			pin:HookScript("OnEnter", function(self)
				if GameTooltip:IsOwned(self) then
					GameTooltip:AddLine("Alt+click: route here (MapPal)", 0.5, 0.8, 1); GameTooltip:Show()
				end
			end)
		end
	end
end
-- the quest icon under the cursor, if any
local function QuestPinAt(x, y)
	local best, bd
	for _, pin in ipairs(QuestPins()) do
		local ok, px, py = pcall(pin.GetPosition, pin)
		if ok and px then
			local d = U.Dist(x, y, px, py)
			if d < 0.012 / CanvasScale() and (not bd or d < bd) then best, bd = pin, d end
		end
	end
	return best
end

local function TryDrop(button)
	if button ~= "LeftButton" then return false end
	if not (W.placing or (IsAltKeyDown and IsAltKeyDown())) then return false end
	local x, y = CursorOnMap()
	local mapID = WorldMapFrame:GetMapID()
	if not (x and mapID and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return false end
	-- Alt+click on one of the game's quest icons: route there, no new pin
	if not W.placing then
		if GetTime and GetTime() - lastQuestClick < 0.5 then return true end
		local qp = QuestPinAt(x, y)
		if qp and W.RouteToQuestPin(qp) then return true end
	end
	W.SetPlacing(false)
	local pin = P.Add(mapID, x, y)
	if S().routeNewPin then P.TargetPin(pin) end
	ns.Editor.Open(pin, nil)
	return true
end
W.TryDrop = TryDrop

---------------------------------------------------------------------------
-- Map buttons: layers menu + Add pin
---------------------------------------------------------------------------
local function LayerItems()
	local OnOff = ns.Kit.OnOff
	local items = { { header = "Show on the map" } }
	for _, l in ipairs(L.LIST) do
		items[#items + 1] = { l.label, function()
			if l.key == "quests" and not L.HasQuestPal() then return "|cff808080needs QuestPal|r" end
			return OnOff(L.On(l.key))
		end, function() L.Toggle(l.key) end, l.tip, icon = l.tex }
	end
	items[#items + 1] = { column = true }
	items[#items + 1] = { header = "MapPal" }
	items[#items + 1] = { "All icons", function() return OnOff(S().layersOn) end, function() S().layersOn = not S().layersOn; W.Redraw() end,
		"Turn every icon type in this list off, or back on, in one click." }
	items[#items + 1] = { "My pins", function() return OnOff(S().showPins) end, function() S().showPins = not S().showPins; W.Redraw() end }
	items[#items + 1] = { "Learned roads", function() return OnOff(S().showRoads) end, function() S().showRoads = not S().showRoads; W.Redraw() end,
		"The trails MapPal has recorded as you travelled, as faint dots. Routes follow these." }
	items[#items + 1] = { "Stop the route", function() local t = P.Target(); return t and ("|cffffffff" .. (t.name or "") .. "|r") or "|cff808080none|r" end,
		function() P.ClearTarget() end, "Stop heading to the current target." }
	items[#items + 1] = { "More settings...", nil, function() ns.Minimap.ToggleMenu(nil) end }
	ns.Minimap.NearestItems(items)
	return items
end

local layerMenu
local function ToggleLayers(anchor)
	layerMenu = layerMenu or ns.Kit.Menu({ name = "MapPalLayerMenu", title = "MapPal: map icons", width = 230, items = LayerItems(),
		footer = "Alt+click the map to drop a pin, or a quest icon to route to it. Click any icon to route there." })
	layerMenu:Toggle(anchor)
	if layerMenu.frame then layerMenu.frame:SetFrameStrata("FULLSCREEN_DIALOG") end
end
W.ToggleLayers = ToggleLayers

local function MakeButtons()
	local parent = WorldMapFrame.ScrollContainer or WorldMapFrame
	local b = CreateFrame("Button", "MapPalMapButton", parent)
	b:SetSize(30, 30)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", 34, -12) -- clear of the map frame's edge art, which covers the canvas corner
	b:SetFrameLevel((parent:GetFrameLevel() or 1) + 600)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(22, 22); bg:SetPoint("CENTER")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(20, 20); icon:SetPoint("CENTER")
	icon:SetTexture(ns.Kit.ICON)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(52, 52); border:SetPoint("TOPLEFT", -1, 1)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	b:SetScript("OnClick", function(self) ToggleLayers(self) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(ns.Kit.Tex(ns.Kit.ICON, 0) .. " MapPal", 1, 1, 1)
		GameTooltip:AddLine("|cffffffffClick:|r choose what shows on the map.", 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine("|cffffffffAlt+click the map:|r drop a pin.", 0.8, 0.8, 0.8, true); GameTooltip:AddLine("|cffffffffAlt+click a quest icon:|r route to it.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local add = CreateFrame("Button", "MapPalAddPinButton", parent, "UIPanelButtonTemplate")
	add:SetSize(110, 22)
	add:SetPoint("LEFT", b, "RIGHT", 4, 0)
	add:SetFrameLevel(b:GetFrameLevel())
	add:SetText("Add pin")
	add:SetScript("OnClick", function() W.SetPlacing(not W.placing) end)
	add:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Add pin", 1, 1, 1)
		GameTooltip:AddLine("Click this, then click the map where the pin goes. Shortcut: Alt+click the map.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	add:SetScript("OnLeave", function() GameTooltip:Hide() end)
	W.addButton = add

	local stop = CreateFrame("Button", "MapPalStopRouteButton", parent, "UIPanelButtonTemplate")
	stop:SetSize(100, 22)
	stop:SetPoint("LEFT", add, "RIGHT", 4, 0)
	stop:SetFrameLevel(b:GetFrameLevel())
	stop:SetText("Stop route")
	function W.StopRoute() P.ClearTarget(); W.RefreshStop(); W.Redraw() end
	stop:SetScript("OnClick", function() W.StopRoute() end)
	stop:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local t = P.Target()
		GameTooltip:SetText("Stop route", 1, 1, 1)
		GameTooltip:AddLine("Stop heading to " .. (t and t.name or "the current target") .. " and clear the line.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	stop:SetScript("OnLeave", function() GameTooltip:Hide() end)
	stop:Hide()
	W.stopButton = stop
end

-- the Stop route button shows only while a route is running
function W.RefreshStop()
	local s = W.stopButton
	if not s then return end
	if P.Target() then s:Show() else s:Hide() end
end

local hooked = false
function W.Init()
	if hooked or not WorldMapFrame then return end
	hooked = true
	canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas() or WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
	if not canvas then U.Print("couldn't find the world map's drawing area; map icons are off."); return end
	overlay = CreateFrame("Frame", "MapPalMapOverlay", canvas)
	overlay:SetAllPoints(canvas)
	overlay:SetFrameLevel((canvas:GetFrameLevel() or 1) + 1000)
	dotLayer = CreateFrame("Frame", nil, canvas)
	dotLayer:SetAllPoints(canvas)
	dotLayer:SetFrameLevel((canvas:GetFrameLevel() or 1) + 900)

	local function Later() W.Redraw(); if C_Timer then C_Timer.After(0.1, function() U.Guard("finding quest icons", W.HookQuestPins) end) end end
	WorldMapFrame:HookScript("OnShow", Later)
	WorldMapFrame:HookScript("OnHide", function() W.SetPlacing(false) end)
	for _, m in ipairs({ "OnMapChanged", "OnCanvasScaleChanged", "OnCanvasSizeChanged" }) do
		if type(WorldMapFrame[m]) == "function" then hooksecurefunc(WorldMapFrame, m, Later) end
	end
	if canvas.HookScript then canvas:HookScript("OnSizeChanged", Later) end

	-- clicks on the map: drop a pin (Alt+click, or after "Add pin")
	-- 1.35.0: a hooked script, not AddCanvasClickHandler. The game calls canvas click handlers inside its own click
	-- code, so the rest of that click (opening a zone, redrawing pins) ran as MapPal's and got blocked in combat
	-- ("MapPal tried Frame:SetPassThroughButtons()"). A hook runs on its own, after the game is done.
	if WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.HookScript then
		WorldMapFrame.ScrollContainer:HookScript("OnMouseUp", function(_, button) U.Guard("dropping a pin", TryDrop, button) end)
	elseif type(WorldMapFrame.AddCanvasClickHandler) == "function" then
		WorldMapFrame:AddCanvasClickHandler(function(_, button) local ok, r = U.Guard("dropping a pin", TryDrop, button); return ok and r end, 100)
	end
	MakeButtons()

	-- keep the route line fresh while the map is open
	local acc = 0
	overlay:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc > 1 then acc = 0; U.Guard("drawing the route on the world map", W.RedrawDots) end
	end)
end
