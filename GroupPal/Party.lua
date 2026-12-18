-- The party roster: who is in your group, their role, and which group buffs they are missing.
-- Everything here reads your own party, which Forever leaves readable inside dungeons; any value that
-- comes back secret is shown as "hidden" instead of guessed.
local _, ns = ...
local P = {}
ns.Party = P
local D = ns.Data

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Ret(ok, ...)
	if not ok or Secret((...)) then return nil end
	return ...
end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Ret(pcall(fn, ...))
end

P.ROLES = { "TANK", "HEALER", "DAMAGER" }
P.ROLE_TEXT = { TANK = "|cff6fa8ffTank|r", HEALER = "|cff55ff55Healer|r", DAMAGER = "|cffff7070Damage|r" }

function P.Units()
	local units = { "player" }
	local n = Safe(GetNumSubgroupMembers) or 0
	for i = 1, math.min(n, 4) do units[#units + 1] = "party" .. i end
	return units
end

-- Buff names on a unit as a set, or nil when the game hides them.
function P.BuffNames(unit)
	local names, hidden = {}, false
	for i = 1, 40 do
		local name
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
			if not ok or not a then break end
			name = a.name
		elseif UnitBuff then
			local ok, n = pcall(UnitBuff, unit, i)
			if not ok or not n then break end
			name = n
		else
			break
		end
		if Secret(name) then hidden = true elseif name then names[name] = true end
	end
	if hidden and not next(names) then return nil end
	return names
end

-- The role: the game's own if it has one, else the one you set by clicking, else nil.
function P.Role(unit, name)
	local r = Safe(UnitGroupRolesAssigned, unit)
	if r == "TANK" or r == "HEALER" or r == "DAMAGER" then return r, true end
	return ns.db.roles[name or ""], false
end

function P.CycleRole(name)
	if not name then return end
	local cur = ns.db.roles[name]
	local nextRole
	for i, r in ipairs(P.ROLES) do if r == cur then nextRole = P.ROLES[i + 1] end end
	if not cur then nextRole = P.ROLES[1] end
	ns.db.roles[name] = nextRole
end

-- Everything the Party tab shows, as plain data (tested offline).
function P.Read()
	local members, classes = {}, {}
	for _, unit in ipairs(P.Units()) do
		if Safe(UnitExists, unit) then
			local name = Safe(UnitName, unit) or "?"
			local _, class = Safe(UnitClass, unit)
			local m = { unit = unit, name = name, class = class, level = Safe(UnitLevel, unit) }
			m.role, m.roleFromGame = P.Role(unit, name)
			local connected = Safe(UnitIsConnected, unit)
			m.offline = connected == false
			m.dead = Safe(UnitIsDeadOrGhost, unit) and true or false
			if unit ~= "player" then
				local inRange, checked = Safe(UnitInRange, unit)
				if checked and inRange == false then m.far = true end
			end
			m.buffs = (not m.offline) and P.BuffNames(unit) or nil
			members[#members + 1] = m
			if class then classes[class] = true end
		end
	end
	local soulstone, hasLock = false, classes.WARLOCK
	for _, m in ipairs(members) do
		m.missing = {}
		if m.buffs then
			for _, b in ipairs(D.BUFFS) do
				if classes[b.class] and not (b.manaOnly and not D.MANA[m.class or ""]) then
					local has = false
					for _, n in ipairs(D.BuffNames(b)) do if m.buffs[n] then has = true end end
					if not has then m.missing[#m.missing + 1] = b.label end
				end
			end
			if m.buffs[D.SoulstoneName()] or m.buffs[D.SOULSTONE_BUFF] then soulstone = m.name end
		end
	end
	local counts = { TANK = 0, HEALER = 0, DAMAGER = 0 }
	for _, m in ipairs(members) do if m.role then counts[m.role] = counts[m.role] + 1 end end
	return { members = members, counts = counts, warlock = hasLock, soulstone = soulstone }
end
