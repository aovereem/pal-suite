local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s)
	s = tostring(s):gsub("|T[^|]*|t ?", "")
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function fire(e, ...) for _, f in ipairs(T.events[e]) do f.scripts.OnEvent(f, e, ...) end end
local function joined(lines) local t = {}; for _, l in ipairs(lines) do t[#t + 1] = strip((l[1] or "") .. " | " .. (l[2] or "")) end; return table.concat(t, "\n") end

fire("ADDON_LOADED", "GroupPal")
ok(GroupPalDB.settings.rollHelp == true, "defaults filled")
ok(GroupPalMinimapButton ~= nil, "minimap button made")

-- Party
local lines, summary = NS.Window.PartyLines()
local txt = joined(lines)
out(strip(summary)); out(txt)
ok(txt:find("Tank   Grukk  32"), "game role shown for the tank")
ok(txt:find("role%?   Me"), "no role yet for me")
ok(txt:find("Missing: Fortitude\n") or txt:find("Missing: Fortitude |"), "I'm missing Fortitude (priest in group)")
ok(not txt:find("Mark of the Wild"), "no druid, so Mark of the Wild isn't asked for")
ok(txt:find("Soulstone on Zul"), "soulstone seen on the priest")
ok(strip(summary):find("1 tank, 0 healer"), "role counts")
ok(strip(summary):find("%(no healer set%)"), "says no healer set")
-- click Zul's row to set healer
for _, l in ipairs(lines) do if strip(l[1]):find("Zul  30") then l[3]() end end
lines = NS.Window.PartyLines()
local zul; for _, l in ipairs(lines) do if strip(l[1]):find("Zul  30") then zul = strip(l[1]) end end
ok(zul and zul:find("^Tank"), "first click sets Tank")
NS.Party.CycleRole("Zul")
lines, summary = NS.Window.PartyLines()
for _, l in ipairs(lines) do if strip(l[1]):find("Zul  30") then zul = strip(l[1]) end end
ok(zul:find("^Healer"), "second click sets Healer")
ok(strip(summary):find("1 tank, 1 healer"), "healer counted")
local tankClick; for _, l in ipairs(lines) do if strip(l[1]):find("Grukk") then tankClick = l[3] end end
ok(tankClick == nil, "a role from the game can't be clicked over")

-- secret buffs
issecretvalue = function(v) return v == "SECRET" end
T.units.party3[4] = { "SECRET" }
lines = NS.Window.PartyLines()
ok(joined(lines):find("buffs hidden"), "hidden buffs say so")
T.units.party3[4] = {}

-- Prep
lines, summary = NS.Window.PrepLines()
txt = joined(lines)
out(strip(summary)); out(txt)
ok(txt:find("Only 5 bag slots free"), "bag space warning")
ok(txt:find("Soul Shards: 3"), "soul shards counted")
ok(txt:find("No Healthstone"), "healthstone reminder for warlocks")
ok(txt:find("Food and drink: 10"), "food counted")
ok(txt:find("Gear is in good repair %(lowest 80%%%)"), "durability ok")
ok(txt:find("Quests for Razorfen Kraul: 2 %(1 done%)"), "dungeon quests counted")
ok(not txt:find("Barrens"), "zone quests not counted")
ok(strip(summary):find("3 things to sort"), "summary counts warnings")
T.chestDur = 30
T.instance = "Razorfen Kraul"
txt = joined((NS.Window.PrepLines()))
ok(txt:find("Razorfen Kraul is for levels 29%-38 %(you're 31%)"), "level range in the dungeon")
ok(txt:find("Repair: Chest is at 30%%"), "repair warning")
local warns = NS.Prep.Announce()
ok(#warns == 4 and T.printed[#T.printed]:find("before you pull"), "chat warning on entering")
GroupPalDB.settings.prepChat = false
local n = #T.printed
NS.Prep.Announce()
ok(#T.printed == n, "chat warning can be switched off")
GroupPalDB.settings.prepChat = true

-- Loot
local a = NS.Loot.Advise("item:100")
out(strip(NS.Loot.Text(a)))
ok(strip(a.advice):find("^Need"), "cloth hood is a Need for a warlock")
ok(strip(a.lines[1]):find("Item level 34 vs your Head 20"), "ilvl compared")
ok(strip(NS.Loot.Text(a)):find("Fits Zul"), "priest also fits cloth")
a = NS.Loot.Advise("item:101")
out(strip(NS.Loot.Text(a)))
ok(strip(a.advice):find("^Greed: let them Need"), "mail helm: greed, let them need")
ok(strip(NS.Loot.Text(a)):find("You can't use it %(mail%)"), "can't use mail")
ok(strip(NS.Loot.Text(a)):find("Fits Kaz") == nil and strip(NS.Loot.Text(a)):find("Fits"), "mail fits the level-32 warrior only")
a = NS.Loot.Advise("item:103")
ok(strip(a.advice):find("^Need") and strip(NS.Loot.Text(a)):find("Anyone can wear it"), "empty ring slot = upgrade, anyone")
ok(strip(NS.Loot.Text(a)):find("Worth: vendor"), "vendor value shown")
CashPalAPI = { AuctionPrice = function() return 25000 end }
ok(strip(NS.Loot.Text(NS.Loot.Advise("item:103"))):find("auction"), "CashPal auction price used when loaded")
CashPalAPI = nil

T.rolls[7] = "item:100"
fire("START_LOOT_ROLL", 7, 60000)
ok(GroupPalRollPanel and GroupPalRollPanel:IsShown(), "roll panel shown")
ok(#GroupPalDB.history == 1, "roll kept in history")
fire("CANCEL_LOOT_ROLL", 7)
ok(not GroupPalRollPanel:IsShown(), "roll panel hides after you roll")
T.rolls[8] = "item:102"
fire("START_LOOT_ROLL", 8, 60000)
ok(#GroupPalDB.history == 1, "white items skipped by default")
lines = NS.Window.LootLines()
ok(#lines == 1 and strip(lines[1][1]):find("Cloth Hood"), "loot tab lists the roll")

-- window and clicks
GroupPalMinimapButton.scripts.OnClick(GroupPalMinimapButton, "LeftButton")
ok(GroupPalFrame:IsShown(), "left-click opens the window")
GroupPalMinimapButton.scripts.OnClick(GroupPalMinimapButton, "RightButton")
ok(GroupPalMenu and GroupPalMenu:IsShown(), "right-click opens settings")
GroupPalMinimapButton.scripts.OnEnter(GroupPalMinimapButton)

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do _G[g] = nil end
	local m = _G["GroupPalMenu"]
	assert(m and m.rows and #m.rows > 0, "GroupPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local okR, v = pcall(item[2])
			if not okR then error("GroupPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
		item[3]()
	end
	ok(type(NS.Loot.Advise("item:103")) == "table", "roll help works without CashPal")
	out("ok   GroupPal settings work with no other Pal loaded")
end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
