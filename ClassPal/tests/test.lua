local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T[^|]*|t ?", ""):gsub("|H[^|]*|h", ""):gsub("|h", "")) end
local G, P, L = NS.Gear, NS.Plan, NS.Leveling

local np = T.NotePal()
local caught = {}
geterrorhandler = function() return function(e) caught[#caught + 1] = tostring(e) end end
Fire("ADDON_LOADED", "ClassPal")
ok(ClassPalDB and ClassPalDB.profile == "auto", "defaults filled")
Fire("PLAYER_LOGIN")
ok(ClassPalMinimapButton ~= nil, "minimap button made")
ok(type(ClassPalAPI) == "table" and ClassPalAPI.version == 1, "ClassPalAPI v1")
ok(WarlockPalAPI == ClassPalAPI, "answers as WarlockPalAPI when WarlockPal isn't there")
ok(np.tips.ClassPal and np.tips.ClassPal.opts.class == "MAGE", "owns the mage tips in NotePal")

-- every class gets a full list at 20, 40 and 60
local items = G.Items()
ok(#items > 4000, "item list parsed: " .. #items)
local ARMOR = { MAGE = 1, PRIEST = 1, WARLOCK = 1, ROGUE = 2, DRUID = 2, HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
	for _, lv in ipairs({ 20, 40, 60 }) do
		local picks = G.Compute(lv, class, "auto")
		local empty, bad = {}, {}
		for _, r in ipairs(G.ROWS) do
			local list = picks[r[2]] or {}
			local want = not (r[2] == "oh" and picks.twoHand) and not (r[2] == "ranged" and (class == "PALADIN" or class == "SHAMAN" or class == "DRUID"))
			if want and #list == 0 then empty[#empty + 1] = r[1] end
			for i = 1, math.min(3, #list) do
				local it = list[i].item
				if it.req > lv then bad[#bad + 1] = it.id .. " needs level " .. it.req end
				local t, n = it.type:sub(1, 1), tonumber(it.type:sub(2))
				if t == "a" and n >= 1 and n <= 4 then
					local max = ARMOR[class]
					if (class == "HUNTER" or class == "SHAMAN") and lv < 40 then max = 2 end
					if (class == "WARRIOR" or class == "PALADIN") and lv < 40 then max = 3 end
					if n > max then bad[#bad + 1] = it.id .. " armor a" .. n end
				end
			end
		end
		ok(#empty == 0 and #bad == 0, ("%s %d: every slot filled, usable (%s%s)"):format(class, lv,
			table.concat(empty, ","), table.concat(bad, ",")))
	end
end

-- class sets: the set decides (Virtuous Crown is the priest dungeon set 2)
local crown = G.ById(22080)
ok(crown and crown.cls == 16, "Virtuous Crown counts as priest gear")
ok(not G.Usable(crown, "WARLOCK", 60) and G.Usable(crown, "PRIEST", 60), "warlocks don't get it, priests do")
for _, p in ipairs(G.Compute(60, "WARLOCK", "affliction").head) do
	if p.item.id == 22080 then ok(false, "Virtuous Crown on the warlock list") end
end

-- set bonuses: a warlock set wins its slots when the bonus pays (raid gear on)
ClassPalDB.raid = true
local wp = G.Compute(60, "WARLOCK", "affliction")
ok(wp.sets and #wp.sets > 0, "warlock 60 with raid gear picks a set: " .. tostring(wp.sets and wp.sets[1] and wp.sets[1].set.name))
local setTop = 0
for _, r in ipairs(G.ROWS) do local p = wp[r[2]] and wp[r[2]][1]; if p and p.set then setTop = setTop + 1 end end
ok(setTop >= 2, "set pieces at the top of " .. setTop .. " slots")
local pk = ClassPalAPI.Picks(60)
ok(pk and pk.lists.head and pk.lists.head[1] and pk.lists.head[1].name and pk.lists.head[1].source, "Picks gives ranked lists with names and sources")
ClassPalDB.raid = false

-- spec: auto follows talents; a fixed spec sticks
ok(NS.Weights.For("MAGE", "auto").key == "frost", "talents pick Frost")
T.talents = { 0, 31, 0 }
ok(NS.Weights.For("MAGE", "auto").key == "fire", "talents pick Fire")
ClassPalDB.profile = "arcane"
ok(NS.Weights.For("MAGE", ClassPalDB.profile).key == "arcane", "set spec sticks")
ClassPalDB.profile = "auto"
NS.Changed()

ok(G.BonusScore(NS.SETS[517], 6, G.Weights("MAGE", nil, 60), 60) > 0, "game set bonus counts for a mage (Sorcerer's Regalia)")
-- spec and stat tuning are per character
ok(ClassPalCharDB and ClassPalCharDB.profile == "auto", "per-character settings made")
NS.SetProfile("arcane")
ok(ClassPalCharDB.profile == "arcane" and NS.Weights.For("MAGE").key == "arcane", "spec setting is per character")
local Tn = NS.Tuning
local base = G.Weights("MAGE", nil, 60).sp
Tn.Bump("arcane", "sp", 1)
ok(Tn.Scale("arcane", "sp") == 1.25 and math.abs(G.Weights("MAGE", nil, 60).sp - base * 1.25) < 1e-6, "click scales spell power up a step")
Tn.Bump("arcane", "sp", -1); Tn.Bump("arcane", "sp", -1)
ok(Tn.Scale("arcane", "sp") == 0.75, "right-click scales it down")
Tn.Reset("arcane")
ok(Tn.Scale("arcane", "sp") == 1 and not Tn.Changed("arcane"), "back to shipped")
-- hit cap: at 16% spell hit, hit stops counting
local hitBase = G.Weights("MAGE", nil, 60).hit
T.spellHit = 16.5
ok(G.Weights("MAGE", nil, 60).hit < hitBase * 0.1, "spell hit capped: hit counts almost nothing")
local rows = Tn.Rows("MAGE", 60)
local hitRow
for _, r in ipairs(rows) do if r.stat == "hit" then hitRow = r end end
ok(hitRow and hitRow.note and hitRow.note:find("capped"), "tuning row says why: " .. tostring(hitRow and hitRow.note))
ClassPalDB.caps = false
ok(G.Weights("MAGE", nil, 60).hit == hitBase, "caps off: hit counts in full")
ClassPalDB.caps = true
T.spellHit = 4
ok(G.Weights("MAGE", nil, 60).hit == hitBase, "below the cap: full hit")
T.spellHit = nil
ok(Tn.HitKind("WARRIOR", NS.Weights.Find("WARRIOR", "arms")) == "melee" and Tn.HitKind("HUNTER", NS.Weights.Find("HUNTER", "mm")) == "ranged", "hit kind per spec")
-- tank defense cap
T.defense = { 440, 0 }
local wp = G.Weights("WARRIOR", "prot", 60)
ok(wp.def < NS.Weights.Find("WARRIOR", "prot").w.def, "tank at the defense cap: defense counts less")
T.defense = nil
NS.SetProfile("auto")
NS.Changed()

-- the plan against what you wear (the end goal: last stage)
ok(NS.Stage() == "next", "stage: next upgrade by default")
NS.SetStage(#G.STAGES)
local plan = P.Build()
local head = plan.rows[1]
ok(head.label == "Head" and #head.picks > 0, "head row has picks")
ok(head.picks[1].e.gain > 0 and head.picks[1].e.pct == 100, "nothing worn: best head is a full upgrade")
local best = head.picks[1].item.id
T.worn[1] = "item:" .. best
NS.Changed()
plan = P.Build()
ok(plan.rows[1].picks[1].e.worn and plan.rows[1].picks[1].e.gain == 0, "wearing the best head: no gain")
local b = ClassPalAPI.BisFor(best)
ok(b and b.rank == 1 and b.worn and b.slot == "Head", "BisFor says worn #1 head")
ok(b.name == "item " .. best, "name while loading: item id (never stored)")
T.cached[best], T.names[best] = true, "Some Hood"
ok(ClassPalAPI.BisFor(best).name == "Some Hood", "name from the game once cached")
local ups = ClassPalAPI.Upgrades()
ok(#ups > 5, "upgrades listed: " .. #ups)
local sorted = true
for i = 2, #ups do if ups[i].gain > ups[i - 1].gain then sorted = false end end
ok(sorted, "upgrades best first")
for _, u in ipairs(ups) do if u.id == best then ok(false, "worn item is not an upgrade") end end
local places = ClassPalAPI.Places()
ok(#places > 0 and places[1].items[1] and type(places[1].place) == "string", "upgrades grouped by place: " .. tostring(places[1] and places[1].place))
local srcOK = true
for _, u in ipairs(ups) do if type(u.source) ~= "string" or u.source == "" then srcOK = false end end
ok(srcOK, "every upgrade says where it comes from")

-- sources in the suite's words
local function Src(raw) return P.Source({ src = G.ParseSource(raw) }) end
ok(Src("dRagnaros@2717") == "Ragnaros, Molten Core", "named boss: 'Boss, Place'")
local t, place = Src("z@209")
ok(t == "Shadowfang Keep" and place == "Shadowfang Keep", "drop in a dungeon: the dungeon")
ok(Src("z@40") == "World drop (Westfall)", "drop in a zone")
ok(Src("q123@40") == "Quest (Westfall)", "quest in a zone")
ok(Src("v@1519") == "Vendor (Stormwind City)", "vendor")
ok(Src("c197") == "Crafted" and Src("p") == "PvP", "crafted, pvp")

-- tooltip line
T.instant = { [best] = { "INVTYPE_HEAD", 4, 1 }, [9001] = { "INVTYPE_CHEST", 4, 4 } }
ok(rawget(_G, "GetItemInfoInstant") == nil, "mock: no global GetItemInfoInstant, like Forever")
local l, r, l2, r2 = NS.Tooltip.Line("item:" .. best)
ok(l and l:find("ClassPal") and strip(r):match("%d"), "tooltip: shows the item's points: " .. strip(tostring(r)))
ok(l2 and (strip(l2):find("vs") or strip(l2):find("you wear this")), "tooltip: second line compares to what you wear: " .. strip(tostring(l2)) .. " " .. strip(tostring(r2)))
local other = head.picks[2] and head.picks[2].item.id
if other then
	T.instant[other] = { "INVTYPE_HEAD", 4, 1 }
	local _, _, vl, vr = NS.Tooltip.Line("item:" .. other)
	ok(vl and strip(vl):find("vs what you wear") and strip(vr):match("[%+%-]?%d"), "tooltip: another head shows points vs yours: " .. strip(tostring(vl)) .. " " .. strip(tostring(vr)))
end
-- an off hand while you wear a two-hander: counted with the best main hand, against the two-hander
do
	local pk = P.Build().picks
	local twoH = G.Compute(60, "MAGE", nil, {}).twoHand and nil
	local staff, offh
	for _, it in ipairs(G.Items()) do
		if it.slot == "2h" and it.type == "w10" and it.req <= 60 and not staff and G.ItemScore(it, pk.w) > 40 then staff = it end
		if it.slot == "held" and it.req <= 60 and not offh and G.ItemScore(it, pk.w) > 5 then offh = it end
	end
	T.instant[staff.id] = { "INVTYPE_2HWEAPON", 2, 10 }
	T.instant[offh.id] = { "INVTYPE_HOLDABLE", 4, 0 }
	T.worn[16] = "item:" .. staff.id; NS.Changed()
	local c = P.Compare("item:" .. offh.id)
	local mh = P.Build().picks.oneMh[1]
	local expect = G.ItemScore(offh, pk.w) + mh.score - G.Worn(16, P.Build().w)
	ok(c and c.what:find("two%-hander") and math.abs(c.gain - expect) < 0.01, ("off hand vs your two-hander counts the best main hand: %s %.1f vs %.1f"):format(tostring(c and c.what), c and c.gain or -1, expect))
	T.worn[16] = nil; NS.Changed()
end
l, r = NS.Tooltip.Line("item:9001")
ok(strip(l):find("can't use"), "tooltip: plate on a mage says so")
ok(NS.Tooltip.Line("item:424242") == nil, "tooltip: nothing for non-gear")
local tip = T.Mock(); tip.GetItem = function() return "Some Hood", "item:" .. best end
local added = {}
tip.AddDoubleLine = function(_, a, b) added[#added + 1] = strip(a) .. " | " .. strip(tostring(b)) end
tip.AddLine = function(_, a) added[#added + 1] = strip(a) end
GameTooltip = tip
local postCall
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCall = fn end }
Enum = Enum or {}; Enum.TooltipDataType = Enum.TooltipDataType or { Item = 0 }
NS.Tooltip.Init()
ok(type(postCall) == "function", "tooltip: hooked on every item tooltip")
if postCall then postCall(tip, { id = best }) end
ok(#added >= 2 and added[1]:find("ClassPal") and added[1]:match("%d"), "tooltip: loot/item tooltip gets the points line: " .. table.concat(added, " / "))
TooltipDataProcessor = nil
ClassPalDB.tooltip = false
for _, f in ipairs({}) do end

-- window
NS.Window.Open()
local f = NS.Window.Frame()
ok(f and f:IsShown(), "window opens")
local function RowItem(i) return strip(f and NS.Window and select(2, NS.Window.RowText(P.Build().rows[i], nil)) or "") end
ok(RowItem(1):gsub(" %(set%)$", "") == "Some Hood", "head row shows the game's name: " .. RowItem(1))
local row2 = P.Build().rows[2]
local _, it2 = NS.Window.RowText(row2, 2)
ok(strip(it2):find("^#2 "), "second pick numbered")
NS.Window.ClickRow(2)
-- the clicked pick stays as your goal and the sheet shows it (a player: "set my goal and pin it")
do
	local r2 = P.Build().rows[2]
	ok(r2.pinned and r2.pinned.id == r2.picks[2].item.id and ClassPalCharDB.pins[r2.group] == r2.pinned.id, "click: pick #2 saved as the goal")
	local _, txt = NS.Window.RowText(r2)
	ok(strip(txt):find("^Goal "), "list row says Goal: " .. strip(txt))
	local info = NS.Sheet.SlotInfo()
	ok(info[2] and info[2].pick.id == r2.pinned.id and info[2].pick.pinned, "character sheet badge shows the goal")
	NS.Window.ClickRow(2, "RightButton")
	ok(not P.Build().rows[2].pinned and ClassPalCharDB.pins[r2.group] == nil, "right-click: back to the best pick")
end
-- Alt+click: on the NotePal list with the dungeon door
local dungeonPick
for _, row in ipairs(P.Build().rows) do
	for i = 1, math.min(3, #row.picks) do
		local e = row.picks[i].e
		if e and e.place and NS.ToNotePal.DOORS[e.place] and not dungeonPick then dungeonPick = e end
	end
end
ok(dungeonPick ~= nil, "a pick from a dungeon with a door")
if dungeonPick then
	ok(NS.ToNotePal.Toggle(dungeonPick) == "added", "Alt+click adds it")
	local task = np.Get("ClassPal", "bis:" .. dungeonPick.id)
	ok(task and task.map and task.map.mapID and strip(task.text):find("^Get %["), "task has text and the door: " .. strip(task and task.text or ""))
	ok(NS.ToNotePal.Toggle(dungeonPick) == "removed", "again takes it off")
end
NS.Window.tab = "train"; NS.Window.Refresh()
NS.Window.tab = "tune"; NS.Window.Refresh()
local tl = NS.Window.TuneLines()
ok(#tl > 4 and NS.Window.tune.rows[1]:IsShown(), "tuning tab lists the spec's stats: " .. #tl)
local firstStat, firstBase = tl[1].stat, tl[1].base
ok(NS.Window.SetTune(1, firstBase * 2), "typing a weight takes it")
ok(math.abs(NS.Tuning.Scale(NS.Window.tune.spec, firstStat) - 2) < 1e-6, "typed weight is kept for this spec")
ok(NS.Window.tune.rows[1].box._text == NS.Window.Num(firstBase * 2), "box shows your weight: " .. tostring(NS.Window.tune.rows[1].box._text))
ok(not NS.Window.SetTune(1, "abc"), "nonsense is ignored")
NS.Tuning.Reset(NS.Window.tune.spec)
ok(NS.Tuning.Scale(NS.Window.tune.spec, firstStat) == 1, "Reset puts it back")
NS.Window.tab = "gear"; NS.Window.Refresh()
ok(f.footer and strip(f.footer._text or ""):find("Upgrades"), "footer: " .. strip(f.footer and f.footer._text or ""))

-- leveling
T.level = 10
local tr = L.At(10)
ok(#tr > 0, "mage level 10 training: " .. table.concat(tr, ", "))
local before = #tr
local id1 = 122 -- Frost Nova, rank 1
T.known[id1] = true
ok(#L.At(10) == before - 1, "known spell left out")
-- race-only spells (portals etc.) only for those races
local raced, mine = 0, 0
for lv, list in pairs(NS.TRAINER.MAGE) do for _, row in ipairs(list) do if row[4] then raced = raced + 1 end end end
ok(raced > 0, "mage list has race-only spells: " .. raced)
-- a talent's later rank: hidden until you have the talent
local talentRow
for lv, list in pairs(NS.TRAINER.MAGE) do for _, row in ipairs(list) do if row[5] and not talentRow then talentRow = { lv, row } end end end
if talentRow then
	local name = "Spell" .. talentRow[2][1]
	local function Has(lv) for _, n in ipairs(L.At(lv)) do if n:find(name, 1, true) then return true end end end
	ok(not Has(talentRow[1]), "talent spell hidden without the talent")
	T.knownNames = { [name] = true }
	ok(not Has(talentRow[1]), "talent spell you have is not listed to train")
	T.knownNames = nil
end
-- later ranks of trainer spells show like any other (same name as a rank 1)
T.spellNames = { [5504] = "Conjure Water", [5505] = "Conjure Water" }
NS.Leveling.Reset()
local function Has10(n) for _, x in ipairs(L.At(10)) do if x == n then return true end end end
ok(Has10("Conjure Water (Rank 2)"), "rank 2 of a trainer spell shows")
T.spellNames = nil
NS.Leveling.Reset()
-- older ranks are known when a newer one is (the game only calls the newest known)
T.spellNames = { [5504] = "Conjure Water", [5505] = "Conjure Water", [116] = "Frostbolt", [205] = "Frostbolt" }
NS.Leveling.Reset()
T.known[205] = true
local l6 = table.concat(L.At(4), ","); local l8 = table.concat(L.At(8), ",")
ok(not l6:find("Frostbolt") and not l8:find("Frostbolt"), "Frostbolt rank 1 hidden once rank 2 is known")
T.known[205] = nil
-- a talent from your trees: hidden until you take it
T.talentList = { "Spell12494" }
NS.Leveling.Reset()
ok(not table.concat(L.At(10), ","):find("Spell12494"), "talent spell hidden: " .. table.concat(L.At(10), ","))
T.talentList = nil
T.spellNames = nil
NS.Leveling.Reset()
local tips = L.Tips(10)
ok(tips[1].head and strip(tips[1].text):find("Mage training"), "tips head")
ok(tips[2] and tips[2].text:find("^Train now:") and tips[2].add:find("^When at a trainer"), "tips train now with a task")
L.OnLevel(10)
local task = np.Get("ClassPal", "train:10")
ok(task and task.text:find("Train level 10 spells"), "level-up puts training on NotePal")
for _, row in ipairs(NS.TRAINER.MAGE[10]) do T.known[row[1]] = true end
L.TickTrained()
ok(np.Get("ClassPal", "train:10").done == true, "task ticks once every spell is learned")
T.class = "SHAMAN"; NS.Changed()
L.OnLevel(10)
ok(np.Get("ClassPal", "quest:2") ~= nil, "shaman level 10: fire totem quest on the list")
local lines = NS.Window.TrainLines()
ok(lines[1].kind == "head" and #lines >= 4, "training tab lines: " .. #lines)
local spellRows = 0
for _, l in ipairs(lines) do if l.kind == "spell" then spellRows = spellRows + 1; ok(not l.text:find(","), "one spell per row") break end end
NS.Window.tab = "train"; NS.Window.Open(); NS.Window.Refresh()
NS.Window.tab = "gear"
T.class = "WARLOCK"; NS.Changed()
T.faction = "Alliance"
local q10
for _, q in ipairs(L.Quests()) do if q.level == 10 then q10 = q.text end end
ok(q10 and q10:find("Stormwind"), "faction picks the right warlock quest")
T.faction = "Horde"; T.class = "MAGE"; T.level = 60; NS.Changed()

-- live stats: Forever gives hit as rating points (a player: a +10 agi, 0.5% hit cloak was "BiS #1")
do
	local gis = GetItemStats
	GetItemStats = function(link)
		if link:find("item:284866") then return { ITEM_MOD_AGILITY_SHORT = 10, ITEM_MOD_HIT_RATING_SHORT = 5, RESISTANCE0_NAME = 33 } end
		if link:find("item:272411") then return { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_HIT_RATING_SHORT = 10, ITEM_MOD_SPELL_POWER_SHORT = 16, RESISTANCE0_NAME = 46 } end
	end
	local ls = G.LiveStats("item:284866")
	ok(ls and ls.hit == 5, "live stats: 0.5% hit stays 5 rating: " .. tostring(ls and ls.hit))
	local w = G.Weights("WARLOCK", "affliction", 60)
	ok(G.Score(G.LiveStats("item:272411"), w) > G.Score(G.LiveStats("item:284866"), w) * 3, "Arcanoweave Cloak beats the agility cloak by far for Affliction")
	GetItemStats = gis
end

-- gear stages: the ladder at 60 (a player: "i need the ladder not the destination")
T.class = "WARLOCK"; T.level = 60; T.worn = {}; NS.SetStage("next")
local function ById(id) return G.ById(id) end
local stageOf = {}
for _, it in ipairs(G.Items()) do stageOf[G.Stage(it)] = (stageOf[G.Stage(it)] or 0) + 1 end
ok(stageOf[1] and stageOf[2] and stageOf[3] and stageOf[4] and stageOf[5], "stages: every stage has items")
local function FirstIn(zone) for _, it in ipairs(G.Items()) do if it.src.zone == zone and it.req >= 55 then return it end end end
ok(G.Stage(FirstIn(1584)) == 1 and G.Stage(FirstIn(2057)) == 2 and G.Stage(FirstIn(2717) or FirstIn(1977)) == 3
	and G.Stage(FirstIn(2677)) == 4 and G.Stage(FirstIn(3456)) == 5, "stages: BRD 1, Scholomance 2, MC/ZG 3, BWL 4, Naxx 5")
ok(G.Stage(G.ById(273942)) == 3, "stages: crafted epic set piece (Demonheart Spaulders) is not an easy step")
local lp = P.Build()
local lh = lp.rows[1]
ok(lh.stage == 1 and lh.picks[1] and G.Stage(lh.picks[1].item) == 1, "ladder: nothing worn -> head from the first stage")
T.worn[1] = "item:" .. lh.picks[1].item.id
NS.Changed()
lp = P.Build()
ok(lp.rows[1].stage > 1 and lp.rows[1].picks[1].e.gain > 0, "ladder: wearing it moves the head up a stage: " .. tostring(lp.rows[1].stage))
local topScore = G.Compute(60, "WARLOCK", nil, { stage = 5 }).head[1].score
local s1Score = G.Compute(60, "WARLOCK", nil, { stage = 1 }).head[1].score
ok(s1Score <= topScore, "stage 1 best is no better than the end goal")
NS.SetStage(2); lp = P.Build()
local only2 = true
for _, r in ipairs(lp.rows) do for _, pk in ipairs(r.picks) do if G.Stage(pk.item) > 2 then only2 = false end end end
ok(only2, "picking Dungeons: nothing past dungeons")
NS.SetStage(5); lp = P.Build()
local raidSeen = false
for _, r in ipairs(lp.rows) do for _, pk in ipairs(r.picks) do if pk.item.tag == "R" then raidSeen = true end end end
ok(raidSeen, "picking the last stage: raid gear shows even with the raid switch off")
-- an item the game can't load is never offered (a player saw "item 234550" in the list)
do
	local pk5 = G.Compute(60, "WARLOCK", nil, { stage = 5 })
	local top = pk5.head[1].item.id
	Fire("GET_ITEM_INFO_RECEIVED", top, false)
	local again = G.Compute(60, "WARLOCK", nil, { stage = 5 }).head[1].item.id
	ok(again ~= top and ClassPalDB.missing.ids[top], "item the game can't load is dropped from the list")
	ClassPalDB.missing = nil; NS.Changed()
end
-- PvP switch: off by default, and the list follows it
ClassPalDB.pvp = nil
local function HasP() for _, r in ipairs(G.ROWS) do for _, pk in ipairs(G.Compute(60, "WARLOCK", nil, { stage = 5 })[r[2]] or {}) do if pk.item.tag == "P" then return true end end end end
ok(not HasP(), "PvP rewards left out while the switch is off")
ClassPalDB.pvp = true; ok(HasP(), "PvP rewards counted once switched on"); ClassPalDB.pvp = nil
NS.SetStage("next"); ok(ClassPalCharDB.stage == nil, "next upgrade saved as the default")
-- the window's stage menu
NS.Window.Open()
NS.Window.ToggleStageMenu()
NS.Window.SetStage(2)
ok(ClassPalCharDB.stage == 2 and NS.Window.StageLabel() == "Dungeons", "window: stage menu sets Dungeons")
NS.Window.SetStage("next")
T.worn = {}; NS.Changed()

-- level-gated gear: a level 60 quest or quest line isn't offered before 60
T.class = "WARLOCK"; NS.Changed()
local function Has59(pred)
	local pk = G.Compute(59, "WARLOCK")
	for _, r in ipairs(G.ROWS) do for _, p in ipairs(pk[r[2]] or {}) do if pred(p.item) then return p.item.id end end end
end
ok(not Has59(function(it) return it.req > 59 end), "level 59: nothing that needs 60")
ok(G.ById(19848) and G.ById(19848).req == 60 and not Has59(function(it) return it.id == 19848 end), "Zandalar quest reward waits for 60")
ok(not Has59(function(it) return it.set == 518 or it.set == 1681 end), "Deathmist (level 60 quest line) waits for 60")
T.class = "MAGE"; NS.Changed()

-- character sheet (moved from WarlockPal): every class
local Sh = NS.Sheet
ok(Sh.Frame() ~= nil, "character sheet built")
Sh.Open("char")
ok(Sh.Frame():IsShown(), "character sheet opens")
ok(T.bound.ESCAPE == "ClassPalSheetClose", "Esc closes the sheet while it's open")
-- Skills tab on Forever: no skill line list, professions only
do
	local skills
	for _, p in ipairs(Sh.PANELS) do if p.key == "skills" then skills = p end end
	local gnsl = GetNumSkillLines
	GetNumSkillLines = nil
	GetProfessions = function() return 3, nil, nil, 5, 4 end
	local info = { [3] = { "Tailoring", 237, 300 }, [4] = { "Cooking", 299, 300 }, [5] = { "Fishing", 170, 225 } }
	GetProfessionInfo = function(i) local d = info[i]; return d[1], 1, d[2], d[3], 0, 0, 0, 0 end
	local items = skills and skills.items() or {}
	local names = {}
	for _, it in ipairs(items) do names[#names + 1] = it.head or it.name end
	ok(table.concat(names, ",") == "Professions,Tailoring,Secondary skills,Fishing,Cooking", "Skills tab reads professions on Forever: " .. table.concat(names, ","))
	GetNumSkillLines, GetProfessions, GetProfessionInfo = gnsl, nil, nil
end
-- an error while filling the sheet must not take Esc away (a player: "esc isnt closing character sheet again")
do
	local f = Sh.Frame()
	f:Hide(); T.bound.ESCAPE = nil
	local build, nerr = P.Build, #caught
	P.Build = function() error("boom") end
	Sh.Open("char")
	P.Build = build
	ok(T.bound.ESCAPE == "ClassPalSheetClose", "Esc still closes the sheet after an error filling it")
	for i = #caught, nerr + 1, -1 do table.remove(caught, i) end
end
local info = Sh.SlotInfo()
local nSlots, pick = 0, nil
for slot, d in pairs(info) do nSlots = nSlots + 1; if d.pick and not d.isWorn and not pick then pick = d end end
ok(nSlots >= 14, "best pick beside every slot: " .. nSlots)
ok(info[11] and info[12] and info[11].pick.id ~= info[12].pick.id, "two different rings for the two ring slots")
local function SecNames() local t = {} for _, s in ipairs(Sh.Sections()) do t[#t + 1] = s[1] end return table.concat(t, ",") end
ok(SecNames() == "Attributes,Spell,Defense", "mage stats: " .. SecNames())
T.class = "WARRIOR"; NS.SetProfile("prot"); NS.Changed()
ok(SecNames() == "Attributes,Tanking,Defense", "prot warrior stats: " .. SecNames())
NS.SetProfile("arms"); NS.Changed()
ok(SecNames() == "Attributes,Melee,Defense", "arms warrior stats: " .. SecNames())
T.class = "HUNTER"; NS.SetProfile("auto"); NS.Changed()
ok(SecNames() == "Attributes,Ranged,Defense", "hunter stats: " .. SecNames())
T.class = "MAGE"; NS.Changed()
Sh.Refresh()
if pick then
	T.alt = true
	Sh.BadgeClick({ data = pick, IsMouseOver = function() return false end })
	T.alt = false
	ok(np.Get("ClassPal", "bis:" .. pick.pick.id) ~= nil, "Alt+click a slot's pick puts it on NotePal")
	NS.ToNotePal.Toggle(pick.pick)
end
ok(ClassPalAPI.SheetOn() == true and ClassPalAPI.OpenSheet("char") == true, "other Pals can see and open the sheet")
NS.Window.OpenBeside(Sh.Frame())
ok(NS.Window.Frame():IsShown() and NS.Window.Frame().beside == Sh.Frame(), "Best in slot tab: list opens against the sheet")
Sh.Frame():Hide(); if Sh.Frame()._scripts.OnHide then Sh.Frame()._scripts.OnHide(Sh.Frame()) end
ok(not NS.Window.Frame():IsShown(), "and closes with it")
Sh.Open("char")
Sh.Toggle()
ok(not Sh.Frame():IsShown(), "sheet toggles shut")

-- settings rows all read
local readOK = true
for _, it in ipairs(NS.Minimap.ITEMS) do
	if it[2] then local okR, v = pcall(it[2]); if not okR or type(v) ~= "string" then readOK = false; out("row " .. tostring(it[1]) .. ": " .. tostring(v)) end end
end
ok(readOK, "every settings row reads")

-- Works alone: no other Pal loaded
NotePalAPI = nil; PalTip = nil; WarlockPalAPI = nil
local alone = true
for _, it in ipairs(NS.Minimap.ITEMS) do
	if it[2] then
		local okR, v = pcall(it[2])
		if not okR then alone = false; out("read " .. tostring(it[1]) .. ": " .. tostring(v)) end
		if it[1] == "New spells on my NotePal list" then ok(strip(v):find("needs NotePal"), "NotePal row says needs NotePal") end
	end
	if it[3] then local okC, e = pcall(it[3]); if not okC then alone = false; out("click " .. tostring(it[1]) .. ": " .. tostring(e)) end; pcall(it[3]) end
end
ok(alone, "every settings row reads and clicks without other Pals")
ok(NS.ToNotePal.Toggle(P.Build().list[1]) == nil and (T.said or ""):find("install NotePal"), "Alt+click without NotePal says so")
ok(pcall(L.OnLevel, 12) and pcall(L.TickTrained) and pcall(L.Init), "leveling without NotePal: no errors")
ok(pcall(NS.Window.Toggle) and pcall(NS.Window.Toggle), "window without other Pals")
ok(pcall(NS.Sheet.Open, "char") and pcall(NS.Sheet.Refresh) and pcall(NS.Sheet.Toggle), "character sheet without other Pals")
ok(#caught == 0, "no errors reported: " .. table.concat(caught, " / "))
T.cached = {}
ok(#ClassPalAPI.Upgrades() > 0, "upgrades without PalTip")

out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
