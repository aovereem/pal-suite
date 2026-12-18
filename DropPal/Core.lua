-- Startup.
local ADDON, ns = ...
local U = ns.U

local DEFAULTS = { tip = true, many = false, shiftHint = true, world = true, quest = true, minimapHide = false, guildShare = true }

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, name)
	if event ~= "ADDON_LOADED" or name ~= ADDON then return end
	DropPalDB = DropPalDB or {}
	local db = DropPalDB
	db.settings = db.settings or {}
	for k, v in pairs(DEFAULTS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	-- No longer settings (2026-12-14 settings trim): best source shown, Shift for the rest.
	db.settings.many, db.settings.shiftHint, db.settings.world, db.settings.quest = false, true, true, true
	ns.db = db
	U.Guard("adding drops to tooltips", ns.Tooltip.Init)
	U.Guard("adding the minimap button", ns.Minimap.Init)
	U.Guard("setting up the enemy window", ns.Window.Init)
	U.Guard("adding the options page", ns.Minimap.OptionsPage)
	U.Guard("sharing loot counts with your guild", ns.GuildLoot.Init)
end)
