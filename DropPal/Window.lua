-- The enemy window: target a creature and left-click the minimap button to see what it casts, what it's
-- immune to and what it drops (contents in Enemy.lua). It follows your target from creature to creature.
local _, ns = ...
local W = {}
ns.Window = W

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local GREY = "|cff8c8c8c"
local CLASS = { elite = "Elite ", rareelite = "Rare Elite ", rare = "Rare ", worldboss = "Boss " }

local win
local current = {}   -- { unit, id, why, info }

local function Build()
	local f = ns.Kit.Window({ name = "DropPalEnemyFrame", title = "DropPal", width = 700, height = 520,
		pos = function() return ns.db end })
	f.portrait = f:CreateTexture(nil, "ARTWORK")
	f.portrait:SetSize(44, 44)
	f.portrait:SetPoint("TOPLEFT", 20, -32)
	f.who = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.who:SetPoint("TOPLEFT", f.portrait, "TOPRIGHT", 12, -4)
	f.desc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.desc:SetPoint("TOPLEFT", f.who, "BOTTOMLEFT", 0, -4)
	f.desc:SetTextColor(0.8, 0.8, 0.8)
	f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.hint:SetPoint("TOPRIGHT", -24, -40)
	f.hint:SetJustifyH("RIGHT")
	f.hint:SetText(GREY .. "Hover an ability or item for details.\nShift-click an item to link it.|r")
	local line = f:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.35)
	line:SetPoint("TOPLEFT", 20, -84)
	line:SetSize(660, 1)
	ns.Enemy.Build(f, -96)
	f:Hide()
	return f
end

function W.Paint()
	if not win or not win:IsShown() then return end
	local info = current.info
	if not info then
		win.portrait:SetTexture(nil)
		win.who:SetText("No creature targeted")
		win.who:SetTextColor(1, 0.82, 0)
		win.desc:SetText("Target a creature to see what it casts and drops.")
		for _, r in ipairs(win.enemy.spells) do r:Hide() end
		for _, r in ipairs(win.enemy.drops) do r:Hide() end
		win.enemy:Hide()
		return
	end
	win.enemy:Show()
	if current.unit and UnitExists(current.unit) then SetPortraitTexture(win.portrait, current.unit) end
	win.who:SetText(info.name or "?")
	win.who:SetTextColor(1, 0.82, 0)
	local lvl = info.level and (info.level < 0 and "??" or tostring(info.level)) or "?"
	win.desc:SetText(("Level %s %s%s"):format(lvl, CLASS[info.class or ""] or "", info.ctype or ""))
	ns.Enemy.Paint(win, current)
end

-- read the unit (a creature) into `current`
local function Read(unit)
	local id, why = ns.Enemy.Identify(unit)
	local d = id and ns.Enemy.Get(id)
	local name, level = UnitName(unit), UnitLevel(unit)
	local okC, class = pcall(UnitClassification, unit)
	local okT, ctype = pcall(UnitCreatureType, unit)
	current = { unit = unit, id = id, why = why, info = {
		name = (not Secret(name) and name) or (d and d.name) or "?",
		level = (not Secret(level) and level) or nil,
		class = okC and not Secret(class) and class or nil,
		ctype = okT and not Secret(ctype) and ctype or nil } }
end

local function TargetIsCreature()
	return UnitExists("target") and not UnitIsPlayer("target")
end

function W.Open()
	win = win or Build()
	if TargetIsCreature() then Read("target") end
	win:Show()
	W.Paint()
end

-- left-click: open on your target creature; click again to close
function W.Toggle()
	if win and win:IsShown() then win:Hide(); return end
	W.Open()
end

local queued
local function PaintSoon()
	if queued then return end
	queued = true
	C_Timer.After(0.3, function() queued = nil; W.Paint() end)
end

function W.Init()
	ns.Enemy.onLearn = function(id) if current.id == id then PaintSoon() end end
	ns.Enemy.onKill = function() PaintSoon() end
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_TARGET_CHANGED")
	ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	ev:SetScript("OnEvent", function(_, event)
		if not (win and win:IsShown()) then return end
		if event == "PLAYER_TARGET_CHANGED" then
			if TargetIsCreature() then
				ns.U.Guard("reading your target", Read, "target")
				W.Paint()
			end
		else
			PaintSoon()
		end
	end)
end
