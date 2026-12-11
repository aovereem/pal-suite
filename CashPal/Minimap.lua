-- A coin on the minimap's edge. Click it for CashPal's menu: every setting as a
-- click, plus the scan button. Drag it to move it around the minimap. The same
-- menu opens from the addon compartment (the list under the minimap's corner).
local _, ns = ...
local U, P = ns.U, ns.P
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff

-- A per-character tooltip switch. rescan: the bag marks depend on it too.
local function Tip(key, label, tip, rescan)
	return { label, function()
		local on = ns.char and ns.char[key] ~= false
		if key ~= "tip" and ns.char and ns.char.tip == false then return "|cff808080" .. (on and "on" or "off") .. "|r" end
		return OnOff(on)
	end, function()
		if not ns.char then return end
		ns.char[key] = ns.char[key] == false
		if rescan then ns.Bags.Schedule() end
	end, tip .. "\n\nSaved for this character only." }
end

-- label, what it shows now, what a click does, tooltip
local ITEMS = {
	{ header = "Auction house" },
	{ "Scan the auction house", function()
		if P.busy or P.requested then return "scanning" end
		local left = P.CooldownLeft()
		if left > 0 then return ("in %dm"):format(math.ceil(left / 60)) end
		return ns.atAH and "ready" or "open the AH"
	end, function() P.Scan() end,
		"Reads every auction in one go (allowed once every 15 minutes). Needs the auction house open." },
	{ "Scan when the AH opens", function() return OnOff(S().autoScan) end,
		function() S().autoScan = not S().autoScan end,
		"Start a scan by itself when you open the auction house, if one is allowed. Off by default: the scan makes the auction house sluggish for a few seconds, so it waits until you click Scan." },
	{ "Reload to load new prices", nil, function()
		if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end
	end, "Reloads the interface (a short loading screen) so prices the updater on your PC saved while you played show up." },
	{ header = "Tooltips and bags" },
	{ "Mark cheapest bag items", function()
		local n = S().markCount or 0
		return n > 0 and ("|cff55ff55%d|r"):format(n) or OnOff(false)
	end, function()
		local c, n = ns.Bags.CHOICES, S().markCount or 0
		local nxt = c[1]
		for i, v in ipairs(c) do if v == n then nxt = c[i % #c + 1] end end
		S().markCount = nxt
		ns.Bags.Schedule()
	end, "Puts a red X and a red edge on the items in your bags worth the least (best of vendor, disenchant and auction house, for the whole stack), so you know what to destroy when your bags are full. Click to change how many: 1, 3, 5, 10 or off. Quest items, the hearthstone, soul shards, reagents, tools and equipment-set gear are never marked." },
	{ header = "Guild" },
	{ "Share prices with guild", function() return OnOff(S().shareGuild) end,
		function()
			S().shareGuild = not S().shareGuild
			if S().shareGuild then ns.Share.Hello() end
		end,
		"Swap auction house prices with guildies who run CashPal. Each price carries when it was seen and the newest wins, and only prices that moved are sent, so it stays light. Messages wait while you are in combat." },
	{ column = true },
	{ header = "Tooltip (this character)" },
	Tip("tip", "CashPal on tooltips", "Show CashPal's section on item tooltips at all. Off hides every line below."),
	Tip("vendor", "   Vendor price", "What a vendor pays for the item."),
	Tip("de", "   Disenchant value", "What disenchanting is worth on average. Turn it off on characters without enchanting: it also stops counting in Best and in the cheapest-bag-item marks.", true),
	Tip("mats", "      Disenchant materials", "What the item disenchants into, with each material's price."),
	Tip("ah", "   Auction house price", "The lowest auction house price last seen."),
	Tip("ahInfo", "      Listings and age", "How many were listed and how old the price is. Hold Shift on an item to see where it came from (your scan, the hourly update or a guildie by name) and when it last moved."),
	Tip("best", "   Best choice", "Shows in green, with a tick, whichever of vendor, disenchant and auction house (after its cut) pays most."),
	Tip("stack", "   Stack totals", "On a stack in your bags, show each value for one and for the whole stack."),
	Tip("destroy", "   Safe-to-destroy note", "The red note on the items CashPal marks as cheapest in your bags."),
	{ header = "CashPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("CashPal") },
}

local function SyncText()
	local scan, api = P.ScanTime(), P.ApiTime()
	local parts = {}
	parts[#parts + 1] = "your scan " .. (scan and U.Ago(time() - scan) or "never")
	parts[#parts + 1] = "hourly update " .. (api and U.Ago(time() - api) or "none")
	parts[#parts + 1] = ns.Share.Status()
	return "Prices: " .. table.concat(parts, ", ")
end

local menu = ns.Kit.Menu({ name = "CashPalMenu", title = "CashPal settings", width = 280, items = ITEMS, footer = SyncText })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh

---------------------------------------------------------------------------
-- The button, on the same ring as the other addons' buttons
---------------------------------------------------------------------------

local button

local function Place()
	local a = math.rad(S().minimapAngle or 160)
	local r = Minimap:GetWidth() / 2 + 10
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	S().minimapAngle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	Place()
end

function M.ApplyShown()
	if button then button:SetShown(not S().minimapHide) end
end

function M.Init()
	if not Minimap or button then return end
	local b = CreateFrame("Button", "CashPalMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForDrag("LeftButton")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self) M.ToggleMenu(self) end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ns.Kit.ButtonTip(self, "CashPal", "settings and the auction house scan.", nil,
			{ { SyncText(), 0.8, 0.8, 0.8 } })
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function CashPal_OnAddonCompartmentClick()
	M.ToggleMenu(nil)
end

-- Esc > Options > AddOns > CashPal: the way back if the button is hidden.
function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "CashPal",
		notes = "On every item tooltip: what a vendor pays, what disenchanting gives, and the last auction house price, with the best of the three. Marks the cheapest items in your bags.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		settings = M.ToggleMenu,
	})
end
