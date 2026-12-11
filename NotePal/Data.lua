-- Bundled level data for the Tips tab. The game can't tell an addon what a
-- trainer will sell until you're standing at the trainer, so it lives here.
--
-- Warlock trainer spells follow the WoW Forever list (it renames some
-- spells, e.g. Curse of Agony -> Bane of Agony). Talent-only spells are left
-- out, and demon summons learned by quest are under quests instead.
local _, ns = ...
local D = {}
ns.Data = D

D.trainer = {}

-- Warlock trainer spells and class quests now come from WarlockPal (NotePalAPI.RegisterTips).

-- Class quests. faction is "Horde", "Alliance" or nil for both.
D.classQuests = {}


-- General quests and dungeons, shown when you're close to the level.
D.quests = {
	{ level = 7,  faction = "Horde", text = "Staff quest \"Stormy Potential\" (Makeshift Stormcaller)." },
	{ level = 7,  faction = "Alliance", text = "Staff quest \"Rare Books\" (Apprentice's Spellstaff)." },
	{ level = 13, faction = "Horde", text = "Staff quest \"The Family Crypt\" (Darkwood Staff)." },
	{ level = 13, faction = "Alliance", text = "Staff quest \"The Fragments Within\" (Oakthrush Staff)." },
	{ level = 13, faction = "Horde", text = "Ragefire Chasm (13-18). Do \"Hidden Enemies\" there for the Staff of Orgrimmar." },
	{ level = 17, faction = "Horde", text = "Wailing Caverns (17-24), lots of quests in the Barrens." },
	{ level = 17, text = "The Deadmines (17-26): Captain Greenskin can drop the Emberstone Staff." },
	{ level = 20, text = "Cozy Sleeping Bag: a long quest chain across both continents. Worth looking up." },
	{ level = 22, text = "Shadowfang Keep (22-30)." },
	{ level = 24, text = "Blackfathom Deeps (24-32): Twilight Lord Kelris can drop the Rod of the Sleepwalker." },
	{ level = 27, text = "Gnomeregan (29-38): \"Vicious Fallout\" rewards the Hydrocane." },
	{ level = 29, faction = "Horde", text = "Razorfen Kraul (29-38)." },
	{ level = 34, text = "Scarlet Monastery (34-45): Arcanist Doan can drop the Illusionary Rod." },
	{ level = 37, text = "Razorfen Downs (37-46)." },
	{ level = 38, text = "Greatstaff of the Necrokhans: Khan Jehn in Desolace." },
	{ level = 41, text = "Uldaman (41-51)." },
	{ level = 43, text = "Zul'Farrak (44-54): Witch Doctor Zum'rah can drop Zum'rah's Vexing Cane." },
	{ level = 46, text = "Maraudon (46-55)." },
	{ level = 50, text = "Sunken Temple (50-56)." },
	{ level = 52, text = "Blackrock Depths (52-60)." },
	{ level = 55, text = "Lower Blackrock Spire, Dire Maul, Stratholme and Scholomance (55-60)." },
}
