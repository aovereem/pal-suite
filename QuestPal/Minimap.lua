-- A book on the minimap's edge. Left-click: the QuestPal window. Right-click
-- (or Settings in the window): every setting as a click. Drag to move it
-- around the minimap. Also in the addon compartment under the minimap.
local _, ns = ...
local U = ns.U
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff
local function Changed() ns.Window.RefreshIfShown(); ns.Panels.UpdateLog() end

-- label, what it shows now, what a click does, tooltip
local ITEMS = {
	{ header = "Open" },
	{ "Open QuestPal window", nil, function() ns.Window.Toggle() end,
		"What you can pick up next (by zone, yours first), your quest log tagged dead end or +N more, and how many quests you've done in each zone. Pick one to see where to get it and its whole chain." },
	{ header = "At quest givers" },
	{ "Chain panel at quest givers", function() return OnOff(S().giverPanel) end,
		function() S().giverPanel = not S().giverPanel; if not S().giverPanel then ns.Panels.HideAll() end end,
		"When an NPC offers you a quest (or you turn one in), show the whole chain with rewards beside their window, so you can decide before you accept." },
	{ "Dead-end warning on screen", function() return OnOff(S().screenWarn) end,
		function() S().screenWarn = not S().screenWarn end,
		"Red text at the top of the screen when you're offered a quest that leads nowhere." },
	{ "Chat line when accepting", function() return OnOff(S().chatNotice) end,
		function() S().chatNotice = not S().chatNotice end,
		"When you accept a quest, say in chat whether it's a dead end or what comes next." },
	{ "Chat line after turn-in", function() return OnOff(S().turnInTip) end,
		function() S().turnInTip = not S().turnInTip end,
		"When you turn a quest in, say in chat which quest it opened and who gives it, or where to find more quests if it was the end of the line." },
	{ "Alert for starred rewards", function() return OnOff(S().wantAlert) end,
		function() S().wantAlert = not S().wantAlert end,
		"When a quest giver offers a quest that rewards, or leads to a quest that rewards, an item you starred in the Rewards tab, say so on screen and in chat." },
	{ header = "Quest log" },
	{ "Don't auto-track quests", function() return OnOff(S().noAutoTrack) end,
		function() ns.Tracking.Toggle() end,
		"Stop the game from adding quests to the tracker on the right of your screen when you accept them or make progress on them. Quests you track yourself (shift-click in the quest log) stay tracked." },
	{ "Tags in quest log", function() return OnOff(S().logTags) end,
		function() S().logTags = not S().logTags end,
		"Adds (+3) or (dead end) after each quest's name in your quest log. Takes effect the next time the log redraws (close and reopen the map)." },
	{ "Panel beside quest log", function() return OnOff(S().logPanel) end,
		function() S().logPanel = not S().logPanel; Changed() end,
		"When you open a quest's details in your quest log, show its whole chain with rewards beside the map." },
	{ header = "Turn-in route" },
	{ "Use the hearthstone", function() return OnOff(S().routeHearth) end,
		function() S().routeHearth = not S().routeHearth; Changed() end,
		"Let the route use your hearthstone (once, when it's ready) if that's quicker than riding or flying." },
	{ "Pick up quests on the way", function() return OnOff(S().routePickups) end,
		function() S().routePickups = not S().routePickups; Changed() end,
		"Add quests you can take from the same NPCs, or from NPCs standing right next to a stop." },
	{ "Gold vs time", function() return ({ cheap = "save gold", balanced = "balanced", fastest = "fastest" })[S().routeGold] or "balanced" end,
		function() local n = { cheap = "balanced", balanced = "fastest", fastest = "cheap" }; S().routeGold = n[S().routeGold] or "balanced"; Changed() end,
		"How much flight fares matter. Save gold: fly only when it saves a lot of time. Balanced: 1 silver is worth about 10 seconds. Fastest: ignore fares." },
	{ "Keep the route in NotePal", function()
		if not ns.Route.NotePalReady() then return "|cff808080needs NotePal|r" end
		return OnOff(S().routeNotePal)
	end,
		function() S().routeNotePal = not S().routeNotePal; if S().routeNotePal then ns.Route.SendToNotePal(nil, true) end end,
		"Put each stop of the turn-in route on your NotePal list, and update it as you finish quests. Needs NotePal." },
	{ header = "Lists" },
	{ "Show grey (low level) quests", function() return OnOff(S().showGrey) end,
		function() S().showGrey = not S().showGrey; Changed() end,
		"Include quests far below your level in What's next. They give little or no XP." },
	{ "Show quests opening soon", function() return OnOff(S().showSoon) end,
		function() S().showSoon = not S().showSoon; Changed() end,
		"Also list quests you'll be able to take within 2 levels, greyed out, under each zone in What's next." },
	{ "Hide quests I've done", function() return OnOff(S().hideDone) end,
		function() S().hideDone = not S().hideDone; Changed() end,
		"Leave finished quests out of the chain lists." },
	{ "Rewards: only gear I can wear", function() return OnOff(S().wearableOnly) end,
		function() S().wearableOnly = not S().wearableOnly; Changed() end,
		"In the Rewards tab, leave out armor your class can't wear (for a warlock: anything but cloth). Weapons, rings, cloaks and other items always show." },
	{ header = "QuestPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("QuestPal") },
}

local menu = ns.Kit.Menu({ name = "QuestPalMenu", title = "QuestPal settings", width = 300, items = ITEMS,
	footer = "Quest data: QuestieDB (Forever)" })
function M.ToggleMenu(anchor) menu:Toggle(anchor) end
M.Refresh = menu.Refresh

local button

local function Place()
	local a = math.rad(S().minimapAngle or 15)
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
	local b = CreateFrame("Button", "QuestPalMinimapButton", Minimap)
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
	icon:SetTexture("Interface\\Icons\\INV_Misc_Book_08")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b:SetScript("OnClick", function(self, btn)
		if btn == "RightButton" then M.ToggleMenu(self) else U.Guard("the QuestPal window", ns.Window.Toggle) end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ns.Kit.ButtonTip(self, "QuestPal", "what to do next, your quests and where they lead.", "settings.")
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function QuestPal_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then M.ToggleMenu(nil) else ns.Window.Toggle() end
end

-- Esc > Options > AddOns > QuestPal: the way back if the button is hidden.
function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "QuestPal",
		notes = "What to do next: quests you can pick up now, which ones you've already done, and where each quest leads.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		main = { "Open QuestPal", function() ns.Window.Toggle() end },
		settings = M.ToggleMenu,
	})
end
