local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s)
	s = s:gsub("|TInterface\\MoneyFrame\\UI%-(%a)%a-Icon[^|]*|t", function(l) return l:lower() end):gsub("|T[^|]*|t ?", "")
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function fire(e, ...) T.events[e].scripts.OnEvent(nil, e, ...) end
local function hover(id)
	GameTooltip.lines = {}; GameTooltip.dropPalFor = nil
	PalTip.has[GameTooltip] = nil; PalTip.hinted[GameTooltip] = nil
	NS.Tooltip.Fill(GameTooltip, id)
	PalTip.Finish(GameTooltip)
	return strip(table.concat(GameTooltip.lines, "\n"))
end
fire("ADDON_LOADED", "DropPal")
ok(DropPalDB and DropPalDB.settings.tip == true, "defaults filled")
ok(DropPalMinimapButton ~= nil, "minimap button made")

local t = hover(5191)
out(t)
ok(t:find("Best drop"), "header")
ok(t:find("Edwin VanCleef The Deadmines, level 21 elite = 20%%"), "VanCleef 20% in Deadmines")

t = hover(2589)
out(t)
ok(select(2, t:gsub("\n", "")) == 2, "one source and the Shift line without shift")
ok(t:find("Hold Shift: 2 more drops"), "one Shift line at the bottom")
T.shift = true
t = hover(2589)
out(t)
ok(t:find("Drops from"), "header with many")
ok(select(2, t:gsub("\n", "")) >= 3, "more sources with shift")
T.shift = false

t = hover(2772)
out(t)
ok(not t:find("314 opened") and t:find("Hold Shift"), "Forever observed count behind Shift")
T.shift = true
t = hover(2772)
ok(t:find("314 opened"), "Shift: Forever observed count shown")
T.shift = false

-- a Forever-only item
local fid
for id, raw in pairs(NS.items) do if id > 200000 and raw:find("^u") then fid = id; break end end
t = hover(fid)
out(fid, t)
ok(t:find("Best drop"), "Forever-only item has a source")

-- world drop only
local wid
for id, raw in pairs(NS.items) do if raw:find("^w") then wid = id; break end end
t = hover(wid)
out(wid, t)
ok(t:find("Any creature levels? [%d%-]+ = [<%d]"), "world drop line")
DropPalDB.settings.world = false
ok(hover(wid) == "", "world drops can be switched off")
DropPalDB.settings.world = true

DropPalDB.settings.tip = false
ok(hover(5191) == "", "tooltip switch off hides all")
DropPalDB.settings.tip = true
ok(hover(17) == "", "item with no source adds nothing")

-- every entry parses and describes
local n, bad = 0, 0
for id in pairs(NS.items) do
	local list = NS.Tooltip.Sources(id)
	if not list or #list == 0 then bad = bad + 1 end
	for _, s in ipairs(list or {}) do
		local name = NS.Tooltip.Describe(s)
		if not name or name:find("^creature %d") or name:find("^object %d") then bad = bad + 1 end
	end
	n = n + 1
end
out(n, "items,", bad, "unnamed")
ok(bad < n / 100, "nearly every source has a name")

NS.Minimap.ToggleMenu(nil)
ok(DropPalMenu ~= nil, "menu builds")

-- the journal
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = p end return table.unpack(t) end
TARGET = "npc"
function SetPortraitTexture() end
function UnitExists(u) return u == "target" and TARGET ~= nil end
function UnitIsPlayer(u) return false end
function UnitGUID(u) if u == "target" then return "Creature-0-5250-1-37-7118-0000123456" end end
function UnitPlayerControlled() return false end
function UnitClassification() return "elite" end
function UnitCreatureType() return "Humanoid" end
function UnitName(u) if u == "target" then return "Jaedenar Darkweaver" end return "Me" end
function UnitLevel() return 54 end
function GetSpellInfo(id) return "Spell" .. id, nil, 136197 end
T.items[11515] = { "Corrupted Soul Shard", 1, 50, 12, 0 }
function IsModifiedClick() return true end
function ChatEdit_InsertLink(l) LINKED = l end
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "LeftButton")
local W = DropPalEnemyFrame
ok(W and W:IsShown(), "left click opens the journal")
local n = W.npc
ok(W.title:GetText() == "Jaedenar Darkweaver", "page title")
ok(W.sub:GetText() == "Elite Humanoid", "sub line " .. W.sub:GetText())
ok(strip(n.stats.level.value:GetText()) == "54", "level from the target")
ok(n.stats.zone.value:GetText() == "Felwood", "location " .. tostring(n.stats.zone.value:GetText()))
ok(n.stats.health.value:GetText():find("^~"), "health estimate marked ~")
ok(n.spells[1]:IsShown() and n.spells[1].id == 11962, "first ability Immolate")
ok(n.drops[1].name:GetText():find("Corrupted Soul Shard"), "first drop named")
ok(n.drops[1].cols[2]:GetText() == "35%", "35%")
n.drops[1].scripts.OnClick(n.drops[1]); ok(LINKED == "item:11515", "shift-click links")
n.drops[1].scripts.OnEnter(n.drops[1]); n.spells[1].scripts.OnEnter(n.spells[1])
ok(rawget(W.list.rows[1], "it") and W.list.rows[1].it.header == "Your target", "list shows your target")
T.events.UNIT_SPELLCAST_CHANNEL_START.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "target", "c", 12345)
ok(DropPalDB.seen[7118][12345], "learned a cast")
T.RunTimers()
local found
for _, r in ipairs(n.spells) do if r:IsShown() and r.id == 12345 then found = r end end
ok(found, "learned cast shows")
-- click a drop: item page with who drops it
function IsModifiedClick() return false end
n.drops[1].scripts.OnClick(n.drops[1])
ok(W.item:IsShown() and not W.npc:IsShown(), "click a drop opens its item page")
ok(W.title:GetText():find("Corrupted Soul Shard"), "item title")
ok(W.item.by[1]:IsShown(), "dropped-by rows")
local firstBy = W.item.by[1].id
ok(firstBy and NS.Enemy.Get(firstBy), "dropped-by row is a known creature")
ok(W.back:IsEnabled() ~= false, "back is possible")
NS.Window.Go(-1)
ok(W.npc:IsShown() and W.title:GetText() == "Jaedenar Darkweaver", "back returns to the creature")
NS.Window.Go(1)
ok(W.item:IsShown(), "forward returns to the item")
-- search
W.search.text = "mottled"
W.search.scripts.OnTextChanged(W.search)
local hdr, boar, item
for _, it in ipairs(W.list.rows) do
	local x = rawget(it, "it")
	if x and x.header == "Creatures" then hdr = x end
	if x and x.kind == "npc" and x.text == "Mottled Boar" then boar = it end
end
ok(hdr and hdr.right:find("found"), "creature results counted")
ok(boar, "Mottled Boar found")
boar.scripts.OnClick(boar)
ok(W.title:GetText() == "Mottled Boar" and n.stats.health.value:GetText() == "42 - 55", "search result opens with Forever health " .. tostring(n.stats.health.value:GetText()))
W.search.text = "runecloth"
W.search.scripts.OnTextChanged(W.search)
local rc, child
for _, it in ipairs(W.list.rows) do
	local x = rawget(it, "it")
	if x and x.kind == "item" and x.id == 14047 then rc = it end
	if rc and not child and x and x.child then child = it end
end
ok(rc and rc.it.right == "Dropped by", "item result says dropped by")
ok(child and child.it.kind == "npc", "item result lists its best dropper")
W.search.scripts.OnEnterPressed(W.search)
W.search.text = ""
W.search.scripts.OnTextChanged(W.search)
local recent
for _, it in ipairs(W.list.rows) do if rawget(it, "it") and it.it.header == "Recently viewed" then recent = true end end
ok(recent, "empty search shows recently viewed")
-- follows the target, by name when the GUID is hidden
function UnitGUID() return nil end
function UnitName(u) return "Hogger" end
fire("PLAYER_TARGET_CHANGED")
ok(W.title:GetText() == "Hogger" and n.spells[1].id == 6730, "follows target, found by name")
issecretvalue = function(v) return v == "Hogger" end
fire("PLAYER_TARGET_CHANGED")
ok(n.empty:IsShown() and n.empty.title:GetText():find("hides"), "hidden creature explained")
-- in a dungeon: offer the creatures that fit, pick one
local function listHas(text)
	for _, r in ipairs(W.list.rows) do if r:IsShown() and r.text:GetText() and r.text:GetText():find(text, 1, true) then return r end end
end
GetInstanceInfo = function() return "Blackrock Depths", "party" end
UnitClassification = function() return "elite" end
UnitLevel = function() return 57 end
UnitCreatureType = function() return "Humanoid" end
issecretvalue = function(v) return v == "Hogger" end
NS.Window.SetEncounter(nil)
fire("PLAYER_TARGET_CHANGED")
local cands = NS.Window.Candidates("target")
local names = {}
for _, d in ipairs(cands) do names[d.name] = true end
ok(names["General Angerforge"] and names["Ambassador Flamelash"] and not names["Lord Roccor"] and not names["Anvilrage Overseer"], "dungeon creatures that fit level/rank/type")
ok(n.empty:IsShown() and n.empty.text and true, "hidden: asks to pick")
local row = listHas("General Angerforge")
ok(row ~= nil and listHas("Who is it?") ~= nil, "pick list on the left")
row.scripts.OnClick(row)
ok(W.title:GetText() == "General Angerforge" and W.sub:GetText():find("you picked it"), "picking opens its page")
-- one boss fight going on: straight to it
NS.Window.SetEncounter("General Angerforge")
fire("PLAYER_TARGET_CHANGED")
ok(W.title:GetText() == "General Angerforge" and W.sub:GetText():find("fighting"), "boss fight guessed")
NS.Window.SetEncounter(nil)
UnitLevel = function() return 51 end
UnitCreatureType = function() return "Elemental" end
UnitClassification = function() return "rareelite" end
fire("PLAYER_TARGET_CHANGED")
ok(W.title:GetText() == "Lord Roccor" and W.sub:GetText():find("only one"), "only match guessed")
-- Stratholme: 20+ elites fit, the model's display picks the one
GetInstanceInfo = function() return "Stratholme", "party" end
UnitLevel = function() return 59 end
UnitClassification = function() return "elite" end
UnitCreatureType = function() return "Undead" end
local P = NS.Window.Probe()
P.GetDisplayInfo = function() return 414 end
P.GetModelFileID = function() return 123456 end
fire("PLAYER_TARGET_CHANGED")
ok(W.title:GetText() == "Fleshflayer Ghoul" and W.sub:GetText():find("look"), "known by its look: " .. tostring(W.title:GetText()))
ok(DropPalDB.probe and DropPalDB.probe.display == 414, "probe recorded")
-- look not readable: the list stays; picking remembers the model file
P.GetDisplayInfo = function() return nil end
P.GetModelFileID = function() return 777 end
fire("PLAYER_TARGET_CHANGED")
ok(W.title:GetText() == "?", "unreadable look: still asks")
NS.Window.Pick(10463)
P.GetModelFileID = function() return 777 end
fire("PLAYER_TARGET_CHANGED")
ok(W.title:GetText() == "Shrieking Banshee" and W.sub:GetText():find("before"), "remembered pick by model")
P.GetDisplayInfo = function() return nil end
P.GetModelFileID = function() return nil end
GetInstanceInfo = function() return "Elwynn Forest", "none" end
UnitLevel = function() return 1 end
UnitClassification = function() return "normal" end
UnitCreatureType = function() return nil end
issecretvalue = nil
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "LeftButton")
ok(not W:IsShown(), "second click closes")
local was = DropPalMenu:IsShown()
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "RightButton")
ok(DropPalMenu:IsShown() ~= was, "right click toggles settings")

-- gold per kill / hour and your loot
function GetTime() return 0 end
function UnitGUID(u) return "Creature-0-5250-1-37-7118-0000123456" end
function UnitName(u) return "Jaedenar Darkweaver" end
T.items[14047] = { "Runecloth", 1, 50, 7, 1000 }
CashPalAPI = { AuctionPrice = function(id) if id == 14047 then return 3000 end end }
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "LeftButton")
ok(W:IsShown() and W.title:GetText() == "Jaedenar Darkweaver", "reopened on target")
local v = strip(n.valueText:GetText())
out("value:", v, "|", strip(n.stats.gph.value:GetText()))
ok(v == "~13s 93c per kill", "value per kill " .. v)
ok(strip(n.stats.gph.value:GetText()):find("^8g 35s at a kill a minute"), "gph default")
n.valueTip.scripts.OnEnter(n.valueTip)
local t0 = 0
function GetTime() return t0 end
function GetNumLootItems() return 1 end
function GetLootSlotLink() return "|cffffffff|Hitem:14047::::|h[Runecloth]|h|r" end
local corpse = 0
function GetLootSourceInfo() return "Creature-0-1-1-1-7118-" .. corpse, 2 end
for i = 1, 4 do corpse = i; t0 = i * 120; T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED") end
T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED") -- same corpse again: not a new kill, not new loot
T.RunTimers()
out("gph:", strip(n.stats.gph.value:GetText()))
ok(strip(n.stats.gph.value:GetText()):find("at your pace"), "pace from loot")
ok(n.stats.you.value:GetText() == "4 kills", "you looted 4 kills " .. tostring(n.stats.you.value:GetText()))
local rcRow
for _, r in ipairs(n.drops) do if r:IsShown() and r.id == 14047 then rcRow = r end end
ok(rcRow and rcRow.cols[1]:GetText() == "8", "looted column counts your runecloth " .. tostring(rcRow and rcRow.cols[1]:GetText()))
function GetLootSourceInfo() return "GameObject-0-1-1-1-1731-9", 1 end
T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED"); T.RunTimers()
ok(n.stats.you.value:GetText() == "4 kills", "ore node not a kill")
-- other Pals (MapPal's dungeon map) open the journal on a creature by name
ok(DropPalAPI and DropPalAPI.ShowEnemy("Baron Rivendare") == true and DropPalEnemyFrame:IsShown(), "DropPalAPI.ShowEnemy opens a boss by name")
ok(W.title:GetText() == "Baron Rivendare", "boss page")
ok(DropPalAPI.ShowEnemy("Grand Crusader Dathrohan / Balnazzar") == true, "a two-name map label still finds the boss")
ok(DropPalAPI.ShowEnemy("Nobody Made This Up") == false, "an unknown name says so")
ok(DropPalAPI.ShowItem(11515) == true and W.item:IsShown(), "DropPalAPI.ShowItem opens an item page")
do
	local list = DropPalAPI.DroppedBy(6889)
	local sw
	for _, e in ipairs(list) do if e.npc == 2971 then sw = e end end
	ok(DropPalAPI.version >= 3 and #list >= 3 and sw and sw.pct > 50 and sw.name == "Taloned Swoop" and list[1].pct >= list[#list].pct, "DroppedBy: Small Egg droppers, best first, with names")
	ok(DropPalAPI.FindItem("small eggs") == 6889 and DropPalAPI.FindItem("SMALL EGG") == 6889 and DropPalAPI.FindItem("zzz") == nil, "FindItem by name, any case, plural")
end
do -- (5) a dungeon's creatures for GroupPal's run coach
	local d = DropPalAPI.Dungeon("Stratholme")
	local baron
	for _, c in ipairs(d or {}) do if c.name == "Baron Rivendare" then baron = c end end
	ok(DropPalAPI.version >= 5 and d and #d > 20 and baron and baron.named and #baron.drops > 0, "Dungeon: Stratholme creatures incl. the Baron " .. tostring(d and #d))
	local spells = 0
	for _, c in ipairs(d or {}) do spells = spells + #c.spells end
	ok(spells > 0, "Dungeon: abilities named " .. spells)
	ok(DropPalAPI.Dungeon("Nowhere Land") == nil and DropPalAPI.Dungeon() == nil, "unknown dungeon / not in one gives nil")
end
do -- (6) Forever's own dungeons (item IDs + chances only; names come from the game)
	local d = DropPalAPI.Dungeon("City of Dalaran")
	local anomaly, atrexis
	for _, c in ipairs(d or {}) do
		if c.name == "Arcane Anomaly" then anomaly = c end
		if c.name == "Atrexis the Grave Knight" then atrexis = c end
	end
	ok(DropPalAPI.version >= 6 and anomaly and #anomaly.drops == 3 and anomaly.drops[1].pct > 30, "Forever: Dalaran boss with real chances")
	ok(atrexis and #atrexis.drops == 3 and atrexis.drops[1].pct < 0, "Forever: chance unknown kept as -1")
	ok(DropPalAPI.Dungeon("Hall of Thanes") ~= nil and DropPalAPI.Dungeon("Hall of Thanes").name == "The Hall of Thanes", "Forever: other spelling of a dungeon's name")
	local saved = GetInstanceInfo
	GetInstanceInfo = function() return "Some Secret Name", "party", 1, "", 5, 0, false, 3065 end
	local here = DropPalAPI.Dungeon()
	ok(here and here.name == "The Hall of Thanes", "Forever: dungeon you're in found by map id")
	GetInstanceInfo = saved
	ok(NS.Enemy.Pct(-1) == "unknown" and NS.Tooltip.Pct(-1) == "chance unknown", "unknown chance reads as words, not -1%")
	local list = NS.Tooltip.Sources(273031)
	ok(list and #list == 1 and list[1].id == 245999 and math.abs(list[1].pct - 33.2) < 0.01, "item tooltip: new Dalaran item has its boss, once")
	ok(select(2, NS.Tooltip.Describe(list[1])):find("City of Dalaran", 1, true), "item tooltip: says which dungeon")
	local l2 = NS.Tooltip.Sources(271201)
	ok(l2 and l2[1] and l2[1].pct < 0 and NS.Tooltip.Describe(l2[1]) == "Witherfang", "item tooltip: unknown-chance boss drop")
	local total = NS.Enemy.Value(NS.Enemy.Get(247126))
	ok(total == 0, "gold per kill ignores unknown chances")
	local named = 0
	for _ in pairs(NS.foreverZones) do named = named + 1 end
	ok(named == 11, "11 Forever dungeons and raids by map id")
end
do -- (7) loot counts pooled with the guild; boss loot in a dungeon tied to the fight that just ended
	function GetNormalizedRealmName() return "Forever" end
	function IsInGuild() return true end
	function GetGuildInfo() return "Pals" end
	local roster = { "Me-Forever", "Grukk-Forever" }
	function GetNumGuildMembers() return #roster end
	function GetGuildRosterInfo(i) return roster[i], "", 0, 60, "", "", "", "", true, 0, "WARRIOR" end
	NS.Kit.Comm.UpdateRoster()
	local GL, GS = NS.GuildLoot, NS.Kit.GuildShare
	ok(GL.share ~= nil, "guild share set up at load")
	local saved, savedSrc = GetInstanceInfo, GetLootSourceInfo
	GetInstanceInfo = function() return "Hall of Thanes", "party", 1, "", 5, 0, false, 3065 end
	T.events.ENCOUNTER_END.scripts.OnEvent(nil, "ENCOUNTER_END", 9, "Magmatus", 1, 5, 1)
	ok(NS.Enemy.boss and NS.Enemy.boss.id == 261316, "boss fight's name -> Magmatus")
	function GetLootSourceInfo() return nil end -- the game hides the corpse
	function GetNumLootItems() return 2 end
	local links = { 270230, 271095 }
	function GetLootSlotLink(i) return "|cff0070dd|Hitem:" .. links[i] .. "::::|h[x]|h|r" end
	function GetLootSlotInfo() return 134400, "x", 1 end
	T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED")
	T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED") -- a later window (trash): not the boss's
	local rec = DropPalDB.looted[261316]
	ok(rec and rec.k == 1 and rec.i[270230] == 1 and rec.i[271095] == 1, "boss kill and its loot counted once")
	local p = GL.Parse(GL.Serialize())
	ok(p[261316] and p[261316].k == 1 and p[261316].i[271095] == 1, "what you share reads back the same")
	ok(not GL.Serialize():find(GS.Enc(7118), 1, true), "classic creatures (known chances) aren't shared")
	local d = NS.Enemy.Get(261316)
	local before
	for _, dr in ipairs(d.drops) do if dr.id == 270230 then before = dr.pct end end
	ok(before and before < 0, "your one kill alone: still chance unknown")
	-- Grukk's DropPal shares 12 kills
	local E = GS.Enc
	GL.share:Store("Grukk-Forever", E(261316) .. ":" .. E(12) .. ":" .. E(270230) .. "=" .. E(3) .. "," .. E(299999) .. "=" .. E(6), "h1", "2.7.0")
	d = NS.Enemy.Get(261316)
	local hood, extra
	for _, dr in ipairs(d.drops) do
		if dr.id == 270230 then hood = dr end
		if dr.id == 299999 then extra = dr end
	end
	ok(hood and hood.guild == 13 and math.abs(hood.pct - 4 / 13 * 100) < 0.01, "guild chance: 4 of 13 kills " .. tostring(hood and hood.pct))
	ok(extra and math.abs(extra.pct - 6 / 13 * 100) < 0.01, "an item only guildies saw is added")
	local src
	for _, s in ipairs(NS.Tooltip.Sources(270230)) do if s.id == 261316 then src = s end end
	ok(src and src.guild and src.seen == 13 and NS.Tooltip.Seen(src) == "13 guild kills", "item tooltip uses the guild chance")
	local ad = DropPalAPI.Dungeon("Hall of Thanes")
	local mg
	for _, c in ipairs(ad) do if c.id == 261316 then mg = c end end
	local mp
	for _, dr in ipairs(mg and mg.drops or {}) do if dr.id == 270230 then mp = dr.pct end end
	ok(mp and mp > 30, "run coach (DropPalAPI.Dungeon) gets it too")
	DropPalDB.settings.guildShare = false
	ok(GL.share.cfg.enabled() == false, "switch off: you stop sending")
	DropPalDB.settings.guildShare = true
	GetInstanceInfo, GetLootSourceInfo = saved, savedSrc
end
do -- (4) a boss's short card for MapPal's dungeon map
	local b = DropPalAPI.Boss("Baron Rivendare")
	ok(DropPalAPI.version >= 4 and b and b.name == "Baron Rivendare" and #b.drops > 0 and #b.drops <= 8, "Boss card: Rivendare, up to 8 drops " .. tostring(b and #b.drops))
	local sorted, white = true, false
	for i, it in ipairs(b and b.drops or {}) do
		if it.quality and it.quality < 2 then white = true end
		local p = b.drops[i - 1]
		if p and (p.quality or 2) == (it.quality or 2) and p.pct < it.pct then sorted = false end
	end
	ok(sorted and not white, "no grey/white loot, best chance first within a quality")
	ok(b and #b.spells <= 6 and (#b.spells == 0 or b.spells[1].name), "abilities named, at most 6")
	ok(DropPalAPI.Boss("Grand Crusader Dathrohan / Balnazzar") ~= nil and DropPalAPI.Boss("Nobody Made This Up") == nil, "two-name labels found; unknown gives nil")
end
DropPalEnemyFrame:Hide()
out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 7) ~= "DropPal" then _G[g] = nil end end
	local m = _G["DropPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["DropPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "DropPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("DropPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   DropPal settings work with no other Pal loaded")
end
