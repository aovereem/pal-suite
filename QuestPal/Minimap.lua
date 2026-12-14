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
		"Available quests, your quest log with each quest's chain, and the full chain for any quest." },
	{ "Quest log key opens QuestPal", function() return OnOff(S().questKey) end,
		function() S().questKey = not S().questKey; U.Guard("the quest log key", ns.Keys.Apply) end,
		"Your quest log key (L) opens this window instead of the game's quest log. The game's log is still in the world map (M). If you change this in combat, it takes effect when combat ends." },
	{ header = "At quest givers" },
	{ "Show the chain at quest givers", function() return OnOff(S().giverPanel) end,
		function() S().giverPanel = not S().giverPanel; if not S().giverPanel then ns.Panels.HideAll() end end,
		"Beside the quest giver's window: the whole chain and its rewards, so you can decide before you accept." },
	{ "Warn when a quest has no follow-up", function() return OnOff(S().screenWarn) end,
		function() S().screenWarn = not S().screenWarn end,
		"Red text at the top of the screen when a quest giver offers a quest with no follow-up." },
	{ "Chat message when you accept", function() return OnOff(S().chatNotice) end,
		function() S().chatNotice = not S().chatNotice end,
		"When you accept a quest, say in chat what comes next in its chain." },
	{ "Chat message when you turn in", function() return OnOff(S().turnInTip) end,
		function() S().turnInTip = not S().turnInTip end,
		"When you turn in a quest, say in chat which quest it unlocked and who gives it." },
	{ "Alert for starred rewards", function() return OnOff(S().wantAlert) end,
		function() S().wantAlert = not S().wantAlert end,
		"Tell me when an offered quest leads to an item I starred in the Rewards tab." },
	{ header = "Quest log" },
	{ "Never track quests", function() return OnOff(S().noAutoTrack) end,
		function() ns.Tracking.Toggle() end,
		"Keeps quests off the game's tracker on the right of your screen, even after you accept or click one. Clicking still points the map arrow. (NotePal can hide the tracker box.)" },
	{ "Chain tags in the game's quest log", function() return OnOff(S().logTags) end,
		function() S().logTags = not S().logTags end,
		"Adds (+3 more) or (no follow-up) after each quest in the game's quest log. Shows after you reopen the map." },
	{ "Chain beside the game's quest log", function() return OnOff(S().logPanel) end,
		function() S().logPanel = not S().logPanel; Changed() end,
		"When you open a quest's details in your quest log, show its whole chain with rewards beside the map." },
	{ header = "Turn-in route" },
	{ "Use the hearthstone", function() return OnOff(S().routeHearth) end,
		function() S().routeHearth = not S().routeHearth; Changed() end,
		"Let the route use your hearthstone (once, when it's ready) if that's quicker than riding or flying." },
	{ "Accept quests on the way", function() return OnOff(S().routePickups) end,
		function() S().routePickups = not S().routePickups; Changed() end,
		"Add available quests from the same NPCs, or from NPCs standing right next to a stop." },
	{ "Gold vs time", function() return ({ cheap = "save gold", balanced = "balanced", fastest = "fastest" })[S().routeGold] or "balanced" end,
		function() local n = { cheap = "balanced", balanced = "fastest", fastest = "cheap" }; S().routeGold = n[S().routeGold] or "balanced"; Changed() end,
		"How much flight fares matter. Save gold: fly only when it saves a lot of time. Balanced: 1 silver = about 10 seconds. Fastest: ignore fares." },
	{ "Keep the route in NotePal", function()
		if not ns.Route.NotePalReady() then return "|cff808080needs NotePal|r" end
		return OnOff(S().routeNotePal)
	end,
		function() S().routeNotePal = not S().routeNotePal; if S().routeNotePal then ns.Route.SendToNotePal(nil, true) else ns.Route.ClearNotePal() end end,
		"Your next few turn-in stops on your NotePal list, kept up to date. Needs NotePal." },
	{ "Stops shown in NotePal", function() return tostring(S().routeNoteStops or 3) end,
		function() local n = { [1] = 3, [3] = 5, [5] = 1 }; S().routeNoteStops = n[S().routeNoteStops or 3] or 3; ns.Route.SendToNotePal(nil, true) end,
		"How many of the next turn-in stops go on your NotePal list: 1, 3 or 5." },
	{ header = "Lists" },
	{ "Show grey (low level) quests", function() return OnOff(S().showGrey) end,
		function() S().showGrey = not S().showGrey; Changed() end,
		"Include quests far below your level in What's next. They give little or no XP." },
	{ "Show quests opening soon", function() return OnOff(S().showSoon) end,
		function() S().showSoon = not S().showSoon; Changed() end,
		"Also list quests that become available within 2 levels, greyed out, in What's next." },
	{ "Hide completed quests", function() return OnOff(S().hideDone) end,
		function() S().hideDone = not S().hideDone; Changed() end,
		"Leave completed quests out of quest chains." },
	{ "Rewards: only gear I can wear", function() return OnOff(S().wearableOnly) end,
		function() S().wearableOnly = not S().wearableOnly; Changed() end,
		"Hide armor your class can't wear in the Rewards tab. Weapons, rings and cloaks always show." },
	{ "Quest text in the window", function() return OnOff(S().questText ~= false) end,
		function() S().questText = not (S().questText ~= false); Changed() end,
		"Above the chain: the quest's objectives with your progress (5/8), what the quest says, and its money reward. Quests you haven't picked up show their objective from QuestPal's data." },
	{ header = "Pictures" },
	{ "Map picture in the window", function() return OnOff(S().cardsWindow ~= false) end,
		function() S().cardsWindow = not (S().cardsWindow ~= false); Changed() end,
		"Under a quest's status: a piece of the zone map with the spot circled, a portrait, and every place the quest sends you (quest giver, mobs, turn in)." },
	{ "Map picture when hovering a quest", function() return OnOff(S().cardsHover ~= false) end,
		function() S().cardsHover = not (S().cardsHover ~= false) end,
		"Under the tooltip of any quest in QuestPal: the map picture for the next place it sends you." },
	{ header = "QuestPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("QuestPal") },
}

local menu = ns.Kit.Menu({ name = "QuestPalMenu", title = "QuestPal settings", width = 300, items = ITEMS,
	footer = "Quest data for WoW Forever" })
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
		notes = "Available quests, completed quests, and where each quest chain leads.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		main = { "Open QuestPal", function() ns.Window.Toggle() end },
		settings = M.ToggleMenu,
	})
end
