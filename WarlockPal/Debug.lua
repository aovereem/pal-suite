-- Debug page: what the game lets addons see right now, plus a short log of
-- recent happenings. Meant for a screenshot when something doesn't work
-- (dungeons and combat hide different things on WoW Forever).
local _, ns = ...
local C = ns.C

local D = {}
ns.Debug = D
local LOG_MAX = 14
D.log = {}

local function IsSecret(v) return C.IsSecret(v) end

-- "secret", "nil", "error", or the value as text.
local function Show(ok, v)
	if not ok then return "|cffff6060error|r" end
	if v == nil then return "|cff888888nil|r" end
	if IsSecret(v) then return "|cffffd060secret|r" end
	return tostring(v)
end

local function Call(fn, ...)
	if type(fn) ~= "function" then return "|cff888888missing|r" end
	return Show(pcall(fn, ...))
end

function D:Log(text)
	local t = GetTime and GetTime() or 0
	table.insert(self.log, 1, ("%.1f  %s"):format(t % 1000, text))
	while #self.log > LOG_MAX do table.remove(self.log) end
end

-- Logged all the time (cheap): whether combat numbers are readable, and
-- which key each DoT cast was filed under.
ns:On("UNIT_COMBAT", function(_, unit, action, _, amount, school)
	if unit ~= "target" then return end
	local now = GetTime()
	if type(action) == "string" and not IsSecret(action) and action ~= "WOUND" then
		D:Log(("target: %s (school %s)"):format(action, Show(true, school)))
		return
	end
	if D.lastCombatLog and now - D.lastCombatLog < 2 then return end
	D.lastCombatLog = now
	D:Log(("hit on target: action %s, amount %s, school %s"):format(Show(true, action), Show(true, amount), Show(true, school)))
end)
ns:On("PLAYER_TARGET_CHANGED", function()
	local key = ns.Dots and ns.Dots.Key and ns.Dots:Key("target")
	D:Log(("target changed: GUID %s, filed as %s"):format(Call(UnitGUID, "target"), tostring(key)))
end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(_, token)
	local key = "plate:" .. tostring(token)
	if ns.Dots and ns.Dots.recent and ns.Dots.recent[key] then D:Log("nameplate gone, dropped its DoTs: " .. tostring(token)) end
end)
ns:On("PLAYER_REGEN_DISABLED", function() D:Log("combat started") end)
ns:On("PLAYER_REGEN_ENABLED", function() D:Log("combat ended") end)
ns:On("ZONE_CHANGED_NEW_AREA", function()
	local ok, name, kind = pcall(GetInstanceInfo)
	D:Log(("zone: %s (%s)"):format(Show(ok, name), Show(ok, kind)))
end)
local report = ns.Report
function ns:Report(where, err)
	D:Log("|cffff6060error|r " .. tostring(where) .. ": " .. tostring(err))
	return report(self, where, err)
end

-- The live readout.
function D:Probe()
	local L = {}
	local function add(s) L[#L + 1] = s end
	local ok, zone, kind = pcall(GetInstanceInfo)
	add(("Zone: %s (%s)   in combat: %s   group: %s"):format(Show(ok, zone), Show(ok, kind),
		Call(InCombatLockdown), Call(GetNumGroupMembers)))
	if not C.Test(UnitExists, "target") then
		add("Target: none - target a mob to see what's readable on it")
	else
		add(("Target: name %s, GUID %s, filed as %s"):format(Call(UnitName, "target"), Call(UnitGUID, "target"),
			tostring(ns.Dots and ns.Dots.Key and ns.Dots:Key("target"))))
		add(("  health %s / %s, dead %s, attackable %s"):format(Call(UnitHealth, "target"), Call(UnitHealthMax, "target"),
			Call(UnitIsDead, "target"), Call(UnitCanAttack, "player", "target")))
		local n, hidden, names = 0, false, {}
		C.ForEachAura("target", "HARMFUL|PLAYER", function(a)
			if a.hidden then hidden = true return true end
			n = n + 1
			names[#names + 1] = tostring(a.name)
		end)
		add(("  your debuffs: %s"):format(hidden and "|cffffd060hidden|r" or (n .. (n > 0 and (" (" .. table.concat(names, ", ") .. ")") or ""))))
	end
	local nb, bh, bnames = 0, false, {}
	C.ForEachAura("player", "HELPFUL", function(a)
		if a.hidden then bh = true return true end
		nb = nb + 1
		if #bnames < 6 then bnames[#bnames + 1] = tostring(a.name) end
	end)
	add(("Your buffs: %s"):format(bh and "|cffffd060hidden|r" or (nb .. (nb > 0 and (" (" .. table.concat(bnames, ", ") .. ")") or ""))))
	local lt = ns.LifeTap
	if lt and lt.loaded then
		add(("Life Tap: HoT %s, healing coming %s, tap costs %s"):format(tostring(lt.hotState or "none"),
			tostring(lt.coming and math.floor(lt.coming) or "?"), tostring(lt.cost or "?")))
	end
	local plates, tokens, bars = 0, 0, 0
	if C_NamePlate and C_NamePlate.GetNamePlates then
		local okP, list = pcall(C_NamePlate.GetNamePlates)
		if okP and type(list) == "table" then
			for _, p in ipairs(list) do
				plates = plates + 1
				local t = p.namePlateUnitToken
				if type(t) == "string" and not IsSecret(t) then tokens = tokens + 1 end
				local uf = type(p.UnitFrame) == "table" and p.UnitFrame
				if uf and (uf.healthBar or uf.HealthBar or (type(uf.HealthBarsContainer) == "table" and uf.HealthBarsContainer.healthBar)) then
					bars = bars + 1
				end
			end
		end
	end
	local tp = C_NamePlate and C_NamePlate.GetNamePlateForUnit and Call(C_NamePlate.GetNamePlateForUnit, "target")
	local byToken = ns.Dots and ns.Dots.PlateUnits and #ns.Dots:PlateUnits() or 0
	add(("Nameplates: %d shown, %d with a readable unit (%d by token), %d with a health bar; target's plate: %s"):format(plates, tokens, byToken, bars,
		tp and (tp:find("table") and "found" or tp) or "n/a"))
	local corr = C.SpellName(172) or "Corruption"
	local okT, text = pcall(C.SpellText, 172)
	add(("Spell tooltips: %s"):format(okT and type(text) == "string" and not IsSecret(text) and text ~= "" and "readable"
		or "|cffff6060not readable|r"))
	if ns.Dots and ns.Dots.MeterTotals then
		local totals, why = ns.Dots.MeterTotals()
		local n = 0
		for _ in pairs(totals or {}) do n = n + 1 end
		add(("Damage meter: %s"):format(totals and (n .. " spells readable") or ("|cffffd060" .. tostring(why) .. "|r")))
	end
	if ns.Dots and ns.Dots.onUnit then
		local mobs = 0
		for _ in pairs(ns.Dots.onUnit) do mobs = mobs + 1 end
		local st = ns.Dots.status or {}
		add(("WarlockPal: DoTs tracked on %d mob(s); %d DoT casts seen; last spell %s"):format(mobs, st.casts or 0,
			tostring(st.lastSpell or "none")))
	end
	add(" ")
	add("|cffffd100Recent|r (newest first)")
	for _, l in ipairs(self.log) do add(l) end
	return table.concat(L, "\n")
end

ns.Shell:AddPage({
	key = "debug", label = "Troubleshooting", order = 99,
	desc = "What the game lets addons see right now. When something isn't working (a dungeon, a fight), open this page "
		.. "there and take a screenshot (Print Screen) - it shows what's hidden.",
	build = function(f, ui)
		local text = ui.Note(f, "", 8, -60, 470)
		local acc = 1
		f:SetScript("OnUpdate", function(_, elapsed)
			acc = acc + elapsed
			if acc < 0.5 then return end
			acc = 0
			local ok, s = pcall(D.Probe, D)
			text:SetText(ok and s or ("probe failed: " .. tostring(s)))
		end)
	end,
})
