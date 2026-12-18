-- The minimap button. Left-click: the GroupPal window (Party, Prep, Loot). Right-click: settings.
-- Drag to move it around the minimap. The same menu opens from the addon list under the minimap
-- and from Esc > Options > AddOns > GroupPal.
local _, ns = ...
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff

local function Switch(key, label, tip)
	return { label, function() return OnOff(S()[key] ~= false) end,
		function() S()[key] = (S()[key] == false) end, tip }
end
local function Cycle(key, label, values, fmt, tip)
	return { label, function() return fmt(S()[key]) end, function()
		local cur, nextV = S()[key], values[1]
		for i, v in ipairs(values) do if v == cur then nextV = values[i % #values + 1] end end
		S()[key] = nextV
	end, tip }
end
local QUALITY = { [0] = "|cff9d9d9dpoor|r", "|cffffffffcommon|r", "|cff1eff00uncommon|r", "|cff0070ddrare|r", "|cffa335eeepic|r" }

local PREP = { "atVendor", "onJoin", "atEntrance", "prepChat" }

local ITEMS = {
	{ header = "Loot rolls", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
	Switch("rollHelp", "Roll help panel", "When a group loot roll starts, show whether it's an upgrade for you, who else it fits and what it's worth. Advice only: you still choose Need, Greed or Pass."),
	{ header = "Dungeon prep", icon = "Interface\\Icons\\INV_Misc_Bag_08" },
	{ "Dungeon prep reminders", function()
		for _, k in ipairs(PREP) do if S()[k] ~= false then return OnOff(true) end end
		return OnOff(false)
	end, function()
		local on = false
		for _, k in ipairs(PREP) do if S()[k] ~= false then on = true end end
		for _, k in ipairs(PREP) do S()[k] = not on end
	end, "When repairs, bag space, food or reagents are low: a note at vendors (with Repair and Sell grays buttons), when you join a party, at dungeon entrances, and one chat line inside. Nothing shows when you're ready." },
	{ header = "Dungeon runs", icon = "Interface\\Icons\\INV_Misc_Map_01" },
	Switch("coach", "Run coach", "Inside a dungeon: a short note with the group's quests, who each boss drops upgrades for, and what to watch out for; the whole run is in the window's Run tab. Shares your quests and upgrades for that dungeon with your party (party members with GroupPal do the same)."),
	{ header = "Guild" },
	Switch("guildShare", "Share with my guild", "Guildies who run GroupPal see which dungeons and group quests you need, what's on your wish list and your spare gear (Guild tab). Off: you still see theirs."),
	Switch("guildSpares", "Offer my spare gear", "Tradeable green or better gear in your bags and bank shows in guildies' Guild tab. Keep single items with a right-click there."),
	{ advanced = true },
	{ header = "Loot rolls", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
	Cycle("minQuality", "Roll help for items from", { 2, 3, 4, 0 }, function(v) return QUALITY[v or 2] .. " up" end, "The lowest item quality that gets roll help."),
	{ header = "Dungeon prep", icon = "Interface\\Icons\\INV_Misc_Bag_08" },
	Cycle("repairAt", "Repair warning below", { 25, 50, 75 }, function(v) return (v or 50) .. "%" end, "Warn when your most worn piece is below this durability."),
	Cycle("bagsAt", "Bag space warning below", { 4, 8, 12, 16 }, function(v) return (v or 8) .. " slots" end, "Warn when you have fewer free bag slots than this."),
	{ header = "Guild" },
	{ "Ask the guild again", function() return "" end, function() if ns.Guild.share then ns.Guild.share:Hello() end end,
		"Ask every guildie running GroupPal to send what they share again." },
	{ "Forget guild data", function() return ns.Guild.MemberCount() .. " guildies" end, function() ns.Guild.Forget() end,
		"Clear what guildies shared. It comes back as they log in." },
	{ "Show kept items again", function() local n = 0; for _ in pairs(ns.db.guild and ns.db.guild.keep or {}) do n = n + 1 end; return n .. " kept" end,
		function() if ns.db.guild then wipe(ns.db.guild.keep) end; ns.Guild.Publish() end, "Spare items you kept with a right-click in the Guild tab count as spare again." },
	{ header = "GroupPal" },
	{ "Forget roles I set", function() local n = 0; for _ in pairs(ns.db.roles) do n = n + 1 end; return n .. " saved" end,
		function() wipe(ns.db.roles) end, "Clear the roles you set by clicking players in the Party tab." },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("GroupPal") },
}

local menu = ns.Kit.Menu({ name = "GroupPalMenu", title = "GroupPal settings", width = 280, items = ITEMS,
	after = function() if ns.Guild and ns.Guild.Publish then ns.Guild.Publish() end; if ns.Window.Refresh then ns.Window.Refresh() end end,
	footer = "Dungeons hide enemy details from addons, so GroupPal only reads your party, your bags and the loot rolls." })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh

local button

local function Place()
	local a = math.rad(S().minimapAngle or 340)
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
	local b = CreateFrame("Button", "GroupPalMinimapButton", Minimap)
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
	icon:SetTexture(ns.Kit.ICON)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, which)
		if which == "RightButton" then M.ToggleMenu(self) else ns.U.Guard("the window", ns.Window.Toggle) end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		local extra = {}
		local okC, checks = pcall(ns.Prep.Checks)
		if okC then
			local w = 0
			for _, c in ipairs(checks) do if c.state == "warn" then w = w + 1 end end
			extra[1] = w == 0 and { "Ready for a dungeon.", 0.33, 1, 0.33 } or { w .. " prep thing" .. (w == 1 and "" or "s") .. " to sort.", 1, 0.82, 0 }
		end
		ns.Kit.ButtonTip(self, "GroupPal", "your party, dungeon prep and loot advice.", "settings.", extra)
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function GroupPal_OnAddonCompartmentClick(_, which)
	if which == "RightButton" then M.ToggleMenu(nil) else ns.Window.Toggle() end
end

function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "GroupPal",
		notes = "Help for groups and dungeons: your party's roles and missing buffs, a prep check before a dungeon, and advice on every loot roll.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		settings = M.ToggleMenu,
		main = { "Open GroupPal", function() ns.Window.Open() end },
	})
end
