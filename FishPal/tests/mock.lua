-- Minimal WoW API mock for exercising FishPal outside the game.
unpack = unpack or table.unpack
local T = { now = 1000, combat = false, reg = {}, frames = {}, chat = {}, sounds = {}, errors = {} }
_G.T = T

T.bindings = { INTERACTTARGET = { "[" } }   -- command -> base keys
T.overrides = {}                             -- key -> command
T.cvars = {
	SoftTargetIconGameObject = "0", SoftTargetIconInteract = "0",
	softTargetInteract = "3", SoftTargetInteractRange = "10", autoLootDefault = "1",
	Sound_EnableSFX = "1", Sound_SFXVolume = "0.5", Sound_MusicVolume = "0.4",
	Sound_AmbienceVolume = "0.6", Sound_EnableSoundWhenGameIsInBG = "0", ActionButtonUseKeyDown = "1",
	Sound_DialogVolume = "0.8", softTargettingInteractKeySound = "1",
	Sound_EnablePositionalLowPassFilter = "1", Sound_EnableReverb = "1",
}
T.soft = nil      -- { object, unit, inRange, loot, usable, guid }
T.target = false
T.mainhand = 6256
T.items = { [6256] = { 2, 20 }, [2131] = { 2, 7 } } -- fishing pole, a sword
T.castSeq = 0

-- Secret values: anything but issecretvalue touching them is a bug.
local secretMT = {
	__index = function() error("indexed a secret value", 2) end,
	__concat = function() error("concatenated a secret value", 2) end,
	__lt = function() error("compared a secret value", 2) end,
	__le = function() error("compared a secret value", 2) end,
	__len = function() error("took length of a secret value", 2) end,
	__tostring = function() return "<secret>" end,
}
T.SECRET = setmetatable({}, secretMT)
function issecretvalue(v) return rawequal(v, T.SECRET) end

-- Frames ---------------------------------------------------------------
local Object = {}
Object.__index = function(_, k)
	local v = rawget(Object, k)
	if v ~= nil then return v end
	return function() end -- unknown widget methods are no-ops
end
local function New(kind, name)
	local o = setmetatable({ kind = kind, shown = true, scripts = {}, attrs = {} }, Object)
	T.frames[#T.frames + 1] = o
	if name then _G[name] = o end
	return o
end
function Object:CreateTexture() return New("Texture") end
function Object:CreateFontString() return New("FontString") end
function Object:SetScript(n, fn) self.scripts[n] = fn end
function Object:GetScript(n) return self.scripts[n] end
function Object:RegisterEvent(e)
	T.reg[e] = T.reg[e] or {}
	T.reg[e][self] = true
end
function Object:RegisterUnitEvent(e) self:RegisterEvent(e) end
function Object:RegisterAllEvents() self.allEvents = true end
function Object:UnregisterAllEvents()
	self.allEvents = false
	for _, set in pairs(T.reg) do set[self] = nil end
end
function Object:GetTexture() return self.texture end
function Object:Show() self.shown = true end
function Object:Hide() self.shown = false end
function Object:IsShown() return self.shown end
function Object:SetAttribute(k, v)
	if T.combat then error("SetAttribute blocked in combat") end
	self.attrs[k] = v
end
function Object:GetAttribute(k) return self.attrs[k] end
function Object:SetText(t) self.text = t end
function Object:GetText() return self.text end
function Object:SetPoint(...) self.point = { ... } end
function Object:GetPoint()
	local p = self.point or { "CENTER", nil, "CENTER", 0, 0 }
	return p[1], p[2], p[3], p[4], p[5]
end
function Object:SetValue(v) self.value = v end
function Object:SetTexture(t) self.texture = t end
function Object:SetAlpha(a) self.alpha = a end
function CreateFrame(kind, name, parent, template)
	local f = New(kind, name)
	f.template = template
	return f
end
UIParent = New("Frame", "UIParent")
WorldFrame = New("Frame", "WorldFrame")
function Object:GetWidth() return 140 end
function Object:GetCenter() return 0, 0 end
function Object:GetEffectiveScale() return 1 end
Minimap = New("Frame", "Minimap")
UISpecialFrames = {}

-- Bindings ---------------------------------------------------------------
function GetBindingKey(cmd)
	local keys = T.bindings[cmd]
	if keys then return unpack(keys) end
end
function GetBindingText(k) return k end
function InCombatLockdown() return T.combat end
function ClearOverrideBindings()
	if T.combat then error("ClearOverrideBindings blocked in combat") end
	T.overrides = {}
end
function SetOverrideBinding(_, _, key, cmd)
	if T.combat then error("SetOverrideBinding blocked in combat") end
	T.overrides[key] = cmd
end
function SetOverrideBindingClick(_, _, key, button, mouse)
	if T.combat then error("SetOverrideBindingClick blocked in combat") end
	T.overrides[key] = "CLICK " .. button .. ":" .. (mouse or "LeftButton")
end

-- Units ------------------------------------------------------------------
local function Soft(u) if u == "softinteract" then return T.soft end end
function UnitIsGameObject(u) local s = Soft(u); return s and s.object or false end
function UnitExists(u)
	if u == "target" then return T.target end
	local s = Soft(u)
	return s and s.unit or false
end
function UnitIsInInteractRange(u)
	if u == "target" then return T.target and T.targetInRange or false end
	local s = Soft(u)
	return s and s.inRange or false
end
function UnitCanAttack(_, u) if u == "target" then return T.target and T.targetHostile or false end return false end
function UnitHasLootInteraction(u) local s = Soft(u); return s and s.loot or false end
function UnitIsInteractable(u) local s = Soft(u); return s and s.usable or false end
function UnitGUID(u) local s = Soft(u); return s and s.guid or nil end
function UnitChannelInfo(u)
	if u == "player" and T.channel then
		return "Fishing", "Fishing", 136245, T.channel.start * 1000, T.channel.stop * 1000, false, false, 7620
	end
end
function SetUnitCursorTexture(tex, unit)
	local s = Soft(unit)
	if not s then return false end
	tex.texture = s.inRange and "Interact" or "UnableInteract"
	return true
end

T.plate = nil -- { unit = "nameplate1", x = 500, y = 300 } while the bobber has a label
T.mouse = { x = 800, y = 450, overBobber = false, overFrame = nil }
function GetCursorPosition() return T.mouse.x, T.mouse.y end
function GetMouseFoci() return { T.mouse.overFrame or WorldFrame } end
function UnitIsUnit(a, b)
	if a == "mouseover" and b == "softinteract" then return T.mouse.overBobber end
	if b == "softinteract" and T.plate and a == T.plate.unit then return T.soft ~= nil and T.soft.object or false end
	return a == b
end
local realIsGameObject = UnitIsGameObject
function UnitIsGameObject(u)
	if u == "mouseover" then return T.mouse.overBobber end
	if T.plate and u == T.plate.unit then return true end
	return realIsGameObject(u)
end
C_NamePlate = {
	GetNamePlates = function()
		if not T.plate then return {} end
		local p = T.plate
		if not p.frame then
			p.frame = CreateFrame("Frame")
			p.frame.UnitFrame = { unit = p.unit, SoftTargetFrame = CreateFrame("Frame") }
			p.frame.GetUnit = function() return p.unit end
			p.frame.GetCenter = function() return p.x, p.y end
		end
		return { p.frame }
	end,
}
C_PlayerInteractionManager = { InteractUnit = function() return true end }
function hooksecurefunc(tbl, name, fn)
	local orig = tbl[name]
	tbl[name] = function(...) local r = orig(...); fn(...); return r end
end
function FlashClientIcon() T.flashed = (T.flashed or 0) + 1 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
T.timers = {}
C_Timer = {
	NewTicker = function(interval, fn)
		local t = { interval = interval, fn = fn, at = T.now + interval }
		function t:Cancel() self.cancelled = true end
		T.timers[#T.timers + 1] = t
		return t
	end,
	After = function(delay, fn)
		local t = { interval = 1e9, at = T.now + delay }
		t.fn = function(self) self.cancelled = true; fn() end
		T.timers[#T.timers + 1] = t
	end,
}
date = os and os.date or function() return "00:00:00" end
GameTooltip = New("GameTooltip", "GameTooltip")
GameTooltip.shown = false
GameTooltipTextLeft1 = New("FontString", "GameTooltipTextLeft1")
function UnitName(u) if u == "softinteract" and T.soft then return "Fishing Bobber" end end
C_AddOns = { GetAddOnMetadata = function() return "test" end }

-- Spells, items, cvars, misc ----------------------------------------------
local FISHING = { [7620] = true, [7731] = true, [7732] = true, [18248] = true }
C_Spell = { GetSpellName = function(id) if FISHING[id] then return "Fishing" end return "Other" end }
function GetInventoryItemID(_, slot) if slot == 16 then return T.mainhand end end
C_Item = {
	GetItemInfoInstant = function(id)
		local it = T.items[id]
		if it then return id, "Weapon", "", "", 0, it[1], it[2] end
	end,
}
Enum = { ItemClass = { Weapon = 2 }, ItemWeaponSubclass = { Fishingpole = 20 } }
INVSLOT_MAINHAND = 16
C_CVar = {
	GetCVar = function(n) return T.cvars[n] end,
	SetCVar = function(n, v) T.cvars[n] = tostring(v) end,
}
C_Secrets = {
	HasSecretRestrictions = function() return true end,
	ShouldUnitIdentityBeSecret = function() return T.secretIdentity or false end,
}
function GetTime() return T.now end
T.log = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) T.chat[#T.chat + 1] = m; T.log[#T.log + 1] = m end }
function print(...)
	local parts = {}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
	T.chat[#T.chat + 1] = table.concat(parts, " ")
end
function PlaySound(id) T.sounds[#T.sounds + 1] = id end
T.files = {}
function PlaySoundFile(path, channel)
	if T.missingFiles then return false end -- WoW started before the file existed
	T.files[#T.files + 1] = { at = T.now, path = path, channel = channel }
	return true, 1
end
SOUNDKIT = { READY_CHECK = 8960, RAID_WARNING = 8959 }
function strsplit(sep, s)
	local out = {}
	for piece in (s .. sep):gmatch("(.-)" .. (sep:gsub("%p", "%%%0"))) do out[#out + 1] = piece end
	return unpack(out)
end
function IsFishingLoot() return T.fishingLoot or false end
SlashCmdList = {}

-- Driving the game --------------------------------------------------------
function T.Fire(event, ...)
	local seen = {}
	for f in pairs(T.reg[event] or {}) do
		seen[f] = true
		local fn = f.scripts.OnEvent
		if fn then fn(f, event, ...) end
	end
	for _, f in ipairs(T.frames) do
		if f.allEvents and not seen[f] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end

function T.Tick(seconds)
	local step = 0.05
	local n = math.floor(seconds / step + 0.5)
	for _ = 1, math.max(1, n) do
		T.now = T.now + step
		for _, t in ipairs(T.timers) do
			if not t.cancelled and T.now >= t.at - 1e-9 then
				t.at = t.at + t.interval
				t.fn(t)
			end
		end
		for _, f in ipairs(T.frames) do
			local fn = f.scripts.OnUpdate
			if f.shown and fn then fn(f, step) end
		end
	end
end

function T.StartChannel()
	T.castSeq = T.castSeq + 1
	T.channel = { start = T.now, stop = T.now + 20, guid = "Cast-3-0-0-7620-" .. T.castSeq }
	T.bite = false
	T.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", T.channel.guid, 7620)
end

function T.StopChannel()
	if not T.channel then return end
	local guid = T.channel.guid
	T.channel = nil
	T.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", guid, 7620)
end

-- Runs a macro the way a secure button would.
local function RunMacro(text)
	for line in text:gmatch("[^\n]+") do
		if line == "/cleartarget" then
			if T.target then T.target = false; T.Fire("PLAYER_TARGET_CHANGED") end
		elseif line == "/stopcasting" then
			T.StopChannel()
		elseif line:match("^/cast ") then
			T.StartChannel()
		end
	end
end

-- Presses a key: override binding first, then the base binding.
function T.Press(key)
	local cmd = T.overrides[key]
	if not cmd then
		for c, keys in pairs(T.bindings) do
			for _, k in ipairs(keys) do if k == key then cmd = c end end
		end
	end
	if not cmd then return "nothing" end
	local button = cmd:match("^CLICK ([^:]+):")
	if button then
		local b = _G[button]
		if b.attrs.type == "macro" then RunMacro(b.attrs.macrotext) end
		return "cast"
	elseif cmd == "INTERACTTARGET" then
		C_PlayerInteractionManager.InteractUnit("anyinteract")
		if T.target then return "interact-target" end
		local s = T.soft
		if s and s.object and s.inRange and T.channel then
			if T.bite then
				T.fishingLoot = true
				T.Fire("LOOT_READY", true)
				T.Fire("LOOT_OPENED", true, false)
				T.fishingLoot = false
				T.soft = nil
				T.StopChannel()
				T.Fire("PLAYER_SOFT_INTERACT_CHANGED", "x", nil)
				return "caught"
			end
			T.StopChannel()
			return "too-early"
		end
		return "interact"
	end
	return cmd
end

function T.SetSoft(s)
	local old = T.soft
	T.soft = s
	T.Fire("PLAYER_SOFT_INTERACT_CHANGED", old and old.guid or nil, s and s.guid or nil)
end
