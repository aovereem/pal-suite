-- Leveling: what to train and which warlock quests to do, fed to NotePal.
--   NotePal's Tips tab shows it (WarlockPal owns the warlock tips there), and
--   on each level-up the training and any class quest go on your NotePal list.
-- Does nothing when NotePal isn't installed.
--
-- Trainer spells follow the WoW Forever list (it renames some spells, e.g.
-- Curse of Agony -> Bane of Agony). Talent-only spells are left out, and demon
-- summons learned by quest are under quests instead.
local _, ns = ...
local L = {}
ns.Leveling = L

L.TRAINER = {
	[4]  = { "Corruption", "Curse of Weakness" },
	[6]  = { "Life Tap", "Shadow Bolt (Rank 2)" },
	[8]  = { "Bane of Agony", "Fear" },
	[10] = { "Drain Soul", "Create Healthstone", "Demon Skin (Rank 2)", "Immolate (Rank 2)" },
	[12] = { "Health Funnel", "Curse of Weakness (Rank 2)", "Shadow Bolt (Rank 3)" },
	[14] = { "Curse of Recklessness", "Drain Life", "Corruption (Rank 2)" },
	[16] = { "Unending Breath", "Life Tap (Rank 2)" },
	[18] = { "Create Soulstone", "Searing Pain", "Bane of Agony (Rank 2)" },
	[20] = { "Demon Armor", "Curse of the Elements", "Ritual of Summoning", "Rain of Fire",
		"Health Funnel (Rank 2)", "Immolate (Rank 3)", "Shadow Bolt (Rank 4)" },
	[22] = { "Eye of Kilrogg", "Curse of Weakness (Rank 3)", "Drain Life (Rank 2)", "Create Healthstone (Rank 2)" },
	[24] = { "Drain Mana", "Sense Demons", "Corruption (Rank 3)", "Drain Soul (Rank 2)" },
	[26] = { "Curse of Tongues", "Detect Invisibility", "Life Tap (Rank 3)", "Searing Pain (Rank 2)" },
	[28] = { "Banish", "Create Firestone", "Bane of Agony (Rank 3)", "Curse of Recklessness (Rank 2)",
		"Health Funnel (Rank 3)", "Shadow Bolt (Rank 5)" },
	[30] = { "Subjugate Demon", "Hellfire", "Drain Life (Rank 3)", "Curse of the Elements (Rank 2)",
		"Create Soulstone (Rank 2)", "Demon Armor (Rank 2)", "Immolate (Rank 4)" },
	[32] = { "Shadow Ward", "Curse of Weakness (Rank 4)", "Fear (Rank 2)" },
	[34] = { "Corruption (Rank 4)", "Drain Mana (Rank 2)", "Create Healthstone (Rank 3)",
		"Searing Pain (Rank 3)", "Rain of Fire (Rank 2)" },
	[36] = { "Create Spellstone", "Life Tap (Rank 4)", "Health Funnel (Rank 4)",
		"Create Firestone (Rank 2)", "Shadow Bolt (Rank 6)" },
	[38] = { "Bane of Agony (Rank 4)", "Drain Soul (Rank 3)", "Drain Life (Rank 4)", "Detect Invisibility (Rank 2)" },
	[40] = { "Howl of Terror", "Curse of the Elements (Rank 3)", "Create Soulstone (Rank 3)",
		"Demon Armor (Rank 3)", "Immolate (Rank 5)" },
	[42] = { "Death Coil", "Curse of Weakness (Rank 5)", "Curse of Recklessness (Rank 3)",
		"Shadow Ward (Rank 2)", "Searing Pain (Rank 4)", "Hellfire (Rank 2)" },
	[44] = { "Corruption (Rank 5)", "Drain Mana (Rank 3)", "Health Funnel (Rank 5)",
		"Subjugate Demon (Rank 2)", "Shadow Bolt (Rank 7)" },
	[46] = { "Life Tap (Rank 5)", "Drain Life (Rank 5)", "Create Healthstone (Rank 4)",
		"Create Firestone (Rank 3)", "Rain of Fire (Rank 3)" },
	[48] = { "Soul Fire", "Bane of Agony (Rank 5)", "Banish (Rank 2)", "Create Spellstone (Rank 2)" },
	[50] = { "Curse of the Elements (Rank 4)", "Curse of Tongues (Rank 2)", "Death Coil (Rank 2)",
		"Create Soulstone (Rank 4)", "Demon Armor (Rank 4)", "Detect Invisibility (Rank 3)",
		"Immolate (Rank 6)", "Searing Pain (Rank 5)" },
	[52] = { "Curse of Weakness (Rank 6)", "Drain Soul (Rank 4)", "Health Funnel (Rank 6)",
		"Shadow Ward (Rank 3)", "Shadow Bolt (Rank 8)" },
	[54] = { "Corruption (Rank 6)", "Drain Life (Rank 6)", "Drain Mana (Rank 4)",
		"Howl of Terror (Rank 2)", "Hellfire (Rank 3)" },
	[56] = { "Life Tap (Rank 6)", "Fear (Rank 3)", "Curse of Recklessness (Rank 4)",
		"Create Firestone (Rank 4)", "Soul Fire (Rank 2)" },
	[58] = { "Bane of Agony (Rank 6)", "Death Coil (Rank 3)", "Create Healthstone (Rank 5)",
		"Subjugate Demon (Rank 3)", "Searing Pain (Rank 6)", "Rain of Fire (Rank 4)" },
	[60] = { "Bane of Doom", "Portal of Summoning", "Corruption (Rank 7)", "Health Funnel (Rank 7)",
		"Create Soulstone (Rank 5)", "Demon Armor (Rank 5)", "Shadow Ward (Rank 4)",
		"Create Spellstone (Rank 3)", "Immolate (Rank 7)", "Shadow Bolt (Rank 9)" },
}

-- faction: "Horde", "Alliance" or nil for both
L.QUESTS = {
	{ level = 1,  text = "Summon Imp: class quest from your starting-area warlock trainer." },
	{ level = 4,  text = "Blood Pact for your Imp: buy the grimoire from a Demon Trainer." },
	{ level = 10, faction = "Horde", text = "Voidwalker quest: the Undercity version is the easy one (the Orgrimmar one sends you into Skull Rock)." },
	{ level = 10, faction = "Alliance", text = "Voidwalker quest: from the Stormwind or Ironforge warlock trainer (Stormwind is a bit faster)." },
	{ level = 20, text = "Succubus (or Incubus) quest: ask a capital-city warlock trainer. Big upgrade for drain tanking." },
	{ level = 30, text = "Felhunter quest: ask a capital-city warlock trainer." },
	{ level = 40, text = "Felsteed: your class mount. Ask your warlock trainer about the quest." },
	{ level = 50, text = "Inferno quest chain: ask your warlock trainer." },
	{ level = 60, text = "Dreadsteed epic mount quest chain, and the Ritual of Doom quest." },
}

local function Faction() return UnitFactionGroup and UnitFactionGroup("player") end
local function Fits(q) return not q.faction or q.faction == Faction() end
local function TrainTask(level, spells)
	return ("When at a trainer, Train level %d spells: %s"):format(level, table.concat(spells, ", "))
end

-- Lines for NotePal's Tips tab: { text, add = task text, head = true }
function L.Tips(level)
	local out = {}
	local function Head(t) out[#out + 1] = { text = t, head = true } end
	local function Item(t, add) out[#out + 1] = { text = t, add = add } end
	Head("Warlock training |cff888888(WarlockPal)|r")
	local now = L.TRAINER[level]
	if now then
		Item("Train now: " .. table.concat(now, ", "), TrainTask(level, now))
	end
	for lv = level + 1, math.min(60, level + 2) do
		if L.TRAINER[lv] then Item(("At %d: %s"):format(lv, table.concat(L.TRAINER[lv], ", "))) break end
	end
	local any
	for _, q in ipairs(L.QUESTS) do
		if Fits(q) and q.level <= level + 4 and q.level >= level - 6 then
			if not any then Head("Warlock quests |cff888888(WarlockPal)|r"); any = true end
			local tag = q.level <= level and "|cff40ff40Ready|r " or ("|cffaaaaaaAt %d|r "):format(q.level)
			Item(tag .. q.text, q.text)
		end
	end
	return out
end

-- On level-up: the training (reminds you at the trainer) and class quests go on the list.
function L.OnLevel(level)
	local api = rawget(_G, "NotePalAPI")
	if not (api and api.Set) then return end
	local spells = L.TRAINER[level]
	if spells then
		api.Set("WarlockPal", "train:" .. level, { text = TrainTask(level, spells),
			note = "New spells at your warlock trainer." })
	end
	for i, q in ipairs(L.QUESTS) do
		if q.level == level and Fits(q) then
			api.Set("WarlockPal", "quest:" .. i, { text = q.text, note = "Warlock class quest." })
		end
	end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:SetScript("OnEvent", function(_, event, level)
	local api = rawget(_G, "NotePalAPI")
	if not api then return end
	if event == "PLAYER_LOGIN" then
		if api.RegisterTips then api.RegisterTips("WarlockPal", L.Tips, { class = "WARLOCK" }) end
	else
		L.OnLevel(tonumber(level) or (UnitLevel and UnitLevel("player")) or 0)
	end
end)
