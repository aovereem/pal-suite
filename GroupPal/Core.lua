-- Startup.
local ADDON, ns = ...
local U = ns.U

local DEFAULTS = { rollHelp = true, minQuality = 2, prepChat = true, repairAt = 50, bagsAt = 8, minimapHide = false,
	atVendor = true, onJoin = true, atEntrance = true, coach = true,
	guildShare = true, guildSpares = true }

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, name)
	if event ~= "ADDON_LOADED" or name ~= ADDON then return end
	GroupPalDB = GroupPalDB or {}
	local db = GroupPalDB
	db.settings = db.settings or {}
	db.roles = db.roles or {}
	db.history = db.history or {}
	for k, v in pairs(DEFAULTS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	ns.db = db
	U.Guard("adding the minimap button", ns.Minimap.Init)
	U.Guard("setting up roll help", ns.Loot.Init)
	U.Guard("setting up the window", ns.Window.Init)
	U.Guard("setting up the prep notes", ns.Auto.Init)
	U.Guard("setting up party sharing", ns.Share.Init)
	U.Guard("setting up the run coach", ns.Coach.Init)
	U.Guard("setting up guild sharing", ns.Guild.Init)
	U.Guard("setting up guild tooltips", ns.Guild.InitTooltip)
	U.Guard("adding the options page", ns.Minimap.OptionsPage)
end)

SLASH_GROUPPAL1 = "/grouppal"
SlashCmdList.GROUPPAL = function() ns.Window.Toggle() end
