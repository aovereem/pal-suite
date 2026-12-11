-- DoesItDie v1.0 ideas: Wrack, Curse of the Elements, talents, idle, channel chaining.
local addon = {}
TALENTS = { { "Soul Siphon", 2 }, { "Shadow and Flame", 5 }, { "Improved Corruption", 5 } }
function GetNumTalentTabs() return 1 end
function GetNumTalents() return #TALENTS end
function GetTalentInfo(_, i) local t = TALENTS[i]; return t[1], "", 1, 1, t[2], 5 end
for _, f in ipairs(ADDON_FILES) do assert(load(f.src, "@" .. f.name))("WarlockPal", addon) end
Fire("ADDON_LOADED", "WarlockPal"); Fire("PLAYER_LOGIN")
local fails = 0
local function check(c, m) if not c then fails = fails + 1; out("FAIL", m) else out("ok  ", m) end end
local function near(a, b, tol) return type(a) == "number" and math.abs(a - b) < (tol or 0.5) end
local ns = addon; local D = ns.Dots
ns.db.dots.animate = false
local function cast(id, name, g)
  Fire("UNIT_SPELLCAST_SENT", "player", name, "c" .. id .. GetTime(), id)
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c" .. id .. GetTime(), id)
end

check(D.talents.soulSiphon == 2 and D.talents.shadowFlame == 5, "talent ranks read")

---------------------------------------------------------------------------
-- Curse of the Elements
---------------------------------------------------------------------------
SPELLS[1311677] = "Curse of the Elements"
DESC[1311677] = "Curses the target for 5 min, reducing Magic resistances by 60 and increasing Magic damage taken by 8%."
local G = "Creature-0-1-2-3-5555-00000001"
UNITS.target = { guid = G, name = "Ogre", hostile = true, hp = 9000, maxhp = 9000, auras = {} }
cast(25311, "Ogre")
local base = D:Remaining(G, GetTime())
cast(1311677, "Ogre")
check(D.amp[G] and near(D.amp[G].bonus, 0.08, 0.001), "CoE +8% from the tooltip")
check(near(D:Remaining(G, GetTime()), base * 1.08, 1), "Corruption counts 8% more: " .. D:Remaining(G, GetTime()) .. " vs " .. base)
-- a Shadow resist right after: it didn't land
Fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
check(D.amp[G] == nil, "resisted CoE dropped")
Advance(1); cast(1311677, "Ogre")
check(D.amp[G], "recast")
-- another curse replaces it
Advance(1); cast(980, "Ogre")
check(D.amp[G] == nil and D.onUnit[G].agony, "Agony ends CoE (one curse per warlock)")
Advance(0.1); Fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
check(D.amp[G] ~= nil, "...unless the new curse was resisted")
-- auras readable and no CoE there: gone
UNITS.target.auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 15, spellId = 25311 } }
Advance(1.5); for _ = 1, 6 do Tick() end
check(D.amp[G] == nil, "no CoE debuff: dropped")
UNITS.target.auras = {}
Fire("UNIT_DIED", G)

---------------------------------------------------------------------------
-- Learning keeps the plain tick
---------------------------------------------------------------------------
do
  ns.db.dots.factor = {}; ns.db.dots.learned = {}
  local G2 = "Creature-0-1-2-3-5555-00000002"
  UNITS.target = { guid = G2, name = "Ogre", hostile = true, hp = 9000, maxhp = 9000,
    auras = { { name = "Curse of the Elements", duration = 300, expirationTime = GetTime() + 300, spellId = 1311677 } } }
  Fire("PLAYER_REGEN_DISABLED")
  cast(1311677, "Ogre")
  cast(25311, "Ogre")
  UNITS.target.auras[2] = { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 }
  Advance(9.1); Tick()
  Fire("UNIT_DIED", G2)
  -- 3 ticks of 200 plain = 648 with +8%
  C_DamageMeter = { GetCombatSessionSourceFromType = function() return { combatSpells = { { spellID = 25311, totalAmount = 648 } } } end }
  Fire("PLAYER_REGEN_ENABLED")
  C_DamageMeter = nil
  local got = D:TickSize({ spellId = 25311, def = D.byName.Corruption, n = 6 })
  check(near(got, 200, 1), "meter learns the plain tick under CoE: " .. tostring(got))
  ns.db.dots.factor = {}
end

---------------------------------------------------------------------------
-- Soul Siphon and Wrack
---------------------------------------------------------------------------
SPELLS[689] = "Drain Life"; DESC[689] = "Transfers 10 health every 1 sec from the target to the caster. Lasts 5 sec."
SPELLS[99200] = "Wrack"; DESC[99200] = "Wracks the target for 6 sec, inflicting 60 Shadow damage every 1 sec. While channeling, your Siphon Life, Corruption, and Bane of Agony effects on the target deal their periodic damage 100% faster."
SPELLS[18265] = "Siphon Life"; DESC[18265] = "Transfers 15 health every 3 sec. from the target to the caster for 30 sec."
local G3 = "Creature-0-1-2-3-5555-00000003"
UNITS.target = { guid = G3, name = "Ogre", hostile = true, hp = 9000, maxhp = 9000, auras = {} }
local chan
function UnitChannelInfo(u) if chan then return chan[3], "", 1, chan[1] * 1000, chan[2] * 1000, false, nil, false, chan[4] end end
local function channel(id, name, dur)
  local t0 = GetTime(); chan = { t0, t0 + dur, name, id }
  Fire("UNIT_SPELLCAST_SENT", "player", "Ogre", "ch" .. id .. t0, id)
  Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "ch" .. id .. t0, id)
end
channel(689, "Drain Life", 5)
local plain = D:Remaining(G3, GetTime())
check(near(plain, 100), "Drain Life alone: 100")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player"); chan = nil
cast(25311, "Ogre"); cast(980, "Ogre"); cast(18265, "Ogre")
channel(689, "Drain Life", 5)
local dl = D.onUnit[G3].drainlife; D:Remaining(G3, GetTime())
check(near(dl.left, 100 * (1 + 3 * 2 * 0.04)), "Soul Siphon 2/3 with 3 DoTs: +24%: " .. tostring(dl.left))
-- straight into Wrack: Drain Life ends now
Advance(2.05)
local beforeW = {}
for k, e in pairs(D.onUnit[G3]) do if k ~= "drainlife" then D:Remaining(G3, GetTime()); beforeW[k] = e.left end end
channel(99200, "Wrack", 6)
check(D.onUnit[G3].drainlife == nil or D.onUnit[G3].drainlife.expires <= GetTime(), "channel into channel: Drain Life stops counting")
local w = D.onUnit[G3].wrack
check(w and w.n == 6, "Wrack tracked as a channel (6 ticks)")
D:Remaining(G3, GetTime())
check(D.onUnit[G3].corruption.left > beforeW.corruption, "Wrack adds Corruption ticks: " .. beforeW.corruption .. " -> " .. D.onUnit[G3].corruption.left)
check(D:StatusText():find("Wrack: DoTs ticking twice as fast"), "status says so")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player"); chan = nil
D:Remaining(G3, GetTime())
check(near(D.onUnit[G3].corruption.left, beforeW.corruption, 1), "after Wrack: back to normal")
-- in combat: Wrack spoils the meter for the DoTs it sped up
Fire("PLAYER_REGEN_DISABLED")
channel(99200, "Wrack", 6)
check(D.tally.Corruption and D.tally.Corruption.unsure, "Corruption not learned from this fight")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player"); chan = nil
Fire("PLAYER_REGEN_ENABLED")
Fire("UNIT_DIED", G3)

---------------------------------------------------------------------------
-- Amplify Curse, Shadow and Flame
---------------------------------------------------------------------------
SPELLS[18288] = "Amplify Curse"; SPELLS[17877] = "Shadowburn"; SPELLS[17962] = "Conflagrate"
local G4 = "Creature-0-1-2-3-5555-00000004"
UNITS.target = { guid = G4, name = "Ogre", hostile = true, hp = 9000, maxhp = 9000, auras = {} }
cast(980, "Ogre"); local plainAgony = D:Remaining(G4, GetTime())
Fire("UNIT_DIED", G4)
local G5 = "Creature-0-1-2-3-5555-00000005"
UNITS.target = { guid = G5, name = "Ogre", hostile = true, hp = 9000, maxhp = 9000, auras = {} }
cast(18288, "Ogre"); cast(980, "Ogre")
check(near(D:Remaining(G5, GetTime()), plainAgony * 1.5, 1), "Amplify Curse: next Agony +50%")
check(D.armed == nil, "used up")
-- Conflagrate: Shadow +20% for 20 sec, only the ticks inside it
local before = D:Remaining(G5, GetTime())
cast(17962, "Ogre")
local after = D:Remaining(G5, GetTime())
check(after > before and after < before * 1.2, "Shadow and Flame on the ticks in its 20 sec: " .. before .. " -> " .. after)
cast(17877, "Ogre")
check(D:SchoolBuff(4, GetTime()) > 1.19, "Shadowburn: Fire +20%")
Advance(21)
check(D:SchoolBuff(4, GetTime()) == 1, "runs out after 20 sec")
Fire("UNIT_DIED", G5)

---------------------------------------------------------------------------
-- Idle
---------------------------------------------------------------------------
UNITS.target = nil
for _ = 1, 3 do Tick() end
check(D.status.idle, "idle with nothing to watch")
local calls = 0
local real = D.CheckAllAuras
D.CheckAllAuras = function(...) calls = calls + 1; return real(...) end
for _ = 1, 50 do Tick() end
check(calls <= 2, "idle: barely any work (" .. calls .. " aura sweeps in 5 sec)")
UNITS.target = { guid = "Creature-0-1-2-3-5555-00000009", name = "Ogre", hostile = true, hp = 900, maxhp = 900, auras = {} }
for _ = 1, 10 do Tick() end
check(not D.status.idle and calls >= 2, "a target wakes it at once")
D.CheckAllAuras = real

for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
