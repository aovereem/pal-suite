-- Startup and events.
local ADDON, ns = ...
local U, S = ns.U, ns.Scan

local DEFAULTS = {
	minSold = 5, minProfit = 2 * 10000, margin = 0.10, days = 0.25, budget = 0, cut = 0.05, minConf = 0.5,
	skipFalling = true, openAtAH = true, autoScan = false, tooltip = true, minimapHide = false, sort = "profit",
	toNotePal = true, share = true, page = "flips", moversSort = "d7", moversDesc = true, moversRaid = false, gearMinSold = 3, gearSort = "profit",
}
local KINDS = { consumables = true, tradegoods = true, recipes = true, gear = false, other = false }

local handlers = {}
local frame = CreateFrame("Frame")
local function On(event, fn)
	handlers[event] = fn
	pcall(frame.RegisterEvent, frame, event) -- an event this client lacks must not stop loading
end

On("ADDON_LOADED", function(name)
	if name == "Blizzard_AuctionHouseUI" and ns.db then U.Guard("the auction house tabs", ns.AHTab.Install) end
	if name ~= ADDON then return end
	ResellPalDB = ResellPalDB or {}
	local db = ResellPalDB
	db.settings = db.settings or {}
	for k, v in pairs(DEFAULTS) do
		if db.settings[k] == nil then db.settings[k] = v end
	end
	-- 0.4: tests on past data showed buying a day's sales was too much; the old default moves down once
	if not db.settings.migrated04 then
		if db.settings.days == 1 then db.settings.days = 0.25 end
		db.settings.migrated04 = true
	end
	db.settings.toNotePal = true -- no longer a setting (2026-12-14 settings trim): on whenever NotePal is there
	db.settings.kinds = db.settings.kinds or {}
	for k, v in pairs(KINDS) do
		if db.settings.kinds[k] == nil then db.settings.kinds[k] = v end
	end
	ns.db = db
	U.Guard("the gold autopilot", ns.Gold.Init)
	U.Guard("the guild's sales numbers", ns.Share.Load)
	U.Guard("guild sharing", ns.Share.Init)
	U.Guard("the minimap button", ns.Menu.Init)
	U.Guard("the options page", ns.Menu.OptionsPage)
	U.Guard("the tooltip", ns.Tooltip.Init)
	U.Guard("remembering what you paid", ns.Sell.HookPurchases)
	U.Guard("NotePal", ns.ToNotePal.Hook)
	if AuctionHouseFrame then U.Guard("the auction house tabs", ns.AHTab.Install) end
end)

On("COMMODITY_PURCHASE_SUCCEEDED", function() ns.ToNotePal.OnPurchased() end)
On("COMMODITY_PURCHASE_FAILED", function() ns.ToNotePal.OnFailed() end)

On("AUCTION_HOUSE_SHOW", function()
	ns.atAH = true
	U.Guard("the sell price", ns.Sell.Hook)
	local s = ns.db.settings
	U.Guard("the auction house tabs", ns.AHTab.Install)
	-- the game opens the auction house on Buy; a moment later, switch to Flips
	if s.openAtAH then
		C_Timer.After(0, function()
			if not ns.atAH then return end
			U.Guard("the Flips tab", function()
				if not (ns.AHTab.Install() and ns.AHTab.Open("flips")) then ns.Window.Show("flips") end
			end)
		end)
	end
	if s.autoScan and not S.CashPalScans() and S.CooldownLeft() == 0 then
		C_Timer.After(1.5, function() if ns.atAH then S.Request() end end)
	end
	ns.Menu.Refresh()
end)

On("AUCTION_HOUSE_CLOSED", function()
	ns.atAH = false
	ns.Menu.Refresh()
end)

On("REPLICATE_ITEM_LIST_UPDATE", function() S.OnReplicate() end)
-- your own searches: results say what is really still listed
local browseTimer
local function Browse()
	if browseTimer then return end
	browseTimer = C_Timer.NewTimer(0.3, function() browseTimer = nil; U.Guard("checking your search", S.OnBrowse) end)
end
On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", Browse)
On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", Browse)
-- (not on ITEM_KEY_ITEM_INFO_RECEIVED: reading the results loaded more items, which fired it
-- again, and the constant loading made item tooltips flicker to "Retrieving item information")
On("COMMODITY_SEARCH_RESULTS_UPDATED", function(id) S.OnCommodity(id) end)
On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey) S.OnItemSearch(itemKey) end)

frame:SetScript("OnEvent", function(_, event, ...)
	local fn = handlers[event]
	if fn then U.Guard(event, fn, ...) end
end)
