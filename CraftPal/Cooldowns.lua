-- Crafting cooldowns (transmutes, Mooncloth, ...): yours, learned from the
-- profession window and from your casts, and your guildies', shared as
--   C:<spell>,<readyAt>.<spell>,<readyAt>...   GUILD (base 36, server time; 0 = ready)
local _, ns = ...
local U = ns.U
local CD = {}
ns.Cooldowns = CD

local function Mine()
	local m = ns.Data.Mine()
	m.cd = m.cd or {}
	m.spells = m.spells or {}
	return m
end

local function Changed()
	ns.Data.MarkDirty()
	CD.Announce()
end

-- A learned recipe's spell and the seconds left on it (0 = ready).
function CD.Seen(spell, remaining)
	if not spell then return end
	local m = Mine()
	m.spells[spell] = true
	if remaining and remaining > 60 then
		local ready = U.Now() + math.floor(remaining)
		if math.abs((m.cd[spell] or 0) - ready) > 120 then m.cd[spell] = ready; Changed() end
	elseif m.cd[spell] and m.cd[spell] > U.Now() + 120 then
		m.cd[spell] = 0
		Changed()
	end
end

local function Remaining(spell)
	local start, duration
	if C_Spell and C_Spell.GetSpellCooldown then
		local info = C_Spell.GetSpellCooldown(spell)
		if type(info) == "table" then start, duration = info.startTime, info.duration end
	elseif GetSpellCooldown then
		start, duration = GetSpellCooldown(spell)
	end
	start, duration = U.Clean(start), U.Clean(duration)
	if not (start and duration) then return nil end
	if duration <= 1.5 or start == 0 then return 0 end -- ready (or just the global cooldown)
	return start + duration - GetTime()
end

-- After you cast one of your recipes: is it now on a real cooldown?
local function AfterCast(spell)
	local left = Remaining(spell)
	if left then CD.Seen(spell, left) end
end

-- ---------------------------------------------------------------- sharing
local pending = false
local function Share()
	if not (ns.db.settings.share and IsInGuild()) then return end
	local parts = {}
	for spell, ready in pairs(Mine().cd) do
		parts[#parts + 1] = U.Enc(spell) .. "," .. U.Enc(ready)
		if #parts >= 20 then break end
	end
	if #parts > 0 then ns.Comm.Send("C:" .. table.concat(parts, ".")) end
end

function CD.Announce()
	if pending or not ns.ready then return end
	pending = true
	U.After(10, function()
		pending = false
		U.Guard("sharing cooldowns", Share)
	end)
end

local function Store(who, list)
	local g = ns.Data.Guild()
	if not g then return end
	g.cd = g.cd or {}
	g.cd[who] = { t = U.Now(), list = list }
	ns.Data.MarkDirty()
end

local function OnCooldowns(who, text)
	local body = text:match("^C:(.*)$")
	if not body then return end
	local list = {}
	for spell, ready in body:gmatch("([%w]+),([%w]+)") do
		spell, ready = U.Dec(spell), U.Dec(ready)
		if spell and ready then list[spell] = ready end
	end
	Store(who, list)
end

-- ---------------------------------------------------------------- rows
-- One row per guildie and cooldown; transmutes that share one timer collapse
-- into a single "Transmute" row.
function CD.Rows(query, showOffline)
	query = (query or ""):lower()
	local g = ns.Data.Guild()
	local rows = {}
	if not g then return rows end
	local all = {}
	for who, e in pairs(g.cd or {}) do all[who] = e.list end
	all[U.Me()] = Mine().cd
	local now = U.Now()
	for who, list in pairs(all) do
		local online = ns.Data.Online(who)
		if ns.Data.InGuild(who) and (showOffline or online) and (who == U.Me() or not U.IsMe(who)) then
			local seen = {}
			for spell, ready in pairs(list) do
				local name = U.Spell(spell) or ("spell " .. spell)
				local group = name:match("^(Transmute)") or name
				local key = group .. "@" .. (ready > now and ready or 0)
				if not seen[key] then
					seen[key] = true
					if query == "" or group:lower():find(query, 1, true) or who:lower():find(query, 1, true) then
						rows[#rows + 1] = { who = who, spell = spell, name = group, ready = ready, online = online,
							left = ready > now and (ready - now) or 0 }
					end
				end
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.left ~= b.left then return a.left < b.left end
		return a.who < b.who
	end)
	return rows
end

function CD.Init()
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "UNIT_SPELLCAST_SUCCEEDED")
	f:SetScript("OnEvent", function(_, _, unit, _, spell)
		unit, spell = U.Clean(unit), U.Clean(spell)
		if unit ~= "player" or not spell or not ns.db then return end
		if not Mine().spells[spell] then return end
		U.After(1, function() U.Guard("reading a cooldown", AfterCast, spell) end)
	end)
	ns.Comm.On("C", OnCooldowns)
	ns.Comm.OnHello(Share)
end
