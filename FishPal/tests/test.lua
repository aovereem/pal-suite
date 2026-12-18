-- Scenario tests for FishPal against the mock API.
local T = _G.T
local ns = {}
local failures = 0

local function check(cond, msg)
	if cond then
		out("  ok   " .. msg)
	else
		failures = failures + 1
		out("  FAIL " .. msg)
	end
end

-- Load the addon in TOC order, like the client does.
for _, file in ipairs(ADDON_FILES) do
	local chunk, err = load(file.src, "@" .. file.name)
	assert(chunk, err)
	chunk("FishPal", ns)
end

local F, S = ns.F, ns.F.S
local BOBBER = "GameObject-0-4170-0-12-35591-0000ABCDEF"
local CHAIR = "GameObject-0-4170-0-12-2000-0000000001"
local NPC = "Creature-0-4170-0-12-3333-0000000002"
local function key() return T.overrides["["] end
local CAST = "CLICK FishPalCastButton:LeftButton"
Minimap = CreateFrame("Frame", "Minimap") -- for the minimap button

local function Login()
	FishPalDB = { ears = false } -- the scenarios below start from plain fishing; ears mode is tested on its own
	T.Fire("ADDON_LOADED", "FishPal")
	T.Fire("PLAYER_LOGIN")
	T.Fire("UPDATE_BINDINGS")
	T.Fire("PLAYER_ENTERING_WORLD", true, false)
	T.Tick(0.1)
end

check(ns.defaults.ears == true, "ears mode is on for new installs")
out("login with a fishing pole")
Login()
check(S.active, "fishing mode on")
check(key() == CAST, "[ casts (got " .. tostring(key()) .. ")")
check(FishPalCastButton.attrs.macrotext == "/cleartarget\n/stopcasting\n/cast Fishing", "macro text")
check(T.cvars.Sound_MusicVolume == "0" and T.cvars.Sound_SFXVolume == "1", "sound boosted")
check(T.cvars.SoftTargetInteractRange == "30", "soft target range raised")
check(FishPalFrame:IsShown(), "panel shown")

out("cast, bobber lands within reach, fish bites, catch")
T.target = true
check(T.Press("[") == "cast", "press casts")
check(T.target == false, "target cleared by the cast")
check(S.channeling and S.phase == "landing", "landing (" .. S.phase .. ")")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(0.1)
check(S.phase == "catch", "catch phase (" .. S.phase .. ")")
check(key() == "INTERACTTARGET", "[ interacts")
T.Tick(5)
T.bite = true
check(T.Press("[") == "caught", "press catches")
T.Tick(0.1)
check(S.stats.caught == 1, "counted the fish")
check(not S.channeling and S.phase == "ready", "ready again (" .. S.phase .. ")")
check(key() == CAST, "[ casts again")

out("bobber lands out of reach -> recast")
local sounds = #T.sounds
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = false, guid = BOBBER })
T.Tick(0.5)
check(S.phase == "landing", "still landing at 1s")
T.Tick(1)
check(S.phase == "far", "too far after the landing time (" .. S.phase .. ")")
check(key() == CAST, "[ recasts")
check(#T.sounds == sounds + 1, "one alert sound")
T.Tick(2)
check(#T.sounds == sounds + 1, "alert not repeated")
local casts = S.stats.casts
check(T.Press("[") == "cast", "press recasts")
check(S.stats.casts == casts + 1 and S.channeling, "new cast running")
check(S.phase == "landing", "landing again (" .. S.phase .. ")")
T.SetSoft(nil)
T.Tick(2)
check(S.phase == "far", "no soft target at all counts as too far")
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(0.1)
check(S.phase == "catch" and key() == "INTERACTTARGET", "comes back when it drifts in reach")

out("pressing before the bite ends the cast")
check(T.Press("[") == "too-early", "early press")
T.Tick(0.1)
check(S.phase == "ready" and key() == CAST, "ready after the early press")

out("GUIDs hidden from addons")
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = T.SECRET })
T.Tick(0.1)
check(S.phase == "catch", "secret GUID game object still counts as the bobber (" .. S.phase .. ")")
T.StopChannel()
T.SetSoft(nil)
T.Tick(0.1)

out("a chair next to you is not the bobber")
T.SetSoft({ object = true, inRange = true, guid = CHAIR })
T.Tick(0.1)
check(S.phase == "ready" and key() == CAST, "idle near a chair still casts")
T.Press("[")
T.Tick(2)
check(S.phase == "far", "chair doesn't count as the bobber (" .. S.phase .. ")")
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(0.1)
check(S.phase == "catch", "real bobber takes over")
T.StopChannel()
T.SetSoft(nil)
T.Tick(0.1)

out("an NPC in reach while idle")
T.SetSoft({ unit = true, inRange = true, guid = NPC })
T.Tick(0.1)
check(S.phase == "npc" and key() == "INTERACTTARGET", "[ talks to the NPC")
T.SetSoft({ unit = true, inRange = false, guid = NPC })
T.Tick(0.1)
check(S.phase == "ready" and key() == CAST, "NPC out of reach: [ casts")
T.SetSoft(nil)

out("combat")
T.Press("[")
T.Tick(0.2)
T.Fire("PLAYER_REGEN_DISABLED")
T.combat = true
check(key() == nil, "[ back to normal for the fight")
T.Tick(1)
T.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", T.channel.guid, 7620)
T.channel = nil
local ok = pcall(function() T.Fire("UPDATE_BINDINGS"); T.Tick(1); SlashCmdList.FISHPAL("target"); SlashCmdList.FISHPAL("target") end)
check(ok, "no blocked calls in combat")
T.combat = false
T.Fire("PLAYER_REGEN_ENABLED")
T.Tick(0.1)
check(key() == CAST and S.phase == "ready", "[ casts after combat (" .. S.phase .. ")")

out("combat lockdown already on when combat starts")
T.Press("[")
T.Tick(0.2)
T.combat = true
local ok2 = pcall(function() T.Fire("PLAYER_REGEN_DISABLED"); T.Tick(1) end)
check(ok2, "no blocked calls")
check(key() == CAST, "key left as it was (can't change it)")
T.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", T.channel.guid, 7620)
T.channel = nil
T.combat = false
T.Fire("PLAYER_REGEN_ENABLED")
T.Tick(0.1)
check(key() == CAST and S.phase == "ready", "fine after combat (" .. S.phase .. ")")

out("rebinding Interact")
T.bindings.INTERACTTARGET = { "F" }
T.Fire("UPDATE_BINDINGS")
T.Tick(0.1)
check(T.overrides["F"] == CAST and T.overrides["["] == nil, "moved to the new key")
T.bindings.INTERACTTARGET = { "[" }
T.bindings["CLICK FishPalCastButton:LeftButton"] = { "BUTTON4" }
T.Fire("UPDATE_BINDINGS")
T.Tick(0.1)
check(T.overrides["["] == CAST and T.overrides["BUTTON4"] == CAST, "own binding joins in")

out("targeted NPC in reach while idle")
T.target, T.targetInRange, T.targetHostile = true, true, false
T.Fire("PLAYER_TARGET_CHANGED")
T.Tick(0.1)
check(S.phase == "npc" and key() == "INTERACTTARGET", "[ talks to the targeted NPC")
T.targetHostile = true
T.Tick(0.1)
check(S.phase == "ready" and key() == CAST, "hostile target: [ casts")
T.target, T.targetInRange, T.targetHostile = false, false, false
T.Tick(0.1)

out("unequip the pole")
T.mainhand = 2131
T.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
T.Tick(0.1)
check(not S.active, "fishing mode off right away")
check(next(T.overrides) == nil, "keys back to normal")
check(tonumber(T.cvars.Sound_MusicVolume) < 0.4, "music fades back in, not all at once")
T.Tick(1.5)
check(T.cvars.Sound_MusicVolume == "0.4" and T.cvars.Sound_SFXVolume == "0.5", "sound restored")
check(T.cvars.SoftTargetInteractRange == "10", "range restored")
check(not FishPalFrame:IsShown(), "panel hidden")

out("fishing without a pole keeps the key for a minute")
T.StartChannel()
T.Tick(0.1)
check(S.active, "casting Fishing turns it on")
T.StopChannel()
T.Tick(30)
check(S.active and key() == CAST, "still on 30s later")
T.Tick(31)
check(not S.active and next(T.overrides) == nil, "off after a minute")

out("slash commands")
for _, c in ipairs({ "", "probe", "debug", "range", "range", "sound", "sound", "bite", "bite", "lock", "unlock", "scale 1.2", "reset", "stats", "on", "off", "auto", "debug" }) do
	local okc, err = pcall(SlashCmdList.FISHPAL, c)
	check(okc, "/fish " .. c .. (okc and "" or (": " .. tostring(err))))
end
T.mainhand = 6256
T.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
check(S.active, "pole back on: fishing mode on")

out("debug log while fishing")
SlashCmdList.FISHPAL("debug")
T.chat = {}
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER, loot = false, usable = true })
T.Tick(2)
T.soft.loot = true
T.Tick(0.2)
check(#T.chat >= 3, "debug lines printed (" .. #T.chat .. ")")
for _, line in ipairs(T.chat) do out("    | " .. line) end
SlashCmdList.FISHPAL("debug")

T.StopChannel()
T.SetSoft(nil)
T.Tick(0.1)

-- One cast: land in reach, optionally change things at the bite, press later.
local function FishOnce(opts)
	T.Press("[")
	T.Tick(0.5)
	T.SetSoft({ object = true, inRange = true, guid = BOBBER, loot = false, usable = true })
	if opts.hover then T.mouse.overBobber = true end
	T.Tick(1.5)
	if opts.noise then T.Fire("BAG_UPDATE", 0) end
	if opts.moveMouse then T.mouse.x = T.mouse.x + 20 end
	T.Tick(opts.wait or 4)
	if opts.noise then T.Fire("BAG_UPDATE", 0) end
	T.bite = true
	if opts.lootFlag then T.soft.loot = true end
	if opts.hover then T.mouse.overBobber = false end -- the bobber dips out from under the mouse
	T.Tick(0.15)
	if opts.hover then T.mouse.overBobber = true end
	T.Tick(opts.reaction or 0.6)
	local r = T.Press("[")
	T.mouse.overBobber, T.mouse.overFrame = false, nil
	T.Tick(0.1)
	return r
end

local function BiteSound(from)
	for i = from + 1, #T.sounds do if T.sounds[i] == 8959 then return true end end
	return false
end

out("bite finder: a signal the game shows at the bite")
SlashCmdList.FISHPAL("bite reset")
ns.db.debug = true
T.chat = {}
check(FishOnce({ lootFlag = true, noise = true }) == "caught", "catch 1")
check(ns.db.finder.catches == 1 and not ns.db.finder.signal, "learning after 1 catch")
check(FishOnce({ lootFlag = true, noise = true }) == "caught", "catch 2")
check(ns.db.finder.signal ~= nil, "signal found after 2 catches (" .. tostring(ns.db.finder.signal) .. ")")
check(ns.db.finder.signals["event BAG_UPDATE"] == nil or ns.db.finder.signal ~= "event BAG_UPDATE", "noise event not picked")
for _, line in ipairs(T.chat) do out("    | " .. line) end
local before = #T.sounds
T.flashed = 0
check(FishOnce({ lootFlag = true }) == "caught", "catch 3")
check(BiteSound(before), "FISH ON sound played at the bite")
check(T.flashed > 0, "taskbar icon flashed")
check(S.biteAt ~= nil, "bite time noted")

out("bite finder: nothing changes at the bite")
SlashCmdList.FISHPAL("bite reset")
T.chat = {}
for i = 1, 3 do check(FishOnce({ noise = true }) == "caught", "catch " .. i) end
check(ns.db.finder.done and not ns.db.finder.signal, "gives up after 3 catches")
for _, line in ipairs(T.chat) do out("    | " .. line) end
local soundsBefore = #T.sounds
FishOnce({ lootFlag = true })
check(#T.sounds == soundsBefore, "no alerts once given up")
check(SlashCmdList.FISHPAL("bite") == nil, "/fish bite status works")

ns.db.debug = false
out("hover alert: mouse resting on the bobber")
before = #T.sounds
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(0.2)
check(FishPalFrame.hint.text:find("Rest your mouse") ~= nil, "panel asks for the mouse on the bobber")
T.mouse.overBobber = true
T.Tick(0.6)
check(ns.B:HoverState() == "settling", "settling")
T.Tick(1)
check(ns.B:HoverState() == "watching", "watching")
check(FishPalFrame.hint.text:find("Watching") ~= nil, "panel says it's watching")
T.Tick(3)
check(not BiteSound(before), "no alert while the bobber sits still")
T.mouse.overBobber = false
T.Tick(0.2)
check(BiteSound(before), "FISH ON when the bobber dips out from under the mouse")
check(S.biteAt ~= nil, "bite noted")
T.mouse.overBobber = true
T.bite = true
check(T.Press("[") == "caught", "catch")
T.mouse.overBobber = false
T.Tick(0.1)

local bb = ns.db.blackbox
local lastBox = bb[#bb]
local text = table.concat(lastBox, " / ")
check(#bb >= 1 and #bb <= 3, "recorder keeps up to 3 casts (" .. #bb .. ")")
check(text:find("hover: watching", 1, true) ~= nil, "recorder saw the watch start")
check(text:find("FISH ON alert", 1, true) ~= nil, "recorder saw the alert")
check(text:find("press (Interact)", 1, true) ~= nil, "recorder saw the press")
check(text:find("caught a fish", 1, true) ~= nil, "recorder saw the catch")
out("    recorder sample:")
for i = 1, math.min(#lastBox, 12) do out("    > " .. lastBox[i]) end

out("hover: moving the mouse off the bobber is not a bite")
before = #T.sounds
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.mouse.overBobber = true
T.Tick(1.5)
check(ns.B:HoverState() == "watching", "watching")
T.mouse.x, T.mouse.overBobber = T.mouse.x + 40, false
T.Tick(1)
check(not BiteSound(before), "no alert when the mouse moved off")
T.mouse.x, T.mouse.overBobber = T.mouse.x - 40, true
T.Tick(1)
check(ns.B:HoverState() == "watching", "re-arms when the mouse comes back")
T.bite = true
check(T.Press("[") == "caught", "catch")
T.mouse.overBobber = false
T.Tick(0.1)

out("hover: the mouse drifts but stays on the bobber")
before = #T.sounds
check(FishOnce({ hover = true, moveMouse = true }) == "caught", "catch")
check(BiteSound(before), "still alerts on the bite")

out("hover: mouse on the label, which doesn't dip")
before = #T.sounds
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.mouse.overFrame, T.mouse.overBobber = {}, true
T.Tick(4)
T.bite = true
T.Tick(1)
check(not BiteSound(before), "no alert: nothing under the mouse changed")
check(T.Press("[") == "caught", "catch")
T.mouse.overFrame, T.mouse.overBobber = nil, false
T.Tick(0.1)

out("both: finder signal and hover")
SlashCmdList.FISHPAL("bite reset")
before = #T.sounds
check(FishOnce({ hover = true, lootFlag = true }) == "caught", "catch")
local n = 0
for i = before + 1, #T.sounds do if T.sounds[i] == 8959 then n = n + 1 end end
check(n == 1, "one alert per bite (" .. n .. ")")

out("ears mode: only the wait makes sound")
T.SetSoft(nil)
T.Tick(0.1)
SlashCmdList.FISHPAL("ears")
check(ns.db.ears, "ears on")
check(T.cvars.Sound_SFXVolume == "0", "effects off between casts (" .. T.cvars.Sound_SFXVolume .. ")")
check(T.cvars.Sound_DialogVolume == "0" and T.cvars.softTargettingInteractKeySound == "0", "voices and interact blip off")
check(T.cvars.Sound_EnablePositionalLowPassFilter == "0" and T.cvars.Sound_EnableReverb == "0", "no muffling or reverb")
local sfxLog = {}
local realSet = C_CVar.SetCVar
C_CVar.SetCVar = function(n, v) if n == "Sound_SFXVolume" then sfxLog[#sfxLog + 1] = { T.now, tonumber(v) } end realSet(n, v) end
local soundsBefore = #T.sounds
T.Press("[")
local castAt = T.now
T.Tick(0.5)
T.SetSoft({ object = true, inRange = false, guid = BOBBER }) -- lands out of reach: the far alert must stay silent
T.Tick(1.5)
check(S.phase == "far", "far phase (" .. S.phase .. ")")
check(#T.sounds == soundsBefore, "no FishPal alert sounds in ears mode")
check(T.cvars.Sound_SFXVolume == "0", "still quiet 2s after the cast")
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(2)
check(tonumber(T.cvars.Sound_SFXVolume) == 1, "fully open while waiting (" .. T.cvars.Sound_SFXVolume .. ")")
local worst, openAt = 0, nil
for i = 2, #sfxLog do
	local a, b = sfxLog[i - 1][2], sfxLog[i][2]
	if a > 0 and b > a then worst = math.max(worst, 20 * math.log(b / a, 10)) end
	if not openAt and b >= 1 then openAt = sfxLog[i][1] end
end
check(sfxLog[1] and sfxLog[1][1] - castAt >= 2.5, "opens no sooner than 2.5s after the cast")
check(worst <= 2.5, ("fades in without jumps (biggest step %.1f dB)"):format(worst))
check(openAt and openAt - sfxLog[1][1] <= 1.0, "fully open within a second")
T.bite = true
check(T.Press("[") == "caught", "catch")
check(tonumber(T.cvars.Sound_SFXVolume) == 0, "shut again the moment the fish is caught")
T.Tick(0.2)
out("ears mode: combat gives your volume back")
T.Fire("PLAYER_REGEN_DISABLED")
T.combat = true
T.Tick(2)
check(tonumber(T.cvars.Sound_SFXVolume) == 0.5, "your own effects volume in combat (" .. T.cvars.Sound_SFXVolume .. ")")
T.combat = false
T.Fire("PLAYER_REGEN_ENABLED")
T.Tick(0.1)
check(tonumber(T.cvars.Sound_SFXVolume) == 0, "quiet again after combat")
C_CVar.SetCVar = realSet
SlashCmdList.FISHPAL("ears")
T.Tick(1.5)
check(not ns.db.ears and T.cvars.Sound_DialogVolume == "0.8" and T.cvars.softTargettingInteractKeySound == "1", "ears off restores voices and blip")
check(T.cvars.Sound_SFXVolume == "1", "normal fishing boost back (" .. T.cvars.Sound_SFXVolume .. ")")
check(T.cvars.Sound_MusicVolume == "0" and ns.db.savedCVars.Sound_MusicVolume == "0.4", "music still off for fishing, yours kept")
SlashCmdList.FISHPAL("ears")
local musicLog = {}
C_CVar.SetCVar = function(n, v) if n == "Sound_MusicVolume" then musicLog[#musicLog + 1] = tonumber(v) end realSet(n, v) end
T.mainhand = 2131
T.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
T.Tick(1.5)
C_CVar.SetCVar = realSet
check(not S.active and T.cvars.Sound_SFXVolume == "0.5" and T.cvars.Sound_MusicVolume == "0.4", "all restored when fishing stops")
-- FishPal Ears counts a jump of 12 dB within 150 ms (3 steps) as a sharp sound
local jump = 0
for i = 5, #musicLog do
	if musicLog[i - 3] > 0 then jump = math.max(jump, 20 * math.log(musicLog[i] / musicLog[i - 3], 10)) end
end
check(#musicLog >= 10 and jump < 9, ("music fades in over %d steps, at most %.1f dB per 150 ms"):format(#musicLog, jump))
check(next(ns.db.savedCVars) == nil, "nothing left to restore")
check(T.cvars.Sound_EnablePositionalLowPassFilter == "1" and T.cvars.Sound_EnableReverb == "1", "muffling and reverb back")
T.mainhand = 6256
T.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
T.Tick(0.1)
SlashCmdList.FISHPAL("ears")

out("ears mode: the tones that tell FishPal Ears what's happening")
if not ns.db.ears then SlashCmdList.FISHPAL("ears") end
T.SetSoft(nil)
T.Tick(0.2)
local function Tones(kind, from)
	local n = 0
	for _, f in ipairs(T.files) do
		if f.at >= from and f.path:find(kind, 1, true) then
			n = n + 1
			assert(f.channel == "Master", "tones go on the Master channel")
		end
	end
	return n
end
local t0 = T.now
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(1.5)
check(Tones("wait.ogg", t0) == 0, "no tone while the cast settles")
T.Tick(5)
local waits = Tones("wait.ogg", t0)
check(waits >= 4 and waits <= 6, "a tone every second while the bobber waits (" .. waits .. ")")
T.SetSoft({ object = true, inRange = false, guid = BOBBER })
local t1 = T.now
T.Tick(3)
check(Tones("wait.ogg", t1) == 0, "no tone while the bobber is out of reach")
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(1.5)
check(Tones("wait.ogg", t1) >= 1, "tones again once it's in reach")
T.bite = true
local t2 = T.now
check(T.Press("[") == "caught", "catch")
check(Tones("caught.ogg", t2) == 1, "one caught tone per fish")
T.Tick(3)
check(Tones("wait.ogg", t2) == 0, "no wait tone after the catch")
out("ears mode: no tones in combat or with the pole put away")
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(3)
T.Fire("PLAYER_REGEN_DISABLED")
T.combat = true
local t3 = T.now
T.Tick(4)
check(Tones("wait.ogg", t3) == 0, "no tone in combat")
T.combat = false
T.Fire("PLAYER_REGEN_ENABLED")
T.StopChannel()
T.SetSoft(nil)
T.mainhand = 2131
T.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
T.Tick(0.1)
local t4 = T.now
T.StartChannel() -- somehow fishing without a pole: FishPal's not in charge of the key
T.Tick(5)
T.StopChannel()
check(Tones("wait.ogg", t4) == 0, "no tone without the pole")
T.mainhand = 6256
T.Fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
T.Tick(2)
SlashCmdList.FISHPAL("ears")
local t5 = T.now
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(5)
check(Tones("wait.ogg", t5) == 0, "no tones with ears mode off")
T.StopChannel()
T.SetSoft(nil)
T.Tick(1.5)
SlashCmdList.FISHPAL("ears")

out("/fish off: keys left alone, FishPal Ears still told about the bobber")
SlashCmdList.FISHPAL("off")
T.Tick(0.2)
check(next(T.overrides) == nil, "no key overrides in off mode")
check(S.active, "still running for the sound side")
local t6 = T.now
T.StartChannel() -- cast by hand
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(5)
check(next(T.overrides) == nil, "keys still untouched with the bobber out")
local offWaits = Tones("wait.ogg", t6)
check(offWaits >= 2, "wait tones while fishing by hand (" .. offWaits .. ")")
T.StopChannel()
T.SetSoft(nil)
T.Tick(1.5)
SlashCmdList.FISHPAL("auto")
T.Tick(0.2)

out("minimap button and menu")
local mb = _G.FishPalMinimapButton
check(mb ~= nil and mb:IsShown(), "minimap button made")
local wasEars = ns.db.ears
mb.scripts.OnClick(mb, "LeftButton")
local menu = _G.FishPalMenu
check(menu ~= nil and menu:IsShown(), "left-click opens the menu")
local earsRow
for _, row in ipairs(menu.rows) do if row.item[1] == "Advanced..." then row.scripts.OnClick(row) end end
check(_G.FishPalMenuAdvanced and _G.FishPalMenuAdvanced:IsShown(), "Advanced... opens the advanced menu")
for _, row in ipairs(_G.FishPalMenuAdvanced.rows) do if row.item[1] == "Ears mode" then earsRow = row end end
earsRow.scripts.OnClick(earsRow)
check(ns.db.ears ~= wasEars, "menu toggles ears mode")
earsRow.scripts.OnClick(earsRow)
check(ns.db.ears == wasEars, "and back")
mb.scripts.OnClick(mb, "RightButton")
check(ns.db.mode == "off", "right-click: key takeover off")
mb.scripts.OnClick(mb, "RightButton")
check(ns.db.mode == "auto", "right-click again: back to auto")
GameTooltip:Hide() -- the mouse leaves the button
mb.scripts.OnClick(mb, "LeftButton")
check(not menu:IsShown(), "left-click closes the menu")
SlashCmdList.FISHPAL("minimap")
check(not mb:IsShown(), "/fish minimap hides the button")
SlashCmdList.FISHPAL("minimap")
check(mb:IsShown(), "and shows it again")
FishPal_OnAddonCompartmentClick(nil, "LeftButton")
check(menu:IsShown(), "addon compartment opens the menu")
menu:Hide()
T.Tick(0.5)

out("bobber beam")
check(ns.db.beam == true, "beam on for new installs")
T.plate = { unit = "nameplate1", x = 500, y = 300 }
local tb = T.now
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(0.5)
check(T.cvars.SoftTargetIconGameObject == "1", "interact icons on while fishing, so the bobber gets its plate")
check(ns.Beam:IsShown(), "beam on the bobber's plate")
local plateFrame = T.plate.frame
check(plateFrame.UnitFrame.SoftTargetFrame.alpha == 0, "gear icon hidden under the beam")
SlashCmdList.FISHPAL("beam color")
check(ns.db.beamColor == "gold", "beam colour cycles")
SlashCmdList.FISHPAL("beam color blue")
check(ns.db.beamColor == "blue", "beam colour by name")
ns.F:BiteAlert(T.now)
T.Tick(0.1)
check(_G.FishPalBeam.bite == true, "beam turns to the FISH ON colour on a bite")
SlashCmdList.FISHPAL("beam size 9")
check(ns.db.beamSize == 3, "beam size capped")
SlashCmdList.FISHPAL("beam size 1")
T.bite = true
check(T.Press("[") == "caught", "catch with the beam up")
T.Tick(0.2)
check(not ns.Beam:IsShown(), "beam gone once the fish is caught")
check(plateFrame.UnitFrame.SoftTargetFrame.alpha == 1, "gear icon back")
T.StopChannel()
T.Tick(0.5)
SlashCmdList.FISHPAL("beam")
check(not ns.db.beam, "/fish beam turns it off")
T.Press("[")
T.Tick(1)
check(not ns.Beam:IsShown(), "no beam when it's off")
T.StopChannel()
T.Tick(0.5)
SlashCmdList.FISHPAL("beam")
check(ns.db.beam, "and back on")
T.plate = nil
T.SetSoft(nil)
T.Tick(1.5)

out("/fish tone and sound files WoW can't see yet")
T.chat = {}
local tf = T.now
SlashCmdList.FISHPAL("tone")
T.Tick(3)
check(Tones("wait.ogg", tf) == 3, "/fish tone sends three signals (" .. Tones("wait.ogg", tf) .. ")")
T.missingFiles = true
T.chat = {}
SlashCmdList.FISHPAL("tone")
local warned = 0
for _, line in ipairs(T.chat) do if line:find("restart WoW", 1, true) then warned = warned + 1 end end
check(warned == 1, "says to restart WoW when it can't play the file")
T.chat = {}
T.Press("[")
T.Tick(0.5)
T.SetSoft({ object = true, inRange = true, guid = BOBBER })
T.Tick(5)
warned = 0
for _, line in ipairs(T.chat) do if line:find("restart WoW", 1, true) then warned = warned + 1 end end
check(warned == 0, "...and doesn't repeat it every second")
T.StopChannel()
T.SetSoft(nil)
T.Tick(0.2)
T.missingFiles = false

out("reload mid-fishing restores settings first")
T.Fire("PLAYER_LOGOUT")
check(T.cvars.Sound_MusicVolume == "0.4", "logout put the player's sound back")

out("minimap menu calls the actions directly")
SlashCmdList.FISHPAL = nil -- the menu must not need the slash command
FishPal_OnAddonCompartmentClick(nil, "LeftButton")
check(FishPalMenu and FishPalMenu.shown, "menu opens")
local before = { beam = FishPalDB.beam, alerts = FishPalDB.alerts, h = FishPalDB.beamHeight }
for i, row in ipairs(FishPalMenu.rows) do
	local label = row.item[1]
	if label ~= "Print fishing info" then
		row.scripts.OnClick()
	end
end
check(FishPalDB.beam ~= before.beam, "beam toggled from the menu")
check(FishPalDB.alerts ~= before.alerts, "alerts toggled from the menu")
check(FishPalDB.beamHeight == before.h, "lower then higher puts the beam back")

out("errors reported by the addon:")
local reported = 0
for _, line in ipairs(T.log) do
	if line:find("error") then reported = reported + 1; out("    " .. line) end
end
check(reported == 0, "no handler errors")

out(failures == 0 and "ALL PASSED" or (failures .. " FAILED"))

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 7) ~= "FishPal" then _G[g] = nil end end
	local m = _G["FishPalMenu"]
	if not (m and m.rows) then FishPal_OnAddonCompartmentClick(nil, "LeftButton"); m = _G["FishPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "FishPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("FishPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   FishPal settings work with no other Pal loaded")
end
