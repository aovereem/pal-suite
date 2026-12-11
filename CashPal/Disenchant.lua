-- What disenchanting an item is worth on average: the classic disenchant tables
-- (by quality, item level, and armor vs weapon) priced at the last auction house
-- price of each material. An estimate: the real drop is random.
local _, ns = ...
local DE = {}
ns.DE = DE

local DUST = { strange = 10940, soul = 11083, vision = 11137, dream = 11176, illusion = 16204 }
local LESSER = { magic = 10938, astral = 10998, mystic = 11134, nether = 11174, eternal = 16202 }
local GREATER = { magic = 10939, astral = 11082, mystic = 11135, nether = 11175, eternal = 16203 }
local SHARD = {
	smallGlimmering = 10978, largeGlimmering = 11084, smallGlowing = 11138, largeGlowing = 11139,
	smallRadiant = 11177, largeRadiant = 11178, smallBrilliant = 14343, largeBrilliant = 14344,
}
local NEXUS = 20725

-- Uncommon (green) armor, by item level. { maxLevel, dust, dustCount, essence, essenceCount, shard }.
-- Weapons swap the chances of dust and essence. Counts are the average of the range.
local GREEN = {
	{ 15, DUST.strange, 1.5, LESSER.magic, 1.5, nil },
	{ 20, DUST.strange, 2.5, GREATER.magic, 1.5, SHARD.smallGlimmering },
	{ 25, DUST.strange, 5, LESSER.astral, 1.5, SHARD.smallGlimmering },
	{ 30, DUST.soul, 1.5, GREATER.astral, 1.5, SHARD.largeGlimmering },
	{ 35, DUST.soul, 3.5, LESSER.mystic, 1.5, SHARD.smallGlowing },
	{ 40, DUST.vision, 1.5, GREATER.mystic, 1.5, SHARD.largeGlowing },
	{ 45, DUST.vision, 3.5, LESSER.nether, 1.5, SHARD.smallRadiant },
	{ 50, DUST.dream, 1.5, GREATER.nether, 1.5, SHARD.largeRadiant },
	{ 55, DUST.dream, 3.5, LESSER.eternal, 1.5, SHARD.smallBrilliant },
	{ 60, DUST.illusion, 1.5, GREATER.eternal, 1.5, SHARD.largeBrilliant },
	{ 999, DUST.illusion, 3.5, GREATER.eternal, 2.5, SHARD.largeBrilliant },
}

-- Rare (blue): almost always one shard. { maxLevel, shard }.
local BLUE = {
	{ 25, SHARD.smallGlimmering }, { 30, SHARD.largeGlimmering }, { 35, SHARD.smallGlowing },
	{ 40, SHARD.largeGlowing }, { 45, SHARD.smallRadiant }, { 50, SHARD.largeRadiant },
	{ 55, SHARD.smallBrilliant }, { 999, SHARD.largeBrilliant },
}

-- Epic (purple). { maxLevel, material, count }.
local PURPLE = {
	{ 45, SHARD.smallRadiant, 3 }, { 50, SHARD.largeRadiant, 3 }, { 55, SHARD.smallBrilliant, 3 },
	{ 60, NEXUS, 1 }, { 999, NEXUS, 1.5 },
}

local function Row(tbl, level)
	for _, r in ipairs(tbl) do if level <= r[1] then return r end end
end

-- How many of a material one disenchant gives, from its average count.
local RANGE = { [1] = { 1, 1 }, [1.5] = { 1, 2 }, [2.5] = { 2, 3 }, [3] = { 3, 3 }, [3.5] = { 2, 5 }, [5] = { 4, 6 } }

-- { { itemID, averageCount, nil, chance, lo, hi }, ... } for one disenchant, or nil if
-- it can't be disenchanted. averageCount already includes the chance.
-- quality: 2 green, 3 blue, 4 epic. classID: 2 weapon, 4 armor.
local function M(id, count, chance)
	local r = RANGE[count] or { math.floor(count), math.ceil(count) }
	return { id, count * chance, nil, chance, r[1], r[2] }
end
function DE.Yield(quality, level, classID)
	if not level or level < 5 then return nil end
	if classID ~= 2 and classID ~= 4 then return nil end
	if quality == 2 then
		local r = Row(GREEN, level)
		if not r then return nil end
		local dustChance, essChance = 0.75, 0.20
		if classID == 2 then dustChance, essChance = 0.20, 0.75 end
		if not r[6] then -- no shard this low: its 5% goes to the likelier material
			if dustChance > essChance then dustChance = dustChance + 0.05 else essChance = essChance + 0.05 end
		end
		local out = { M(r[2], r[3], dustChance), M(r[4], r[5], essChance) }
		if r[6] then out[#out + 1] = M(r[6], 1, 0.05) end
		return out
	elseif quality == 3 then
		local r = Row(BLUE, level)
		return r and { M(r[2], 1, 1) }
	elseif quality == 4 then
		local r = Row(PURPLE, level)
		return r and { M(r[2], r[3], 1) }
	end
end

-- What disenchanting an item gives: { { itemID, averageCount, unitPrice or nil }, ... }
-- and the average copper it is worth at the last auction house prices (nil when
-- no material has a price). nil, nil when the item can't be disenchanted.
function DE.Materials(itemID)
	local _, _, quality, level, _, _, _, _, _, _, _, classID = ns.U.GetItemInfo(itemID)
	local yield = quality and DE.Yield(quality, level, classID)
	if not yield then return nil end
	local total = 0
	for _, m in ipairs(yield) do
		local p = ns.P.Last(m[1])
		m[3] = p and p.min
		if m[3] then total = total + m[3] * m[2] end
	end
	return yield, total > 0 and math.floor(total) or nil
end
