-- Life Tap hint: a Life Tap button that lights up when your mana is low and
-- your health is high enough to tap safely. Click it to cast.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("LifeTap", "lifetap")

local function db() return ns.db.lifetap end
local MANA = C.MANA

local button

-- Heals over time other players put on you. Names come from the game by
-- spell ID (so they match your client's language); the fallback is English.
local HOTS = {
	{ 139, "Renew" }, { 774, "Rejuvenation" }, { 8936, "Regrowth" }, { 33763, "Lifebloom" },
	{ 61295, "Riptide" }, { 5672, "Healing Stream" }, { 20267, "Judgement of Light" },
}
local hotNames
local function HotNames()
	if hotNames then return hotNames end
	hotNames = {}
	for _, h in ipairs(HOTS) do hotNames[C.SpellName(h[1]) or h[2]] = true end
	return hotNames
end


-- "aura" (a known HoT is on you), "ticks" (heals keep landing), or nil.
-- Also returns the HoT's seconds left when it's known.
-- Healing a HoT does in all, from its tooltip ("45 damage over 15 sec",
-- "32 over 12 sec", "... and another 98 over 21 sec").
local hotTotal = {}
function M.ParseHot(text)
	if type(text) ~= "string" or C.IsSecret(text) then return nil end
	text = text:gsub("(%d),(%d%d%d)", "%1%2")
	local total, dur = text:match("(%d+) [%a ]-over (%d+) sec")
	if total then return tonumber(total), tonumber(dur) end
	local per, every, n = text:match("(%d+) [%a ]-every (%d+) sec[^%d]- for (%d+) sec")
	if per then return tonumber(per) * math.floor(tonumber(n) / tonumber(every) + 0.01), tonumber(n) end
end

local hotDur = {}
local function HotTotal(spellId)
	if type(spellId) ~= "number" or C.IsSecret(spellId) then return nil end
	if hotTotal[spellId] == nil then
		local ok, text = pcall(C.SpellText, spellId)
		local total, dur
		-- only heals: a buff whose text heals over time (any class's, Forever's own too)
		if ok and type(text) == "string" and not C.IsSecret(text) and text:lower():find("heal") then
			total, dur = M.ParseHot(text)
		end
		hotTotal[spellId] = total or false
		hotDur[spellId] = dur
	end
	return hotTotal[spellId] or nil, hotDur[spellId]
end

-- Health one Life Tap costs, from its tooltip ("Converts 155 health into
-- 155 mana"); nil if unreadable.
function M:TapCost()
	-- by name first: that's the highest rank you know
	for _, id in ipairs({ C.SpellName(1454) or "Life Tap", 1454 }) do
		local ok, text = pcall(C.SpellText, id)
		if ok and type(text) == "string" and not C.IsSecret(text) then
			local n = tonumber((text:gsub("(%d),(%d%d%d)", "%1%2")):match("(%d+) health"))
			if n then return n end
		end
	end
end

-- Returns "aura" when one is on you, seconds left, and healing still to come
-- (nil when it can't be told).
function M:HotOn(now)
	now = now or GetTime()
	local found, left, coming
	C.ForEachAura("player", "HELPFUL", function(a)
		if a.hidden then return true end
		local total, tdur = HotTotal(a.spellId)
		if a.name and (HotNames()[a.name] or total) then
			found = "aura"
			if type(a.expires) == "number" and a.expires > now then
				local l = a.expires - now
				left = math.max(left or 0, l)
				local dur = (type(a.duration) == "number" and a.duration > 0 and a.duration) or tdur
				if total and dur then coming = (coming or 0) + total * math.min(1, l / dur) end
			end
		end
	end)
	if found then return found, left, coming end
	-- (heals landing on you can't count: your own Siphon Life and Drain
	-- Life heal you too, and the game hides whose heal it was)
end

function M:Apply()
	if InCombatLockdown() or not button then return end
	local spell = C.SpellName(1454) or "Life Tap"
	button:SetSpell(spell)
	button:SetShown(db().show and C.KnownByName(spell))
end

-- true when it's a good moment to tap, nil when it can't tell
function M:Wanted()
	local mana = C.Pct(UnitPower, UnitPowerMax, "player", MANA)
	local hp = C.Pct(UnitHealth, UnitHealthMax, "player")
	if not mana or not hp then return nil end
	return mana < (db().mana or 40) and hp > (db().health or 60)
end

function M:Update()
	if not button or not button:IsShown() then return end
	local hot, left, coming
	if db().hot ~= false then hot, left, coming = self:HotOn() end
	local bright = self:Wanted() == true
	if hot then
		-- a heal is coming in anyway: tap unless mana is already (nearly) full
		local mana = C.Pct(UnitPower, UnitPowerMax, "player", MANA)
		bright = not mana or mana < 95
	end
	button:SetBright(bright)
	local cost = self:TapCost()
	self.free = coming and cost and coming >= cost or false
	button.hot:SetText(hot and ((self.free and "FREE TAP" or "HoT") .. (coming and (" +" .. math.floor(coming)) or "")
		.. (left and left < 60 and ("\n%ds"):format(math.floor(left)) or "")) or "")
	self.hotState, self.coming, self.cost = hot, coming, cost
	self:DrawBar(hot or bright, coming, cost)
end

---------------------------------------------------------------------------
-- The "can I tap" band on your own health bar: red = the health a Life Tap
-- takes, off the end of your health; green = what your HoTs will still
-- heal, past it. Green reaching past the red = the tap costs you nothing.
-- Works even if the game hides your health: the game fills the bars.
---------------------------------------------------------------------------

local band

local function Path(t, ...)
	for i = 1, select("#", ...) do
		if type(t) ~= "table" then return nil end
		t = t[(select(i, ...))]
	end
	return type(t) == "table" and t or nil
end

local function PlayerHealthBar()
	local c = {
		Path(_G, "PlayerFrameHealthBar"),
		Path(PlayerFrame, "healthbar"),
		Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain", "HealthBarsContainer", "HealthBar"),
		Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain", "HealthBarArea", "HealthBar"),
	}
	for i = 1, 4 do
		if c[i] and c[i].GetLeft then return c[i] end
	end
end

local function Rect(region)
	local ok, l, b, w, h = pcall(function() return region:GetLeft(), region:GetBottom(), region:GetWidth(), region:GetHeight() end)
	if not ok or C.IsSecret(l, b, w, h) or not (l and b and w and h) or w <= 0 then return nil end
	local sc = (region:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	return l * sc, b * sc, w * sc, h * sc
end

local function Bar(parent, r, g, b, reverse)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetStatusBarColor(r, g, b, 0.85)
	if reverse and bar.SetReverseFill then bar:SetReverseFill(true) end
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	C.Shade(fill, r, g, b, 0.85)
	-- a thin dark edge where it meets your health
	if fill then
		local edge = bar:CreateTexture(nil, "OVERLAY")
		edge:SetColorTexture(0, 0, 0, 0.7)
		edge:SetPoint("TOP" .. (reverse and "RIGHT" or "LEFT"), fill, "TOP" .. (reverse and "RIGHT" or "LEFT"))
		edge:SetPoint("BOTTOM" .. (reverse and "RIGHT" or "LEFT"), fill, "BOTTOM" .. (reverse and "RIGHT" or "LEFT"))
		edge:SetWidth(1)
	end
	return bar
end

local function BuildBand()
	band = CreateFrame("Frame", "WarlockPalTapBand", UIParent)
	band:SetFrameStrata("MEDIUM")
	band:SetFrameLevel(50)
	band:SetSize(120, 12)
	if band.SetClipsChildren then band:SetClipsChildren(true) end
	band.hp = CreateFrame("StatusBar", nil, band)
	band.hp:SetAllPoints(band)
	band.hp:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	band.hp:SetStatusBarColor(0, 0, 0, 0)
	local fill = band.hp.GetStatusBarTexture and band.hp:GetStatusBarTexture()
	band.cost = Bar(band, 1, 0.2, 0.2, true)
	band.cost:SetPoint("RIGHT", fill or band, "RIGHT", 0, 0)
	band.heal = Bar(band, 0.3, 1, 0.3, false)
	band.heal:SetPoint("LEFT", fill or band, "RIGHT", 0, 0)
	band.heal:SetFrameLevel(band.cost:GetFrameLevel() + 1)
	band:Hide()
	M.band = band
end

-- Lays the band over your health bar (by coordinates, never anchored to it).
function M:PlaceBand()
	if not band then return end
	local hb = PlayerHealthBar()
	local l, b, w, h
	if hb then l, b, w, h = Rect(hb) end
	if not l then band.placed = false return end
	band:ClearAllPoints()
	band:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
	band:SetSize(w, h)
	band.placed = true
end

function M:DrawBar(want, coming, cost)
	if not band then return end
	if db().band == false or not want or not band.placed or not (cost or coming) then
		band:Hide()
		return
	end
	local w, h = band:GetWidth(), band:GetHeight()
	local ok = pcall(function()
		local maxHp = UnitHealthMax("player")
		band.hp:SetMinMaxValues(0, maxHp)
		band.hp:SetValue(UnitHealth("player"))
		band.cost:SetSize(w, h)
		band.cost:SetMinMaxValues(0, maxHp)
		band.cost:SetValue(cost or 0)
		band.heal:SetSize(w, h)
		band.heal:SetMinMaxValues(0, maxHp)
		band.heal:SetValue(coming or 0)
	end)
	band.cost:SetShown(cost and true or false)
	band.heal:SetShown(coming and true or false)
	band:SetShown(ok)
end

function M:Init()
	button = ns:SpellButton("WarlockPalLifeTap", UIParent, (ns.Dock and ns.Dock:Btn("lifetap")) or 36)
	ns:Movable(button, "lifetap", { "CENTER", "CENTER", 60, -170 })
	button.hot = button:CreateFontString(nil, "OVERLAY", "GameFontGreen")
	button.hot:SetPoint("BOTTOM", button, "TOP", 0, 2)
	BuildBand()
	self:PlaceBand()
	ns:On("PLAYER_ENTERING_WORLD", function() M:PlaceBand() end)
	if C_Timer.NewTicker then C_Timer.NewTicker(2, function() M:PlaceBand() end) end
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Click: " .. (self.spell or "Life Tap"))
		GameTooltip:AddLine(("Lights up below %d%% mana while above %d%% health."):format(db().mana or 40, db().health or 60), 0.8, 0.8, 0.8, true)
		if db().hot ~= false then
			GameTooltip:AddLine("Also lights up (\"HoT\" above it) while a heal over time is ticking on you.", 0.4, 1, 0.4, true)
		end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ns:On("PLAYER_REGEN_ENABLED", function() M:Apply() end)
	ns:On("SPELLS_CHANGED", function() M:Apply() end)
	self:Apply()
end

ns.Shell:AddPage({
	key = "lifetap", label = "Life Tap", tool = true, order = 70,
	short = "lights up when it's safe to Life Tap",
	desc = "A Life Tap button that glows when your mana is low and your health is high enough, or when a heal over time is ticking on you. Your own health bar then shows the tap (red) and what your HoTs will still heal (green). On Forever, Life Tap scales with Spirit.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the Life Tap button", x, y, function() return db().show end, function(v) db().show = v; M:Apply() end, nil, true)
		y = y - 32
		ui.Label(f, "Light up below", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local m = ui.NumberBox(f, 36, function() return db().mana or 40 end, function(v) db().mana = math.max(1, math.min(99, v)) end)
		m:SetPoint("TOPLEFT", x + 120, y)
		ui.Note(f, "% mana", x + 162, y - 4, 100)
		y = y - 28
		ui.Label(f, "while above", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local h = ui.NumberBox(f, 36, function() return db().health or 60 end, function(v) db().health = math.max(1, math.min(99, v)) end)
		h:SetPoint("TOPLEFT", x + 120, y)
		ui.Note(f, "% health", x + 162, y - 4, 100)
		y = y - 32
		ui.Check(f, "Show the tap on my health bar", x, y + 0, function() return db().band ~= false end,
			function(v) db().band = v end,
			"On your own health bar, while the button is lit: red = the health a Life Tap takes, green = what your HoTs will still heal. Green past the red = a free tap.")
		y = y - 26
		ui.Check(f, "Light up while a heal over time is on me", x, y, function() return db().hot ~= false end,
			function(v) db().hot = v end,
			"Renew, Rejuvenation, Regrowth, or any buff whose tooltip heals you over time. "
			.. "The button then shows \"HoT\" and lights up unless your mana is nearly full: the heal pays back the tap.")
		y = y - 36
		ui.Note(f, "Drag the button (when frames are unlocked) to move it. If the game hides your mana or health from addons "
			.. "in combat, it stays dim then.", x, y, 440)
	end,
})
