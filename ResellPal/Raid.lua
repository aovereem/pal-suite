-- Items raiders use up every week: flasks, potions, elixirs, food, weapon oils and
-- stones, and the herbs and materials they are made from. The Movers page can show
-- just these, to see which already went up before a raid opens and which have not yet.
local _, ns = ...
local ids = {
	-- flasks
	13510, 13511, 13512, 13506, 13513,
	-- potions
	13444, 13446, 13442, 3387, 18253, 9224, 5634, 13455, 3928, 6149, 13443, 2459, 9088,
	13457, 13456, 13459, 13461, 13458, 13460, 6049,
	-- elixirs and juju
	13454, 13452, 9187, 9206, 9264, 21546, 9155, 13445, 20007, 20004, 12820, 12451, 12460, 20079,
	250328, 250329, 250332, 250333, 250336, 250337, 250338, 250342, 250343, 250348, 250949, 250951,
	-- food and drink
	12217, 20452, 13931, 18254, 13888, 250072, 21151,
	-- oils, stones, kits, bandages, explosives
	20749, 20748, 12643, 12404, 18262, 3824, 14530, 15564, 252487, 252488, 18641, 10646,
	-- herbs and materials for the above
	13468, 13463, 13464, 13465, 13466, 13467, 8846, 8845, 8839, 8831, 8838, 8153, 7068, 7077, 12803, 12808,
}
ns.RAID = {}
for _, id in ipairs(ids) do ns.RAID[id] = true end
