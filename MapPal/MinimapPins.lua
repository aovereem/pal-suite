-- On the minimap: your pins nearby, the target (held at the edge when it's
-- further away), and a dotted route to it. A line under the minimap says how
-- far and how long. Also records the trails that become MapPal's roads.
local _, ns = ...
local U, Geo, P = ns.U, ns.Geo, ns.Pins
local M = {}
ns.MiniPins = M

local function S() return ns.db.settings end

-- How many yards the minimap shows edge to edge, per zoom level.
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local layer, hud
local pinPool, pinUsed = {}, 0
local dotPool, dotUsed = {}, 0

local function GetPin()
	pinUsed = pinUsed + 1
	local b = pinPool[pinUsed]
	if not b then
		b = CreateFrame("Button", nil, layer)
		b:SetSize(14, 14)
		b.bg = b:CreateTexture(nil, "BORDER")
		b.bg:SetPoint("TOPLEFT", -1, 1)
		b.bg:SetPoint("BOTTOMRIGHT", 1, -1)
		b.bg:SetColorTexture(0, 0, 0, 0.85)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.glow = b:CreateTexture(nil, "BACKGROUND")
		b.glow:SetTexture("Interface\\Cooldown\\star4")
		b.glow:SetBlendMode("ADD")
		b.glow:SetPoint("CENTER")
		b.glow:SetSize(30, 30)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.name or "", 1, 1, 1)
			if self.dist then GameTooltip:AddLine(U.Yards(self.dist) .. " away", 0.7, 0.7, 0.7) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		pinPool[pinUsed] = b
	end
	return b
end

local function GetDot()
	dotUsed = dotUsed + 1
	local t = dotPool[dotUsed]
	if not t then
		t = layer:CreateTexture(nil, "OVERLAY", nil, 2)
		t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		t:SetSize(5, 5)
		t.rim = layer:CreateTexture(nil, "OVERLAY", nil, 0) -- dark rim so the line reads on pale ground
		t.rim:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
		t.rim:SetPoint("CENTER", t, "CENTER")
		for _, x in ipairs({ t, t.rim }) do -- no pixel snapping: keeps the row of dots straight
			if x.SetSnapToPixelGrid then pcall(x.SetSnapToPixelGrid, x, false) end
			if x.SetTexelSnappingBias then pcall(x.SetTexelSnappingBias, x, 0) end
		end
		dotPool[dotUsed] = t
	end
	return t
end

local function Square()
	local shape = GetMinimapShape and GetMinimapShape()
	return shape == "SQUARE"
end

-- Is a minimap offset (pixels from the centre) inside the visible map?
local function Inside(x, y, half)
	if Square() then return math.abs(x) <= half and math.abs(y) <= half end
	return x * x + y * y <= half * half
end

local function ToEdge(x, y, half)
	if Square() then
		local m = math.max(math.abs(x), math.abs(y))
		return x * half / m, y * half / m
	end
	local d = math.sqrt(x * x + y * y)
	return x * half / d, y * half / d
end

-- The view: player position and how to turn a world point into a minimap offset.
local function View()
	local inst, px, py, mapID = Geo.Player()
	if not inst then return nil end
	local b = Geo.Basis(mapID)
	if not b then return nil end
	local zoom = Minimap:GetZoom() or 0
	local indoors = IsIndoors and IsIndoors()
	local diam = (indoors and INDOOR or OUTDOOR)[zoom] or OUTDOOR[0]
	local ppy = Minimap:GetWidth() / diam
	local cosf, sinf = 1, 0
	if GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing then
		local ok, f = pcall(GetPlayerFacing)
		if ok and type(f) == "number" and not U.Secret(f) then M.lastFacing = f end
		if M.lastFacing then cosf, sinf = math.cos(M.lastFacing), math.sin(M.lastFacing) end
	end
	return {
		inst = inst, px = px, py = py, diam = diam, half = Minimap:GetWidth() / 2 - 4,
		at = function(wx, wy)
			local e, n = Geo.EastNorth(b, wx - px, wy - py)
			return (e * cosf + n * sinf) * ppy, (-e * sinf + n * cosf) * ppy
		end,
	}
end
M.View = View

local function Place(b, x, y, tex, name, dist, glow)
	local plain = tex == U.PLAIN
	b:SetSize(plain and 9 or 14, plain and 9 or 14)
	ns.SetIcon(b, tex)
	b.name, b.dist = name, dist
	b.glow:SetShown(glow and not plain and true or false)
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", x, y)
	b:Show()
end

function M.Draw()
	for i = 1, pinUsed do pinPool[i]:Hide() end
	for i = 1, dotUsed do dotPool[i]:Hide(); dotPool[i].rim:Hide() end
	pinUsed, dotUsed = 0, 0
	local v = View()
	local nav = P.nav
	if not v then return end

	-- the route
	if nav and nav.line and nav.inst == v.inst and S().minimapRoute then
		local spacing = v.diam / 16
		local line, left = P.DrawLine(nav), 0
		local shown = 0
		for i = 1, #line - 3, 2 do
			local ax, ay, bx, by = line[i], line[i + 1], line[i + 2], line[i + 3]
			local len = U.Dist(ax, ay, bx, by)
			local d = left
			while d < len and shown < 60 do
				local wx, wy = ax + (bx - ax) * d / len, ay + (by - ay) * d / len
				local x, y = v.at(wx, wy)
				if not Inside(x, y, v.half) then shown = 99 break end
				local guess = P.IsGuess(nav, i, #line - 3)
				local r, g, b, a, size = U.RouteStyle(guess)
				local t = GetDot()
				t:SetVertexColor(r, g, b, a)
				-- the minimap is small: dots a bit over half the world map's size, thin rim
				local s = math.max(2.5, size * 0.6)
				t:SetSize(s, s)
				t.rim:SetVertexColor(0, 0, 0, a * 0.8)
				t.rim:SetSize(s + 2, s + 2)
				t.rim:Show()
				t:ClearAllPoints()
				t:SetPoint("CENTER", Minimap, "CENTER", x, y)
				t:Show()
				shown = shown + 1
				d = d + spacing
			end
			if shown >= 60 then break end
			left = d - len
		end
	end

	-- your pins nearby
	local targetDone = false
	if S().minimapPins then
		for _, pin in ipairs(P.All()) do
			local inst, wx, wy = Geo.World(pin.mapID, pin.x, pin.y)
			if inst == v.inst then
				local x, y = v.at(wx, wy)
				local isT = P.IsTarget(pin)
				if isT then targetDone = true end
				if Inside(x, y, v.half) or isT then
					if not Inside(x, y, v.half) then x, y = ToEdge(x, y, v.half) end
					Place(GetPin(), x, y, P.Tex(pin.icon), P.Label(pin), U.Dist(v.px, v.py, wx, wy), isT)
				end
			end
		end
	end
	local t = P.Target()
	if t and not targetDone then
		local inst, wx, wy = Geo.World(t.mapID, t.x, t.y)
		if inst == v.inst then
			local x, y = v.at(wx, wy)
			if not Inside(x, y, v.half) then x, y = ToEdge(x, y, v.half) end
			Place(GetPin(), x, y, U.TargetTex(t.tex), t.name, U.Dist(v.px, v.py, wx, wy), true)
		end
	end
end

-- "(icon) Name  420 yd  0:35  by road"
function M.HudText()
	local t, nav = P.Target(), P.nav
	if not t then return nil end
	local head = ns.Kit.Tex(t.tex or "Interface\\Icons\\INV_Misc_Map_01", 0) .. " " .. (t.name or "Target")
	if not nav then return head end
	if nav.far then return head .. "  |cff999999" .. nav.far .. "|r" end
	local left = P.Remaining(nav)
	-- your speed is secret in combat: keep the last one we could read
	local speed = GetUnitSpeed and GetUnitSpeed("player")
	if type(speed) == "number" and not U.Secret(speed) and speed >= 1 then M.lastSpeed = speed end
	speed = M.lastSpeed or 7
	local how = nav.searching and not nav.recheck and "|cff999999finding the way...|r"
		or nav.noWalk and "|cffff7777no way on foot: take a flight, boat or zeppelin|r"
		or nav.noWay and "|cffff7777no way found, straight|r"
		or nav.partial and "|cffffaa55walk as close as you can|r"
		or nav.indoor and ("|cff88dd88inside " .. nav.indoor .. "|r")
		or nav.ground and "|cff88dd88walkable route|r"
		or nav.indoors and "|cffccccccstraight line: no map indoors here|r"
		or nav.byRoad and "|cffd9b366by road|r" or "|cffccccccstraight line|r"
	-- second line: the one thing to do next
	local nxt
	local mk = nav.marks and nav.marks[1]
	if mk and ns.Indoor then
		-- stairs or a lift coming up
		local _, px, py = Geo.Player()
		local d = px and U.Dist(px, py, mk.x, mk.y)
		nxt = "Next: " .. ns.Indoor.Say(mk) .. (d and d > 10 and (", " .. U.Yards(d) .. " ahead") or "")
	elseif nav.step then
		nxt = "Then " .. nav.step
	elseif nav.via and #nav.via > 0 then
		nxt = "Take the " .. table.concat(nav.via, ", ")
	end
	if nav.indoor then how = "" end -- the next step says it all
	local top = ("%s  |cffffffff%s|r  %s"):format(head, U.Yards(left), U.Clock(left / speed))
	if how ~= "" then top = top .. "  " .. how end
	if nxt then top = top .. "\n|cffffd200" .. nxt .. "|r" end
	return top
end

local function DrawHud()
	if not hud then return end
	local txt = S().showHud and M.HudText()
	if txt then hud:SetText(txt); hud:Show() else hud:Hide() end
end

---------------------------------------------------------------------------
-- Recording trails
---------------------------------------------------------------------------
local function CanRecord()
	if not S().learnRoads then return false end
	if UnitOnTaxi and UnitOnTaxi("player") then return false end
	if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end
	if IsInInstance and IsInInstance() then return false end
	if IsFlying and IsFlying() then return false end
	return true
end

function M.Tick(now)
	if CanRecord() then
		local inst, x, y = Geo.Player()
		if inst then ns.Roads.Record(inst, x, y) else ns.Roads.Break() end
	else
		ns.Roads.Break()
	end
end

function M.Init()
	if layer or not Minimap then return end
	layer = CreateFrame("Frame", "MapPalMinimapLayer", Minimap)
	layer:SetAllPoints(Minimap)
	layer:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 5)
	hud = Minimap:CreateFontString("MapPalMinimapText", "OVERLAY", "GameFontNormalSmall")
	hud:SetPoint("TOP", Minimap, "BOTTOM", 0, -18)
	hud:SetWidth(260)
	hud:Hide()
	local fast, slow = 0, 0
	layer:SetScript("OnUpdate", function(_, el)
		fast, slow = fast + el, slow + el
		local now = GetTime and GetTime() or 0
		if slow >= 0.5 then
			slow = 0
			U.Guard("recording roads", M.Tick, now)
		end
		if fast >= 0.08 then
			fast = 0
			U.Guard("working out the route", P.UpdateNav, now)
			U.Guard("drawing on the minimap", M.Draw)
			U.Guard("the line under the minimap", DrawHud)
		end
	end)
end
