-- ClassPal: gear and leveling help for every class. Reads your class and talents, scores
-- items for your spec, keeps a best-in-slot list by level, says what to train next and puts
-- the next steps on your NotePal list (when NotePal is installed). Works alone.
local ADDON, ns = ...
ns.ADDON = ADDON

ns.defaults = {
	profile = "auto",     -- "auto" = your talents decide, else a spec key from Weights.lua
	pvp = false,          -- best-in-slot list counts PvP rewards
	raid = false,         -- ... and raid drops / endgame vendor sets
	tooltip = true,       -- score line on item tooltips
	levelingAdjust = true,-- below max level: more Stamina/Spirit, less hit
	trainTasks = true,    -- new spells at each level go on your NotePal list
	caps = true,
	sheetOn = true,       -- our character sheet (needs a reload to switch)          -- hit / defense caps from your own numbers adjust the weights
	minimapAngle = 300,
}

local U = {}
ns.U = U

function U.Secret(...)
	if not issecretvalue then return false end
	for i = 1, select("#", ...) do if issecretvalue((select(i, ...))) then return true end end
	return false
end

function U.Number(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if ok and type(v) == "number" and not U.Secret(v) then return v end
	return nil
end

function U.Guard(what, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and geterrorhandler then geterrorhandler()(("ClassPal (%s): %s"):format(what, tostring(err))) end
	return ok, err
end

-- GetItemInfoInstant: Forever's client has it only under C_Item
function U.Instant(item)
	local fn = (C_Item and C_Item.GetItemInfoInstant) or rawget(_G, "GetItemInfoInstant")
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d, e, f, g = pcall(fn, item)
	if not ok then return nil end
	return a, b, c, d, e, f, g
end

function U.Level() return U.Number(UnitLevel, "player") or 60 end
function U.MaxLevel() return U.Number(GetMaxPlayerLevel) or 60 end

function U.Class()
	if ns.forceClass then return ns.forceClass end
	if type(UnitClass) ~= "function" then return nil end
	local ok, _, file = pcall(UnitClass, "player")
	if ok and type(file) == "string" and not U.Secret(file) then return file end
	return nil
end

function U.Faction()
	if type(UnitFactionGroup) ~= "function" then return nil end
	local ok, f = pcall(UnitFactionGroup, "player")
	if ok and type(f) == "string" and not U.Secret(f) then return f end
	return nil
end

-- Talent tree with the most points (1-3), or nil before any talents.
-- Handles both GetTalentTabInfo return orders (name, icon, points / id, name, desc, icon, points).
function U.TalentTab()
	if type(GetTalentTabInfo) ~= "function" then return nil end
	local best, bestPts = nil, 0
	for i = 1, 3 do
		local r = { pcall(GetTalentTabInfo, i) }
		if r[1] then
			local pts
			if type(r[2]) == "number" and type(r[3]) == "string" then pts = r[6] else pts = r[4] end
			if U.Secret(pts) or type(pts) ~= "number" then pts = 0 end
			if pts > bestPts then best, bestPts = i, pts end
		end
	end
	return best
end

-- Things that change the answers (gear, level, talents, settings) bump this.
ns.stamp = 1
local listeners = {}
function ns.OnChange(fn) listeners[#listeners + 1] = fn end
function ns.Changed()
	ns.stamp = ns.stamp + 1
	for _, fn in ipairs(listeners) do pcall(fn) end
end

local f = CreateFrame("Frame")
ns.events = f
local handlers = {}
function ns.On(event, fn)
	if not handlers[event] then handlers[event] = {}; pcall(f.RegisterEvent, f, event) end
	table.insert(handlers[event], fn)
end
f:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event] or {}) do U.Guard(event, fn, ...) end
end)

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	ClassPalDB = ClassPalDB or {}
	for k, v in pairs(ns.defaults) do if ClassPalDB[k] == nil then ClassPalDB[k] = v end end
	ClassPalDB.notes = ClassPalDB.notes or {}
	ns.db = ClassPalDB
	-- per character: which spec your gear is scored for, and your own stat scaling
	ClassPalCharDB = ClassPalCharDB or {}
	if ClassPalCharDB.profile == nil then ClassPalCharDB.profile = "auto" end
	ClassPalCharDB.scale = ClassPalCharDB.scale or {}
	ns.char = ClassPalCharDB
end)

-- the spec setting for this character ("auto" = your talents)
-- Best-in-slot stage (per character): "next" = next upgrade per slot, or 1..#Gear.STAGES
function ns.Stage()
	local v = ns.char and ns.char.stage
	if type(v) == "number" and ns.Gear and ns.Gear.STAGES and ns.Gear.STAGES[v] then return v end
	return "next"
end
function ns.SetStage(v)
	if ns.char then ns.char.stage = (v ~= "next") and v or nil end
	if ns.Changed then ns.Changed() end
end

-- Pinned goals (per character): pins[row group] = item id, set from the Best in slot list
function ns.Pins()
	if not ns.char then return {} end
	ns.char.pins = ns.char.pins or {}
	return ns.char.pins
end
function ns.SetPin(group, id)
	if not ns.char then return end
	ns.Pins()[group] = id
	if ns.Changed then ns.Changed() end
end

function ns.Profile() return (ns.char and ns.char.profile) or (ns.db and ns.db.profile) or "auto" end
function ns.SetProfile(v)
	if ns.char then ns.char.profile = v elseif ns.db then ns.db.profile = v end
end

ns.On("PLAYER_LOGIN", function()
	if ns.Minimap and ns.Minimap.Init then U.Guard("minimap button", ns.Minimap.Init) end
	if ns.Leveling and ns.Leveling.Init then U.Guard("leveling", ns.Leveling.Init) end
	if ns.Tooltip and ns.Tooltip.Init then U.Guard("tooltips", ns.Tooltip.Init) end
	if ns.Sheet and ns.db.sheetOn ~= false then U.Guard("character sheet", function() ns.Sheet:Init() end) end
	if ns.Minimap and ns.Minimap.OptionsPage then U.Guard("options page", ns.Minimap.OptionsPage) end
	if ns.Kit and ns.Kit.GuideAdd then
		pcall(ns.Kit.GuideAdd, { name = "ClassPal", notes = "Best-in-slot gear for your class and spec at your level, item scores on tooltips, and what to train next.",
			main = { "Open your best-in-slot list", function() if ns.Window then ns.Window.Open() end end },
			settings = function(a) if ns.Minimap then ns.Minimap.ToggleMenu(a) end end })
	end
end)

for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE" }) do
	ns.On(e, function() ns.Changed() end)
end
