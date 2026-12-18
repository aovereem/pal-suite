-- Startup.
local ADDON, ns = ...
local U = ns.U

local DEFAULTS = {
	routeMode = "auto", detour = 1.5, clearOnArrive = true, followWaypoint = true, routeNewPin = true, arriveYards = 10,
	minimapRoute = true, minimapPins = true, showHud = true,
	learnRoads = true, useGround = true, avoidDanger = true, useFlights = true, useHearth = true, shareRoads = true, routeColor = "cyan", routeSize = "medium", routeAlpha = 1, layersOn = true, showPins = true, showRoads = false, roadsOnRoute = "dim", dungeonMapAuto = true, dungeonMapKey = true, dungeonQuestTips = true,
	minimapHide = false, pinScale = 1, shopTips = true,
}

function ns.Redraw()
	if ns.WorldMap and ns.WorldMap.Redraw then U.Guard("drawing on the world map", ns.WorldMap.Redraw) end
	if ns.Minimap and ns.Minimap.Refresh then ns.Minimap.Refresh() end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("USER_WAYPOINT_UPDATED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name == ADDON then
			MapPalDB = MapPalDB or {}
			local db = MapPalDB
			db.settings = db.settings or {}
			for k, v in pairs(DEFAULTS) do
				if db.settings[k] == nil then db.settings[k] = v end
			end
			-- 1.5.1: the 1.5.0 route look was too faint; move old defaults up once
			if not db.settings.routeLook2 then
				if db.settings.routeAlpha == 0.65 then db.settings.routeAlpha = 1 end
				if db.settings.routeSize == "small" then db.settings.routeSize = "medium" end
				db.settings.routeLook2 = true
			end
			-- 1.6.1: gold was hard to read on gold maps; old default moves to cyan once
			if not db.settings.routeLook3 then
				if db.settings.routeColor == "gold" then db.settings.routeColor = "cyan" end
				db.settings.routeLook3 = true
			end
			-- No longer settings (2026-12-14 settings trim): fixed at the old defaults.
			local fixed = { routeMode = "auto", detour = 1.5, useGround = true, clearOnArrive = true, shopTips = true,
				followWaypoint = true, routeNewPin = true, minimapRoute = true, minimapPins = true, learnRoads = true,
				roadsOnRoute = "dim", dungeonQuestTips = true }
			for k, v in pairs(fixed) do db.settings[k] = v end
			db.pins = db.pins or {}
			db.layers = db.layers or {}
			ns.db = db
			ns.Roads.Init(db)
			U.Guard("adding the minimap button", ns.Minimap.Init)
			U.Guard("adding the options page", ns.Minimap.OptionsPage)
			U.Guard("setting up the minimap route", ns.MiniPins.Init)
			U.Guard("setting up travel", ns.Travel.Init)
			U.Guard("setting up road sharing", ns.Share.Init)
			U.Guard("setting up Alt+click on quest items", ns.QuestItems.Init)
			U.Guard("setting up farming spots", ns.Farm.Init)
		end
		if ns.db and WorldMapFrame then U.Guard("setting up the world map", ns.WorldMap.Init) end
	elseif event == "PLAYER_LOGIN" then
		if WorldMapFrame then U.Guard("setting up the world map", ns.WorldMap.Init) end
	elseif event == "USER_WAYPOINT_UPDATED" then
		if ns.db then U.Guard("following the map pin", ns.Pins.FromUserWaypoint) end
	elseif event == "PLAYER_ENTERING_WORLD" then
		if ns.DungeonMap then U.Guard("the dungeon map", ns.DungeonMap.OnEnterWorld) end
		ns.Roads.Break() -- a loading screen is never a trail
	end
end)
