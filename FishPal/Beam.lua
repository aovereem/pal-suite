-- The bobber beam: a column of light rising from your bobber while the line
-- is out, so it's easy to find on busy water.
--
-- Addons can't draw in the world or ask where an object is. But with the
-- game's interact icons on, the soft-interact target (your bobber, while you
-- fish) gets a nameplate, and a nameplate is a real frame that follows the
-- object around the screen. The beam hangs off that plate, sitting where the
-- game's gear icon would be, and the gear icon is hidden while it shows.
local _, ns = ...
local U, F = ns.U, ns.F
local Beam = {}
ns.Beam = Beam

local S = F.S
local BOBBER_ID = 35591
local WIDTH, HEIGHT = 34, 260 -- the column, before /fish beam size
local WHITE = "Interface\\Buttons\\WHITE8x8"
local SPARK = "Interface\\Cooldown\\star4"
-- The plate floats well above the object it follows, so the beam's foot goes
-- this far below the plate's bottom edge (beamHeight moves it, /fish beam
-- lower | higher). It's in the beam's own units, so it shrinks with distance.
local DEFAULT_HEIGHT = -55

-- Further away, everything on screen is smaller: the plate's gap above the
-- bobber and the beam with it. The camera zoom is the best guess addons get.
local function DistanceScale()
	local ok, zoom = pcall(GetCameraZoom or function() end)
	if not ok or type(zoom) ~= "number" or U.IsSecret(zoom) then return 1 end
	return math.min(2, math.max(0.4, 24 / (math.max(0, zoom) + 9)))
end

Beam.COLORS = {
	{ "blue",   0.31, 0.76, 0.97 },
	{ "gold",   1.00, 0.82, 0.20 },
	{ "green",  0.30, 1.00, 0.40 },
	{ "red",    1.00, 0.30, 0.25 },
	{ "purple", 0.75, 0.40, 1.00 },
	{ "white",  1.00, 1.00, 1.00 },
}

-- FISH ON (FishPal's own bite alert fired): red, or gold if red is your colour.
local function BiteColor()
	if ns.db and ns.db.beamColor == "red" then return 1, 0.82, 0.2 end
	return 1, 0.2, 0.15
end

local function Color()
	if S.biteAt then return BiteColor() end
	local want = ns.db and ns.db.beamColor
	for _, c in ipairs(Beam.COLORS) do
		if c[1] == want then return c[2], c[3], c[4] end
	end
	local c = Beam.COLORS[1]
	return c[2], c[3], c[4]
end

-- Vertical fade: strong at the bottom, gone at the top.
local function Gradient(tex, r, g, b, bottom, top)
	if tex.SetGradient and CreateColor then
		local ok = pcall(tex.SetGradient, tex, "VERTICAL", CreateColor(r, g, b, bottom), CreateColor(r, g, b, top))
		if ok then return end
	end
	if tex.SetGradientAlpha then
		pcall(tex.SetGradientAlpha, tex, "VERTICAL", r, g, b, bottom, r, g, b, top)
		return
	end
	tex:SetVertexColor(r, g, b, (bottom + top) / 2)
end

local frame -- the one beam (there's only ever one bobber of yours)

local function Build()
	local f = CreateFrame("Frame", "FishPalBeam", UIParent)
	f:SetSize(WIDTH, HEIGHT)
	f:EnableMouse(false)
	f:SetFrameStrata("BACKGROUND")
	-- the wide soft halo and the bright core
	f.halo = f:CreateTexture(nil, "ARTWORK", nil, 1)
	f.core = f:CreateTexture(nil, "ARTWORK", nil, 2)
	f.base = f:CreateTexture(nil, "ARTWORK", nil, 3)
	f.spark = f:CreateTexture(nil, "ARTWORK", nil, 4)
	for _, t in ipairs({ f.halo, f.core }) do
		t:SetTexture(WHITE)
		t:SetBlendMode("ADD")
	end
	f.base:SetTexture(SPARK)
	f.base:SetBlendMode("ADD")
	f.spark:SetTexture(SPARK)
	f.spark:SetBlendMode("ADD")
	f.t = 0
	f:SetScript("OnUpdate", function(self, elapsed)
		self.t = self.t + elapsed
		self:SetScale(DistanceScale())
		-- a slow breath while you wait, a fast throb once a fish is on
		local pulse = S.biteAt and (0.65 + 0.35 * math.sin(self.t * 14)) or (0.8 + 0.2 * math.sin(self.t * 3))
		self:SetAlpha(pulse)
		-- a spark that rises up the column, over and over
		local u = (self.t * 0.6) % 1
		local h = self:GetHeight() or HEIGHT
		self.spark:ClearAllPoints()
		self.spark:SetPoint("CENTER", self, "BOTTOM", 0, u * h * 0.85)
		self.spark:SetAlpha(math.sin(math.pi * u))
	end)
	f:Hide()
	return f
end

function Beam:Style()
	local f = frame
	if not f then return end
	local size = (ns.db and ns.db.beamSize) or 1
	local w, h = WIDTH * size, HEIGHT * size
	f:SetSize(w, h)
	f.halo:ClearAllPoints()
	f.halo:SetPoint("BOTTOM", f, "BOTTOM")
	f.halo:SetSize(w, h)
	f.core:ClearAllPoints()
	f.core:SetPoint("BOTTOM", f, "BOTTOM")
	f.core:SetSize(w * 0.3, h * 0.95)
	f.base:ClearAllPoints()
	f.base:SetPoint("CENTER", f, "BOTTOM")
	f.base:SetSize(w * 2.2, w * 2.2)
	f.spark:SetSize(w * 0.8, w * 0.8)
	local r, g, b = Color()
	Gradient(f.halo, r, g, b, 0.35, 0)
	Gradient(f.core, r, g, b, 0.9, 0)
	f.base:SetVertexColor(r, g, b, 0.9)
	f.spark:SetVertexColor(r, g, b, 1)
end

-- Is this plate's unit your bobber?
local function IsBobber(unit)
	if not U.Bool(UnitIsGameObject, unit) then return false end
	local ok, guid = pcall(UnitGUID, unit)
	local _, id = U.ParseGUID(ok and guid or nil)
	if id then return id == BOBBER_ID end
	-- the game hides which object it is: while you fish, the soft target is the bobber
	return U.Bool(UnitIsUnit, unit, "softinteract") == true
end

local plate, iconFaded -- the plate the beam is on now

local function FadeIcon(unitFrame, fade)
	local icon = unitFrame and unitFrame.SoftTargetFrame
	if not icon then return end
	if fade then
		icon:SetAlpha(0)
		iconFaded = unitFrame
	elseif iconFaded == unitFrame then
		icon:SetAlpha(1)
		iconFaded = nil
	end
end

local function Detach()
	if frame then
		frame:Hide()
		frame:ClearAllPoints()
		frame:SetParent(UIParent)
	end
	if plate then FadeIcon(plate.UnitFrame, false) end
	plate = nil
end

local function Attach(p)
	frame = frame or Build()
	if plate ~= p then
		Detach()
		plate = p
		frame:SetParent(p)
		frame:SetFrameLevel((p:GetFrameLevel() or 0) + 1)
		Beam:Style()
	end
	local bite = S.biteAt ~= nil
	if frame.bite ~= bite then
		frame.bite = bite
		Beam:Style()
	end
	-- the foot goes down from the plate onto the bobber
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOM", p, "BOTTOM", 0, (ns.db and tonumber(ns.db.beamHeight)) or DEFAULT_HEIGHT)
	FadeIcon(p.UnitFrame, true)
	frame:Show()
end

function Beam:Wanted()
	return ns.db and ns.db.beam and S.active and S.channeling and not S.caught
end

-- Finds your bobber's plate and puts the beam on it (or takes it away).
function Beam:Update()
	if not self:Wanted() or not (C_NamePlate and C_NamePlate.GetNamePlates) then
		if plate then Detach() end
		return
	end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	if not ok or type(plates) ~= "table" then return end
	for _, p in ipairs(plates) do
		local unit = p.UnitFrame and p.UnitFrame.unit
		if unit and not U.IsSecret(unit) and p:IsShown() and IsBobber(unit) then
			Attach(p)
			return
		end
	end
	if plate then Detach() end
end

-- What the beam needs from the game while you fish: the interact icons, so
-- the bobber gets its plate. Added to FishPal's other fishing settings.
function Beam:CVars(list)
	if ns.db.beam then
		list.SoftTargetIconGameObject = "1"
		list.SoftTargetIconInteract = "1"
	end
end

function Beam:IsShown()
	return frame ~= nil and frame:IsShown() and plate ~= nil
end
