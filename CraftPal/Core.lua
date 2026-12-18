-- Startup.
local ADDON, ns = ...
local U = ns.U

ns.VERSION = "1.7.0"

local DEFAULTS = { share = true, tooltip = true, showOffline = true, minimapHide = false, boardNotice = true, tooltipCost = true, levelResale = false, quietWindow = true }

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_GUILD_UPDATE")
frame:RegisterEvent("GUILD_ROSTER_UPDATE")

local hadGuild
local function Start()
	hadGuild = IsInGuild() and true or false
	U.Guard("reading your professions", ns.Data.RefreshMine)
	ns.ready = true
	U.Guard("saying hello to the guild", ns.Comm.Hello)
	if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
end

frame:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name ~= ADDON then return end
		CraftPalDB = CraftPalDB or {}
		local db = CraftPalDB
		db.settings = db.settings or {}
		for k, v in pairs(DEFAULTS) do
			if db.settings[k] == nil then db.settings[k] = v end
		end
		-- No longer settings (2026-12-14 settings trim): always on.
		db.settings.tooltip, db.settings.tooltipCost = true, true
		db.mine = db.mine or {}
		db.guilds = db.guilds or {}
		db.diag = db.diag or {}
		db.reagents = db.reagents or {}
		db.allRecipes = db.allRecipes or {}
		ns.db = db
		U.Guard("starting guild messages", ns.Comm.Init)
		U.Guard("watching profession windows", ns.Scan.Init)
		U.Guard("materials", ns.Mats.Init)
		U.Guard("cooldowns", ns.Cooldowns.Init)
		U.Guard("the request board", ns.Board.Init)
		U.Guard("crafting", ns.Craft.Init)
		U.Guard("the window", ns.Window.Init)
		U.Guard("the profession window tab", ns.SideTab.Init)
		U.Guard("the item tooltip", ns.Tooltip.Init)
		U.Guard("adding the minimap button", ns.Minimap.Init)
		U.Guard("adding the options page", ns.Minimap.OptionsPage)
	elseif event == "PLAYER_LOGIN" then
		-- guild info and professions arrive a few seconds after login
		U.After(8, function() U.Guard("starting up", Start) end)
	elseif event == "GUILD_ROSTER_UPDATE" then
		U.Guard("reading the guild roster", ns.Data.UpdateRoster)
	elseif event == "PLAYER_GUILD_UPDATE" and ns.ready then
		local now = IsInGuild() and true or false
		if now and not hadGuild then U.After(3, function() U.Guard("joining the guild", Start) end) end
		hadGuild = now
	end
end)
