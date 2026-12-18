-- A CraftPal tab on the game's profession window (a player, 2026-12-16: put our content
-- into the game's windows as tabs). Forever's profession window has a column of
-- profession tabs down its right edge; CraftPal adds one more under them, with its
-- anvil. Click it: the CraftPal window opens beside the profession window on Recipes,
-- filtered to that profession (who in the guild can craft what). Click again, or close
-- the profession, and it goes away.
-- Taint rules (blizzard-taint, from ResellPal 0.11): this only creates its own button,
-- reads the game frame's fields and post-hooks it. It never writes to the game's frames
-- or calls their methods that change anything.
local _, ns = ...
local U = ns.U
local T = {}
ns.SideTab = T

local ICON = "Interface\\Icons\\Trade_BlackSmithing"
local tab, docked, saved = nil, false, nil

local function Game() local f = rawget(_G, "ProfessionsFrame"); return type(f) == "table" and f or nil end

-- under the lowest profession tab the game shows (it hides the ones you don't have)
local function Place()
	local pf = Game()
	if not (tab and pf) then return end
	local below
	local list = rawget(pf, "rightProfessionTabs")
	if type(list) == "table" then
		for i = 1, 10 do
			local b = rawget(list, i)
			if type(b) == "table" and b.IsShown and b:IsShown() then below = b end
		end
	end
	below = below or rawget(pf, "ProfessionsOverviewTab")
	tab:ClearAllPoints()
	if type(below) == "table" and below.IsShown and below:IsShown() then
		tab:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -14)
	else
		tab:SetPoint("TOPLEFT", pf, "TOPRIGHT", 0, -48)
	end
end

local function Release()
	local w = ns.Window.Frame()
	docked = false
	w:ClearAllPoints()
	if saved and saved[1] then
		for _, p in ipairs(saved) do w:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
	else
		w:SetPoint("CENTER")
	end
	saved = nil
	w:RegisterForDrag("LeftButton")
	if tab then tab:SetChecked(false) end
end

-- Open beside the profession window (right of the tabs), or close.
function T.Click()
	local pf, w = Game(), ns.Window.Frame()
	if docked and w:IsShown() then w:Hide(); return end
	if not docked then
		saved = {}
		for i = 1, (w:GetNumPoints() or 0) do saved[i] = { w:GetPoint(i) } end
		docked = true
		w:RegisterForDrag() -- stays beside the profession window (a drag would save a spot relative to it)
	end
	w:ClearAllPoints()
	w:SetPoint("TOPLEFT", pf, "TOPRIGHT", 46, 0) -- past the profession tabs
	ns.Window.ShowFor("recipes", ns.Craft.open)
	tab:SetChecked(true)
end

local function Tip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText("Guild crafters", 1, 1, 1)
	GameTooltip:AddLine("Who in your guild can craft each recipe of this profession, with materials and costs. From CraftPal.", nil, nil, nil, true)
	GameTooltip:Show()
end

-- Build the tab once the game's profession window exists. Safe to call again.
function T.Install()
	if tab then Place(); return true end
	local pf = Game()
	if not pf then return false end
	-- the look of the game's side tabs (spellbook / profession tabs): dark frame, square icon
	tab = CreateFrame("CheckButton", "CraftPalProfessionTab", pf)
	tab:SetSize(32, 32)
	local bg = tab:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
	bg:SetSize(64, 64)
	bg:SetPoint("TOPLEFT", -3, 11)
	tab:SetNormalTexture(ICON)
	tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	tab:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight", "ADD")
	tab:SetScript("OnClick", function() U.Guard("the guild crafters tab", T.Click) end)
	tab:SetScript("OnEnter", Tip)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
	Place()
	-- the profession window closed: take our window with it
	pf:HookScript("OnHide", function()
		if not docked then return end
		U.Guard("closing guild crafters", function() local w = ns.Window.Frame(); Release(); w:Hide() end)
	end)
	-- you closed our window (X, Esc, minimap): next time it opens where you keep it
	ns.Window.Frame():HookScript("OnHide", function() if docked then U.Guard("closing guild crafters", Release) end end)
	return true
end

function T.Init()
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "TRADE_SKILL_SHOW")
	f:SetScript("OnEvent", function()
		-- the game fills in its profession tabs as it opens; place ours after that
		U.After(0, function() U.Guard("the profession window tab", T.Install) end)
	end)
end
