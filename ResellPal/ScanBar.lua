-- A small progress bar over the auction house while a Pal reads the full scan, so
-- prices changing in tooltips make sense. This file is copied unchanged into each
-- Pal that reads the scan (CashPal, ResellPal); they share one bar by its global
-- name, each reporting its own part, and the bar shows the one furthest behind.
-- Any Pal works alone: whichever loads first makes the bar.
local _, ns = ...
local Bar = {}
ns.ScanBar = Bar

local NAME = "PalScanBar"

local function Get()
	local f = _G[NAME]
	if f then return f end
	if not (AuctionHouseFrame and CreateFrame) then return nil end
	f = CreateFrame("StatusBar", NAME, AuctionHouseFrame)
	f:SetSize(300, 16)
	f:SetPoint("BOTTOM", AuctionHouseFrame, "TOP", 0, 6)
	f:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f:SetStatusBarColor(1, 0.82, 0)
	f:SetMinMaxValues(0, 1)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.text:SetPoint("CENTER")
	f.parts = {}
	f:Hide()
	return f
end

local function Show(f)
	local low
	local now = GetTime and GetTime() or 0
	for who, p in pairs(f.parts) do
		if now - p.at > 60 then f.parts[who] = nil -- a Pal that stopped reporting
		elseif not low or p.frac < low.frac then low = p end
	end
	if not low then f:Hide(); return end
	f:SetValue(low.frac)
	f.text:SetText(low.text)
	f:Show()
end

-- frac 0..1, or nil when this Pal is done. text is what the bar says.
function Bar.Set(who, frac, text)
	local f = Get()
	if not f then return end
	f.parts = f.parts or {}
	if frac then
		f.parts[who] = { frac = math.max(0, math.min(1, frac)), text = text or ("Reading the auction house scan... %d%%"):format(math.floor(frac * 100)), at = GetTime and GetTime() or 0 }
	else
		f.parts[who] = nil
	end
	Show(f)
end

-- "Reading... 42%" for a tooltip line, or nil when nothing is being read.
function Bar.Percent(frac) return ("%d%%"):format(math.floor((frac or 0) * 100)) end
