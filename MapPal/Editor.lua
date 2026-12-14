-- The small window for one pin: its name, its picture, route there, delete.
local _, ns = ...
local P = ns.Pins
local E = {}
ns.Editor = E

local f, current

local function Sync()
	if not current then return end
	f.name:SetText(current.name or "")
	for i, b in ipairs(f.icons) do b.sel:SetShown(current.icon == i) end
	f.route:SetText(P.IsTarget(current) and "Stop route" or "Route here")
end

local function Build()
	f = CreateFrame("Frame", "MapPalPinEditor", UIParent, "BackdropTemplate")
	f:SetSize(232, 150)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0, 0, 0, 0.92)
	end
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("TOPLEFT", 12, -10)
	title:SetText("Pin")
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)

	local name = CreateFrame("EditBox", "MapPalPinEditorName", f, "InputBoxTemplate")
	name:SetSize(170, 20)
	name:SetPoint("TOPLEFT", 50, -30)
	name:SetAutoFocus(false)
	name:SetMaxLetters(40)
	local nl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	nl:SetPoint("RIGHT", name, "LEFT", -8, 0)
	nl:SetText("Name")
	name:SetScript("OnTextChanged", function(self, user)
		if user and current then current.name = self:GetText(); P.Changed() end
	end)
	name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	name:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.name = name

	f.icons = {}
	for i, ic in ipairs(P.ICONS) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(22, 22)
		b:SetPoint("TOPLEFT", 12 + ((i - 1) % 8) * 26, -58 - math.floor((i - 1) / 8) * 26)
		local t = b:CreateTexture(nil, "ARTWORK")
		t:SetAllPoints()
		t:SetTexture(ic[1])
		if type(ic[1]) == "string" and ic[1]:find("^Interface\\Icons\\") then t:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
		b.sel = b:CreateTexture(nil, "OVERLAY")
		b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		b.sel:SetBlendMode("ADD")
		b.sel:SetAllPoints()
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
		b:SetScript("OnClick", function()
			if not current then return end
			current.icon = i
			ns.db.settings.lastIcon = i
			if P.IsTarget(current) then P.Target().tex = ic[1] end
			P.Changed(); Sync()
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(ic[2], 1, 1, 1); GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.icons[i] = b
	end

	local route = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	route:SetSize(96, 22)
	route:SetPoint("BOTTOMLEFT", 10, 10)
	route:SetScript("OnClick", function() if current then P.TargetPin(current); Sync() end end)
	f.route = route
	local del = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	del:SetSize(60, 22)
	del:SetPoint("LEFT", route, "RIGHT", 4, 0)
	del:SetText("Delete")
	del:SetScript("OnClick", function() if current then P.Remove(current) end; f:Hide() end)
	local done = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	done:SetSize(56, 22)
	done:SetPoint("LEFT", del, "RIGHT", 4, 0)
	done:SetText("Done")
	done:SetScript("OnClick", function() f:Hide() end)
	f:SetScript("OnHide", function() f.name:ClearFocus(); current = nil end)
	if UISpecialFrames then table.insert(UISpecialFrames, "MapPalPinEditor") end
	f:Hide()
end

function E.Open(pin, anchor)
	if not f then Build() end
	current = pin
	f:ClearAllPoints()
	if anchor and anchor.GetCenter and anchor:GetCenter() then
		f:SetPoint("TOPLEFT", anchor, "BOTTOMRIGHT", 4, -4)
	else
		local x, y = GetCursorPosition()
		local s = UIParent:GetEffectiveScale()
		f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + 12, y / s - 12)
	end
	f:Show()
	Sync()
end

function E.Current() return current end
