-- Startup, events, settings and slash commands.
local ADDON, ns = ...
local U, F = ns.U, ns.F

ns.defaults = {
	mode = "auto",       -- auto (while a fishing pole is equipped) | on | off
	clearTarget = true,  -- casting clears your target: Interact picks it before the bobber
	rangeCheck = true,   -- recast when the game says the bobber is out of Interact range
	boostSound = true,   -- effects up, music and ambience off while fishing
	quiet = true,        -- fish sounds only: everything else muted, effects only while the bobber is in the water
	ears = false,        -- also send the inaudible tones the separate FishPal Ears program listens for
	biteAlerts = false,  -- experimental FISH ON alert and screen flash (guesses, see Finder.lua)
	alerts = true,       -- play a sound with the on-screen alerts
	finder = {           -- what the bite finder has learned, see Finder.lua
		catches = 0,
		misses = 0,
		done = false,
		signals = {},
	},
	debug = false,
	locked = false,
	scale = 1,
	beam = true,         -- a column of light on your bobber (Beam.lua)
	beamColor = "blue",
	beamSize = 1,
	beamHeight = -55,    -- how far below the bobber's nameplate the beam starts
	minimapAngle = 250,  -- where the minimap button sits, in degrees
	minimapHide = false,
	savedCVars = {},     -- settings changed while fishing, restored afterwards
	blackbox = {},       -- the last few casts, as the game reported them (Finder.lua)
}

local function FillDefaults(db, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(db[k]) ~= "table" then db[k] = {} end
			FillDefaults(db[k], v)
		elseif db[k] == nil then
			db[k] = v
		end
	end
end

local reported = {}

-- Prints an error once per `where`, so a broken handler doesn't spam chat.
function ns:Report(where, err)
	if reported[where] then return end
	reported[where] = true
	U.Print(("%s error (shown once): %s"):format(where, tostring(err)))
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function OnOff(v)
	return v and "|cff55ff55on|r" or "|cffff5555off|r"
end

local function Help()
	local db = ns.db
	U.Print("one-key fishing on your Interact key. Commands:")
	print("  /fish auto | on | off - key takeover; auto = while a fishing pole is equipped, off = sound help only (now " .. db.mode .. ")")
	print("  /fish target - clear your target when casting: " .. OnOff(db.clearTarget))
	print("  /fish range - recast when the bobber is out of Interact range: " .. OnOff(db.rangeCheck))
	print("  /fish sound - louder splash, no music or ambience while fishing: " .. OnOff(db.boostSound))
	print("  /fish alerts - sounds with the on-screen alerts: " .. OnOff(db.alerts))
	print("  /fish quiet - fish sounds only, everything else muted while fishing: " .. OnOff(db.quiet))
	print("  /fish ears - game quiet except while the bobber is in the water, for FishPal Ears: " .. OnOff(db.ears))
	print("  /fish tone - check FishPal Ears can hear FishPal (its box turns green for a few seconds)")
	print("  /fish bite on | off - experimental bite alerts: " .. OnOff(db.biteAlerts))
	print("  /fish bite - bite alert: " .. ns.B:Status() .. " (/fish bite reset to relearn)")
	print("  /fish beam - light beam on your bobber: " .. OnOff(db.beam) .. " (/fish beam color | lower | higher | size 1.5)")
	print("  /fish minimap - show or hide the minimap button (left-click it for all of these)")
	print("  /fish lock | unlock, /fish scale 1.2, /fish reset - the status panel")
	print("  /fish stats - reset the fish counter")
	print("  /fish probe - what the game reports right now; /fish debug - log it while fishing: " .. OnOff(db.debug))
end

local PROBE_CVARS = {
	"softTargetInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetIconInteract", "SoftTargetIconGameObject", "autoLootDefault",
	"ActionButtonUseKeyDown", "Sound_SFXVolume",
}

local function ProbeReport()
	local S = F.S
	F:Evaluate()
	local keys = {}
	for i, k in ipairs(S.keys) do keys[i] = U.KeyText(k) end
	U.Print(("mode %s, fishing %s, phase %s, key does %s"):format(
		ns.db.mode, tostring(S.active), S.phase, tostring(S.key or "normal")))
	print("  keys: " .. (#keys > 0 and table.concat(keys, ", ") or "none") .. "   spell: " .. F:SpellName())
	print("  soft target: " .. F.Describe(S.probe))
	print("  " .. ns.B:Status())
	local cvars = {}
	for _, name in ipairs(PROBE_CVARS) do
		cvars[#cvars + 1] = ("%s=%s"):format(name, tostring(U.GetCVar(name)))
	end
	print("  " .. table.concat(cvars, " "))
	if C_Secrets then
		print(("  secret restrictions %s, soft target identity secret %s"):format(
			tostring(U.Bool(C_Secrets.HasSecretRestrictions)),
			tostring(U.Bool(C_Secrets.ShouldUnitIdentityBeSecret, "softinteract"))))
	end
end

-- Every setting and tool as a named action. The minimap menu calls these
-- directly; the /fish command just looks one up by its first word.
local A = {}
ns.Act = A

function A.mode(m)
	ns.db.mode = m
	F:UpdateActive()
	U.Print("fishing mode: " .. m)
end
A.auto = function() A.mode("auto") end
A.on = function() A.mode("on") end
A.off = function() A.mode("off") end

function A.target()
	local db = ns.db
	db.clearTarget = not db.clearTarget
	F:UpdateMacro()
	U.Print("clear target when casting: " .. OnOff(db.clearTarget))
end

function A.range()
	local db = ns.db
	db.rangeCheck = not db.rangeCheck
	U.Print("recast when out of Interact range: " .. OnOff(db.rangeCheck))
end

function A.sound()
	local db = ns.db
	db.boostSound = not db.boostSound
	F:ReapplyCVars()
	U.Print("fishing sound boost: " .. OnOff(db.boostSound))
end

function A.quiet()
	local db = ns.db
	db.quiet = not db.quiet
	F:ReapplyCVars()
	if db.quiet then
		U.Print("fish sounds only " .. OnOff(true) .. ": everything but the splash goes quiet while you fish.")
	else
		U.Print("fish sounds only " .. OnOff(false))
	end
end

function A.ears()
	local db = ns.db
	db.ears = not db.ears
	F:ReapplyCVars()
	if db.ears then
		U.Print("ears mode " .. OnOff(true) .. ": game sounds stay off except while the bobber is out, so FishPal Ears hears only the splash.")
	else
		U.Print("ears mode " .. OnOff(false))
	end
end

function A.tone() F:TestSignal() end

function A.alerts()
	local db = ns.db
	db.alerts = not db.alerts
	U.Print("alert sounds: " .. OnOff(db.alerts))
end

function A.bitealerts()
	local db = ns.db
	db.biteAlerts = not db.biteAlerts
	U.Print("bite alerts (experimental): " .. OnOff(db.biteAlerts) .. (db.biteAlerts
		and " - FishPal guesses at bites, so expect some missed or false alerts." or ""))
	ns.UI:Update()
end

function A.bite(arg)
	if arg == "on" or arg == "off" then
		if (arg == "on") ~= (ns.db.biteAlerts == true) then A.bitealerts() end
	elseif arg == "reset" then
		ns.B:Reset()
		U.Print("bite finder reset - catch 2 fish and it will look again.")
	else
		U.Print(ns.B:Status())
	end
end
A.finder = A.bite

function A.lock() ns.db.locked = true; ns.UI:ApplyLock(); U.Print("panel locked") end
function A.unlock() ns.db.locked = false; ns.UI:ApplyLock(); U.Print("panel unlocked - drag it to move") end

function A.scale(arg)
	if not tonumber(arg) then return Help() end
	ns.db.scale = math.min(2, math.max(0.5, tonumber(arg)))
	ns.UI:ApplyScale()
end

function A.reset() ns.db.pos = nil; ns.UI:RestorePosition() end
function A.stats() F:ResetStats(); U.Print("counter reset") end

function A.beam(arg)
	local db = ns.db
	local sub, val = (arg or ""):match("^(%S*)%s*(.-)$")
	if sub == "color" or sub == "colour" then
		local list, at = ns.Beam.COLORS, 0
		for i, c in ipairs(list) do if c[1] == db.beamColor then at = i end end
		local pick = list[at % #list + 1][1]
		for _, c in ipairs(list) do if c[1] == val then pick = val end end
		db.beamColor = pick
		ns.Beam:Style()
		U.Print("beam colour: " .. pick)
	elseif sub == "lower" or sub == "higher" or (sub == "height" and tonumber(val)) then
		local h = tonumber(db.beamHeight) or -55
		if sub == "height" then h = tonumber(val) else h = h + (sub == "lower" and -10 or 10) end
		db.beamHeight = math.min(100, math.max(-200, h))
		ns.Beam:Update()
		U.Print(("beam height: %d"):format(db.beamHeight))
	elseif sub == "size" and tonumber(val) then
		db.beamSize = math.min(3, math.max(0.3, tonumber(val)))
		ns.Beam:Style()
		U.Print(("beam size: %.1f"):format(db.beamSize))
	else
		db.beam = not db.beam
		F:ReapplyCVars()
		ns.Beam:Update()
		U.Print("bobber beam: " .. OnOff(db.beam))
	end
end

function A.minimap()
	local db = ns.db
	db.minimapHide = not db.minimapHide
	ns.MM:ApplyShown()
	U.Print("minimap button: " .. OnOff(not db.minimapHide))
end

function A.menu() ns.MM:ToggleMenu(nil) end
A.probe = ProbeReport

function A.debug()
	ns.db.debug = not ns.db.debug
	U.Print("debug log: " .. OnOff(ns.db.debug))
end

local function Slash(input)
	local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	local fn = A[cmd]
	if fn and cmd ~= "mode" then fn(arg) else Help() end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local handlers = {}

local function On(event, fn)
	handlers[event] = fn
	-- an event this client doesn't have would stop the whole file loading
	pcall(frame.RegisterEvent, frame, event)
end

local function OnPlayer(event, fn)
	handlers[event] = fn
	if not pcall(frame.RegisterUnitEvent, frame, event, "player") then
		pcall(frame.RegisterEvent, frame, event)
	end
end

frame:SetScript("OnEvent", function(_, event, ...)
	local fn = handlers[event]
	if not fn or (not ns.db and event ~= "ADDON_LOADED") then return end
	local ok, err = pcall(fn, ...)
	if not ok then ns:Report(event, err) end
end)

On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	FishPalDB = FishPalDB or {}
	FillDefaults(FishPalDB, ns.defaults)
	-- No longer settings (2026-12-14 settings trim): always on. "Louder splash" follows "Fish sounds only".
	FishPalDB.clearTarget, FishPalDB.rangeCheck, FishPalDB.alerts = true, true, true
	FishPalDB.boostSound = FishPalDB.quiet and true or false
	ns.db = FishPalDB
	-- 0.7.1 put every addon's button on one ring; 200 (the old default) is DeckForge's spot there
	if not FishPalDB.ringMoved then
		if FishPalDB.minimapAngle == 200 then FishPalDB.minimapAngle = 250 end
		FishPalDB.ringMoved = true
	end
	-- the game may have closed mid-fishing with the sound settings changed
	F:RestoreCVars()
end)

On("PLAYER_LOGIN", function()
	F:ResolveSpell()
	F:UpdateMacro()
	ns.UI:Init()
	ns.MM:Init()
	ns.MM:OptionsPage()
	SLASH_FISHPAL1 = "/fish"
	SLASH_FISHPAL2 = "/fishpal"
	SlashCmdList.FISHPAL = function(input)
		Slash(input)
		ns.MM.Refresh()
	end
end)

On("PLAYER_ENTERING_WORLD", function()
	F:RefreshKeys()
	F:UpdateActive()
end)

On("PLAYER_EQUIPMENT_CHANGED", function() F:UpdateActive() end)
On("UPDATE_BINDINGS", function() F:RefreshKeys() end)
On("PLAYER_SOFT_INTERACT_CHANGED", function() if F.S.active then F:Evaluate() end end)
On("PLAYER_SOFT_TARGET_INTERACTION", function() F:Debug("soft target interaction") end)
On("PLAYER_TARGET_CHANGED", function() if F.S.active then F:Evaluate() end end)

OnPlayer("UNIT_SPELLCAST_CHANNEL_START", function(unit, castGUID, spellID)
	if unit == "player" then F:OnChannelStart(castGUID, spellID) end
end)
OnPlayer("UNIT_SPELLCAST_CHANNEL_UPDATE", function(unit, _, spellID)
	if unit == "player" then F:OnChannelUpdate(spellID) end
end)
OnPlayer("UNIT_SPELLCAST_CHANNEL_STOP", function(unit, castGUID, spellID)
	if unit == "player" then F:OnChannelStop(castGUID, spellID) end
end)

On("LOOT_READY", function() F:OnLoot() end)
On("LOOT_OPENED", function() F:OnLoot() end)
On("PLAYER_REGEN_DISABLED", function() F:OnCombatStart() end)
On("PLAYER_REGEN_ENABLED", function() F:OnCombatEnd() end)
-- put the player's own settings back before the game saves them
On("PLAYER_LOGOUT", function() F:RestoreCVars() end)
