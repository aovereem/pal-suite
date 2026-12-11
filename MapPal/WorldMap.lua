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
	if e.title then GameTooltip:AddLine(e.title, 1, 0.82, 0) end
	for _, l in ipairs(e.lines or {}) do GameTooltip:AddLine(l, 0.9, 0.9, 0.9) end
	local inst, px, py = Geo.Player()
	local ti, tx, ty = Geo.World(e.mapID, e.x, e.y)
	if inst and ti == inst then GameTooltip:AddLine(U.Yards(U.Dist(px, py, tx, ty)) .. " away", 0.7, 0.7, 0.7) end
	if e.isTarget then
		GameTooltip:AddLine("|cffffffffLeft-click:|r stop the route", 0.8, 0.8, 0.8)
	else
		GameTooltip:AddLine("|cffffffffLeft-click:|r route here", 0.8, 0.8, 0.8)
	end
	if e.pin then GameTooltip:AddLine("|cffffffffRight-click:|r change or delete", 0.8, 0.8, 0.8)
	elseif e.npc or e.layer then GameTooltip:AddLine("|cffffffffRight-click:|r keep as your own pin", 0.8, 0.8, 0.8) end
	GameTooltip:Show()
end

local function PinClick(self, button)
	local e = self.entry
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
	b:SetSize(size, size)
	b:SetFrameLevel(overlay:GetFrameLevel() + (e.pin and 30 or e.isTarget and 40 or 10))
	ns.SetIcon(b, e.tex)
	-- the minimap-button ring: its art sits off-centre, so line its hole up with the icon
	-- the gold ring marks your own pins (and the target), not the many layer icons
	local isIcon = e.tex and e.tex:find("^Interface\\Icons\\") and (e.pin or e.isTarget) and true or false
	b.ring:SetShown(isIcon)
	local k = size / 17
	b.ring:SetSize(53 * k, 53 * k)
	b.ring:ClearAllPoints()
	b.ring:SetPoint("TOPLEFT", b, "CENTER", -15.5 * k, 14.5 * k)
	b.glow:SetSize(size * 2.2, size * 2.2)
	b.glow:SetShown(e.isTarget and true or false)
	b:ClearAllPoints()
	b:SetPoint("CENTER", canvas, "TOPLEFT", e.dx * canvas:GetWidth() / s, -e.dy * canvas:GetHeight() / s)
	b:Show()
end

local function Dot(x, y, size, r, g, b, a)
	dotUsed = dotUsed + 1
	local t = dotPool[dotUsed]
	if not t then
		t = dotLayer:CreateTexture(nil, "OVERLAY")
		t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- a soft white circle, tinted below
		dotPool[dotUsed] = t
	end
	t:SetVertexColor(r, g, b, a)
	t:SetSize(size, size)
	t:ClearAllPoints()
	t:SetPoint("CENTER", dotLayer, "TOPLEFT", x * canvas:GetWidth(), -y * canvas:GetHeight())
	t:Show()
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
	local list = {}
	local n = ns.Roads.Points(inst)
	if n then
		for i = 1, #n.x do
			local mx, my = Geo.MapPos(inst, n.x[i], n.y[i], shown)
			if mx and mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then
				list[#list + 1] = mx; list[#list + 1] = my
				if #list > 8000 then break end
			end
		end
	end
	roadCache.key, roadCache.list = key, list
	return list
end

local function DrawDots(shown)
	for i = 1, dotUsed do dotPool[i]:Hide() end
	dotUsed = 0
	local scale = CanvasScale()
	-- learned roads, faint
	if S().showRoads then
		local d = RoadDots(shown)
		for i = 1, #d, 2 do Dot(d[i], d[i + 1], 3 / scale, 0.85, 0.7, 0.4, 0.55) end
	end
	-- the route
	local nav = P.nav
	if nav and nav.line and nav.inst then
		local line = nav.line
		local step = 0.007 / scale -- even spacing on screen at any zoom
		for i = 1, #line - 3, 2 do
			local ax, ay = Geo.MapPos(nav.inst, line[i], line[i + 1], shown)
			local bx, by = Geo.MapPos(nav.inst, line[i + 2], line[i + 3], shown)
			if ax and bx then
				local len = U.Dist(ax, ay, bx, by)
				local n = math.max(1, math.floor(len / step))
				for k = 0, n - 1 do
					local x, y = ax + (bx - ax) * k / n, ay + (by - ay) * k / n
					if x >= 0 and x <= 1 and y >= 0 and y <= 1 then Dot(x, y, 6 / scale, 1, 0.82, 0, 0.9) end
				end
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
		PlacePin(e, e.quest and 16 or 13)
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
					x = st.x / 100, y = st.y / 100, dx = x, dy = y, isTarget = isT, tripStop = k }, isT and 20 or 16)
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
					dx = x, dy = y, isTarget = isT }, 20)
			end
		end
	end
	-- a target that isn't one of your pins or on a layer here
	if tgt and not targetDrawn then
		local x, y = OnThisMap(tgt.mapID, tgt.x, tgt.y, shown)
		if x then
			PlacePin({ tex = tgt.tex or "Interface\\Icons\\INV_Misc_Map_01", name = tgt.name, mapID = tgt.mapID, x = tgt.x, y = tgt.y,
				dx = x, dy = y, isTarget = true }, 20)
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

local function TryDrop(button)
	if button ~= "LeftButton" then return false end
	if not (W.placing or (IsAltKeyDown and IsAltKeyDown())) then return false end
	local x, y = CursorOnMap()
	local mapID = WorldMapFrame:GetMapID()
	if not (x and mapID and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return false end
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
		footer = "Alt+click the map to drop a pin. Click any icon to route there." })
	layerMenu:Toggle(anchor)
	if layerMenu.frame then layerMenu.frame:SetFrameStrata("FULLSCREEN_DIALOG") end
end
W.ToggleLayers = ToggleLayers

local function MakeButtons()
	local parent = WorldMapFrame.ScrollContainer or WorldMapFrame
	local b = CreateFrame("Button", "MapPalMapButton", parent)
	b:SetSize(30, 30)
	b:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -8)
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
		GameTooltip:AddLine("|cffffffffAlt+click the map:|r drop a pin.", 0.8, 0.8, 0.8, true)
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

	local function Later() W.Redraw() end
	WorldMapFrame:HookScript("OnShow", Later)
	WorldMapFrame:HookScript("OnHide", function() W.SetPlacing(false) end)
	for _, m in ipairs({ "OnMapChanged", "OnCanvasScaleChanged", "OnCanvasSizeChanged" }) do
		if type(WorldMapFrame[m]) == "function" then hooksecurefunc(WorldMapFrame, m, Later) end
	end
	if canvas.HookScript then canvas:HookScript("OnSizeChanged", Later) end

	-- clicks on the map: drop a pin (Alt+click, or after "Add pin")
	if type(WorldMapFrame.AddCanvasClickHandler) == "function" then
		WorldMapFrame:AddCanvasClickHandler(function(_, button) local ok, r = U.Guard("dropping a pin", TryDrop, button); return ok and r end, 100)
	elseif WorldMapFrame.ScrollContainer then
		WorldMapFrame.ScrollContainer:HookScript("OnMouseUp", function(_, button) U.Guard("dropping a pin", TryDrop, button) end)
	end
	MakeButtons()

	-- keep the route line fresh while the map is open
	local acc = 0
	overlay:SetScript("OnUpdate", function(_, el)
		acc = acc + el
		if acc > 1 then acc = 0; U.Guard("drawing the route on the world map", W.RedrawDots) end
	end)
end
