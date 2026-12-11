-- Drain channels on the band, Shadowburn kill icon, immune mob types.
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local function near(a, b) return a and math.abs(a - b) < 0.5 end
local ns = addon
local D = ns.Dots
local function Ticks(n) for _ = 1, n do Tick() end end

---------------------------------------------------------------------------
-- Drain Life while channeling
---------------------------------------------------------------------------
SPELLS[689] = "Drain Life"; SPELLS[1120] = "Drain Soul"
DESC[689] = "Transfers 10 health every 1 sec from the target to the caster. Lasts 5 sec."
DESC[1120] = "Drains the soul of the target, causing 55 Shadow damage over 15 sec."
local BOAR = "Creature-0-1-2-3-1111-0000AAAA"
UNITS.target = { guid = BOAR, name = "Boar", hostile = true, hp = 90, maxhp = 500, auras = {} }
local chan -- { start, stop } in seconds
function UnitChannelInfo(u)
  if u ~= "player" or not chan then return nil end
  return "Drain Life", "", 1, chan[1] * 1000, chan[2] * 1000, false, nil, false, 689
end
local t0 = GetTime()
chan = { t0, t0 + 5 }
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "c1", 689)
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "c1", 689)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 689)
local e = D.onUnit[BOAR] and D.onUnit[BOAR].drainlife
check(e and e.channel and e.n == 5 and e.upto == 5, "Drain Life tracked on the target with 5 ticks")
-- (50 health + 100 spell damage x 0.5) over 5 ticks = 20 a tick
check(near(D:Remaining(BOAR, GetTime()), 100), "whole channel counts: " .. tostring(D:Remaining(BOAR, GetTime())))
Tick()
check(D.lethalNow, "100 left vs 90 health: lethal")
Advance(2.05)
check(near(D:Remaining(BOAR, GetTime()), 60), "2 ticks in: 3 left = 60")
-- pushback: the channel now ends a second early
chan = { t0, t0 + 4 }
Fire("UNIT_SPELLCAST_CHANNEL_UPDATE", "player")
check(near(D:Remaining(BOAR, GetTime()), 40), "pushback drops a tick: " .. tostring(D:Remaining(BOAR, GetTime())))
-- moved: channel stops halfway to the next tick
Advance(0.5)
chan = nil
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
check(near(D:Remaining(BOAR, GetTime()), 0), "stopped: nothing left")
Tick()
check(not D.lethalNow, "no longer lethal after the stop")
Advance(1); D:Remaining(BOAR, GetTime())
check(not (D.onUnit[BOAR] and D.onUnit[BOAR].drainlife), "stopped channel cleared")
check(D.byName["Drain Life"] == nil, "Drain Life never treated as a cast DoT")

-- Drain Soul with no castGUID on the channel start: uses the last cast sent
UNITS.target.hp = 400
t0 = GetTime(); chan = { t0, t0 + 15 }
UnitChannelInfo = function(u) if chan then return "Drain Soul", "", 1, chan[1] * 1000, chan[2] * 1000, false, nil, false, 1120 end end
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "c2", 1120)
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", nil, 1120)
local ds = D.onUnit[BOAR] and D.onUnit[BOAR].drainsoul
check(ds and ds.n == 5, "Drain Soul tracked (5 ticks of 3 sec)")
check(near(D:Remaining(BOAR, GetTime()), 55 + 50), "Drain Soul size from tooltip + spell damage")
check(D:StatusText():find("%(channel%)"), "status marks the channel")
chan = nil; Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
Fire("UNIT_DIED", BOAR)

-- the meter learns Drain Life too
do
  ns.db.dots.factor = {}
  UNITS.target = { guid = "Creature-0-1-2-3-1111-0000BBBB", name = "Boar", hostile = true, hp = 900, maxhp = 900, auras = {} }
  Fire("PLAYER_REGEN_DISABLED")
  t0 = GetTime(); chan = { t0, t0 + 5 }
  UnitChannelInfo = function(u) if chan then return "Drain Life", "", 1, chan[1] * 1000, chan[2] * 1000, false, nil, false, 689 end end
  Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "c3", 689)
  Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "c3", 689)
  Advance(5.01); chan = nil
  Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
  C_DamageMeter = { GetCombatSessionSourceFromType = function() return { combatSpells = { { spellID = 689, totalAmount = 150 } } } end }
  Fire("PLAYER_REGEN_ENABLED")
  C_DamageMeter = nil
  check(ns.db.dots.factor["Drain Life"] and math.abs(ns.db.dots.factor["Drain Life"] - 1.5) < 0.01,
    "meter: Drain Life 150 over 5 ticks = 30 a tick (x1.5): " .. tostring(ns.db.dots.factor["Drain Life"]))
  ns.db.dots.factor = {}
end

---------------------------------------------------------------------------
-- Immune mob types
---------------------------------------------------------------------------
check(D.KindKey("Creature-0-1-2-3-4567-00ABCDEF", { name = "Corruption" }) == "4567:Corruption", "kind key from creature GUID")
check(D.KindKey("Player-1-00000001", { name = "Corruption" }) == nil, "players have no kind")
check(D.KindKey("plate:nameplate1", { name = "Corruption" }) == nil, "nameplate keys have no kind")

local n = 0
local function Golem()
  n = n + 1
  local g = "Creature-0-1-2-3-2222-0000000" .. n
  UNITS.target = { guid = g, name = "Golem", hostile = true, hp = 300, maxhp = 300, auras = {} }
  return g
end
local function CastCorruption(g)
  Fire("UNIT_SPELLCAST_SENT", "player", "Golem", "i" .. n, 25311)
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "i" .. n, 25311)
  return D.onUnit[g] and D.onUnit[g].corruption
end
-- debuffs readable, none shows up: failed to land (twice -> immune kind)
local g = Golem()
check(CastCorruption(g), "cast on golem 1")
Advance(1.5); Ticks(5)
check(not (D.onUnit[g] and D.onUnit[g].corruption), "no debuff: dropped")
check(ns.db.dots.immune["2222:Corruption"] == 1, "golems counted once")
-- a resist is bad luck, not immunity
g = Golem()
CastCorruption(g)
Fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
check(not (D.onUnit[g] and D.onUnit[g].corruption), "resisted cast dropped")
Advance(1.5); Ticks(5)
check(ns.db.dots.immune["2222:Corruption"] == 1, "resist doesn't count toward immune")
g = Golem()
CastCorruption(g)
Advance(1.5); Ticks(5)
check(ns.db.dots.immune["2222:Corruption"] == 2, "second failure: golems immune")
-- next golem: tracked but not counted until it ticks
g = Golem()
local ce = CastCorruption(g)
check(ce and ce.waiting, "new cast waits for a first tick")
check(D:Remaining(g, GetTime()) == 0, "not on the band yet")
check(D:StatusText():find("this kind of mob was immune"), "status explains the wait")
-- other spells and other mobs are unaffected
local boar = "Creature-0-1-2-3-1111-0000CCCC"
UNITS.target = { guid = boar, name = "Boar", hostile = true, hp = 300, maxhp = 300, auras = {} }
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "b1", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "b1", 25311)
check(D.onUnit[boar].corruption and not D.onUnit[boar].corruption.waiting and D:Remaining(boar, GetTime()) > 0, "boars still count at once")
Fire("UNIT_DIED", boar)
-- the golem's debuff shows after all: not immune any more
UNITS.target = { guid = g, name = "Golem", hostile = true, hp = 300, maxhp = 300,
  auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 } } }
Advance(0.5); Ticks(5)
check(ns.db.dots.immune["2222:Corruption"] == nil, "debuff on a golem clears the immunity")
check(D:Remaining(g, GetTime()) > 0, "and it counts")
Fire("UNIT_DIED", g)

-- auras hidden (open world combat): the tick rhythm decides
ns.db.dots.immune = {}
issecretvalue = function(v) return v == "SECRET" end
C_Secrets = { ShouldAurasBeSecret = function() return true end, ShouldUnitAuraIndexBeSecret = function() return true end }
g = Golem()
Fire("UNIT_COMBAT", "target", "WOUND", "", "SECRET", 4) -- some fire hit: school readable
CastCorruption(g)
Advance(7); Ticks(5)
check(not (D.onUnit[g] and D.onUnit[g].corruption), "never ticked: dropped")
check(ns.db.dots.immune["2222:Corruption"] == 1, "counted once from the ticks")
g = Golem(); CastCorruption(g)
Fire("UNIT_COMBAT", "target", "IMMUNE", "", 0, 32)
check(ns.db.dots.immune["2222:Corruption"] == 3, "the game saying IMMUNE counts double")
g = Golem()
ce = CastCorruption(g)
check(ce.waiting, "waiting on the next golem")
Advance(3); Fire("UNIT_COMBAT", "target", "WOUND", "", "SECRET", 32)
check(ce.seen and not ce.waiting and ns.db.dots.immune["2222:Corruption"] == nil, "a tick lands: counted, immunity forgotten")
check(D:Remaining(g, GetTime()) > 0, "on the band after its tick")
issecretvalue = nil; C_Secrets = nil
Fire("UNIT_DIED", g)

---------------------------------------------------------------------------
-- Shadowburn
---------------------------------------------------------------------------
SPELLS[17877] = "Shadowburn"
DESC[17877] = "Instantly blasts the target for 87 to 99 Fire damage. If the target dies within 5 sec of Shadowburn, and yields experience or honor, the caster gains a Soul Shard."
UNITS.target = { guid = "Creature-0-1-2-3-3333-00000001", name = "Kobold", hostile = true, hp = 100, maxhp = 400, auras = {} }
Ticks(12)
check(D.sbDamage == nil and not WarlockPalShadowburn._shown, "unknown spell: no icon")
KNOWN.Shadowburn = true
ns.Shards.count = 3 -- (a shard in the bags)
Fire("SPELLS_CHANGED")
Ticks(12)
check(D.sbDamage and math.abs(D.sbDamage - (87 + 100 * 0.43)) < 0.01, "low end + 43% of spell damage: " .. tostring(D.sbDamage))
check(WarlockPalShadowburn._shown, "icon fed on the target frame")
check(D:StatusText():find("Shadowburn: at least 130 damage"), "status shows the estimate")
-- nameplate icons for every hostile plate
local pA = { namePlateUnitToken = "nameplate1", UnitFrame = { healthBar = CreateFrame("StatusBar") } }
local pB = { namePlateUnitToken = "nameplate2", UnitFrame = { healthBar = CreateFrame("StatusBar") } }
UNITS.nameplate1 = UNITS.target
UNITS.nameplate2 = { guid = "Creature-0-1-2-3-3333-00000002", name = "Kobold", hostile = true, hp = 400, maxhp = 400, auras = {} }
C_NamePlate.GetNamePlates = function() return { pA, pB } end
Tick()
check(D.plateSb[pA] and D.plateSb[pA]._shown and D.plateSb[pB] and D.plateSb[pB]._shown, "icon fed on each enemy nameplate")
-- no shard: no icon
ns.Shards.loaded, ns.Shards.count = true, 0
Tick()
check(not WarlockPalShadowburn._shown and not D.plateSb[pA]._shown, "hidden with no Soul Shard")
ns.Shards.count = 3
ns.db.dots.shadowburn = false
Ticks(12)
check(not WarlockPalShadowburn._shown and not D.plateSb[pA]._shown, "switched off")
ns.db.dots.shadowburn = true
ns.db.dots.onPlate = false; Ticks(12)
check(WarlockPalShadowburn._shown and not D.plateSb[pA]._shown, "nameplates off hides plate icons only")
ns.db.dots.onPlate = nil
UNITS.target = nil; UNITS.nameplate1 = nil; UNITS.nameplate2 = nil; Tick()
check(not WarlockPalShadowburn._shown, "no target: no icon")
C_NamePlate.GetNamePlates = function() return {} end

-- options page still builds
ns.Shell.ShowPage("dots")
check(#D:AllDefs() >= 7, "colour list includes the two drains")

for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
