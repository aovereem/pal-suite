-- A map on the minimap's edge. Left-click: the world map (MapPal's pins and
-- layers are there). Right-click: MapPal's settings (every one is a click).
-- Drag it to move it around the minimap. The same menu opens from the addon
-- list under the minimap and from Esc > Options > AddOns > MapPal.
local _, ns = ...
local P = ns.Pins
local M = {}
ns.Minimap = M

local function S() return ns.db.settings end
local OnOff = ns.Kit.OnOff
local function Flip(key) return function() S()[key] = not S()[key]; if ns.Redraw then ns.Redraw() end end end
local function Is(key) return function() return OnOff(S()[key]) end end

local MODES = { "auto", "road", "direct" }
local MODE_TEXT = { auto = "quickest", road = "roads first", direct = "straight line" }
local DETOURS = { 1.25, 1.5, 2, 3 }

local forgetArmed = false
local NEAR_LABEL = { mail = "Mailbox", flight = "Flight master", inn = "Innkeeper", repair = "Repair", vendor = "Vendor",
	ctrain = "Class trainer", bank = "Bank", auction = "Auction house" }
local function NearestItems(items)
	items[#items + 1] = { header = "Take me to the nearest", icon = "Interface\\Icons\\INV_Misc_Map_01" }
	items[#items + 1] = { "Vendor who sells...", function() return "|cffffffffsearch|r" end, function() ns.Shop.Toggle() end,
		"Type an item (reagents, vials, ammo, food...) and head to the nearest vendor of your faction who sells it. You can also Alt+click the item in your bags or a chat link.", icon = 132060 }
	for _, key in ipairs(ns.Layers.NEAREST) do
		items[#items + 1] = { NEAR_LABEL[key], function()
			local _, d = ns.Layers.Nearest(key)
			return d and ("|cffffffff%s|r"):format(ns.U.Yards(d)) or "|cff808080-|r"
		end, function() ns.Layers.GoNearest(key) end, nil, icon = ns.Layers.BY_KEY[key].tex }
	end
	return items
end
M.NearestItems = NearestItems

local ITEMS = NearestItems({})
for _, it in ipairs({
	{ header = "Quest run", icon = "Interface\\GossipFrame\\ActiveQuestIcon" },
	{ "Turn-in trip", function()
		if not ns.Trip.Available() then return "|cff808080needs QuestPal|r" end
		if ns.Trip.Kind() == "quest" then return ("|cffffffffstop %d of %d|r"):format(ns.Trip.Index(), #ns.Trip.Stops()) end
		return "|cffffffffstart|r"
	end, function()
		if ns.Trip.Kind() == "quest" then ns.Trip.Stop() else ns.Trip.Start() end
	end, "Visit every quest giver you can hand in to, in QuestPal's quickest order, picking up new quests on the way. Click again to stop." },
	{ "Skip this stop", function() return ns.Trip.Active() and "|cffffffffnext|r" or "|cff808080-|r" end, function() ns.Trip.Next() end },
	{ header = "Gathering", icon = "Interface\\Icons\\INV_Misc_Flower_02" },
	{ "Herb loop", function()
		local sk = ns.GatherRun.Skill("herb")
		if not sk then return "|cff808080no Herbalism|r" end
		return ns.Trip.Kind() == "herb" and ("|cffffffffstop %d of %d|r"):format(ns.Trip.Index(), #ns.Trip.Stops()) or ("|cffffffffstart|r (%d)"):format(sk)
	end, function() ns.GatherRun.Toggle("herb") end, "A round trip through nearby spots where herbs grow, only ones your Herbalism can pick, preferring ones that still raise it. Starts over at the end. Click again to stop." },
	{ "Ore loop", function()
		local sk = ns.GatherRun.Skill("ore")
		if not sk then return "|cff808080no Mining|r" end
		return ns.Trip.Kind() == "ore" and ("|cffffffffstop %d of %d|r"):format(ns.Trip.Index(), #ns.Trip.Stops()) or ("|cffffffffstart|r (%d)"):format(sk)
	end, function() ns.GatherRun.Toggle("ore") end, "A round trip through nearby spots where veins appear, only ones your Mining can mine, preferring ones that still raise it. Starts over at the end. Click again to stop." },
	{ header = "Route" },
	{ "Route style", function() return "|cffffffff" .. MODE_TEXT[S().routeMode or "auto"] .. "|r" end, function()
		local cur = S().routeMode or "auto"
		for i, m in ipairs(MODES) do if m == cur then S().routeMode = MODES[i % #MODES + 1] break end end
		P.nav = nil
	end, "Quickest: follow roads you've travelled unless that's a long way round, otherwise go straight. Roads first: always use a road when there is one. Straight line: ignore roads." },
	{ "Road detour limit", function() return ("|cffffffff%d%%|r longer"):format(math.floor(((S().detour or 1.5) - 1) * 100 + 0.5)) end, function()
		local cur = S().detour or 1.5
		local nxt = DETOURS[1]
		for i, d in ipairs(DETOURS) do if math.abs(d - cur) < 0.01 then nxt = DETOURS[i % #DETOURS + 1] break end end
		S().detour = nxt; P.nav = nil
	end, "\"Quickest\" takes a road only if it's at most this much longer than going straight. Straight lines can run into cliffs and water; roads you've ridden never do." },
	{ "Path around cliffs and water", Is("useGround"), function() S().useGround = not S().useGround; P.nav = nil end, "Plan the route over the ground itself (around cliffs, hills and deep water) on Kalimdor and the Eastern Kingdoms, preferring roads you've ridden. Off: only your learned roads and straight lines." },
	{ "Steer around danger", Is("avoidDanger"), function() S().avoidDanger = not S().avoidDanger; P.nav = nil end, "Go around the other faction's towns, elites, and mobs 3 or more levels above you, when there's a reasonable way round." },
	{ "Use flight paths", function() local on = S().useFlights ~= false; return on and ("|cffffffff%d known|r"):format(ns.Travel.KnownCount()) or "|cff808080off|r" end,
		function() S().useFlights = not (S().useFlights ~= false); P.nav = nil end, "Fly when it's quicker, only between flight masters you've learned. MapPal learns them each time you open a flight map." },
	{ "Use hearthstone", Is("useHearth"), function() S().useHearth = not S().useHearth; P.nav = nil end, "Tell you to hearth when it's off cooldown and gets you there sooner. MapPal learns where it goes when you set it or use it." },
	{ "Stop when I arrive", Is("clearOnArrive"), Flip("clearOnArrive"), "Clear the route once you're within 10 yards of the target." },
	{ "Where to buy on tooltips", Is("shopTips"), Flip("shopTips"), "Item tooltips name the nearest vendor who sells the item, and how far." },
	{ "Follow the game's map pin", Is("followWaypoint"), Flip("followWaypoint"), "Ctrl+click on the world map (or QuestPal's \"Show on map\") sets the route too." },
	{ "Route to a new pin", Is("routeNewPin"), Flip("routeNewPin"), "Start heading to a pin as soon as you drop it." },
	{ "Stop the route", function() local t = P.Target(); return t and ("|cffffffff" .. (t.name or "") .. "|r") or "|cff808080none|r" end,
		function() P.ClearTarget() end },
	{ header = "Route look" },
	{ "Colour", function()
		local U = ns.U; local cur = S().routeColor or "cyan"
		for _, c in ipairs(U.ROUTE_COLORS) do if c.key == cur then return ("|cff%02x%02x%02x%s|r"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), c.label) end end
	end, function()
		local U = ns.U; local cur = S().routeColor or "cyan"
		for i, c in ipairs(U.ROUTE_COLORS) do if c.key == cur then S().routeColor = U.ROUTE_COLORS[i % #U.ROUTE_COLORS + 1].key break end end
		ns.Redraw()
	end, "Colour of the route dots. Grey dashes always mean a straight-line guess (no known way, like inside a city building)." },
	{ "Dot size", function()
		local cur = S().routeSize or "medium"
		for _, z in ipairs(ns.U.ROUTE_SIZES) do if z.key == cur then return "|cffffffff" .. z.label .. "|r" end end
	end, function()
		local list, cur = ns.U.ROUTE_SIZES, S().routeSize or "medium"
		for i, z in ipairs(list) do if z.key == cur then S().routeSize = list[i % #list + 1].key break end end
		ns.Redraw()
	end },
	{ "Strength", function() return ("|cffffffff%d%%|r"):format(math.floor((S().routeAlpha or 1) * 100 + 0.5)) end, function()
		local list, cur = ns.U.ROUTE_ALPHAS, S().routeAlpha or 1
		local nxt = list[1]
		for i, a in ipairs(list) do if math.abs(a - cur) < 0.01 then nxt = list[i % #list + 1] break end end
		S().routeAlpha = nxt
		ns.Redraw()
	end, "How solid the route dots are: lower lets the map show through." },
	{ header = "Minimap" },
	{ "Route dots", Is("minimapRoute"), Flip("minimapRoute"), "Dots on the minimap along the way to where you're heading." },
	{ "My pins", Is("minimapPins"), Flip("minimapPins"), "Show your pins on the minimap when they're close." },
	{ "Distance line", Is("showHud"), Flip("showHud"), "Under the minimap: where you're heading, how far, and about how long at your speed." },
	{ column = true },
	{ header = "Roads" },
	{ "Share with my guild", Is("shareRoads"), Flip("shareRoads"), "Swap learned roads with guildmates who use MapPal: what you ride helps their routes and theirs help yours. Only stretches of road are sent." },
	{ "Learn roads as I travel", Is("learnRoads"), Flip("learnRoads"), "Record the paths you walk and ride (not flights). Routes follow them. Shared by all your characters." },
	{ "Roads learned", function() return ("|cffffffff%d|r points"):format(ns.Roads.Count()) end, nil },
	{ "Forget all roads", function() return forgetArmed and "|cffff5555click again|r" or "" end, function()
		if forgetArmed then ns.Roads.Clear(); forgetArmed = false; ns.U.Print("Forgot every learned road.")
		else forgetArmed = true end
	end, "Wipe every recorded trail. Click twice." },
	{ header = "World map" },
	{ "Choose map icons...", nil, function() ns.U.MapSafe(function() if not (WorldMapFrame and WorldMapFrame:IsShown()) and ToggleWorldMap then ToggleWorldMap() end; ns.WorldMap.ToggleLayers(_G.MapPalMapButton) end, "The world map") end,
		"Choose which icons show on the world map: flight masters, inns, vendors, trainers, quests..." },
	{ "Show map icons", Is("layersOn"), Flip("layersOn") },
	{ "My pins", Is("showPins"), Flip("showPins") },
	{ "Learned roads", Is("showRoads"), Flip("showRoads") },
	{ "Roads while on a route", function()
		local v = S().roadsOnRoute or "dim"
		return "|cffffffff" .. (v == "dim" and "Dim" or v == "hide" and "Hide" or "Show") .. "|r"
	end, function()
		local v = S().roadsOnRoute or "dim"
		S().roadsOnRoute = v == "dim" and "hide" or v == "hide" and "show" or "dim"
		if ns.Redraw then ns.Redraw() end
	end, "While you follow a route, your walked roads fade (or hide) so the route stands out." },
	{ header = "Dungeon maps" },
	{ "Dungeon and raid maps", nil, function() ns.DungeonMap.Toggle() end,
		"Inside a dungeon or raid: its map. Anywhere else: a list of every dungeon and raid to pick from. On the map, click its name or Maps to switch." },
	{ "Open when I enter", Is("dungeonMapAuto"), Flip("dungeonMapAuto"), "Open the dungeon map by itself when you enter a dungeon that has one." },
	{ "Quest reminders in dungeons", Is("dungeonQuestTips"), Flip("dungeonQuestTips"), "When a boss you kill still has a quest item, or you hover a quest object, MapPal says what to loot or click." },
	{ header = "MapPal" },
	{ "Minimap button", function() return OnOff(not S().minimapHide) end,
		function() S().minimapHide = not S().minimapHide; M.ApplyShown() end, ns.Kit.HideTip("MapPal") },
}) do ITEMS[#ITEMS + 1] = it end
for _, it in ipairs(ITEMS) do if it[1] and not it[3] then it[3] = function() end end end

local function Footer()
	return "Drop pins: Alt+click the world map, or use its Add pin button. Click any icon on the map to head there. NPC data: " .. (ns.BUILT or "?") .. ", vendors: " .. (ns.VENDORS_BUILT or "?") .. "."
end

local menu = ns.Kit.Menu({ name = "MapPalMenu", title = "MapPal settings", width = 250, items = ITEMS, footer = Footer,
	after = function() if ns.Redraw then ns.Redraw() end end })
function M.ToggleMenu(anchor)
	forgetArmed = false
	menu:Toggle(anchor)
	if menu.frame and WorldMapFrame and WorldMapFrame:IsShown() then menu.frame:SetFrameStrata("FULLSCREEN_DIALOG") end
end
M.Refresh = menu.Refresh

local button

local function Place()
	local a = math.rad(S().minimapAngle or 120)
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

local function OpenMap()
	ns.U.MapSafe(function()
		if ToggleWorldMap then ToggleWorldMap() elseif WorldMapFrame then WorldMapFrame:SetShown(not WorldMapFrame:IsShown()) end
	end, "The world map")
end
M.OpenMap = OpenMap

function M.Init()
	if not Minimap or button then return end
	local b = CreateFrame("Button", "MapPalMinimapButton", Minimap)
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
	icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	b:SetScript("OnClick", function(self, which)
		if which == "RightButton" then M.ToggleMenu(self) else OpenMap() end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		local lines = {}
		local t = P.Target()
		if t then lines[1] = { "Heading to " .. (t.name or "a pin") .. ".", 1, 1, 1 } end
		lines[#lines + 1] = { "Alt+click the world map to drop a pin.", 0.8, 0.8, 0.8 }
		lines[#lines + 1] = { "Alt+click a quest item in your bags to head to its turn-in.", 0.8, 0.8, 0.8 }
		ns.Kit.ButtonTip(self, "MapPal", "the world map with your pins and icons.", "settings.", lines)
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button = b
	Place()
	M.ApplyShown()
end

function MapPal_OnAddonCompartmentClick(_, which)
	if which == "RightButton" then M.ToggleMenu(nil) else OpenMap() end
end

function M.OptionsPage()
	ns.Kit.OptionsPage({
		name = "MapPal",
		notes = "Put your own pins on the world map and follow a route to them on the minimap. World map icons show flight masters, inns, vendors, trainers, quest givers and more.",
		isShown = function() return not S().minimapHide end,
		setShown = function(v) S().minimapHide = not v; M.ApplyShown() end,
		settings = M.ToggleMenu,
		main = { "Open the world map", OpenMap },
	})
end
