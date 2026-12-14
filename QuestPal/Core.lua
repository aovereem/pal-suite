-- Startup.
local ADDON, ns = ...
local U = ns.U

local DEFAULTS = { giverPanel = true, logPanel = true, logTags = true, screenWarn = true, chatNotice = true, hideDone = false, minimapHide = false,
	turnInTip = true, showGrey = false, showSoon = true, wantAlert = true, wearableOnly = true, noAutoTrack = true,
	routeHearth = true, routePickups = true, routeGold = "balanced", routeNotePal = true, routeNoteStops = 3,
	cardsWindow = true, cardsHover = true, questKey = true, questText = true }

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, _, name)
	if name ~= ADDON then return end
	QuestPalDB = QuestPalDB or {}
	local db = QuestPalDB
	db.settings = db.settings or {}
	for k, v in pairs(DEFAULTS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	ns.db = db
	local _, _, raceID = UnitRace("player")
	local _, _, classID = UnitClass("player")
	ns.Chain.SetPlayer(raceID, classID)
	U.Guard("reading the quest data", ns.Chain.Init)
	U.Guard("hooking the quest windows", ns.Panels.Init)
	U.Guard("the tracking setting", ns.Tracking.Init)
	U.Guard("the turn-in route", ns.Route.Init)
	U.Guard("the quest log key", ns.Keys.Init)
	U.Guard("adding the minimap button", ns.Minimap.Init)
	U.Guard("adding the options page", ns.Minimap.OptionsPage)
end)
