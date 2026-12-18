-- MapPal Floors view: the dungeon's floors stacked in 3D, slightly apart, the ones above the floor you're
-- looking at peeled up and faded. The floors are pictures made outside the game (tools/maps/iso/floors3d.py)
-- at 8 view angles; the route, the bosses and the floor you look at are drawn live on top.
local _, ns = ...
local U = ns.U
local DM = ns.DungeonMap
local F = {}
DM.Floors = F
local function S() return ns.db.settings end
local SKULL = 311238
local DIR = "Interface\\AddOns\\MapPal\\Maps\\Floors\\"
local box, cv, bg, label
local texs, lines, marks = {}, {}, {}
local zoom, panX, panY = 1, 0, 0
local cur -- { id =, page =, d = data, fi = focus floor index }
local VIEW = 512

F.roomLabels = {}
F.hereLines = {}
function F.Has(id) return DM.FLOORS3D and DM.FLOORS3D[id] and true or false end
-- 1.44.1: maps whose pages are wings side by side (Scarlet Monastery, Dire Maul) keep one 3D set per wing:
-- DM.FLOORS3D[id] = { wings = { set, set ... } }; the wing holding the page is the one shown
function F.Data(id, page)
	local t = DM.FLOORS3D and DM.FLOORS3D[id]
	if not (t and t.wings) then return t end
	for _, w in ipairs(t.wings) do if F.FloorOfPage(w, page) then return w end end
	return t.wings[1]
end
function F.On(id) return F.Has(id) and S().dungeonFloors and true or false end
function F.Angle(d) local a = S().dungeonFloorsAngle or 1; return d.angles[a] and a or 1 end

-- world spot -> picture pixel (0-1024) at angle a, before the floor's own lift/peel
function F.Project(d, a, x, y, z)
	local ang = math.rad(a.ang)
	local ca, sa = math.cos(ang), math.sin(ang)
	local e, s = -(y - d.cy), -(x - d.cx)
	local rx, ry = e * ca - s * sa, e * sa + s * ca
	return rx * d.S - a.ox, ry * d.S * d.SQ - z * d.S * d.ZX - a.oy
end
-- floor index (1 = lowest) of a dungeon map page, and of a height
function F.FloorOfPage(d, page) for fi, p in ipairs(d.pages) do if p == page then return fi end end end
function F.FloorOfZ(id, d, z)
	if #d.pages == 1 then return 1 end
	if not z then return nil end
	local pages = DM.Pages(DM.MAPS[id])
	for fi, p in ipairs(d.pages) do
		local fl = pages[p] and pages[p].floor
		if fl and z >= fl[1] and z < fl[2] then return fi end
	end
end
-- a wing set: is this walk inside the wing's own map pictures? (other wings' legs aren't drawn on it)
function F.InWing(id, d, pts)
	local pages = DM.Pages(DM.MAPS[id])
	for _, p in ipairs(pts or {}) do
		local inside = false
		for _, pg in ipairs(d.pages) do
			local m = pages[pg]
			if m and m.top and p[1] <= m.top and p[1] >= m.top - 1024 * m.ypp and p[2] <= m.left and p[2] >= m.left - 1024 * m.ypp then inside = true; break end
		end
		if not inside then return false end
	end
	return true
end
-- how far up a floor sits (picture px) and how it looks, with floor fi in focus
function F.Offset(d, f, fi)
	local dy = -(f - 1) * d.lift
	if f > fi then return dy - d.peel, 0.22, 1 end -- peeled away above
	if f < fi then return dy, 1, 0.45 end -- below: dimmed
	return dy, 1, 1
end

local linesOK
local function Line(i, sub)
	local l = lines[i]
	if not l then
		l = cv:CreateLine(nil, "ARTWORK", nil, sub)
		l:SetTexture("Interface\\Buttons\\WHITE8X8")
		lines[i] = l
	end
	l:SetDrawLayer("ARTWORK", sub)
	return l
end
local function LinesOK()
	if linesOK == nil then
		linesOK = false
		if type(cv.CreateLine) == "function" then
			local ok, l = pcall(cv.CreateLine, cv, nil, "ARTWORK", nil, 0)
			if ok and type(l) == "table" and type(l.SetThickness) == "function" and type(l.SetStartPoint) == "function" then
				l:SetTexture("Interface\\Buttons\\WHITE8X8"); l:Hide(); lines[1] = l; linesOK = true
			end
		end
	end
	return linesOK
end
-- 1.43.0: a boss mark opens the same boss card as the flat map
function F.ClickMark(m)
	if m.boss == true and m.name then DM.ShowBossCard(m.name) end
end
local function Mark(i)
	local b = marks[i]
	if not b then
		b = CreateFrame("Button", nil, cv)
		b:SetSize(18, 18)
		b.icon = b:CreateTexture(nil, "OVERLAY")
		b.icon:SetAllPoints()
		b.icon:SetTexture(SKULL)
		b.ring = b:CreateTexture(nil, "OVERLAY", nil, 1)
		b.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
		b.ring:Hide()
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.label:SetPoint("LEFT", b, "RIGHT", 1, 0)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.name or "", 1, 1, 1)
			if self.floorName then GameTooltip:AddLine(self.floorName, 0.8, 0.8, 0.8) end
			local api = rawget(_G, "DropPalAPI")
			if self.boss == true and api and (api.Boss or api.ShowEnemy) then GameTooltip:AddLine("Click: loot and abilities", 0, 1, 0) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self) F.ClickMark(self) end)
		marks[i] = b
	end
	return b
end

F.stairMarks = {}
function F.StairMark(i)
	local b = F.stairMarks[i]
	if not b then
		b = CreateFrame("Button", nil, cv)
		b:SetSize(22, 22)
		b:SetFrameLevel(cv:GetFrameLevel() + 10)
		b.icon = b:CreateTexture(nil, "OVERLAY")
		b.icon:SetAllPoints()
		b.glow = b:CreateTexture(nil, "OVERLAY", nil, 1)
		b.glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
		b.glow:SetBlendMode("ADD")
		b.glow:SetPoint("CENTER"); b.glow:SetSize(40, 40)
		b.glow:Hide()
		b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		b.label:SetPoint("LEFT", b, "RIGHT", 0, 0)
		b.label:SetShadowOffset(1, -1)
		b:SetScript("OnEnter", function(self)
			for _, o in ipairs(F.stairMarks) do if o:IsShown() and o.w == self.w then o.glow:Show() end end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tip or "", 1, 1, 1)
			GameTooltip:AddLine("Click to view", 0.6, 0.8, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function()
			for _, o in ipairs(F.stairMarks) do o.glow:Hide() end
			GameTooltip:Hide()
		end)
		b:SetScript("OnClick", function(self)
			if cur and self.to and cur.d.pages[self.to] then U.Guard("turning the dungeon map page", DM.Show, cur.id, cur.d.pages[self.to]) end
		end)
		F.stairMarks[i] = b
	end
	return b
end

local function Build()
	if box then return end
	local frame, view = DM.Parts()
	box = CreateFrame("Frame", nil, view)
	box:SetAllPoints(view)
	box:SetFrameLevel(view:GetFrameLevel() + 5)
	if box.SetClipsChildren then box:SetClipsChildren(true) end
	bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.07, 0.06, 0.05, 1)
	cv = CreateFrame("Frame", nil, box)
	cv:SetSize(VIEW, VIEW)
	cv:SetPoint("TOPLEFT")
	box:EnableMouse(true)
	box:EnableMouseWheel(true)
	box:SetScript("OnMouseWheel", function(self, dlt)
		local cx, cy = VIEW / 2, VIEW / 2
		if GetCursorPosition and self:GetLeft() then
			local x, y = GetCursorPosition()
			local sc = self:GetEffectiveScale()
			cx, cy = x / sc - self:GetLeft(), self:GetTop() - y / sc
		end
		F.Zoom(zoom * (dlt > 0 and 1.25 or 0.8), cx, cy)
	end)
	box:SetScript("OnMouseDown", function(self, btn)
		if btn ~= "LeftButton" then return end
		if zoom <= 1 then frame:StartMoving(); frame.moving = true; return end
		local x, y = GetCursorPosition()
		self.drag = { x, y, panX, panY, self:GetEffectiveScale() }
	end)
	box:SetScript("OnMouseUp", function(self)
		if frame.moving then frame.moving = nil; frame:GetScript("OnDragStop")(frame) end
		self.drag = nil
	end)
	box:SetScript("OnUpdate", function(self)
		local g = self.drag
		if not g then return end
		local x, y = GetCursorPosition()
		panX, panY = g[3] - (x - g[1]) / g[5], g[4] + (y - g[2]) / g[5]
		F.Layout()
	end)
	-- turn the view 45 degrees (the floors were drawn at 8 angles)
	local function Rot(dir, point, x)
		local b = CreateFrame("Button", nil, box)
		b:SetSize(28, 28)
		b:SetPoint(point, x, 8)
		b:SetFrameLevel(box:GetFrameLevel() + 20)
		local base = dir < 0 and "Interface\\Buttons\\UI-RotationLeft-Button-" or "Interface\\Buttons\\UI-RotationRight-Button-"
		b:SetNormalTexture(base .. "Up"); b:SetPushedTexture(base .. "Down")
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Round", "ADD")
		b:SetScript("OnClick", function() U.Guard("turning the floors view", F.Rotate, dir) end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(dir < 0 and "Turn left" or "Turn right", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		return b
	end
	box.rotL = Rot(-1, "BOTTOMLEFT", 8)
	box.rotR = Rot(1, "BOTTOMRIGHT", -8)
	label = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("BOTTOM", 0, 14)
	-- one button per floor, highest at the top: jump straight to a floor
	box.floorBtns = {}
	box:Hide()
end

function F.Rotate(dir)
	if not cur then return end
	local n = #cur.d.angles
	S().dungeonFloorsAngle = (F.Angle(cur.d) - 1 + dir) % n + 1
	F.Draw()
	F.Fit()
end
function F.Toggle()
	local _, _, id, page = DM.Parts()
	if not id then return end
	S().dungeonFloors = not S().dungeonFloors
	DM.Show(id, page)
end
-- called at the end of DM.Show: the floors view follows the map's page (the title arrows change floors)
function F.Sync(id, page)
	local frame, view, _, _, canvas = DM.Parts()
	-- 1.45: the Drawn / 3D / Game map tabs (DM.ViewTabs) replace the 3D button
	local on = F.On(id) and not DM.PaperOn(id)
	if not on then
		if box then box:Hide() end
		if canvas then canvas:Show() end
		cur = nil
		return false
	end
	Build()
	local d = F.Data(id, page)
	local newMap = not cur or cur.id ~= id or cur.d ~= d
	local old = cur or {}
	cur = { id = id, page = page, d = d, fi = F.FloorOfPage(d, page) or 1, wings = DM.FLOORS3D[id].wings ~= nil }
	local refit = newMap or old.fi ~= cur.fi
	canvas:Hide()
	frame.key:Hide()
	box:Show()
	F.Draw()
	F.FloorButtons()
	if refit then F.Fit() end
	return true
end

function F.Draw()
	if not cur then return end
	local id, d, fi = cur.id, cur.d, cur.fi
	local ai = F.Angle(d)
	local a = d.angles[ai]
	local pages = DM.Pages(DM.MAPS[id])
	-- the floors: one picture each, lowest first, sub-levels leave room for each floor's route lines
	for f = 1, #d.pages do
		local t = texs[f]
		if not t then t = cv:CreateTexture(nil, "ARTWORK", nil, -8 + (f - 1) * 5); texs[f] = t end
		t:SetTexture(DIR .. d.name .. "_F" .. (f - 1) .. "_A" .. (ai - 1))
		local dy, alpha, dim = F.Offset(d, f, fi)
		t.dy = dy
		t:SetAlpha(alpha)
		t:SetVertexColor(dim, dim, dim)
		t:Show()
	end
	-- 1.54.3: a map with fewer floors than the last one: hide the leftover pictures (BFD showed another map's floor)
	for f = #d.pages + 1, #texs do texs[f]:Hide() end
	-- the route: every leg, faint; the leg you're on, bright. Each piece sits with the floor it's on
	local nl = 0
	local lineOK = LinesOK()
	local sel, all = DM.Route(id)
	local nextK = DM.NextStop(id)
	local function P(p)
		local f = F.FloorOfZ(id, d, p[3]) or fi
		local u, v = F.Project(d, a, p[1], p[2], p[3])
		local dy, alpha = F.Offset(d, f, fi)
		return u, v + dy, f, alpha
	end
	-- a leg's floor changes once it stays on the new floor for 3 points (a stair landing doesn't count); the climb
	-- itself isn't drawn: both ends get the same letter instead (A on this floor goes to A on that one)
	local stairs = {} -- { letter, from floor, from spot, to floor, to spot, now = on the leg you're on }
	local function Stairwell(fa, pa, fb, pb, now)
		local lo, hi = math.min(fa, fb), math.max(fa, fb)
		for _, w in ipairs(stairs) do
			local wlo = w.fa < w.fb and w.pa or w.pb
			local plo = fa < fb and pa or pb
			if math.min(w.fa, w.fb) == lo and math.max(w.fa, w.fb) == hi and (wlo[1] - plo[1]) ^ 2 + (wlo[2] - plo[2]) ^ 2 < 144 then
				w.now = w.now or now
				return
			end
		end
		stairs[#stairs + 1] = { letter = string.char(64 + math.min(26, #stairs + 1)), fa = fa, pa = pa, fb = fb, pb = pb, now = now }
	end
	if DM.LayerOn("route") then
		for k = 1, #sel do
			local akey = k == 1 and DM.StartKey(DM.RouteDoor(id)) or sel[k - 1]
			local pts = DM.Leg(id, akey, sel[k])
			if pts and cur.wings and not F.InWing(id, d, pts) then pts = nil end
			if pts then
				local now = k == nextK
				local raw = {}
				for i, p in ipairs(pts) do raw[i] = F.FloorOfZ(id, d, p[3]) end
				local curF
				for i = 1, #pts do if raw[i] then curF = raw[i]; break end end
				curF = curF or fi
				-- the stair ends: from the last spot on the old floor walk back down (or up) the flight to its foot;
				-- from the first spot on the new floor walk on to where the climb levels out
				-- (never more than 12 yd from where the floor changes: thinned paths have long straight pieces)
				local function Near(q, o) return (q[1] - o[1]) ^ 2 + (q[2] - o[2]) ^ 2 < 144 end
				local function Flight(j, step, floor)
					local o = pts[j]
					while pts[j + step] and raw[j + step] == floor and Near(pts[j + step], o) do
						local dz = pts[j + step][3] - pts[j][3]
						if math.abs(dz) < 0.15 then break end
						j = j + step
					end
					return pts[j]
				end
				local lu, lv, la, lpf
				for i, p in ipairs(pts) do
					local r = raw[i]
					if r and r ~= curF and raw[i + 1] == r and raw[i + 2] == r then
						local j = i - 1
						while j > 1 and raw[j] ~= curF do j = j - 1 end
						local m = j + 1
						while m < i and raw[m] ~= r do m = m + 1 end
						if j >= 1 and raw[j] == curF then
							local dir = r > curF and 1 or -1
							-- foot on the old floor: back along the path while it keeps climbing towards the new floor
							local jj = j
							while pts[jj - 1] and raw[jj - 1] == curF and (pts[jj][3] - pts[jj - 1][3]) * dir > 0.15 and Near(pts[jj - 1], pts[j]) do jj = jj - 1 end
							Stairwell(curF, pts[jj], r, Flight(m, 1, r), now)
						end
						curF = r
					end
					-- each point sits with the floor its height belongs to, so nothing floats between two floors
					local pf = r or curF
					local u, v = F.Project(d, a, p[1], p[2], p[3])
					local dy, alpha = F.Offset(d, pf, fi)
					v = v + dy
					if pf ~= lpf then lu = nil end
					lpf = pf
					if lineOK and lu and (u - lu) ^ 2 + (v - lv) ^ 2 >= 9 then
						local base = -8 + (pf - 1) * 5
						if now then
							nl = nl + 1
							local e = Line(nl, base + 1)
							e.seg = { lu, lv, u, v }
							e:SetThickness(6); e:SetVertexColor(0, 0, 0, 0.8 * alpha); e:Show()
							nl = nl + 1
							local c = Line(nl, base + 2)
							c.seg = { lu, lv, u, v }
							c:SetThickness(3); c:SetVertexColor(0.3, 0.92, 1, alpha); c:Show()
						else
							nl = nl + 1
							local c = Line(nl, base + 1)
							c.seg = { lu, lv, u, v }
							c:SetThickness(2); c:SetVertexColor(0.3, 0.92, 1, 0.35 * alpha); c:Show()
						end
						lu, lv = u, v
					elseif not lu then lu, lv = u, v end
				end
			end
		end
	end
	F.stairs = stairs
	-- the lettered stair ends: an arrow up or down plus the letter, on both floors
	local ns_ = 0
	local pages_ = DM.Pages(DM.MAPS[id])
	for _, w in ipairs(stairs) do
		for side = 1, 2 do
			local f, p, other = w.fa, w.pa, w.fb
			if side == 2 then f, p, other = w.fb, w.pb, w.fa end
			local dy, alpha, dim = F.Offset(d, f, fi)
			local u, v = F.Project(d, a, p[1], p[2], p[3])
			ns_ = ns_ + 1
			local b = F.StairMark(ns_)
			b.u, b.v, b.w, b.to, b.f = u, v + dy, w, other, f
			b.icon:SetTexture(other > f and 293773 or 293770)
			b.label:SetText(w.letter)
			b.label:SetTextColor(w.now and 0.3 or 0.85, w.now and 0.92 or 0.85, w.now and 1 or 0.85)
			local toName = (pages_[d.pages[other]] or {}).name or "another floor"
			b.tip = ("%s: %s to %s"):format(w.letter, other > f and "Up" or "Down", toName)
			b:SetAlpha(f > fi and 0.35 or (f < fi and 0.75 or 1))
			b:SetSize(f == fi and 22 or 16, f == fi and 22 or 16)
			b:Show()
		end
	end
	for i = ns_ + 1, #F.stairMarks do F.stairMarks[i]:Hide() end
	for i = nl + 1, #lines do lines[i]:Hide() end
	-- the bosses on your route, on the floor you're looking at and the ones below it. A boss spot has no height:
	-- take it from the walking path that ends there, else the floor's usual height
	local function BossZ(i, f)
		for _, from in ipairs({ 0, sel[1], sel[2] }) do
			local pts = from ~= i and DM.Leg(id, from, i)
			if pts and pts[#pts] and pts[#pts][3] then return pts[#pts][3] end
		end
		return d.zmid and d.zmid[f] or 0
	end
	local nm = 0
	local num = {}
	if DM.LayerOn("route") then for k, i in ipairs(sel) do num[i] = k end end
	for i, b in ipairs(all) do
		local s = b[1]
		if b[2] and b[2] > 0 and s[2] and DM.LayerOn("boss") then
			local f = F.FloorOfPage(d, b[2])
			if f and f <= fi then
				local u, v = F.Project(d, a, s[2], s[3], s.z or BossZ(i, f))
				local dy, _, dim = F.Offset(d, f, fi)
				nm = nm + 1
				local m = Mark(nm)
				m.u, m.v = u, v + dy
				m.name, m.floorName = s[1], pages[b[2]].name
				m.icon:SetTexture(SKULL); m.door = nil; m.boss = s[4] ~= "event"
				m:SetAlpha(f == fi and 1 or 0.6)
				local face = DM.BossPortrait(m.icon, id, s[1])
				local sz = face and (f == fi and 16 or 12) or (f == fi and 16 or 12)
				m:SetSize(sz, sz)
				DM.PortraitRing(m, face)
				m.label:SetText(num[i] and tostring(num[i]) or "") -- 1.53: portrait only, name on hover
				m:Show()
			end
		end
	end
	-- the way in: the game's blue dungeon-entrance mark, on its floor
	local door, dp = DM.Entrance(id)
	local df = door and F.FloorOfPage(d, dp)
	if door and df and df <= fi and DM.LayerOn("door") then
		local pts = sel[1] and DM.Leg(id, 0, sel[1])
		local z = door.z or (pts and pts[1] and pts[1][3]) or (d.zmid and d.zmid[df]) or 0
		local u, v = F.Project(d, a, door[2], door[3], z)
		local dy = F.Offset(d, df, fi)
		nm = nm + 1
		local m = Mark(nm)
		m.u, m.v = u, v + dy
		m.name, m.floorName = "Entrance", pages[dp] and pages[dp].name
		m.icon:SetTexture(1488824); DM.PortraitRing(m, false)
		m:SetAlpha(df == fi and 1 or 0.6)
		m:SetSize(df == fi and 18 or 13, df == fi and 18 or 13)
		m.label:SetText("")
		m.door = true; m.boss = false
		m:Show()
	end
	for i = nm + 1, #marks do marks[i]:Hide() end
	-- the room you're in (the game names it even where it hides your position): its outline, on its own floor
	local nh = 0
	local _, here = DM.HereRoom(id)
	if here and LinesOK() then
		for _, r in ipairs(here) do
			local f = F.FloorOfPage(d, r[2])
			if f and f <= fi then
				local dy, _, dim = F.Offset(d, f, fi)
				for _, loop in ipairs(DM.RoomShape(r).loops) do
					for i = 1, (loop.off3d and 0 or #loop) do
						local p1, p2 = loop[i], loop[i % #loop + 1]
						-- each point on the floor height drawn there (1.54.2), else the piece's one height
						local u1, v1 = F.Project(d, a, p1[1], p1[2], p1[3] or r[3])
						local u2, v2 = F.Project(d, a, p2[1], p2[2], p2[3] or r[3])
						nh = nh + 1
						local l = F.hereLines[nh]
						if not l then
							l = cv:CreateLine(nil, "ARTWORK", nil, 0)
							l:SetTexture("Interface\\Buttons\\WHITE8X8")
							l:SetThickness(2)
							F.hereLines[nh] = l
						end
						l:SetDrawLayer("ARTWORK", math.min(7, -8 + (f - 1) * 5 + 3))
						l:SetVertexColor(1, 0.82, 0.3, f == fi and 0.95 or 0.5)
						l.seg = { u1, v1 + dy, u2, v2 + dy }
						l:Show()
					end
				end
			end
		end
	end
	for i = nh + 1, #F.hereLines do F.hereLines[i]:Hide() end
	-- room names (the game's own), on the floor you're looking at only: quiet text under the marks
	local nr = 0
	if DM.LayerOn("area") then
		for _, r in ipairs(DM.ROOMS and DM.ROOMS[id] or {}) do
			if F.FloorOfPage(d, r[5]) == fi then
				local u, v = F.Project(d, a, r[2], r[3], r[4])
				nr = nr + 1
				local fs = F.roomLabels[nr]
				if not fs then
					fs = cv:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
					fs:SetTextColor(0.85, 0.75, 0.5, 0.85); fs:SetShadowOffset(1, -1)
					F.roomLabels[nr] = fs
				end
				fs:SetText(r[1]:upper()); fs.u, fs.v = u, v + (F.Offset(d, fi, fi)); fs:Show()
				if DM.hereName and DM.NormName(r[1]) == DM.NormName(DM.hereName) then fs:SetTextColor(1, 1, 1, 1) else fs:SetTextColor(0.85, 0.75, 0.5, 0.85) end
			end
		end
	end
	for i = nr + 1, #F.roomLabels do F.roomLabels[i]:Hide() end
	label:SetText("") -- 1.41: the lit floor button and the title already say which floor
	F.Layout()
end

-- fit the floor you're looking at to the view (room left for the route bar on top and the floor name below)
function F.Fit()
	if not (cur and cur.d.bbox) then return end
	local d, fi = cur.d, cur.fi
	local b = d.bbox[F.Angle(d)] and d.bbox[F.Angle(d)][fi]
	if not b then return end
	local dy = F.Offset(d, fi, fi)
	local w, h = math.max(1, b[3] - b[1]), math.max(1, b[4] - b[2])
	local top, bottom, side = 44, 34, 96 -- route bar; floor name; floor buttons on the left
	local z = math.max(1, math.min(3, (VIEW - side - 16) * 2 / w, (VIEW - top - bottom) * 2 / h))
	zoom = z
	local k = VIEW * z / 1024
	local cx, cy = (b[1] + b[3]) / 2 * k, ((b[2] + b[4]) / 2 + dy) * k
	panX = cx - (side + (VIEW - side) / 2)
	panY = cy - (top + (VIEW - top - bottom) / 2)
	F.Layout()
end
function F.FloorButtons()
	if not cur then return end
	local d, fi = cur.d, cur.fi
	local pages = DM.Pages(DM.MAPS[cur.id])
	local n = cur.wings and #pages or #d.pages
	for i = 1, n do
		local f = n - i + 1 -- highest first
		local b = box.floorBtns[i]
		if not b then
			b = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
			b:SetSize(88, 22)
			b:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -40 - (i - 1) * 26)
			b:SetFrameLevel(box:GetFrameLevel() + 20)
			if b:GetFontString() then b:GetFontString():SetFontObject("GameFontNormalSmall") end
			b:SetScript("OnClick", function(self)
				if cur and self.page then U.Guard("turning the dungeon map page", DM.Show, cur.id, self.page) end
			end)
			box.floorBtns[i] = b
		end
		-- wings: every page of the map, in the map's own order; else this set's floors, highest first
		b.page = cur.wings and i or d.pages[f]
		local lit = cur.wings and b.page == cur.page or (not cur.wings and f == fi)
		b:SetText((pages[b.page] or {}).name or ("Floor " .. f))
		local tw = b:GetFontString() and b:GetFontString():GetStringWidth()
		b:SetWidth(type(tw) == "number" and math.max(88, tw + 20) or 88)
		if lit then b:LockHighlight() else b:UnlockHighlight() end
		local fs = b:GetFontString()
		if fs then
			if lit then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end
		end
		b:Show()
	end
	for i = n + 1, #box.floorBtns do box.floorBtns[i]:Hide() end
end
function F.Marks() return marks end
function F.Pictures() return texs end
function F.Zoom(z, cx, cy)
	z = math.max(1, math.min(6, z))
	cx, cy = cx or VIEW / 2, cy or VIEW / 2
	local mx, my = (panX + cx) / zoom, (panY + cy) / zoom
	zoom = z
	panX, panY = mx * zoom - cx, my * zoom - cy
	F.Layout()
end
function F.ZoomLevel() return zoom, panX, panY end

function F.Layout()
	if not cv then return end
	local size = VIEW * zoom
	-- the floors don't fill the picture: let a small floor sit in the middle even at the picture's edge
	panX = math.max(-VIEW / 2, math.min(size - VIEW / 2, panX))
	panY = math.max(-VIEW / 2, math.min(size - VIEW / 2, panY))
	cv:SetSize(size, size)
	cv:ClearAllPoints()
	cv:SetPoint("TOPLEFT", box, "TOPLEFT", -panX, panY)
	local k = size / 1024
	for _, t in ipairs(texs) do
		if t:IsShown() then
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", cv, "TOPLEFT", 0, -(t.dy or 0) * k)
			t:SetSize(size, size)
		end
	end
	for _, l in ipairs(lines) do
		if l:IsShown() and l.seg then
			local s = l.seg
			l:SetStartPoint("TOPLEFT", cv, s[1] * k, -s[2] * k)
			l:SetEndPoint("TOPLEFT", cv, s[3] * k, -s[4] * k)
		end
	end
	for _, l in ipairs(F.hereLines) do
		if l:IsShown() and l.seg then
			local s = l.seg
			l:SetStartPoint("TOPLEFT", cv, s[1] * k, -s[2] * k)
			l:SetEndPoint("TOPLEFT", cv, s[3] * k, -s[4] * k)
		end
	end
	for _, m in ipairs(F.stairMarks) do
		if m:IsShown() and m.u then
			m:ClearAllPoints()
			m:SetPoint("CENTER", cv, "TOPLEFT", m.u * k, -m.v * k)
		end
	end
	for _, m in ipairs(marks) do
		if m:IsShown() and m.u then
			m:ClearAllPoints()
			m:SetPoint("CENTER", cv, "TOPLEFT", m.u * k, -m.v * k)
		end
	end
	local blk = {}
	for _, m in ipairs(marks) do if m:IsShown() and m.u then blk[#blk + 1] = { m.u * k, m.v * k, 9, 9 } end end
	for _, fs in ipairs(F.roomLabels) do
		if fs:IsShown() and fs.u then
			fs:ClearAllPoints()
			fs:SetPoint("CENTER", cv, "TOPLEFT", fs.u * k, -fs.v * k)
		end
	end
	DM.Declutter(F.roomLabels, k, blk)
end
