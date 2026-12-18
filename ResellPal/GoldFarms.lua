-- Every farm ResellPal knows (Data.lua) and its gold per hour for you right now.
-- Data lines (Data.lua ns.GoldData.farms), by kind:
--   m|npc|name|uiMap|x|y|minLvl-maxLvl|health|coin|spawns|respawn s|gap yd|loot|skinning loot
--   h / o|area|zone|uiMap|x|y|area (1000 sq yd)|type:skill:up:respawn s:loot;type:...   (herbs / ore in a zone)
--   f|area|zone|uiMap|x|y|zone fishing level|loot
-- loot = itemID:expected count per kill / node / catch, ...
-- Rates are modelled ("guess") until you farm a spot yourself; then your own
-- gold per hour there replaces the guess, and your kill pace tunes every mob guess.
local _, ns = ...
local U = ns.Gold.U
local P = ns.Gold.Prices
local F = {}
ns.Gold.Farms = F

F.KIND_TEXT = { mob = "Kill", herb = "Herbs", ore = "Ore", fish = "Fish" }
F.KIND_ICON = {
	mob = "Interface\\Icons\\Ability_Warrior_Rampage",
	herb = "Interface\\Icons\\INV_Misc_Flower_02",
	ore = "Interface\\Icons\\INV_Ore_Copper_01",
	fish = "Interface\\Icons\\Trade_Fishing",
}
local KIND = { m = "mob", h = "herb", o = "ore", f = "fish" }

local function Loot(s)
	local out = {}
	for part in (s or ""):gmatch("[^,]+") do
		local id, e = part:match("^(%d+):([%d.]+)$")
		if id then out[#out + 1] = { id = tonumber(id), e = tonumber(e) } end
	end
	return out
end

local list
function F.All()
	if list then return list end
	list = {}
	for _, line in ipairs(ns.GoldData.farms or {}) do
		local p = { strsplit("|", line) }
		local kind = KIND[p[1]]
		local f = { kind = kind, id = tonumber(p[2]), name = p[3], mapID = tonumber(p[4]), x = tonumber(p[5]), y = tonumber(p[6]) }
		if f.x and f.x < 0 then f.x, f.y = nil, nil end
		if kind == "mob" then
			local lo, hi = p[7]:match("(%d+)%-(%d+)")
			f.minLvl, f.maxLvl = tonumber(lo), tonumber(hi)
			f.health, f.coin, f.spawns, f.respawn, f.gap = tonumber(p[8]), tonumber(p[9]), tonumber(p[10]), tonumber(p[11]), tonumber(p[12])
			f.loot, f.skin = Loot(p[13]), Loot(p[14])
			f.key = ("m:%d:%d:%d"):format(f.id, math.floor(f.x or 0), math.floor(f.y or 0))
		elseif kind == "herb" or kind == "ore" then
			f.zone = p[3]
			f.area = (tonumber(p[7]) or 1000) * 1000
			f.types = {}
			for t in (p[8] or ""):gmatch("[^;]+") do
				local tname, skill, up, respawn, loot = t:match("^([^:]+):(%d+):([%d.]+):(%d+):(.*)$")
				if tname then f.types[#f.types + 1] = { name = tname, skill = tonumber(skill), up = tonumber(up), respawn = math.max(120, tonumber(respawn) or 300), loot = Loot(loot) } end
			end
			f.key = (kind == "herb" and "h:" or "o:") .. f.id
		elseif kind == "fish" then
			f.zone = p[3]
			f.base = tonumber(p[7]) or 0
			f.loot = Loot(p[8])
			f.key = "f:" .. f.id
		end
		if kind then
			f.zone = f.zone or (ns.GoldData.ZONES and ns.GoldData.ZONES[f.mapID])
			list[#list + 1] = f
		end
	end
	return list
end

---------------------------------------------------------------------------
-- You: level, gathering skills, faction.
local SKILL = { herb = "Herbalism", ore = "Mining", fish = "Fishing", skin = "Skinning" }
function F.Skills()
	local out = {}
	local want = {}
	for k, n in pairs(SKILL) do want[n] = k end
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, header, _, rank = GetSkillLineInfo(i)
			name, rank = U.Clean(name), U.Clean(rank)
			if name and not header and want[name] then out[want[name]] = tonumber(rank) or 0 end
		end
	end
	if next(out) == nil and GetProfessions and GetProfessionInfo then
		for _, idx in ipairs({ GetProfessions() }) do
			if idx then
				local ok, name, _, rank = pcall(GetProfessionInfo, idx)
				if ok and want[U.Clean(name)] then out[want[name]] = tonumber(U.Clean(rank)) or 0 end
			end
		end
	end
	return out
end

function F.Context()
	local lvl = U.Clean(UnitLevel and UnitLevel("player")) or 1
	return { level = tonumber(lvl) or 1, skills = F.Skills(), pace = F.Pace(),
		mounted = (tonumber(lvl) or 1) >= 40 }
end

-- Your kill pace against the model: < 1 = you kill faster than ResellPal guesses.
function F.Pace()
	local p = ns.gold and ns.gold.pace
	if not p or (p.model or 0) < 300 then return 1 end
	return math.max(0.35, math.min(3, p.real / p.model))
end

---------------------------------------------------------------------------
-- The model. Every number here is a guess until you farm a spot yourself.
F.WALK, F.RIDE = 7, 9.8   -- yards a second

-- Rough solo damage a second for a level (pet, dots and wand for a warlock;
-- about the same for other classes). Your own pace corrects it.
function F.Dps(level) return 0.09 * level * level + 5 end

function F.SkinSkill(level)
	if level < 10 then return 1 end
	if level < 20 then return (level - 10) * 10 end
	return level * 5
end

-- Drops rarer than 1 in 50 count at a third: the average says 0.6 an hour,
-- but most hours you'd see none, and a ranking shouldn't hang on luck.
F.RARE, F.RARE_WEIGHT = 0.02, 1 / 3
local function Sum(loot, perHour, out, mult)
	local total = 0
	for _, l in ipairs(loot) do
		local units = l.e * perHour * (mult or 1)
		local v, room, where = P.Worth(l.id, units)
		local rare = l.e < F.RARE
		if rare then v = v * F.RARE_WEIGHT end
		total = total + v
		if out then out[#out + 1] = { id = l.id, units = units, value = v, room = room, where = where, rare = rare } end
	end
	return total
end

-- Gold per hour for one farm: copper, or nil when it's not for you.
-- detail = true also returns the breakdown for the tooltip.
function F.Estimate(f, ctx, detail)
	local d = detail and { items = {}, notes = {} } or nil
	local gph
	if f.kind == "mob" then
		if f.maxLvl > ctx.level + 2 then return nil end
		local hp = f.health or (f.maxLvl * 50)
		local kill = hp / F.Dps(ctx.level)
		if f.maxLvl >= ctx.level - 3 then kill = kill * 1.3 end   -- resting between pulls
		kill = math.max(4, math.min(90, kill)) * ctx.pace
		local skinRank = ctx.skills.skin
		local canSkin = #f.skin > 0 and skinRank and skinRank >= F.SkinSkill(f.maxLvl)
		local secs = kill + 3 + (f.gap or 30) / F.WALK + (canSkin and 2 or 0)
		local kph = 3600 / secs
		local cap = (f.spawns or 1) * 3600 / math.max(60, f.respawn or 300)
		if kph > cap then kph = cap; if d then d.notes[#d.notes + 1] = "Capped by respawns: " .. f.spawns .. " spawns here." end end
		local value = Sum(f.loot, kph, d and d.items) + (f.coin or 0) * kph
		if canSkin then value = value + Sum(f.skin, kph, d and d.items) end
		gph = value
		if d then d.kph, d.secs, d.coin, d.canSkin = kph, secs, f.coin, canSkin end
		if d and #f.skin > 0 and not canSkin then
			d.notes[#d.notes + 1] = skinRank and ("Skinning " .. F.SkinSkill(f.maxLvl) .. " would add its hides.") or "Skinning would add its hides."
		end
	elseif f.kind == "herb" or f.kind == "ore" then
		local rank = ctx.skills[f.kind]
		if not rank then return nil end
		local up, per, cap = 0, 0, 0
		local parts = {}
		for _, t in ipairs(f.types) do
			if t.skill <= rank then
				up = up + t.up
				cap = cap + t.up * 3600 / t.respawn
				parts[#parts + 1] = t
			end
		end
		if up < 2 then return nil end
		-- nodes sit along paths, so they're closer than an even spread
		local spacing = math.sqrt(f.area / up) * 0.6
		local speed = ctx.mounted and F.RIDE or F.WALK
		local secs = spacing / speed + 4
		-- no faster than you can ride between them, nor than they grow back
		local nph = math.min(70, 3600 / secs, cap)
		for _, t in ipairs(parts) do
			per = per + Sum(t.loot, nph * (t.up * 3600 / t.respawn) / cap, d and d.items)
		end
		gph = per
		if d then d.nph, d.types = nph, parts end
	elseif f.kind == "fish" then
		local rank = ctx.skills.fish
		if not rank then return nil end
		local chance = math.max(0, math.min(1, (rank - f.base + 5) / 100))
		if chance < 0.5 then return nil end
		local cph = 300 * chance
		gph = Sum(f.loot, cph, d and d.items)
		if d then
			d.cph, d.chance = cph, chance
			if chance < 1 then d.notes[#d.notes + 1] = ("%d%% of fish get away at your skill (%d needed for none)."):format(math.floor((1 - chance) * 100 + 0.5), f.base + 95) end
		end
	end
	if not gph then return nil end
	-- what you really made here replaces the guess once there's enough of it
	local L = ns.gold and ns.gold.learned[f.key]
	local guess = true
	if L and (L.secs or 0) >= 600 then
		local mine = L.value / L.secs * 3600
		local w = math.min(1, (L.secs - 300) / 1500)
		gph = gph * (1 - w) + mine * w
		guess = w < 1
		if d then d.mine, d.mineSecs = mine, L.secs end
	end
	if d then table.sort(d.items, function(a, b) return a.value > b.value end) end
	return gph, guess, d
end

-- Everything you can farm now, best first. opts.kinds = { mob = true, ... }
function F.Rank(opts)
	opts = opts or {}
	local ctx = opts.ctx or F.Context()
	local kinds = opts.kinds or { mob = true, herb = true, ore = true, fish = true }
	local out = {}
	local bestByMob = {}
	for _, f in ipairs(F.All()) do
		if kinds[f.kind] then
			local gph, guess = F.Estimate(f, ctx)
			if gph and gph > 0 then
				local e = { farm = f, gph = gph, guess = guess }
				if f.kind == "mob" then
					-- one row per creature: its best spot
					local prev = bestByMob[f.id]
					if not prev or prev.gph < gph then
						if prev then prev.drop = true end
						bestByMob[f.id] = e
						out[#out + 1] = e
					end
				else
					out[#out + 1] = e
				end
			end
		end
	end
	local keep = {}
	for _, e in ipairs(out) do if not e.drop then keep[#keep + 1] = e end end
	table.sort(keep, function(a, b) return a.gph > b.gph end)
	return keep, ctx
end

-- The item that makes most of a farm's money (for its icon and NotePal text).
function F.MainItem(f, ctx)
	local _, _, d = F.Estimate(f, ctx or F.Context(), true)
	local top = d and d.items[1]
	return top and top.id
end

function F.Title(f)
	if f.kind == "mob" then return "Kill " .. f.name end
	if f.kind == "herb" then return "Herbs in " .. f.zone end
	if f.kind == "ore" then return "Mining in " .. f.zone end
	return "Fishing in " .. f.zone
end

function F.Where(f)
	local z = f.zone or "?"
	if f.x then return ("%s %d, %d"):format(z, math.floor(f.x + 0.5), math.floor(f.y + 0.5)) end
	return z
end

function F.ByKey(key)
	for _, f in ipairs(F.All()) do if f.key == key then return f end end
end
