-- The fishing loop. One key does everything:
--   no line out          -> cast Fishing
--   bobber within reach  -> Interact (reel in when it splashes)
--   bobber out of reach  -> recast
-- The key is your Interact key, plus FishPal's own binding if you set one.
-- Addons can't press keys: every press is yours, FishPal only decides what
-- the press does by pointing the key at Interact or at a secure cast button.
--
-- Interact goes to your hard target before the soft target (the bobber), so
-- the cast also clears your target. Bindings can't change in combat, so the
-- key goes back to plain Interact until combat ends.
local _, ns = ...
local U = ns.U
local F = {}
ns.F = F

local BOBBER_IDS = { [35591] = true }            -- the "Fishing Bobber" object
local FISHING_IDS = { 7620, 7731, 7732, 18248 }  -- Fishing, each rank
local LANDING = 1.5 -- seconds from the cast until a missing bobber counts as too far
local CAST_BUTTON = "FishPalCastButton"

-- While fishing: louder splash, no music or ambience over it, and loot
-- without holding a modifier. Old values come back when fishing stops.
local SOUND_CVARS = {
	Sound_EnableSFX = "1",
	Sound_SFXVolume = "1",
	Sound_MusicVolume = "0",
	Sound_AmbienceVolume = "0",
	Sound_EnableSoundWhenGameIsInBG = "1",
}
-- Some clients let the soft target reach further than 10 yards; others
-- ignore this. Whether the bobber can really be reached is checked anyway.
local RANGE_CVAR, RANGE = "SoftTargetInteractRange", "30"

-- Ears mode, for the FishPal Ears helper that listens to the game: sound
-- effects stay off except while the bobber sits in the water, so the splash
-- is the only sharp sound it hears. Voices and the interact-key blip go too,
-- and so do distance muffling and reverb, so every splash sounds the same.
local EARS_CVARS = {
	Sound_EnableSFX = "1",
	Sound_MusicVolume = "0",
	Sound_AmbienceVolume = "0",
	Sound_DialogVolume = "0",
	Sound_EnableSoundWhenGameIsInBG = "1",
	Sound_EnablePositionalLowPassFilter = "0",
	Sound_EnableReverb = "0",
	softTargettingInteractKeySound = "0",
	-- other people's noise in a crowd (clients without one of these skip it)
	Sound_EnableEmoteSounds = "0",
	Sound_EnablePetSounds = "0",
	Sound_EnableErrorSpeech = "0",
	Sound_EnableArmorFoleySoundForOthers = "0",
	Sound_EnableArmorFoleySoundForSelf = "0",
	Sound_EnablePingSounds = "0",
	Sound_EnableEncounterWarningsSounds = "0",
}
local EARS_OPEN_AFTER = 2.5 -- seconds after the cast: the cast and the landing plop are over

-- FishPal Ears can't see the game, so FishPal tells it with two tones too
-- high to hear: one every second while a bobber is in the water (pole out,
-- not in combat) - Ears only alerts while it plays - and one when a fish is
-- looted, so Ears learns which sound was the splash.
local TONE_WAIT = "Interface\\AddOns\\FishPal\\Sounds\\wait.ogg"
local TONE_CAUGHT = "Interface\\AddOns\\FishPal\\Sounds\\caught.ogg"

-- WoW only finds sound files that were there when the game started, and says
-- so by refusing to play them: then Ears would never hear a thing.
local signalWarned = false

local function Signal(file)
	local ok, willPlay = false, false
	if PlaySoundFile then ok, willPlay = pcall(PlaySoundFile, file, "Master") end
	if not (ok and willPlay) and not signalWarned then
		signalWarned = true
		U.Print("FishPal Ears can't hear it yet: restart WoW once to load FishPal's new sounds.")
	end
	return ok and willPlay
end

-- /fish tone: three "bobber in the water" signals, to check FishPal Ears hears them.
function F:TestSignal()
	signalWarned = false
	if not Signal(TONE_WAIT) then return end
	U.Print("sent FishPal Ears the \"bobber in the water\" signal: its box should turn green for a few seconds.")
	if C_Timer and C_Timer.After then
		C_Timer.After(1, function() Signal(TONE_WAIT) end)
		C_Timer.After(2, function() Signal(TONE_WAIT) end)
	end
end

local S = {
	active = false,    -- fishing mode: the key is ours
	phase = "off",     -- off | ready | npc | landing | catch | far | combat
	key = nil,         -- what the key does now: "cast", "interact" or nil (normal)
	keys = {},         -- the keys we take over
	channeling = false,
	castGUID = nil,
	castAt = 0,
	castEnd = nil,
	preCastGUID = nil, -- soft target when the cast started (a chair, a mailbox)
	bobberAt = nil,    -- when the bobber first came within reach
	biteAt = nil,
	farWarned = false,
	caught = false,    -- this cast already looted
	lastFishAt = -1000,
	probe = {},
	stats = { casts = 0, caught = 0 },
}
F.S = S

---------------------------------------------------------------------------
-- The Fishing spell and the secure button that casts it
---------------------------------------------------------------------------

local fishingName = "Fishing"
local fishingSpell = {}

local button = CreateFrame("Button", CAST_BUTTON, UIParent, "SecureActionButtonTemplate")
button:SetSize(1, 1)
button:EnableMouse(false)
button:RegisterForClicks("AnyUp", "AnyDown")
button:SetAttribute("type", "macro")
-- Act on key down like Interact does, so letting go of the key right after a
-- catch can't also cast.
button:SetAttribute("useOnKeyDown", true)

BINDING_HEADER_FISHPAL = "FishPal"
_G["BINDING_NAME_CLICK " .. CAST_BUTTON .. ":LeftButton"] = "Fish (cast / reel in / recast)"

function F:ResolveSpell()
	for _, id in ipairs(FISHING_IDS) do fishingSpell[id] = true end
	for _, id in ipairs(FISHING_IDS) do
		local name = U.SpellName(id)
		if name then
			fishingName = name
			return
		end
	end
end

function F:SpellName() return fishingName end

local function IsFishing(spellID)
	if U.IsSecret(spellID) or not spellID then return false end
	return fishingSpell[spellID] or U.SpellName(spellID) == fishingName
end

function F:UpdateMacro()
	if InCombatLockdown() then
		S.macroPending = true
		return
	end
	local lines = {}
	if ns.db.clearTarget then lines[#lines + 1] = "/cleartarget" end
	lines[#lines + 1] = "/stopcasting"
	lines[#lines + 1] = "/cast " .. fishingName
	button:SetAttribute("macrotext", table.concat(lines, "\n"))
	S.macroPending = false
end

---------------------------------------------------------------------------
-- Keys
---------------------------------------------------------------------------

local owner = CreateFrame("Frame") -- owns our override bindings

-- The keys bound (not counting overrides) to Interact and to our button.
local function CollectKeys()
	local keys, seen = {}, {}
	local function add(...)
		for i = 1, select("#", ...) do
			local k = select(i, ...)
			if k and k ~= "" and not seen[k] then
				seen[k] = true
				keys[#keys + 1] = k
			end
		end
	end
	add(GetBindingKey("INTERACTTARGET"))
	add(GetBindingKey("CLICK " .. CAST_BUTTON .. ":LeftButton"))
	return keys
end

-- Order doesn't matter: our own overrides can reorder what the game reports.
local function SameKeys(a, b)
	if #a ~= #b then return false end
	local set = {}
	for _, k in ipairs(a) do set[k] = true end
	for _, k in ipairs(b) do
		if not set[k] then return false end
	end
	return true
end

-- Points every fishing key at "cast", "interact", or back to normal (nil).
local function SetKey(action, force)
	-- mode "off": FishPal keeps its hands off your keys, but still runs the
	-- sound side (ears mode, the tones for FishPal Ears) while you fish
	if ns.db.mode == "off" then action = nil end
	if action == S.key and not force then return end
	if InCombatLockdown() then return end
	ClearOverrideBindings(owner)
	for _, key in ipairs(S.keys) do
		if action == "cast" then
			SetOverrideBindingClick(owner, true, key, CAST_BUTTON, "LeftButton")
		elseif action == "interact" then
			SetOverrideBinding(owner, true, key, "INTERACTTARGET")
		end
	end
	S.key = action
end

function F:RefreshKeys()
	local keys = CollectKeys()
	if SameKeys(keys, S.keys) then return end
	S.keys = keys
	SetKey(S.key, true)
end

function F:KeyText()
	return S.keys[1] and U.KeyText(S.keys[1])
end

---------------------------------------------------------------------------
-- What the game says about the soft interact target
---------------------------------------------------------------------------

local function Probe()
	local p = S.probe
	p.object = U.Bool(UnitIsGameObject, "softinteract")
	p.unit = U.Bool(UnitExists, "softinteract")
	p.inRange = U.Bool(UnitIsInInteractRange, "softinteract")
	p.loot = U.Bool(UnitHasLootInteraction, "softinteract")
	p.usable = U.Bool(UnitIsInteractable, "softinteract")
	local ok, guid = pcall(UnitGUID, "softinteract")
	p.secret = ok and U.IsSecret(guid)
	p.guid = ok and U.PlainGUID(guid) or nil
	p.kind, p.id = U.ParseGUID(p.guid)
	return p
end

local function IsBobber(p)
	if not p.object then return false end
	if p.id then
		if BOBBER_IDS[p.id] then return true end
		-- Some other object: it's the bobber if it wasn't already the soft
		-- target before the cast.
		return p.guid ~= S.preCastGUID
	end
	return true -- the game hides which object it is; during a cast it's the bobber
end

local function Reachable(p)
	if not ns.db.rangeCheck then return true end
	return p.inRange ~= false
end

-- A friendly target (or corpse) you could talk to or loot right now.
local function TargetInReach()
	return U.Bool(UnitExists, "target") and U.Bool(UnitIsInInteractRange, "target")
		and U.Bool(UnitCanAttack, "player", "target") == false
end

local function YesNo(v)
	if v == nil then return "?" end
	return v and "1" or "0"
end

local function Describe(p)
	local who = "-"
	if p.secret then
		who = "secret"
	elseif p.kind then
		who = p.kind .. ":" .. tostring(p.id)
	end
	return ("obj=%s unit=%s range=%s loot=%s use=%s id=%s"):format(
		YesNo(p.object), YesNo(p.unit), YesNo(p.inRange), YesNo(p.loot), YesNo(p.usable), who)
end
F.Describe = Describe

function F:Debug(msg)
	if not ns.db.debug then return end
	local t = S.channeling and ("+%.1fs "):format(GetTime() - S.castAt) or ""
	U.Print("|cff888888" .. t .. msg .. "|r")
end

---------------------------------------------------------------------------
-- The state machine
---------------------------------------------------------------------------

local function OnPhase(phase, now)
	if phase == "catch" then
		S.bobberAt = S.bobberAt or now
		ns.UI:ClearAlert("far")
	elseif phase == "far" and not S.farWarned and ns.db.mode ~= "off" then
		S.farWarned = true
		ns.UI:Alert("far", ("Bobber too far - press %s to recast"):format(F:KeyText() or "your key"),
			1, 0.3, 0.3, (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960)
	end
end

-- A fish is on: make it impossible to miss, even alt-tabbed.
function F:BiteAlert(now)
	-- Experimental and off by default: both ways of spotting a bite are guesses.
	if not ns.db.biteAlerts then return end
	S.biteAt = now
	self:Debug("bite")
	ns.B:Box("FISH ON alert")
	ns.UI:Alert("bite", ("FISH ON - press %s"):format(self:KeyText() or "your key"),
		0.3, 1, 0.3, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959)
	ns.UI:Flash(0.2, 1, 0.3)
	if FlashClientIcon then pcall(FlashClientIcon) end
end

function F:Evaluate()
	local now = GetTime()
	local p = Probe()
	local phase, key
	if not S.active then
		phase = "off"
	elseif InCombatLockdown() then
		phase = "combat"
	elseif S.channeling then
		if IsBobber(p) and Reachable(p) then
			phase, key = "catch", "interact"
		elseif now - S.castAt < LANDING then
			phase, key = "landing", "cast"
		else
			phase, key = "far", "cast"
		end
	elseif (p.unit and p.inRange) or TargetInReach() then
		-- an NPC or a corpse to loot: Interact works as usual
		phase, key = "npc", "interact"
	else
		phase, key = "ready", "cast"
	end

	if phase ~= "combat" then SetKey(key) end

	if ns.db.debug then
		local line = Describe(p)
		if line ~= S.lastLine or phase ~= S.phase then
			S.lastLine = line
			F:Debug(("%s  [%s]"):format(line, phase))
		end
	end

	if phase ~= S.phase then
		S.phase = phase
		OnPhase(phase, now)
	end
	F:EarsGate(now)
	F:SendTones(now)
	if ns.Beam then ns.Beam:Update() end
end

-- Fish sounds only (and Ears mode): effects on while waiting for a bite, off otherwise. They fade in
-- over most of a second, which the helper doesn't mistake for a splash, and
-- cut out at once. In combat you get your own volume back.
function F:EarsGate(now)
	if not ((ns.db.quiet or ns.db.ears) and S.active) then return end
	local target = 0
	if InCombatLockdown() then
		target = tonumber(ns.db.savedCVars.Sound_SFXVolume) or 1
	elseif S.channeling and not S.caught and now - S.castAt >= EARS_OPEN_AFTER then
		target = 1
	end
	local gain = S.gain or 0
	if target <= gain then
		gain = target
	else
		gain = math.min(target, math.max(gain * 1.3, 0.02))
	end
	if gain ~= S.gain then
		S.gain = gain
		U.SetCVar("Sound_SFXVolume", ("%.3f"):format(gain))
	end
end

function F:EarsOpen()
	return (S.gain or 0) >= 0.5
end

---------------------------------------------------------------------------
-- Fishing mode
---------------------------------------------------------------------------

local function PoleEquipped()
	local id = GetInventoryItemID("player", INVSLOT_MAINHAND or 16)
	if not id then return false end
	local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not info then return false end
	local _, _, _, _, _, classID, subclassID = info(id)
	local weapon = (Enum.ItemClass and Enum.ItemClass.Weapon) or 2
	local pole = (Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
	return classID == weapon and subclassID == pole
end

-- Volumes come back as a fade over about a second: FishPal Ears would take
-- the game's sound snapping back on for a splash. A volume stays in
-- savedCVars until its fade is done.
local VOLUMES = { Sound_SFXVolume = true, Sound_MusicVolume = true, Sound_AmbienceVolume = true, Sound_DialogVolume = true }
local fade
local fading = {} -- cvar -> { level = now, want = the player's }

local function FadeStep()
	local saved = ns.db.savedCVars
	for name, f in pairs(fading) do
		if saved[name] == nil then
			fading[name] = nil
		else
			f.level = math.min(f.want, f.level * 1.3)
			if f.level >= f.want then
				U.SetCVar(name, saved[name])
				saved[name] = nil
				fading[name] = nil
			else
				U.SetCVar(name, ("%.3f"):format(f.level))
			end
		end
	end
	if not next(fading) and fade then
		fade:Cancel()
		fade = nil
	end
end

-- What fishing changes with the current settings.
local function FishingCVars()
	local list = { autoLootDefault = "1", [RANGE_CVAR] = RANGE }
	if ns.db.boostSound then
		for name, value in pairs(SOUND_CVARS) do list[name] = value end
	end
	if ns.db.quiet or ns.db.ears then
		for name, value in pairs(EARS_CVARS) do list[name] = value end
		list.Sound_SFXVolume = "0" -- the gate starts shut
	end
	-- The Interact key only while fishing: switched on here if it was off, and
	-- put back off afterwards like everything else in this list.
	if ns.db.mode ~= "off" and (not U.InteractKeyEnabled() or ns.db.savedCVars.softTargetInteract) then
		list.softTargetInteract = "3"
	end
	if ns.Beam then ns.Beam:CVars(list) end
	return list
end

-- The "bobber in the water" tone, every second: only with the pole out, the
-- bobber in reach, the cast settled, no fish yet and no fight going on.
function F:SendTones(now)
	-- Whenever the line is out: not only when the bobber is the Interact
	-- target. In a crowd the soft target jumps to NPCs and other players'
	-- bobbers, and Ears would then ignore your splash.
	if not ns.db.ears or not S.channeling or S.caught or now - S.castAt < EARS_OPEN_AFTER then return end
	if InCombatLockdown() then return end
	if S.nextTone and now < S.nextTone then return end
	if not PoleEquipped() then return end
	S.nextTone = now + 1
	Signal(TONE_WAIT)
end

function F:ApplyCVars()
	local saved = ns.db.savedCVars
	for name, value in pairs(FishingCVars()) do
		fading[name] = nil -- fishing wants this one again
		local current = U.GetCVar(name)
		if current ~= nil and current ~= value then
			if saved[name] == nil then saved[name] = current end
			U.SetCVar(name, value)
		end
	end
	if ns.db.quiet or ns.db.ears then S.gain = 0 end
end

-- Puts the player's settings back, except those in `keep`; volumes fade back
-- in when `gently`. Also runs (at once) at login and logout, in case the game
-- closed while fishing.
function F:RestoreCVars(gently, keep)
	local saved = ns.db.savedCVars
	for name, value in pairs(saved) do
		if not (keep and keep[name]) then
			local want = tonumber(value)
			local now = tonumber(U.GetCVar(name)) or 0
			if gently and VOLUMES[name] and want and now < want and C_Timer and C_Timer.NewTicker then
				fading[name] = fading[name] or { level = math.max(now, want * 0.01), want = want }
			else
				fading[name] = nil
				U.SetCVar(name, value)
				saved[name] = nil
			end
		end
	end
	if not keep then S.gain = nil end
	if next(fading) then
		if not fade then fade = C_Timer.NewTicker(0.05, FadeStep) end
	elseif fade then
		fade:Cancel()
		fade = nil
	end
end

-- Auto mode: while a fishing pole is equipped, or for a minute after fishing
-- without one. Swapping the pole out ends it at once. Off mode works the same
-- way but leaves your keys alone (see SetKey): FishPal Ears only hears the
-- splash while FishPal is running, so "off" must not silence it.
function F:WantActive()
	local mode = ns.db.mode
	if mode == "on" then return true end
	local pole = PoleEquipped()
	if S.hadPole and not pole then S.lastFishAt = -1000 end
	S.hadPole = pole
	return S.channeling or pole or GetTime() - S.lastFishAt < 60
end

local ticker = CreateFrame("Frame")
ticker:Hide()
local elapsedFast, elapsedSlow = 0, 0
ticker:SetScript("OnUpdate", function(_, elapsed)
	elapsedFast = elapsedFast + elapsed
	if elapsedFast < 0.05 then return end
	elapsedSlow = elapsedSlow + elapsedFast
	elapsedFast = 0
	-- runs 20 times a second: report a failure once instead of every tick
	local ok, err = pcall(F.Evaluate, F)
	if ok then ok, err = pcall(ns.UI.Update, ns.UI) end
	if not ok then ns:Report("fishing update", err) end
	if elapsedSlow >= 1 then
		elapsedSlow = 0
		ok, err = pcall(F.UpdateActive, F)
		if not ok then ns:Report("fishing state", err) end
	end
end)

function F:SetActive(on)
	if on == S.active then return end
	S.active = on
	if on then
		S.keys = CollectKeys()
		self:ApplyCVars()
		ticker:Show()
		if ns.db.mode == "off" then
			-- keys left alone on purpose
		elseif #S.keys == 0 then
			U.Print("no key to fish with: bind FishPal in Key Bindings > AddOns (or bind Interact With Target).")
		elseif not U.InteractKeyEnabled() then
			U.Print("turn on Enable Interact Key (Options > Controls) so the key can reach the bobber.")
		end
	else
		self:RestoreCVars(true)
		ticker:Hide()
		ns.UI:ClearAlert("far")
	end
	self:Evaluate()
	ns.UI:Update()
end

function F:UpdateActive()
	self:SetActive(self:WantActive())
end

-- A setting changed: give back what fishing no longer changes, then apply the rest.
function F:ReapplyCVars()
	if S.active then
		self:RestoreCVars(true, FishingCVars())
		self:ApplyCVars()
	else
		self:RestoreCVars(true)
	end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function ChannelEnd()
	local ok, _, _, _, _, endMS = pcall(UnitChannelInfo, "player")
	if ok and endMS and not U.IsSecret(endMS) then return endMS / 1000 end
end

function F:OnChannelStart(castGUID, spellID)
	if not IsFishing(spellID) then return end
	local now = GetTime()
	S.channeling = true
	S.castGUID = U.PlainGUID(castGUID)
	S.castAt, S.lastFishAt = now, now
	S.castEnd = ChannelEnd()
	S.bobberAt, S.biteAt, S.nextTone = nil, nil, nil
	S.farWarned, S.caught = false, false
	S.preCastGUID = Probe().guid
	S.stats.casts = S.stats.casts + 1
	ns.UI:ClearAlert("far")
	ns.UI:ClearAlert("bite")
	self:Debug("cast started")
	self:UpdateActive()
	self:Evaluate()
	ns.B:Start()
end

function F:OnChannelUpdate(spellID)
	if S.channeling and IsFishing(spellID) then S.castEnd = ChannelEnd() end
end

function F:OnChannelStop(castGUID, spellID)
	if not S.channeling or not IsFishing(spellID) then return end
	-- after a recast the old cast can end after the new one started
	local guid = U.PlainGUID(castGUID)
	if guid and S.castGUID and guid ~= S.castGUID then return end
	S.channeling = false
	S.castEnd = nil
	S.lastFishAt = GetTime()
	ns.B:Stop()
	ns.UI:ClearAlert("bite")
	self:Debug(S.caught and "cast ended (caught)" or "cast ended")
	self:Evaluate()
end

function F:OnLoot()
	if S.caught then return end
	local fishing = U.Bool(IsFishingLoot)
	if fishing or (S.channeling and S.phase == "catch") then
		S.caught = true
		S.stats.caught = S.stats.caught + 1
		self:EarsGate(GetTime()) -- loot sounds must not reach the helper
		if ns.db.ears then Signal(TONE_CAUGHT) end
		self:Debug("caught")
		ns.B:OnCatch()
	end
end

function F:OnCombatStart()
	-- the last chance to hand the key back before bindings lock
	if S.key and not InCombatLockdown() then
		ClearOverrideBindings(owner)
		S.key = nil
	end
	if S.active then S.phase = "combat" end
end

function F:OnCombatEnd()
	if S.macroPending then self:UpdateMacro() end
	self:Evaluate()
end

function F:ResetStats()
	S.stats.casts, S.stats.caught = 0, 0
end
