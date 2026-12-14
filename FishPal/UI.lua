-- The status panel (shown while fishing) and the big center-screen alerts.
local _, ns = ...
local U = ns.U
local UI = {}
ns.UI = UI

local FISHING_ICON = "Interface\\Icons\\Trade_Fishing"

-- title, r, g, b, what the key does
local PHASES = {
	ready   = { "Ready to cast", 1, 0.82, 0, "cast" },
	npc     = { "Something to interact with", 1, 1, 1, "interact" },
	landing = { "Casting...", 0.7, 0.7, 0.7, "recast" },
	catch   = { "Bobber in reach", 0.25, 1, 0.25, "reel in when it splashes" },
	far     = { "Bobber too far", 1, 0.3, 0.3, "recast" },
	combat  = { "In combat", 0.7, 0.7, 0.7, "Interact as normal" },
}

local DEFAULT_POS = { "CENTER", "CENTER", 0, -260 }

function UI:SavePosition()
	local point, _, relPoint, x, y = self.frame:GetPoint()
	ns.db.pos = { point, relPoint, x, y }
end

function UI:RestorePosition()
	local p = ns.db.pos or DEFAULT_POS
	self.frame:ClearAllPoints()
	self.frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

function UI:ApplyLock()
	-- locked: clicks pass through to the world
	self.frame:EnableMouse(not ns.db.locked)
end

function UI:ApplyScale()
	self.frame:SetScale(ns.db.scale)
end

function UI:Init()
	local f = CreateFrame("Frame", "FishPalFrame", UIParent, "BackdropTemplate")
	f:SetSize(250, 60)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if not ns.db.locked then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		UI:SavePosition()
	end)
	if f.SetBackdrop then
		f:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		f:SetBackdropColor(0, 0, 0, 0.6)
		f:SetBackdropBorderColor(0.31, 0.76, 0.97, 0.6)
	end

	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(30, 30)
	f.icon:SetPoint("TOPLEFT", 8, -8)
	f.icon:SetTexture(FISHING_ICON)

	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 8, -1)

	f.stats = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.stats:SetPoint("TOPRIGHT", -8, -10)

	f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.hint:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
	f.hint:SetPoint("RIGHT", f, "RIGHT", -8, 0)
	f.hint:SetJustifyH("LEFT")
	f.hint:SetWordWrap(false)

	f.bar = CreateFrame("StatusBar", nil, f)
	f.bar:SetPoint("BOTTOMLEFT", 8, 7)
	f.bar:SetPoint("BOTTOMRIGHT", -8, 7)
	f.bar:SetHeight(5)
	f.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f.bar:SetStatusBarColor(0.31, 0.76, 0.97)
	f.bar:SetMinMaxValues(0, 1)
	f.bar.bg = f.bar:CreateTexture(nil, "BACKGROUND")
	f.bar.bg:SetAllPoints()
	f.bar.bg:SetColorTexture(0, 0, 0, 0.5)

	f:Hide()
	self.frame = f
	self:RestorePosition()
	self:ApplyScale()
	self:ApplyLock()
	self:CreateAlert()
end

-- Shows the same icon the game draws over the soft interact target (the gear
-- over the bobber), or the fishing icon when there's none.
function UI:UpdateIcon(useCursor)
	local f = self.frame
	if useCursor and SetUnitCursorTexture and U.Bool(SetUnitCursorTexture, f.icon, "softinteract") then
		return
	end
	f.icon:SetTexCoord(0, 1, 0, 1)
	f.icon:SetTexture(FISHING_ICON)
end

function UI:Update()
	local f = self.frame
	if not f then return end
	local F = ns.F
	local S = F.S
	if not S.active then
		f:Hide()
		return
	end
	f:Show()

	local ph = PHASES[S.phase] or PHASES.ready
	f.title:SetText(ph[1])
	f.title:SetTextColor(ph[2], ph[3], ph[4])

	local key = F:KeyText()
	local hint
	if ns.db.mode == "off" and S.phase ~= "catch" then
		hint = "Keys are yours (/fish auto lets FishPal cast)"
	elseif not key then
		hint = "|cffff5555No key: bind FishPal (Key Bindings > AddOns)|r"
	elseif not U.InteractKeyEnabled() then
		hint = "|cffff5555Turn on Enable Interact Key (Options > Controls)|r"
	elseif S.phase == "catch" and UnitExists("target") then
		hint = "|cffffa500Clear your target (Esc) - Interact picks it first|r"
	elseif S.phase == "catch" then
		local hover = ns.B:HoverState()
		if not ns.db.biteAlerts then
			hint = (ns.db.ears or ns.db.quiet) and not ns.F:EarsOpen() and "Quiet until the bobber settles..."
				or ("|cff55ff55Listen for the splash|r, then press |cffffffff%s|r"):format(key)
		elseif ns.db.finder.signal then
			hint = ("|cffffffff%s|r: reel in when FISH ON shows"):format(key)
		elseif ns.db.ears or ns.db.quiet then
			hint = ns.F:EarsOpen() and (ns.db.ears and "|cff55ff55Listening|r - FishPal Ears flashes on the splash"
				or "|cff55ff55Listen for the splash|r")
				or "Quiet until the bobber settles..."
		elseif hover == "watching" then
			hint = "|cff55ff55Watching the bobber under your mouse|r - look away"
		elseif hover == "settling" then
			hint = "Hold the mouse still on the bobber..."
		else
			hint = "Rest your mouse on the bobber for a bite alert"
		end
	else
		hint = ("|cffffffff%s|r: %s"):format(key, ph[5])
	end
	f.hint:SetText(hint)
	f.stats:SetText(("%d fish / %d casts"):format(S.stats.caught, S.stats.casts))

	-- the cursor icon greys out when the target is out of reach, so keep it live
	local useCursor = S.phase == "catch" or S.phase == "far" or S.phase == "npc"
	if useCursor or S.phase ~= self.iconPhase then
		self.iconPhase = S.phase
		self:UpdateIcon(useCursor)
	end

	if S.channeling and S.castEnd and S.castEnd > S.castAt then
		local left = (S.castEnd - GetTime()) / (S.castEnd - S.castAt)
		f.bar:SetValue(math.max(0, math.min(1, left)))
		f.bar:Show()
	else
		f.bar:Hide()
	end
end

---------------------------------------------------------------------------
-- Big center-screen alerts and a full-screen flash
---------------------------------------------------------------------------

function UI:Flash(r, g, b)
	local fl = self.flash
	if not fl then
		fl = CreateFrame("Frame", nil, UIParent)
		fl:SetAllPoints(UIParent)
		fl:SetFrameStrata("FULLSCREEN_DIALOG")
		fl:EnableMouse(false)
		fl.tex = fl:CreateTexture(nil, "BACKGROUND")
		fl.tex:SetAllPoints()
		fl:SetScript("OnUpdate", function(self, elapsed)
			self.t = self.t + elapsed
			local alpha = 0.35 * (1 - self.t / 0.9)
			if alpha <= 0 then self:Hide() else self.tex:SetAlpha(alpha) end
		end)
		self.flash = fl
	end
	fl.tex:SetColorTexture(r, g, b)
	fl.tex:SetAlpha(0.35)
	fl.t = 0
	fl:Show()
end

function UI:CreateAlert()
	local a = CreateFrame("Frame", nil, UIParent)
	a:SetSize(800, 60)
	a:SetPoint("TOP", 0, -160)
	a:SetFrameStrata("HIGH")
	a.text = a:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	a.text:SetPoint("CENTER")
	a:Hide()
	a:SetScript("OnUpdate", function(self, elapsed)
		self.t = self.t + elapsed
		if self.t > 2.5 then
			local alpha = 1 - (self.t - 2.5) / 0.6
			if alpha <= 0 then self:Hide() else self:SetAlpha(alpha) end
		end
	end)
	self.alert = a
end

function UI:Alert(kind, text, r, g, b, sound)
	local a = self.alert
	if not a then return end
	a.kind = kind
	a.text:SetText(text)
	a.text:SetTextColor(r, g, b)
	a.t = 0
	a:SetAlpha(1)
	a:Show()
	-- in ears mode the helper listening to the game would take it for a splash
	if sound and ns.db.alerts and not ns.db.ears then PlaySound(sound, "Master") end
end

function UI:ClearAlert(kind)
	local a = self.alert
	if a and a:IsShown() and a.kind == kind then a:Hide() end
end
