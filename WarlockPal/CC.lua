-- Crowd control tracker: Fear, Banish, Seduction, Enslave Demon, Death Coil
-- and Howl of Terror, with a focus bar of click/keybind buttons that cast on
-- your focus (or your target when you have no hostile focus).
--
-- WoW Forever closes the combat log to addons, so casts are seen through
-- UNIT_SPELLCAST_* events, and a CC ending is seen by looking for the debuff
-- on any unit we can see the mob as (focus, target, mouseover, nameplates).
-- In combat the game may hide those debuffs; then the timer runs on the
-- spell's duration (learned from the real debuff whenever it was visible),
-- and a break is only detected once the debuff is readable again.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("CCT", "cc")

local MAX_ROWS = 8
local BUTTONS = { "fear", "banish", "enslave", "seduce", "coil" }

M.active = {}   -- tracked CCs: { cc, spellId, guid, name, icon, start, expires, token, seen, warned }
M.pending = {}  -- castGUID -> what we're casting at

---------------------------------------------------------------------------
-- Units
---------------------------------------------------------------------------

local function Hostile(unit)
	return C.Test(UnitExists, unit) and C.Test(UnitCanAttack, "player", unit) and not C.Test(UnitIsDeadOrGhost, unit)
end

-- Every unit token the game currently has for something hostile we might
-- have CC'd. Nameplates first: they're there for everything nearby.
local function Tokens()
	local list = { "focus", "target", "mouseover", "pettarget", "targettarget", "focustarget", "pet" }
	if C_NamePlate and C_NamePlate.GetNamePlates then
		local ok, plates = pcall(C_NamePlate.GetNamePlates)
		plates = ok and C.Copy(plates)
		if plates then
			for _, plate in ipairs(plates) do
				local token = C.Field(plate, "namePlateUnitToken") or C.Field(C.Field(plate, "UnitFrame"), "unit")
				if type(token) == "string" then list[#list + 1] = token end
			end
		end
	end
	return list
end

-- A unit token that is the mob with this GUID right now, or nil.
local function FindToken(entry)
	if not entry.guid then return nil end
	if entry.token and C.GUID(entry.token) == entry.guid then return entry.token end
	for _, t in ipairs(Tokens()) do
		if C.GUID(t) == entry.guid then
			entry.token = t
			return t
		end
	end
	entry.token = nil
end

-- The CC's debuff on the unit: aura, or nil plus whether the game hid some auras.
local function FindDebuff(unit, name)
	local found, hidden
	C.ForEachAura(unit, "HARMFUL", function(a)
		if a.hidden then
			hidden = true
		elseif a.name == name then
			found = a
			return true
		end
	end)
	return found, hidden
end

local function MarkText(icon)
	if not icon then return "" end
	return (" |TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:0|t"):format(icon)
end

---------------------------------------------------------------------------
-- Starting and ending
---------------------------------------------------------------------------

local function Duration(cc, spellId)
	return ns.db.ccDuration[spellId] or cc.ranks[spellId] or cc.maxDuration
end

local function Remove(entry)
	for i, e in ipairs(M.active) do
		if e == entry then
			table.remove(M.active, i)
			return
		end
	end
end

function M:Start(cc, spellId, target)
	local now = GetTime()
	-- Recasting on the same mob refreshes it; a single-target CC that only one
	-- mob can have at a time (Banish, Seduce, Enslave, Fear) moves to the new mob.
	for i = #self.active, 1, -1 do
		local e = self.active[i]
		if e.cc == cc and (cc.key ~= "coil") and (cc.key ~= "howl" or e.guid == nil) then
			if e.guid ~= target.guid then e.replaced = true end
			table.remove(self.active, i)
		end
	end
	local entry = {
		cc = cc, spellId = spellId, guid = target.guid, name = target.name or "",
		icon = target.icon, token = target.token, start = now,
		expires = now + Duration(cc, spellId), channel = target.channel,
	}
	table.insert(self.active, 1, entry)
	while #self.active > MAX_ROWS do table.remove(self.active) end

	-- Raid icons are put on by the cast buttons' own macro (/tm): an addon
	-- calling SetRaidTarget itself is blocked by this client.
	self:Redraw()
	return entry
end

-- how: true = ended well before its time (broken or dispelled),
-- "resist" = the debuff never showed up, false = ran out. quiet: no alert.
function M:End(entry, how, quiet)
	Remove(entry)
	self:Redraw()
	if quiet then return end
	local cc = entry.cc
	if how == "resist" then
		ns:Alert("resist" .. cc.key, ("%s RESISTED  %s%s"):format(cc.name:upper(), entry.name, MarkText(entry.icon)),
			1, 0.2, 0.2, true)
	elseif cc.key == "coil" then
		return
	elseif how then
		local what = cc.key == "enslave" and "ENSLAVE BROKE - demon is hostile!" or (cc.name:upper() .. " BROKE")
		ns:Alert("break" .. cc.key, ("%s  %s%s"):format(what, entry.name, MarkText(entry.icon)), 1, 0.2, 0.2, true)
	elseif cc.key ~= "coil" and cc.key ~= "howl" then
		ns:Alert("fade" .. cc.key, ("%s faded  %s%s"):format(cc.name, entry.name, MarkText(entry.icon)), 1, 0.82, 0, true)
	end
end

---------------------------------------------------------------------------
-- Cast events
---------------------------------------------------------------------------

local function TargetInfo(token)
	if not token or not C.Test(UnitExists, token) then return {} end
	return { token = token, guid = C.GUID(token), name = C.Name(token), icon = C.RaidIcon(token) }
end

local function CCFor(spellId)
	if C.IsSecret(spellId) then return nil end
	local cc = ns.CC_BY_ID[spellId]
	if cc then return cc end
	local name = spellId and C.SpellName(spellId)
	return name and ns.CC_BY_NAME[name]
end

-- Which unit a cast at `targetName` went to: the button you pressed, or the
-- unit with that name, or your target.
local function ResolveTarget(targetName)
	if M.pressed and GetTime() - M.pressedAt < 1 then
		local t = M.pressed
		M.pressed = nil
		return t
	end
	if type(targetName) == "string" and not C.IsSecret(targetName) and targetName ~= "" then
		for _, t in ipairs({ "target", "focus", "mouseover" }) do
			if C.Name(t) == targetName then return t end
		end
	end
	return "target"
end

function M:OnSent(unit, targetName, castGUID, spellId)
	if unit ~= "player" then return end
	local cc = CCFor(spellId)
	if not cc or cc.pet then return end
	local key = (not C.IsSecret(castGUID) and castGUID) or "last"
	local info = cc.aoe and {} or TargetInfo(ResolveTarget(targetName))
	self.pending[key] = { cc = cc, spellId = spellId, target = info, at = GetTime() }
end

function M:OnSucceeded(unit, castGUID, spellId)
	if unit == "pet" then
		local cc = CCFor(spellId)
		if cc and cc.pet and not self.petChannel then
			-- not channeled on this client: start from the cast
			self:Start(cc, spellId, TargetInfo(Hostile("pettarget") and "pettarget" or (Hostile("focus") and "focus" or "target")))
		end
		return
	end
	if unit ~= "player" then return end
	local key = (not C.IsSecret(castGUID) and castGUID) or "last"
	local p = self.pending[key] or self.pending.last
	self.pending[key] = nil
	if not p then
		-- cast without a SENT event (shouldn't happen): assume the target
		local cc = CCFor(spellId)
		if not cc or cc.pet then return end
		p = { cc = cc, spellId = spellId, target = cc.aoe and {} or TargetInfo("target") }
	end
	local entry = self:Start(p.cc, p.spellId, p.target)
	if p.cc.key == "enslave" then self.enslaved = entry end
end

function M:OnFailed(unit, castGUID)
	if unit ~= "player" then return end
	local key = (not C.IsSecret(castGUID) and castGUID) or "last"
	self.pending[key] = nil
end

-- Seduction is channeled: its end is the most reliable signal we get.
function M:OnPetChannel(event, unit, _, spellId)
	if unit ~= "pet" then return end
	if event == "UNIT_SPELLCAST_CHANNEL_START" then
		local cc = CCFor(spellId)
		if not cc or not cc.pet then return end
		self.petChannel = true
		local t = Hostile("pettarget") and "pettarget" or (Hostile("focus") and "focus" or "target")
		local info = TargetInfo(t)
		info.channel = true
		self:Start(cc, spellId, info)
	else
		for _, e in ipairs(self.active) do
			if e.channel then
				local left = e.expires - GetTime()
				self:End(e, left > 1)
				return
			end
		end
	end
end

-- Enslave Demon ends when your pet stops being that demon.
function M:OnPetChanged()
	local e = self.enslaved
	if not e then return end
	local petGUID = C.GUID("pet")
	if petGUID and petGUID == e.guid then
		e.token = "pet"
		return
	end
	-- right after the cast your old demon leaves before the new one arrives
	if GetTime() - e.start < 3 then return end
	if C.Test(UnitExists, "pet") and not petGUID then return end -- can't tell
	self.enslaved = nil
	for _, a in ipairs(self.active) do
		if a == e then
			self:End(e, e.expires - GetTime() > 2)
			return
		end
	end
end

function M:OnDied(guid)
	if not guid or C.IsSecret(guid) then return end
	for i = #self.active, 1, -1 do
		local e = self.active[i]
		if e.guid == guid then
			if e == self.enslaved then self.enslaved = nil end
			self:End(e, false, true)
		end
	end
end

---------------------------------------------------------------------------
-- Update: read debuffs, run timers, warn
---------------------------------------------------------------------------

function M:Check(e, now)
	local token = FindToken(e)
	if token then
		if C.Test(UnitIsDead, token) then return self:End(e, false, true) end
		local aura, hidden = FindDebuff(token, e.cc.name)
		if aura then
			e.seen = true
			if aura.expires and aura.expires > 0 and not C.IsSecret(aura.expires) then
				e.expires = aura.expires
			end
			if aura.duration and aura.duration > 0 and not C.IsSecret(aura.duration) and e.spellId then
				ns.db.ccDuration[e.spellId] = aura.duration
			end
		elseif not hidden and now - e.start > 0.8 and not e.channel then
			-- We can see all its debuffs and ours isn't there: it ended (or never landed).
			if not e.seen then return self:End(e, now - e.start < 3 and "resist" or true) end
			return self:End(e, e.expires - now > 1)
		end
	end
	if now >= e.expires + 0.3 then
		if e == self.enslaved then self.enslaved = nil end
		return self:End(e, false)
	end
	local left = e.expires - now
	if e.cc.warn > 0 and not e.warned and left <= e.cc.warn and left > 0 then
		e.warned = true
		ns:Alert("warn" .. e.cc.key, ("%s ending: %s%s  %.0fs"):format(e.cc.name, e.name, MarkText(e.icon), left),
			1, 0.6, 0.1, true)
	end
end

local checkAcc = 0
function M:Update(now)
	checkAcc = checkAcc + 1
	if checkAcc >= 2 then -- debuffs every 0.2s, bars every 0.1s
		checkAcc = 0
		for i = #self.active, 1, -1 do
			local e = self.active[i]
			if e then self:Check(e, now) end
		end
		for k, p in pairs(self.pending) do
			if now - p.at > 10 then self.pending[k] = nil end
		end
	end
	self:Draw(now)
end

---------------------------------------------------------------------------
-- Frames: the focus bar (secure buttons) and the CC list below it
---------------------------------------------------------------------------

local function CreateBar()
	local bar = CreateFrame("Frame", "WarlockPalBar", UIParent, "BackdropTemplate")
	bar:SetSize(262, 58)
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function(self)
		if not ns.db.locked and not InCombatLockdown() then ns.Kit.BeginMove(self) end
	end)
	bar:SetScript("OnDragStop", function(self)
		ns.Kit.EndMove(self, function(f)
			ns:SavePosition(f, "main")
			M:AnchorList()
		end)
	end)
	ns:ApplyBackdrop(bar)
	ns:RestorePosition(bar, "main")

	bar.title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	bar.title:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 4, 2)
	bar.title:SetText("WarlockPal - drag to move")

	-- options gear (not a secure button, so it works in combat too)
	local gear = CreateFrame("Button", nil, bar)
	gear:SetSize(16, 16)
	gear:SetPoint("TOPRIGHT", -5, -5)
	gear:SetNormalTexture("Interface\\Icons\\INV_Misc_Gear_01")
	gear:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	gear:SetScript("OnClick", function() ns.Shell:Toggle() end)
	gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine("WarlockPal options")
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

	bar.focus = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.focus:SetPoint("TOPLEFT", 8, -7)
	bar.focus:SetPoint("TOPRIGHT", -24, -7)
	bar.focus:SetJustifyH("LEFT")
	bar.focus:SetWordWrap(false)

	M.buttons = {}
	for i, key in ipairs(BUTTONS) do
		local b = CreateFrame("Button", "WarlockPalCast_" .. key, bar, "SecureActionButtonTemplate")
		b:SetSize(28, 28)
		b:SetPoint("BOTTOMLEFT", 8 + (i - 1) * 32, 7)
		b:RegisterForClicks("AnyUp", "AnyDown")
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		b.key = key
		b:SetScript("PreClick", function()
			if key == "seduce" then return end
			M.pressed = (Hostile("mouseover") and "mouseover") or (Hostile("focus") and "focus") or "target"
			M.pressedAt = GetTime()
		end)
		b:SetScript("OnEnter", function(self)
			local cc = ns.CC_BY_KEY[self.key]
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(cc.name)
			GameTooltip:AddLine("Casts on the mob under your mouse, else your focus, else your target.", 0.8, 0.8, 0.8)
			GameTooltip:AddLine("Set a focus with /focus. Keybind: Key Bindings > AddOns.", 0.8, 0.8, 0.8)
			if not ns.known[self.key] then GameTooltip:AddLine("You don't have this spell.", 1, 0.3, 0.3) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		M.buttons[key] = b
	end

	bar.status = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	bar.status:SetPoint("BOTTOMRIGHT", -8, 14)
	bar.status:SetJustifyH("RIGHT")
	M.bar = bar
end

local function CreateRow(parent, i)
	local r = CreateFrame("StatusBar", nil, parent)
	r:SetHeight(18)
	r:SetPoint("TOPLEFT", 22, -(i - 1) * 21)
	r:SetPoint("TOPRIGHT", 0, -(i - 1) * 21)
	r:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	r:SetMinMaxValues(0, 1)
	r.bg = r:CreateTexture(nil, "BACKGROUND")
	r.bg:SetAllPoints()
	r.bg:SetColorTexture(0, 0, 0, 0.55)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("RIGHT", r, "LEFT", -3, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", 4, 0)
	r.text:SetPoint("RIGHT", -36, 0)
	r.text:SetJustifyH("LEFT")
	r.text:SetWordWrap(false)
	r.time = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.time:SetPoint("RIGHT", -4, 0)
	return r
end

local function CreateList()
	local list = CreateFrame("Frame", "WarlockPalList", UIParent)
	list:SetSize(230, 1)
	-- Not anchored to the bar: the bar holds secure cast buttons, and a frame
	-- tied to it can't be shown or resized in combat. It's placed under the
	-- bar by position instead (AnchorList), whenever we're out of combat.
	list:SetPoint("TOPLEFT", UIParent, "CENTER", -435, 0)
	list.rows = {}
	for i = 1, MAX_ROWS do list.rows[i] = CreateRow(list, i) end
	M.list = list
end

---------------------------------------------------------------------------
-- Ring buttons: Banish and Subjugate Demon floating round the dock's orb,
-- only while your target or focus is something they work on. Out of combat
-- they really hide; in a fight the game won't let a secure button hide, so
-- they fade to invisible instead (the spot still takes clicks).
---------------------------------------------------------------------------

-- which creature types each one works on (what UnitCreatureType says)
local RING_TYPES = {
	banish = { Demon = true, Elemental = true },
	enslave = { Demon = true },
}
M.RING_TYPES = RING_TYPES
M.ring = {}

local function CreatureType(unit)
	if not (C.Test(UnitExists, unit) and C.Test(UnitCanAttack, "player", unit)) then return nil end
	if C.Test(UnitIsDeadOrGhost, unit) then return nil end
	local ok, kind = pcall(UnitCreatureType, unit)
	if not ok or C.IsSecret(kind) or type(kind) ~= "string" then return "?" end
	return kind
end

-- true when the target or focus is something this spell works on. An
-- unreadable type counts as yes (unless DropPal knows this dungeon has nothing
-- it works on), so the button is never missing when needed.
function M:RingWanted(key)
	local types = RING_TYPES[key]
	for _, unit in ipairs({ "target", "focus" }) do
		local kind = CreatureType(unit)
		if kind == "?" then
			-- the game hides the type (dungeons): if DropPal is loaded, ask it which
			-- creatures of this dungeon the unit could be; without it, show the button
			local maybe = DropPalAPI and DropPalAPI.UnitTypes and select(2, pcall(DropPalAPI.UnitTypes, unit))
			if type(maybe) ~= "table" then return true end
			for t in pairs(maybe) do if types[t] then return true end end
		elseif kind and types[kind] then return true end
	end
	return false
end

-- Docked, learned, and the CC module on: the button may show at all.
function M:RingAllowed(key)
	return ns.Dock and ns.Dock:Holds(key) and ns.known[key] and true or false
end

function M:UpdateRing(entering)
	for key, b in pairs(self.ring) do
		local allowed = self:RingAllowed(key)
		local want = allowed and self:RingWanted(key)
		if entering then
			-- the fight is starting: last moment to show it, so it can fade
			-- in during the fight when you pick a demon
			b:SetShown(allowed)
		elseif not InCombatLockdown() then
			b:SetShown(want)
		end
		b:SetAlpha(want and 1 or 0)
	end
end

local function CreateRingButtons()
	for _, key in ipairs({ "banish", "enslave" }) do
		local b = ns:SpellButton("WarlockPalRing_" .. key, UIParent, (ns.Dock and ns.Dock:Btn(key)) or 30)
		b.key = key
		b:Hide()
		b:SetScript("PreClick", function()
			M.pressed = (Hostile("mouseover") and "mouseover") or (Hostile("focus") and "focus") or "target"
			M.pressedAt = GetTime()
		end)
		b:SetScript("OnEnter", function(self)
			local cc = ns.CC_BY_KEY[self.key]
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(cc and cc.name or self.key)
			GameTooltip:AddLine("Casts on the mob under your mouse, else your focus, else your target.", 0.8, 0.8, 0.8)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		M.ring[key] = b
		ns:RestorePosition(b, key, { "CENTER", "CENTER", 0, -200 })
	end
end

function M:Init()
	CreateBar()
	CreateList()
	CreateRingButtons()
	ns:On("PLAYER_TARGET_CHANGED", function() M:UpdateRing() end)
	ns:On("PLAYER_FOCUS_CHANGED", function() M:UpdateRing() end)
	ns:On("UNIT_FLAGS", function(_, unit) if unit == "target" or unit == "focus" then M:UpdateRing() end end)
	ns:On("PLAYER_REGEN_DISABLED", function() M:UpdateRing(true) end)
	ns:On("PLAYER_REGEN_ENABLED", function() M:UpdateRing() end)
	self:ApplyScale()
	self:ApplyLock()
	self:ApplyVisibility()

	ns:On("UNIT_SPELLCAST_SENT", function(_, ...) M:OnSent(...) end)
	ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, ...) M:OnSucceeded(...) end)
	ns:On("UNIT_SPELLCAST_FAILED", function(_, ...) M:OnFailed(...) end)
	ns:On("UNIT_SPELLCAST_INTERRUPTED", function(_, ...) M:OnFailed(...) end)
	ns:On("UNIT_SPELLCAST_CHANNEL_START", function(...) M:OnPetChannel(...) end)
	ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(...) M:OnPetChannel(...) end)
	ns:On("UNIT_PET", function(_, unit) if unit == "player" then M:OnPetChanged() end end)
	-- WoW Forever's own death events (GUID only); not the combat log.
	ns:On("UNIT_DIED", function(_, guid) M:OnDied(guid) end)
	ns:On("PARTY_KILL", function(_, _, guid) M:OnDied(guid) end)
	ns:On("PLAYER_REGEN_ENABLED", function()
		if M.lockAfterCombat then
			M.lockAfterCombat = nil
			M:ApplyLock()
		end
	end)
	ns:On("PLAYER_ENTERING_WORLD", function()
		M:AnchorList()
		wipe(M.active)
		M.enslaved = nil
		M:Redraw()
	end)
end

-- Out of combat only (Core calls this through RefreshKnown).
function M:OnSpellsChanged()
	if InCombatLockdown() then return end
	for key, b in pairs(self.buttons) do
		local cc = ns.CC_BY_KEY[key]
		b.icon:SetTexture(cc.icon)
		b:SetAttribute("type", "macro")
		local macro = ("/cast [@mouseover,harm,nodead][@focus,harm,nodead][] %s"):format(cc.name)
		if ns.db.mark and key ~= "coil" and key ~= "enslave" then
			macro = macro .. ("\n/tm [@mouseover,harm,nodead][@focus,harm,nodead][] %d"):format(ns.db.markIcon)
		end
		b:SetAttribute("macrotext", macro)
		b.icon:SetDesaturated(not ns.known[key])
		b:SetAlpha(ns.known[key] and 1 or 0.35)
	end
	for key, b in pairs(self.ring) do
		local cc = ns.CC_BY_KEY[key]
		b:SetSpell(cc.name, ("/cast [@mouseover,harm,nodead][@focus,harm,nodead][] %s"):format(cc.name))
		if cc.icon then b.icon:SetTexture(cc.icon) end
	end
	self:UpdateRing()
end

-- Puts the CC list right under the bar (same spot when the bar is hidden).
function M:AnchorList()
	if InCombatLockdown() then return end
	local left, bottom = self.bar:GetLeft(), self.bar:GetBottom()
	if not (left and bottom) then return end
	self.list:ClearAllPoints()
	self.list:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, bottom - 4)
end

function M:ApplyScale()
	if InCombatLockdown() then return end
	self.bar:SetScale(ns.db.scale)
	self.list:SetScale(ns.db.scale)
	self:AnchorList()
end

function M:ApplyLock()
	self.bar.title:SetShown(not ns.db.locked)
	if InCombatLockdown() then
		self.lockAfterCombat = true
		return
	end
	self.bar:EnableMouse(not ns.db.locked)
end

function M:ApplyVisibility()
	if InCombatLockdown() then return end
	self.bar:SetShown(ns.db.show.focus)
	self:AnchorList()
	self:Redraw()
end

function M:ResetPosition()
	ns:RestorePosition(self.bar, "main")
	self:ApplyVisibility()
end

function M:Redraw()
	self.dirty = true
end

local function FocusLine(now)
	if not C.Test(UnitExists, "focus") then
		return "|cff888888No focus - /focus a mob to CC it|r"
	end
	local name = C.Name("focus") or "?"
	local icon = C.RaidIcon("focus")
	local guid = C.GUID("focus")
	if guid then
		for _, e in ipairs(M.active) do
			if e.guid == guid then
				local c = e.cc.color
				return ("Focus: %s%s  |cff%02x%02x%02x%s %s|r"):format(name, MarkText(icon),
					math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), e.cc.name, ns:FormatTime(math.max(0, e.expires - now)))
			end
		end
	end
	if C.Test(UnitIsDeadOrGhost, "focus") then return ("Focus: %s |cff888888(dead)|r"):format(name) end
	if not C.Test(UnitCanAttack, "player", "focus") then return ("Focus: %s"):format(name) end
	if C.Test(UnitAffectingCombat, "focus") then
		return ("Focus: %s%s  |cffff3333FREE|r"):format(name, MarkText(icon))
	end
	return ("Focus: %s%s"):format(name, MarkText(icon))
end

function M:Draw(now)
	if self.bar:IsShown() then self.bar.focus:SetText(FocusLine(now)) end
	local show = ns.db.show.cc and #self.active > 0
	self.list:SetShown(show)
	if not show then return end
	for i = 1, MAX_ROWS do
		local r, e = self.list.rows[i], self.active[i]
		if e then
			local left = math.max(0, e.expires - now)
			local total = math.max(1, e.expires - e.start)
			local c = e.cc.color
			r:SetStatusBarColor(c[1], c[2], c[3], 0.85)
			r:SetValue(left / total)
			r.icon:SetTexture(e.cc.icon)
			local who = e.cc.aoe and "(area)" or e.name
			local seen = (e.seen or e.channel) and "" or " |cffaaaaaa?|r"
			r.text:SetText(("%s  %s%s%s"):format(e.cc.name, who, MarkText(e.icon), seen))
			r.time:SetText(ns:FormatTime(left))
			r:Show()
		else
			r:Hide()
		end
	end
	if self.dirty then
		self.dirty = false
		self.list:SetHeight(math.max(1, math.min(#self.active, MAX_ROWS) * 21))
	end
end

function M:Test()
	local now = GetTime()
	local function add(key, name, dur, icon)
		local cc = ns.CC_BY_KEY[key]
		local e = { cc = cc, name = name, icon = icon, start = now, expires = now + dur, seen = true }
		table.insert(self.active, e)
	end
	add("banish", "Test Felguard", 30, 3)
	add("fear", "Test Scout", 20, nil)
	add("seduce", "Test Mage", 15, 4)
	self:Redraw()
	ns:Print("sample bars shown; they fade on their own")
end
