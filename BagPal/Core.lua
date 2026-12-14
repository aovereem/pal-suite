-- Startup.
local ADDON, ns = ...
local U = ns.U

local DEFAULTS = { questMarks = true, orphanMark = true, freeCount = true, lockButton = true, wholeBank = true, minimapHide = false }

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, _, name)
	if name ~= ADDON then return end
	BagPalDB = BagPalDB or {}
	local db = BagPalDB
	db.settings = db.settings or {}
	for k, v in pairs(DEFAULTS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	db.lockedItems = db.lockedItems or {}
	ns.db = db
	U.Guard("reading the quest log", ns.Quests.Init)
	U.Guard("drawing on the bags", ns.Decor.Init)
	U.Guard("setting up the whole bank view", ns.Bank.Init)
	U.Guard("adding the minimap button", ns.Minimap.Init)
	U.Guard("adding the options page", ns.Minimap.OptionsPage)
end)
