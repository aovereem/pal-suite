local ADDON, ns = ...
local C = ns.C

ns.defaults = {
	locked = false,
	scale = 1,
	sound = true,
	tooltip = true,       -- item scores on tooltips
	profile = "auto",     -- auto | affliction | demonology | destruction | leveling | pvp
	hitCap = 16,          -- % spell hit from gear that stops being worth anything
	mark = false,         -- put a raid icon on what you CC
	markIcon = 3,         -- 3 = purple diamond
	levelingAdjust = true, -- below max level: wand DPS, Stamina, Spirit count more
	weights = {},         -- profile -> stat -> value, overrides ns.PROFILES
	ccDuration = {},      -- spell ID -> seconds, learned from the real debuff
	show = { focus = true, cc = true },
	pos = {},
	tools = {},           -- tool key -> false when switched off (Shell.lua)
	page = "general",     -- last page open in the options window
	dots = { numbers = true, sound = false, ownBar = false, split = false,
		learned = {}, colors = {}, seen = {}, immune = {}, shadowburn = true },
	shards = { counter = true, gather = true, low = 5, max = 0 },
	procs = { icon = true, text = true, sound = true },
	tracker = { show = true, warn = 3 },
	reminders = { on = true, checks = {}, before = 60 },
	trade = { show = true },
	channel = { on = true, alpha = 0.8, thick = 2 },
	cooldowns = { show = true, always = false, size = 32, spells = {}, lens = {} },
	pet = { show = true, alertDead = true, alertLow = true, low = 35 },
	lifetap = { show = true, mana = 40, health = 60 },
	ticks = { show = true, stick = true, fsr = true, spark = true, text = true, hideFull = true, combat = false, sound = false, height = 6, width = 150 },
	panic = { usePlayer = true, usePet = true, player = 35, pet = 30, idle = true, alert = true, size = 44 },
	round = true,
	art = true,           -- WarlockPal's own drawn art (Art\*.tga); off = plain circles
	dock = { on = true, style = "ring", gauge = true, btn = 30, panel = true, alerts = true, items = {} },
	sheet = { replace = true, bis = true, tab = "char" },
	summon = { show = true, close = true, layout = "ring", size = 36, scale = 1, hide = {} },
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

function ns:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff9482c9WarlockPal|r: " .. tostring(msg))
end

---------------------------------------------------------------------------
-- Modules and events
---------------------------------------------------------------------------

ns.modules = {}

-- tool: the Shell page key that switches this module on/off (nil = always on).
function ns:NewModule(name, tool)
	local m = { name = name, tool = tool }
	ns.modules[#ns.modules + 1] = m
	ns[name] = m
	return m
end

local eventFrame = CreateFrame("Frame")
local handlers = {}

-- Events are registered with pcall: an event this client doesn't have
-- (e.g. UNIT_DIED elsewhere) is skipped instead of erroring.
function ns:On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		pcall(eventFrame.RegisterEvent, eventFrame, event)
	end
	table.insert(handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event]) do
		local ok, err = pcall(fn, event, ...)
		if not ok then ns:Report(event, err) end
	end
end)

-- When the game blocks something this addon did, say exactly what in chat
-- (the game's own box doesn't).
local function Blocked(_, addon, what)
	if addon == ADDON then
		ns:Print(("the game blocked %s%s"):format(tostring(what),
			InCombatLockdown() and " (in combat)" or ""))
	end
end
ns:On("ADDON_ACTION_BLOCKED", Blocked)
ns:On("ADDON_ACTION_FORBIDDEN", Blocked)

local reported = {}

-- Prints an error once per `where`, so a broken module doesn't spam chat.
function ns:Report(where, err)
	if reported[where] then return end
	reported[where] = true
	ns:Print(("%s error (shown once): %s"):format(where, tostring(err)))
end

function ns:FormatTime(sec)
	if not sec then return "" end
	local floor = math.floor
	if sec >= 60 then return ("%d:%02d"):format(floor(sec / 60), floor(sec % 60)) end
	if sec < 10 then return ("%.1f"):format(sec) end
	return ("%d"):format(floor(sec))
end

function ns:ApplyBackdrop(frame)
	if not frame.SetBackdrop then return end
	frame:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(0, 0, 0, 0.6)
	frame:SetBackdropBorderColor(0.58, 0.51, 0.79, 0.7)
end

function ns:SavePosition(frame, key)
	local point, _, relPoint, x, y = frame:GetPoint()
	ns.db.pos[key] = { point, relPoint, x, y }
	if frame.SetUserPlaced then frame:SetUserPlaced(false) end
end

local DEFAULT_POS = {
	main = { "TOP", "CENTER", -320, 60 },
}

-- def: { point, relPoint, x, y } used until the frame is moved.
ns.placed = {} -- key -> { frame, def }, so the dock can hand frames back

function ns:RestorePosition(frame, key, def, own)
	ns.placed[key] = { frame, def }
	if not own and ns.Dock and ns.Dock:Holds(key) then return ns.Dock:Place(frame, key) end
	local p = ns.db.pos[key] or def or DEFAULT_POS[key]
	frame:ClearAllPoints()
	frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

---------------------------------------------------------------------------
-- Round buttons (db.round): icons clipped to a circle with a thin purple rim,
-- a round highlight and a soft round glow instead of the square action-bar
-- look. The circle is the game's own round mask texture.
---------------------------------------------------------------------------

ns.CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Clips a texture to a circle (the mask lives on the texture's own frame).
-- anchor: the region the circle covers (default the texture itself).
function ns:Mask(tex, anchor)
	if not (tex and tex.AddMaskTexture) then return end
	local owner = tex.GetParent and tex:GetParent()
	if not (owner and owner.CreateMaskTexture) then return end
	local ok, m = pcall(owner.CreateMaskTexture, owner)
	if not ok or not m then return end
	m:SetTexture(ns.CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	m:SetAllPoints(anchor or tex)
	tex:AddMaskTexture(m)
	return m
end

-- WarlockPal's own drawn textures (Art folder). nil when db.art is off, so
-- callers fall back to plain circles. New files need a full game restart.
ns.ART = "Interface\\AddOns\\WarlockPal\\Art\\"
ns.FEL = { 0.45, 1, 0.25 } -- fel green accents (runes, hover, summoning circle)
function ns:Art(name)
	if ns.db and ns.db.art == false then return nil end
	return ns.ART .. name
end

function ns:Roundify(b, icon)
	if b.round or ns.db.round == false then return end
	b.round = true
	icon = icon or b.icon
	if icon then
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		ns:Mask(icon, b)
	end
	local art = ns:Art("btn_ring")
	local rim
	if art then
		-- a thin matte shadow-purple ring over the icon's edge (the art is
		-- coloured), plus a soft inner shadow so the icon sits in it
		local shade = b:CreateTexture(nil, "ARTWORK", nil, 7) -- (under any text)
		shade:SetTexture(ns:Art("btn_shade"))
		shade:SetAllPoints(b)
		b.shade = shade
		rim = b:CreateTexture(nil, "OVERLAY", nil, 6)
		rim:SetTexture(art)
		rim:SetVertexColor(1, 1, 1, 1)
	else
		rim = b:CreateTexture(nil, "BACKGROUND", nil, 1)
		rim:SetTexture(ns.CIRCLE)
		rim:SetVertexColor(0.22, 0.16, 0.3, 1)
	end
	rim:SetPoint("TOPLEFT", -1.5, 1.5)
	rim:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
	b.rim = rim
	local hl = b.GetHighlightTexture and b:GetHighlightTexture()
	if hl then
		if art then
			hl:SetTexture(ns:Art("btn_hover"))
			hl:SetBlendMode("ADD")
			hl:SetVertexColor(0.5, 1, 0.35, 0.3) -- a fel-green flicker
		else
			hl:SetTexture(ns.CIRCLE)
			hl:SetVertexColor(1, 1, 1, 0.15)
		end
		hl:ClearAllPoints()
		hl:SetAllPoints(b)
	end
	if b.glow then
		-- "lit": the rim itself turns colour (a ring the rim's size drawn over
		-- it), not a halo round the button
		if art then
			b.glow:SetTexture(ns:Art("btn_lit"))
			b.glow:SetDrawLayer("OVERLAY", 7)
		else
			b.glow:SetTexture(ns.CIRCLE)
			b.glow:SetDrawLayer("BACKGROUND", 2)
		end
		b.glow:SetBlendMode("BLEND")
		b.glow:ClearAllPoints()
		b.glow:SetPoint("TOPLEFT", -1.5, 1.5)
		b.glow:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
		b.glow:SetAlpha(1)
		b.glow:SetVertexColor(1, 0.82, 0.25)
	end
	if b.border then b.border:Hide() end
end

-- Dragging a frame that sits in the dock moves the whole dock instead.
function ns:StartDrag(frame, key)
	if ns.Dock and ns.Dock:Holds(key) and ns.Dock.frame then
		ns.Dock.dragging = ns.Kit.BeginMove(ns.Dock.frame)
	else
		ns.Kit.BeginMove(frame)
	end
end

function ns:StopDrag(frame, key)
	if ns.Dock and ns.Dock.dragging then
		ns.Dock.dragging = false
		ns.Kit.EndMove(ns.Dock.frame, function(f) ns:SavePosition(f, "dock") end)
	else
		ns.Kit.EndMove(frame, function(f) ns:SavePosition(f, key) end)
	end
end

-- Makes a frame draggable (while frames are unlocked and out of combat) and
-- remembers where it was left.
function ns:Movable(frame, key, def)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self)
		if not ns.db.locked and not InCombatLockdown() then ns:StartDrag(self, key) end
	end)
	frame:SetScript("OnDragStop", function(self) ns:StopDrag(self, key) end)
	ns:RestorePosition(frame, key, def)
end

-- A clickable spell icon (secure: works in combat). Its macro can only be
-- changed out of combat; show it dim or bright with SetAlpha, which is
-- allowed any time.
function ns:SpellButton(name, parent, size)
	local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	b:SetSize(size, size)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "macro")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b.glow = b:CreateTexture(nil, "OVERLAY")
	b.glow:SetPoint("TOPLEFT", -size * 0.35, size * 0.35)
	b.glow:SetPoint("BOTTOMRIGHT", size * 0.35, -size * 0.35)
	b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	b.glow:SetBlendMode("ADD")
	b.glow:Hide()
	ns:Roundify(b)
	-- out of combat only
	function b:SetSpell(spellName, macro)
		if InCombatLockdown() then return end
		self.spell = spellName
		self:SetAttribute("macrotext", macro or ("/cast " .. spellName))
		self.icon:SetTexture(spellName and C.SpellIcon(spellName) or nil)
	end
	function b:SetBright(on)
		self:SetAlpha(on and 1 or (ns.db.dimAlpha or 0.3))
		self.glow:SetShown(on)
	end
	return b
end

-- Best rank of a spell whose name starts with prefix ("Create Healthstone"
-- has a name per rank), or nil when not in the spellbook.
function ns:BookSpell(prefix)
	local found
	C.ForEachBookSpell(function(name)
		if name and not C.IsSecret(name) and name:sub(1, #prefix) == prefix then found = name end
	end)
	return found
end

---------------------------------------------------------------------------
-- Known spells (refreshed when the spellbook changes, out of combat only:
-- spell data can be hidden in combat and the cast buttons can't change then)
---------------------------------------------------------------------------

ns.known = {}

function ns:RefreshKnown()
	local k = {}
	for _, cc in ipairs(ns.CC) do
		if cc.pet then
			k[cc.key] = C.KnownByName(cc.name)
			for id in pairs(cc.ranks) do
				if C.KnownByID(id) then k[cc.key] = true end
			end
		else
			k[cc.key] = C.KnownByName(cc.name)
		end
	end
	ns.known = k
	for _, m in ipairs(ns.modules) do
		if m.loaded and m.OnSpellsChanged then
			local ok, err = pcall(m.OnSpellsChanged, m)
			if not ok then ns:Report(m.name, err) end
		end
	end
end

local refreshTimer, refreshAfterCombat

function ns:QueueRefresh()
	if InCombatLockdown() then
		refreshAfterCombat = true
		return
	end
	if refreshTimer then return end
	refreshTimer = true
	C_Timer.After(0.5, function()
		refreshTimer = nil
		if InCombatLockdown() then
			refreshAfterCombat = true
		else
			ns:RefreshKnown()
		end
	end)
end

ns:On("PLAYER_REGEN_ENABLED", function()
	if refreshAfterCombat then
		refreshAfterCombat = false
		ns:QueueRefresh()
	end
end)

---------------------------------------------------------------------------
-- Big center-screen alerts
---------------------------------------------------------------------------

local alert, lastAlert = nil, {}

local function CreateAlertFrame()
	alert = CreateFrame("Frame", "WarlockPalAlert", UIParent)
	alert:SetSize(700, 50)
	alert:SetPoint("TOP", 0, -150)
	alert:SetFrameStrata("HIGH")
	ns.alertFrame = alert
	alert.text = alert:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	alert.text:SetPoint("CENTER")
	alert:Hide()
	alert:SetScript("OnUpdate", function(self, elapsed)
		self.t = self.t + elapsed
		if self.t > 2 then
			local a = 1 - (self.t - 2) / 0.8
			if a <= 0 then self:Hide() else self:SetAlpha(a) end
		end
	end)
end

-- Shows text in the middle of the screen, at most once per `throttle`
-- seconds for the same key.
function ns:Alert(key, text, r, g, b, sound, throttle)
	local now = GetTime()
	if lastAlert[key] and now - lastAlert[key] < (throttle or 1.5) then return end
	lastAlert[key] = now
	alert.text:SetText(text)
	alert.text:SetTextColor(r or 1, g or 0.82, b or 0)
	alert.t = 0
	alert:SetAlpha(1)
	alert:Show()
	if sound and ns.db.sound then
		PlaySound((SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
	end
end

---------------------------------------------------------------------------
-- Update loop
---------------------------------------------------------------------------

local function StartTicker()
	local ticker = CreateFrame("Frame")
	local acc = 0
	ticker:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + elapsed
		if acc < 0.1 then return end
		acc = 0
		local now = GetTime()
		for _, m in ipairs(ns.modules) do
			if m.loaded and m.Update then
				local ok, err = pcall(m.Update, m, now)
				if not ok then ns:Report(m.name, err) end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

local function Help()
	ns:Print("commands:")
	print("  /wlp lock | unlock - lock or move the frame")
	print("  /wlp scale 0.8 - resize")
	print("  /wlp sound - toggle alert sound")
	print("  /wlp show focus|cc - toggle the focus bar or the CC list")
	print("  /wlp mark - toggle putting a raid icon on what you CC (/wlp mark 1-8 picks it)")
	print("  /wlp tooltip - toggle item scores on tooltips")
	print("  /wlp profile auto|aff|demo|destro|leveling|pvp - stat weight profile")
	print("  /wlp leveling - toggle the below-max-level adjustments (wand, Stamina, Spirit)")
	print("  /wlp weights - show the current weights")
	print("  /wlp weight <stat> <value> - change one (/wlp weight reset to undo all)")
	print("  /wlp hitcap 16 - % spell hit from gear after which hit is worth nothing")
	print("  /wlp test - show sample CC bars")
	print("  /wlp reset - reset the frame position")
	print("  Keybinds: Esc > Key Bindings > AddOns > WarlockPal (Fear/Banish/Subjugate/Seduce/Coil focus)")
end

local function Slash(input)
	local cmd, arg = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	local db = ns.db
	local cct = ns.CCT.loaded and ns.CCT or nil
	local needCC = { lock = 1, unlock = 1, scale = 1, show = 1, mark = 1, test = 1, reset = 1 }
	if needCC[cmd] and not cct then
		return ns:Print("the Crowd control tool is off - turn it on in the options (click the minimap button)")
	end
	if cmd == "lock" or cmd == "unlock" then
		db.locked = (cmd == "lock")
		cct:ApplyLock()
		ns:Print(db.locked and "locked" or "unlocked - drag the bar to move it")
	elseif cmd == "scale" and tonumber(arg) then
		if InCombatLockdown() then return ns:Print("can't resize in combat") end
		db.scale = math.min(2, math.max(0.5, tonumber(arg)))
		cct:ApplyScale()
	elseif cmd == "sound" then
		db.sound = not db.sound
		ns:Print("sound " .. (db.sound and "on" or "off"))
	elseif cmd == "show" and (arg == "focus" or arg == "cc") then
		if InCombatLockdown() then return ns:Print("can't change that in combat") end
		db.show[arg] = not db.show[arg]
		cct:ApplyVisibility()
		ns:Print(("%s %s"):format(arg, db.show[arg] and "shown" or "hidden"))
	elseif cmd == "mark" then
		local n = tonumber(arg)
		if n and n >= 1 and n <= 8 then
			db.mark, db.markIcon = true, n
		else
			db.mark = not db.mark
		end
		ns:Print("raid icon on CC: " .. (db.mark and ("on (icon " .. db.markIcon .. ")") or "off"))
	elseif cmd == "tooltip" then
		db.tooltip = not db.tooltip
		ns:Print("tooltip scores " .. (db.tooltip and "on" or "off"))
	elseif cmd == "profile" then
		local p = ns.PROFILE_ALIASES[arg]
		if not p then return ns:Print("profiles: auto, aff, demo, destro, leveling, pvp") end
		db.profile = p
		if ns.Weights then ns.Weights:Changed() end
		ns:Print("profile: " .. (p == "auto" and ("auto (now " .. ns.Weights:ProfileLabel() .. ")") or ns.PROFILES[p].label))
	elseif cmd == "leveling" then
		db.levelingAdjust = (db.levelingAdjust == false)
		ns.Weights:Changed()
		ns:Print("leveling adjustments below max level: " .. (db.levelingAdjust and "on" or "off"))
	elseif cmd == "weights" then
		ns.Weights:PrintWeights()
	elseif cmd == "weight" then
		ns.Weights:SetWeight(arg)
	elseif cmd == "hitcap" and tonumber(arg) then
		db.hitCap = tonumber(arg)
		ns.Weights:Changed()
		ns:Print(("hit cap %g%%"):format(db.hitCap))
	elseif cmd == "test" then
		cct:Test()
	elseif cmd == "reset" then
		if InCombatLockdown() then return ns:Print("can't move frames in combat") end
		wipe(db.pos)
		cct:ResetPosition()
	elseif cmd == "help" then
		Help()
	else
		ns.Shell:Toggle()
	end
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

BINDING_HEADER_WARLOCKPAL = "WarlockPal"
_G["BINDING_NAME_CLICK WarlockPalCast_fear:LeftButton"] = "Fear mouseover / focus / target"
_G["BINDING_NAME_CLICK WarlockPalCast_banish:LeftButton"] = "Banish mouseover / focus / target"
_G["BINDING_NAME_CLICK WarlockPalRing_banish:LeftButton"] = "Banish (dock ring button)"
_G["BINDING_NAME_CLICK WarlockPalRing_enslave:LeftButton"] = "Subjugate Demon (dock ring button)"
_G["BINDING_NAME_CLICK WarlockPalCast_enslave:LeftButton"] = "Subjugate Demon mouseover / focus / target"
_G["BINDING_NAME_CLICK WarlockPalCast_seduce:LeftButton"] = "Seduction on mouseover / focus / target"
_G["BINDING_NAME_CLICK WarlockPalCast_coil:LeftButton"] = "Death Coil mouseover / focus / target"
_G["BINDING_NAME_CLICK WarlockPalSummon:LeftButton"] = "Open / close the summon dial"
_G["BINDING_NAME_CLICK WarlockPalSummon:RightButton"] = "Summon your last demon"
_G["BINDING_NAME_CLICK WarlockPalSacrifice:Keybind"] = "Sacrifice panic button (Voidwalker)"

ns:On("ADDON_LOADED", function(_, name)
	if name ~= ADDON then return end
	WarlockPalDB = WarlockPalDB or {}
	FillDefaults(WarlockPalDB, ns.defaults)
	ns.db = WarlockPalDB
end)

ns:On("PLAYER_LOGIN", function()
	local _, class = UnitClass("player")
	if class ~= "WARLOCK" then return end

	ns:ResolveNames()
	CreateAlertFrame()
	ns.Shell:SnapshotTools()
	for _, m in ipairs(ns.modules) do
		if not m.tool or ns.Shell:ToolOn(m.tool) then
			local ok, err = true, nil
			if m.Init then ok, err = pcall(m.Init, m) end
			if ok then m.loaded = true else ns:Report(m.name .. " setup", err) end
		end
	end
	ns:RefreshKnown()
	StartTicker()

	ns:On("SPELLS_CHANGED", function() ns:QueueRefresh() end)
	ns:On("UNIT_PET", function(_, unit) if unit == "player" then ns:QueueRefresh() end end)

	SLASH_WARLOCKPAL1 = "/wlp"
	SLASH_WARLOCKPAL2 = "/warlockpal"
	SlashCmdList.WARLOCKPAL = Slash
	ns:Print("loaded. Click the WarlockPal minimap button for options and tools.")
end)
