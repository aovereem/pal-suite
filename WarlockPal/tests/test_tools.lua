-- the newer tools: shards, trance, tracker, reminders, pet, life tap, drain soul
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
SPELLS[1120] = "Drain Soul"; SPELLS[1454] = "Life Tap"; SPELLS[755] = "Health Funnel"; SPELLS[706] = "Demon Armor"
SPELLS[6201] = "Create Healthstone"; SPELLS[17941] = "Shadow Trance"
KNOWN["Drain Soul"] = true; KNOWN["Life Tap"] = true; KNOWN["Health Funnel"] = true; KNOWN["Demon Armor"] = true
BOOK = { "Create Healthstone (Minor)", "Create Healthstone (Lesser)" }
C_SpellBook = nil
function GetNumSpellTabs() return 1 end
function GetSpellTabInfo() return "x", nil, 0, #BOOK end
function GetSpellBookItemName(i) return BOOK[i], "", 1000 + i end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
for _, k in ipairs({ "Shards", "Procs", "Tracker", "Reminders", "Pet", "LifeTap", "Dots" }) do check(ns[k].loaded, k .. " loaded") end

-- shards: 3 in backpack, soul bag (bag 1) has room -> gathered one per bag update
local SH = { id = 6265, name = "Soul Shard" }
BAGS[0].items = { [1] = SH, [2] = SH, [5] = SH, [6] = { id = 5, name = "Major Healthstone" } }
BAGS[1].items = { [1] = SH }
local S = ns.Shards
S:Scan()
check(S.count == 4 and S:HomeBag() == 1, "4 shards, soul bag found")
for i = 1, 4 do S:Tidy(); S:Scan() end
local inBag1 = 0 for _ in pairs(BAGS[1].items) do inBag1 = inBag1 + 1 end
check(inBag1 == 4, "all shards moved into the soul bag: " .. inBag1)
-- fill soul bag, extras outside get deleted on click
BAGS[1].size = 4
BAGS[0].items[3] = SH; BAGS[0].items[4] = SH
S:Scan()
check(#S:Extras() == 2, "2 extras once the soul bag is full")
S:DeleteExtras()
S:Scan()
check(S.count == 5 and DELETED == 1, "one click deletes one extra")
S:DeleteExtras()
S:Scan()
check(S.count == 4 and DELETED == 2, "second click deletes the other, 4 kept")
S:DeleteExtras()
check(DELETED == 2, "no extras left: nothing deleted")
-- the game blocks the delete: the shard goes back, no 'deleted' claim
BAGS[0].items[3] = SH
local realDelete, realClear = DeleteCursorItem, ClearCursor
DeleteCursorItem = function() end
ClearCursor = function() BAGS[0].items[3] = CURSOR; CURSOR = nil end
S:Scan(); S:DeleteExtras(); S:Scan()
check(CURSOR == nil and S.count == 5 and DELETED == 2, "blocked delete puts the shard back")
DeleteCursorItem, ClearCursor = realDelete, realClear
BAGS[0].items[3] = nil
S:Scan()

-- auto-delete: armed by extras, one shard per borrowed press
HOOKED = {}
hooksecurefunc = function(a, b, c) if type(a) == "string" then HOOKED[a] = b else HOOKED[b] = c end end
function UseAction() end
BAGS[0].items[3] = SH; BAGS[0].items[4] = SH
ns.db.shards.auto = true
S:Scan(); S:Arm()
check(S.armed and WarlockPalShardKeys ~= nil, "auto armed with 2 extras, key listener built")
local keysFrame = WarlockPalShardKeys
keysFrame._scripts.OnKeyDown(keysFrame, "W")
S:Scan()
check(DELETED == 3 and S.count == 5, "a key press deleted one")
keysFrame._scripts.OnKeyDown(keysFrame, "W")
check(DELETED == 3, "busy until the bags update")
S:Scan(); S:Arm()
WorldFrame._scripts.OnMouseDown(WorldFrame, "LeftButton")
S:Scan(); S:Arm()
check(DELETED == 4 and S.count == 4 and not S.armed, "world click deleted the last, disarmed")
-- a refused press kind is skipped from then on
BAGS[0].items[3] = SH
DeleteCursorItem = function() end
ClearCursor = function() BAGS[0].items[3] = CURSOR; CURSOR = nil end
S:Scan(); S:Arm()
keysFrame._scripts.OnKeyDown(keysFrame, "W")
check(S.refused.key and CURSOR == nil, "refused key press remembered, shard back")
DeleteCursorItem, ClearCursor = realDelete, realClear
keysFrame._scripts.OnKeyDown(keysFrame, "W")
check(DELETED == 4, "key presses no longer tried")
WorldFrame._scripts.OnMouseDown(WorldFrame, "LeftButton")
check(DELETED == 5, "clicks still work")
BAGS[0].items[3] = SH; S:Scan(); S:Arm()
HOOKED.UseAction()
check(DELETED == 6, "casting from an action button deletes one")
-- off: nothing armed
BAGS[0].items[3] = SH
ns.db.shards.auto = false
S:Scan(); S:Arm()
check(not S.armed, "auto off: not armed")
BAGS[0].items[3] = nil
S:Scan()
ns.db.shards.max = 3
S:Scan()
check(#S:Extras() == 1, "limit 3 -> 1 extra")
ns.db.shards.max = 0

-- shadow trance
UNITS.player = { auras = { { name = "Shadow Trance", spellId = 17941, duration = 10, expirationTime = GetTime() + 10 } } }
SOUND = 0
Fire("UNIT_AURA", "player")
check(ns.Procs.active and WarlockPalTrance._shown and SOUND > 0, "trance icon + sound")
UNITS.player.auras = {}
Fire("UNIT_AURA", "player")
check(not WarlockPalTrance._shown, "trance icon gone")

ns.db.shards.low = 0
-- reminders: no Demon Armor aura, healthstone in bags -> only armor
ns.Reminders:Refresh()
local todo = ns.Reminders.todo
check(#todo == 1 and todo[1].spell == "Demon Armor", "reminds Demon Armor only: " .. #todo)
BAGS[0].items[6] = nil
ns.Reminders:Refresh()
local spells = {}
for _, r in ipairs(ns.Reminders.todo) do spells[#spells + 1] = r.spell end
check(table.concat(spells, ",") == "Demon Armor,Create Healthstone (Lesser)", "healthstone highest rank: " .. table.concat(spells, ","))
check(WarlockPalRemind2._attr.macrotext == "/cast Create Healthstone (Lesser)", "button casts it")
UNITS.player.auras = { { name = "Demon Armor", duration = 1800, expirationTime = GetTime() + 1800 } }
ns.db.shards.low = 10
ns.Reminders:Refresh()
local hasShardWarn = false
for _, r in ipairs(ns.Reminders.todo) do if r.text:find("Soul Shard") then hasShardWarn = true end end
check(hasShardWarn, "low shard reminder")
ns.db.shards.low = 0
-- soulstone timer
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "ss", 20707)
SPELLS[20707] = "Soulstone Resurrection"
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "ss", 20707)
check(ns.db.reminders.soulstoneAt ~= nil, "soulstone use recorded")

-- life tap
POWER = { 20, 100 }
UNITS.player.hp = 90; UNITS.player.maxhp = 100
Tick()
check(WarlockPalLifeTap.glow._shown, "life tap lights at 20% mana / 90% hp")
UNITS.player.hp = 40
Tick()
check(not WarlockPalLifeTap.glow._shown, "life tap dim at 40% hp")
-- a HoT on you: lit even at 40% hp, with the can-I-tap band
local LT = ns.LifeTap
SPELLS[1454] = "Life Tap"; DESC[1454] = "Converts 155 health into 155 mana."
SPELLS[139] = "Renew"; DESC[139] = "Heals the target of 450 damage over 15 sec."
check(LT.ParseHot("Heals the target for 32 over 12 sec.") == 32, "parse rejuv")
check(LT.ParseHot("Heals a friendly target for 93 to 107 and another 98 over 21 sec.") == 98, "parse regrowth")
check(LT:TapCost() == 155, "tap cost from tooltip: " .. tostring(LT:TapCost()))
PlayerFrameHealthBar = CreateFrame("StatusBar"); LT:PlaceBand()
UNITS.player.auras = { { name = "Renew", duration = 15, expirationTime = GetTime() + 10, spellId = 139 } }
Tick()
check(LT.hotState == "aura" and WarlockPalLifeTap.glow._shown, "HoT lights the button even at 40% hp")
check(math.abs((LT.coming or 0) - 300) < 1 and LT.free, "Renew 10s of 15 left = 300 coming >= 155: free tap")
check(WarlockPalLifeTap.hot._text:find("FREE TAP"), "button says FREE TAP: " .. tostring(WarlockPalLifeTap.hot._text))
check(WarlockPalTapBand._shown and WarlockPalTapBand.heal._shown and WarlockPalTapBand.cost._shown, "band shows cost and healing")
-- a HoT we don't list (Forever's own, another class's) is found from its tooltip
SPELLS[99100] = "Blossom"; DESC[99100] = "Heals 400 health over 20 sec."
SPELLS[99101] = "Inner Fire"; DESC[99101] = "Increases armor by 300 for 10 min."
UNITS.player.auras = { { name = "Blossom", duration = 20, expirationTime = GetTime() + 10, spellId = 99100 },
  { name = "Inner Fire", duration = 600, expirationTime = GetTime() + 500, spellId = 99101 } }
Tick()
check(LT.hotState == "aura" and math.abs((LT.coming or 0) - 200) < 1, "unlisted HoT read from its tooltip: " .. tostring(LT.coming))
UNITS.player.auras = { { name = "Inner Fire", duration = 600, expirationTime = GetTime() + 500, spellId = 99101 } }
Tick()
check(LT.hotState == nil, "a buff that doesn't heal isn't a HoT")
UNITS.player.auras = {}
-- your own Siphon Life heals you: that's not a HoT
Fire("UNIT_COMBAT", "player", "HEAL", "", 30, 2); Advance(3); Fire("UNIT_COMBAT", "player", "HEAL", "", 30, 2)
Tick()
check(LT.hotState == nil, "drain heals don't count as a HoT")
check(ns.Debug:Probe():find("Life Tap: HoT none"), "debug shows life tap state")

-- pet
UNITS.pet = { name = "Kreel", hp = 20, maxhp = 100 }
Tick()
check(WarlockPalFunnel.glow._shown, "funnel lights when pet low")
check(WarlockPalPet._driver == "[nopet] hide; show", "pet bar shown only with a pet")
UNITS.pet.dead = true
Tick()
UNITS.pet = nil

-- tracker + drain soul
UNITS.target = { guid = "T1", name = "Ogre", hostile = true, hp = 1000, maxhp = 2000, auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18 } } }
Fire("UNIT_SPELLCAST_SENT", "player", "Ogre", "t1", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "t1", 25311)
Tick()
check(WarlockPalTracker._shown and WarlockPalTracker.rows[1].name._text == "Ogre", "tracker lists the mob")
check(WarlockPalDrainSoul == nil, "drain soul prompt removed")
BAGS[1].size = 20; ns.Shards:Scan()
for i = 1, 20 do Advance(0.1); UNITS.target.hp = UNITS.target.hp - 10; Tick() end
-- corruption runs out: shows missing (red)
UNITS.target.auras = {}
Advance(20); Tick()
local ic = WarlockPalTracker.rows[1].icons[1]
check(ic._shown and ic.tex._color and ic.tex._color[2] == 0.2, "expired DoT shows red")
Fire("UNIT_DIED", "T1")
Tick()
check(not WarlockPalTracker._shown, "tracker empties when mob dies")

-- tracker order: expiring first
UNITS.target = { guid = "T5", name = "Gnoll", hostile = true, hp = 900, maxhp = 2000, auras = {} }
Fire("UNIT_SPELLCAST_SENT", "player", "Gnoll", "o1", 980)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "o1", 980)
Advance(10)
Fire("UNIT_SPELLCAST_SENT", "player", "Gnoll", "o2", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "o2", 25311)
local mobs = ns.Tracker:Collect(GetTime())
local g
for _, m in ipairs(mobs) do if m.guid == "T5" then g = m end end
check(g and g.dots[1].def.key == "agony" and g.dots[2].def.key == "corruption", "agony (14s left) before corruption (18s)")
Fire("UNIT_DIED", "T5")
-- a DoT on the mob that we never saw cast is picked up from the debuff
UNITS.target = { guid = "T6", name = "Raptor", hostile = true, hp = 900, maxhp = 2000,
  auras = { { name = "Immolate", spellId = 348, duration = 15, expirationTime = GetTime() + 9 } } }
Advance(0.5); Tick(); Tick(); Tick(); Tick(); Tick()
check(ns.Dots.onUnit.T6 and ns.Dots.onUnit.T6.immolate, "immolate adopted from the debuff")
mobs = ns.Tracker:Collect(GetTime())
local found6 = false
for _, m in ipairs(mobs) do if m.guid == "T6" and m.dots[1].def.key == "immolate" then found6 = true end end
check(found6, "adopted immolate shows on the tracker")
Fire("UNIT_DIED", "T6")
-- tooltip wordings
local P = ns.Dots.ParseDot
local i1 = P("Corrupts the target, causing 822 Shadow damage over 18 sec.", 18, 3)
check(i1.total == 822 and i1.dur == 18, "parse: X Shadow damage over N sec")
local i2 = P("Causes 1,200 Shadow damage every 3 sec. for 18 sec.", 18, 3)
check(i2.total == 7200 and i2.dur == 18, "parse: per tick wording " .. tostring(i2.total))
local i3 = P("Burns the enemy for 10 to 14 Fire damage and then an additional 20 Fire damage over 15 sec.", 15, 3)
check(i3.total == 20 and i3.dur == 15, "parse: immolate wording " .. tostring(i3.total))
local i4 = P("Siphons 15 life from the target every 3 seconds for 30 sec.", 30, 3)
check(i4.total == 150, "parse: siphon per-tick wording " .. tostring(i4.total))
check(i3.direct == 12, "parse: immolate upfront hit " .. tostring(i3.direct))
-- status text
UNITS.target = { guid = "T9", name = "Ogre", hostile = true, hp = 900, maxhp = 2000, auras = {} }
Fire("UNIT_SPELLCAST_SENT", "player", "Ogre", "t9", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "t9", 25311)
local st = ns.Dots:StatusText()
out(st)
check(st:find("Corruption") and st:find("Ogre"), "status shows target and its DoTs")
check(WarlockPalDot_corruption._attr.macrotext == "/cast [@mouseover,harm,nodead][] Corruption", "mouseover corruption key")
-- own bar fallback when no target frame
TargetFrameHealthBar = nil; TargetFrame = nil
ns.Dots:Place()
check(ns.Dots.usingOwn and ns.Dots.placed, "falls back to its own bar when there's no target frame")
-- every page builds
for _, p in ipairs(ns.Shell.pages) do ns.Shell.ShowPage(p.key) end
check(ns.Shell.pages[1].key == "general" and ns.Shell.pages[#ns.Shell.pages].key == "debug", #ns.Shell.pages .. " pages, General first, Debug last")
for _, p in ipairs(ns.Shell.pages) do check(p.key ~= "gear" and p.key ~= "bis" and p.key ~= "sheet", "no gear page: " .. p.key) end
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
