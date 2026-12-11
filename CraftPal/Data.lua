-- The directory: your own professions and recipes, everyone else's (per guild),
-- the wire format they travel in, and the searches the window runs.
local _, ns = ...
local U = ns.U
local D = {}
ns.Data = D

-- ---------------------------------------------------------------- wire format
-- prof~rank~max~item.item.item~spell.spell ^ next prof ...   (ids in base 36)
local function SortedKeys(t)
	local out = {}
	for k in pairs(t or {}) do out[#out + 1] = k end
	table.sort(out)
	return out
end

local function EncList(set)
	local ids = SortedKeys(set)
	for i, id in ipairs(ids) do ids[i] = U.Enc(id) end
	return table.concat(ids, ".")
end

function D.Serialize(mine)
	local parts = {}
	for _, prof in ipairs(SortedKeys(mine.profs)) do
		local p = mine.profs[prof]
		local r = mine.rec[prof] or {}
		parts[#parts + 1] = table.concat({ (prof:gsub("[~%^]", "")), U.Enc(p[1] or 0), U.Enc(p[2] or 0),
			EncList(r.i), EncList(r.s) }, "~")
	end
	return table.concat(parts, "^")
end

local function DecList(s)
	local out = {}
	for tok in (s or ""):gmatch("[^%.]+") do
		local n = U.Dec(tok)
		if n then out[#out + 1] = n end
	end
	return out
end

-- -> { profs = { [prof] = { rank, max } }, rec = { [prof] = { i = { ids }, s = { ids } } } }
function D.Parse(payload)
	local profs, rec = {}, {}
	for entry in (payload or ""):gmatch("[^%^]+") do
		local f = {}
		for field in (entry .. "~"):gmatch("([^~]*)~") do f[#f + 1] = field end
		local prof = f[1]
		if prof and prof ~= "" then
			profs[prof] = { U.Dec(f[2] or "0") or 0, U.Dec(f[3] or "0") or 0 }
			rec[prof] = { i = DecList(f[4]), s = DecList(f[5]) }
		end
	end
	return { profs = profs, rec = rec }
end

-- ---------------------------------------------------------------- storage
function D.GuildKey()
	if not (IsInGuild and IsInGuild()) then return nil end
	local g = U.Clean(GetGuildInfo("player"))
	if type(g) ~= "string" or g == "" then return nil end
	return g .. "-" .. U.Realm()
end

function D.Guild()
	local key = D.GuildKey()
	if not key then return nil end
	local g = ns.db.guilds[key]
	if not g then g = { members = {} }; ns.db.guilds[key] = g end
	return g
end

function D.Mine()
	local me = U.Me()
	local m = ns.db.mine[me]
	if not m then m = { profs = {}, rec = {} }; ns.db.mine[me] = m end
	return m
end

local dirty = true
local function Changed()
	dirty = true
	if ns.Window then ns.Window.Refresh() end
end

-- Keep someone's record (ours included) in the current guild's directory.
function D.Store(who, payload, hash, ver)
	local g = D.Guild()
	if not g or not who then return false end
	local parsed = D.Parse(payload)
	g.members[who] = { t = time(), hash = hash, ver = ver, profs = parsed.profs, rec = parsed.rec }
	Changed()
	return true
end

function D.Forget()
	local key = D.GuildKey()
	if key then ns.db.guilds[key] = nil end
	Changed()
	D.Publish(true)
end

-- Our payload and its hash; stored in our own directory and announced when changed.
function D.Publish(force)
	local mine = D.Mine()
	local payload = D.Serialize(mine)
	local hash = U.Hash(payload)
	local changed = hash ~= mine.hash
	mine.hash = hash
	local g = D.Guild()
	local me = U.Me()
	if g then
		-- 1.0.0-1.0.2 could store our own echo under another realm spelling
		for who in pairs(g.members) do
			if who ~= me and U.IsMe(who) then g.members[who] = nil; changed = true end
		end
	end
	if g and (force or changed or not g.members[me] or g.members[me].hash ~= hash) then
		D.Store(me, payload, hash, ns.VERSION)
	end
	if changed and ns.Comm then ns.Comm.Announce() end
	return payload, hash
end

function D.RefreshMine()
	local profs = ns.Scan.Professions()
	if next(profs) == nil then return end -- not loaded yet; never wipe on an empty answer
	local mine = D.Mine()
	mine.profs = profs
	for prof in pairs(mine.rec) do
		if not profs[prof] then mine.rec[prof] = nil end -- dropped the profession
	end
	D.Publish()
end

function D.MergeMine(prof, found)
	local mine = D.Mine()
	if not mine.profs[prof] then
		local profs = ns.Scan.Professions()
		if next(profs) then mine.profs = profs end
	end
	local r = mine.rec[prof] or { i = {}, s = {} }
	mine.rec[prof] = r
	for kind, set in pairs(found) do
		r[kind] = r[kind] or {}
		for id in pairs(set) do r[kind][id] = true end
	end
	D.Publish()
end

-- ---------------------------------------------------------------- roster
local roster, rosterCount = {}, 0
function D.UpdateRoster()
	if not (GetNumGuildMembers and GetGuildRosterInfo) then return end
	local n = GetNumGuildMembers() or 0
	local fresh = {}
	for i = 1, n do
		local name, _, _, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
		local full = U.Full(name)
		if full then fresh[full] = { online = U.Clean(online) and true or false, class = U.Clean(class), level = U.Clean(level) } end
	end
	roster, rosterCount = fresh, n
	Changed()
end

-- The roster's own spelling of a guildie's name (for whispers).
function D.RosterName(who)
	if not who then return nil end
	if roster[who] then return who end
	local part = U.NamePart(who)
	for name in pairs(roster) do
		if U.NamePart(name) == part then return name end
	end
	return nil
end

function D.Online(who)
	if U.IsMe(who) then return true end
	local r = roster[who] or roster[D.RosterName(who) or ""]
	return r and r.online or false
end

-- Members who left the guild are hidden once the roster has loaded.
function D.InGuild(who)
	if rosterCount == 0 or U.IsMe(who) then return true end
	return D.RosterName(who) ~= nil
end

function D.ClassColor(who)
	local r = roster[who] or roster[D.RosterName(who) or ""]
	local c = r and r.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[r.class]
	return c and c.colorStr
end

-- ---------------------------------------------------------------- lookups
local names = {} -- "i123" -> name, filled as the client caches items
function D.Name(kind, id)
	local key = kind .. id
	local n = names[key]
	if n then return n end
	local icon
	if kind == "i" then n, _, icon = U.Item(id) else n, icon = U.Spell(id) end
	if n then names[key] = n end
	return n, icon
end

function D.Icon(kind, id)
	if kind == "i" then
		local _, _, icon = U.Item(id)
		return icon
	end
	local _, icon = U.Spell(id)
	return icon
end

local index = {}
-- "i123" -> { { who, prof }, ... }
function D.Index()
	if not dirty then return index end
	dirty = false
	index = {}
	local g = D.Guild()
	if not g then return index end
	for who, m in pairs(g.members) do
		if D.InGuild(who) then
			for prof, r in pairs(m.rec or {}) do
				for _, kind in ipairs({ "i", "s" }) do
					for _, id in ipairs(r[kind] or {}) do
						local key = kind .. id
						local list = index[key]
						if not list then list = {}; index[key] = list end
						list[#list + 1] = { who = who, prof = prof }
					end
				end
			end
		end
	end
	return index
end

function D.Crafters(kind, id)
	return D.Index()[kind .. id]
end

function D.MemberCount()
	local g = D.Guild()
	local n = 0
	if g then for who in pairs(g.members) do if D.InGuild(who) then n = n + 1 end end end
	return n
end

local function Rank(who, prof)
	local g = D.Guild()
	local m = g and g.members[who]
	local p = m and m.profs and m.profs[prof]
	return p and p[1] or 0
end

-- Recipe view: one row per (recipe, crafter); the recipe name only on its first row.
-- Returns rows, number of recipes, number of recipes whose name isn't loaded yet.
function D.RecipeRows(query, profFilter, showOffline)
	query = (query or ""):lower()
	local groups, waiting = {}, 0
	for key, list in pairs(D.Index()) do
		local kind, id = key:sub(1, 1), tonumber(key:sub(2))
		local name = D.Name(kind, id)
		if not name then waiting = waiting + 1 end
		local label = name or ("loading item " .. id)
		if query == "" or (name and name:lower():find(query, 1, true)) then
			local crafters = {}
			for _, c in ipairs(list) do
				local online = D.Online(c.who)
				if (not profFilter or c.prof == profFilter) and (showOffline or online) then
					crafters[#crafters + 1] = { who = c.who, prof = c.prof, online = online, rank = Rank(c.who, c.prof) }
				end
			end
			if #crafters > 0 then
				table.sort(crafters, function(a, b)
					if a.online ~= b.online then return a.online end
					if a.rank ~= b.rank then return a.rank > b.rank end
					return a.who < b.who
				end)
				groups[#groups + 1] = { kind = kind, id = id, name = label, crafters = crafters }
			end
		end
	end
	table.sort(groups, function(a, b) return a.name < b.name end)
	local rows = {}
	for _, g in ipairs(groups) do
		for i, c in ipairs(g.crafters) do
			rows[#rows + 1] = { kind = g.kind, id = g.id, name = g.name, first = i == 1,
				who = c.who, prof = c.prof, online = c.online, rank = c.rank }
		end
	end
	return rows, #groups, waiting
end

-- Members view: one row per guildie with CraftPal data.
function D.MemberRows(query, profFilter, showOffline)
	query = (query or ""):lower()
	local g = D.Guild()
	local rows = {}
	if not g then return rows end
	for who, m in pairs(g.members) do
		local online = D.Online(who)
		if D.InGuild(who) and (showOffline or online) then
			local list, match = {}, query == "" or who:lower():find(query, 1, true)
			for _, prof in ipairs(SortedKeys(m.profs)) do
				local p = m.profs[prof]
				list[#list + 1] = ("%s %d"):format(prof, p[1] or 0)
				if query ~= "" and prof:lower():find(query, 1, true) then match = true end
			end
			if match and (not profFilter or (m.profs and m.profs[profFilter])) then
				rows[#rows + 1] = { who = who, online = online, profs = table.concat(list, ", "), t = m.t }
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.online ~= b.online then return a.online end
		return a.who < b.who
	end)
	return rows
end

-- Every profession anyone in the directory has, for the filter button.
function D.AllProfessions()
	local set = {}
	local g = D.Guild()
	if g then for _, m in pairs(g.members) do for prof in pairs(m.profs or {}) do set[prof] = true end end end
	return SortedKeys(set)
end

function D.ProfessionCounts()
	local out = {}
	local g = D.Guild()
	if g then
		for who, m in pairs(g.members) do
			if D.InGuild(who) then for prof in pairs(m.profs or {}) do out[prof] = (out[prof] or 0) + 1 end end
		end
	end
	return out
end

function D.MarkDirty() Changed() end
