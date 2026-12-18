-- Startup and events.
local ADDON, ns = ...
local U, P = ns.U, ns.P

local DEFAULTS = { autoScan = false, showMats = true, minimapHide = false, markCount = 3, shareGuild = true }

local handlers = {}
local frame = CreateFrame("Frame")

local function On(event, fn)
	handlers[event] = fn
	pcall(frame.RegisterEvent, frame, event) -- an event this client lacks must not stop loading
end

On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	CashPalDB = CashPalDB or {}
	local db = CashPalDB
	db.settings = db.settings or {}
	for k, v in pairs(DEFAULTS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	db.realms = db.realms or {}
	db.names = db.names or {}
	ns.db = db
	U.Guard("loading item names", U.Preload, U.KNOWN_NAMES)
	-- tooltip parts, per character (an alt without enchanting can drop disenchant)
	db.chars = db.chars or {}
	local key = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
	local c = db.chars[key] or {}
	db.chars[key] = c
	for k, v in pairs(ns.TIP_DEFAULTS) do
		if c[k] == nil then c[k] = v end
	end
	if c.mats == nil then c.mats = db.settings.showMats ~= false end
	-- No longer settings (2026-12-14 settings trim): always shown.
	for _, k in ipairs({ "vendor", "ah", "ahInfo", "mats", "best", "stack", "destroy" }) do c[k] = true end
	ns.char = c
	U.Guard("adding prices to tooltips", ns.Tooltip.Init)
	U.Guard("adding the minimap button", ns.Minimap.Init)
	U.Guard("adding the options page", ns.Minimap.OptionsPage)
	U.Guard("marking cheap bag items", ns.Bags.Init)
	U.Guard("sharing prices with the guild", ns.Share.Init)
end)

On("AUCTION_HOUSE_SHOW", function()
	ns.atAH = true
	ns.Minimap.Refresh()
	if ns.db.settings.autoScan and P.CooldownLeft() == 0 then
		C_Timer.After(1, function() if ns.atAH then P.Scan() end end)
	end
end)

On("AUCTION_HOUSE_CLOSED", function()
	ns.atAH = false
	ns.Minimap.Refresh()
end)

On("REPLICATE_ITEM_LIST_UPDATE", function() P.OnReplicate() end)

frame:SetScript("OnEvent", function(_, event, ...)
	local fn = handlers[event]
	if fn then U.Guard(event, fn, ...) end
end)
