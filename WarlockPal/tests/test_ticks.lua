-- Mana ticks: five-second rule, learning a tick beat vs continuous regen, secret mana.
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
SPELLS[1454] = "Life Tap"; SPELLS[5019] = "Shoot"
COSTS = { [686] = { { type = 0, cost = 100 } }, [1454] = {} }
C_Spell.GetSpellPowerCost = function(id) return COSTS[id] end
function UnitAffectingCombat() return INCOMBAT_UNIT or false end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
local T = ns.Ticks
check(T and T.loaded and WarlockPalTicks, "ticks module loaded, strip made")

-- 5SR
POWER = { 500, 3000 }
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 686)
check(T:FsrLeft(GetTime()) and math.abs(T:FsrLeft(GetTime()) - 5) < 0.01, "Shadow Bolt starts the 5-second rule")
T:Update(GetTime())
check(WarlockPalTicks._shown and T.strip.fsr._shown, "strip and gold fill shown")
Advance(5.1)
check(not T:FsrLeft(GetTime()), "rule over after 5s")
T.fsrEnd = 0
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1454)
check(not T:FsrLeft(GetTime()), "Life Tap (no mana cost) doesn't start it")
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 5019)
check(not T:FsrLeft(GetTime()), "wand doesn't start it")
COSTS[686] = nil; SPELLS[999] = "Mystery"
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 999)
check(T:FsrLeft(GetTime()), "unreadable cost: assumed to cost mana")
T.fsrEnd = 0

-- 2s ticks learned from mana gains (with a Life Tap in the middle)
Advance(10)
local function gain(src, amt)
  if src == "mana" then POWER[1] = POWER[1] + amt; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
  else UNITS.player.hp = UNITS.player.hp + amt; Fire("UNIT_HEALTH", "player") end
end
UNITS.player = { hp = 500, maxhp = 1000, name = "Me" }
Fire("UNIT_HEALTH", "player")
for i = 1, 3 do Advance(2.03); gain("mana", 45) end
check(T.model.mana.kind == "learning", "3 gains: still learning")
Advance(0.7); Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1454); gain("mana", 300)
Advance(1.33); gain("mana", 45)
Advance(1.98); gain("mana", 45)
Advance(2.01); gain("mana", 45)
local m = T.model.mana
check(m.kind == "ticks" and m.period == 2.0, "learned ticks every 2.0s: " .. tostring(m.kind) .. " " .. tostring(m.period))
check(m.amt == 45, "+45 per tick")
check(math.abs(m.anchor - GetTime()) < 0.01, "beat anchored on the last tick")
Advance(0.5)
local nextIn, period = T:NextTick(GetTime())
check(period == 2 and math.abs(nextIn - 1.5) < 0.01, "next tick in 1.5s: " .. tostring(nextIn))
T:Update(GetTime())
T:Draw(GetTime())
check(T.strip.spark._shown, "spark shown")
check(T.strip.count._text == "", "no countdown when not drinking: " .. tostring(T.strip.count._text))
T.drinking = true; T:Draw(GetTime())
check(T.strip.count._text == "1.5", "drinking: countdown 1.5: " .. tostring(T.strip.count._text))
T.drinking = false

-- mana hidden in combat: beat keeps running
local realSecret = _G.issecretvalue
_G.issecretvalue = function(v) return type(v) == "table" and v.secret == true end
POWER[1] = { secret = true }
Advance(31)
T:Update(GetTime())
nextIn = T:NextTick(GetTime())
T:Draw(GetTime())
check(math.abs(nextIn - 0.5) < 0.01 and T.strip.spark._shown, "secret mana: spark still runs on the beat")
check(T.strip._shown, "secret mana: strip shown (can't tell if full)")
_G.issecretvalue = realSecret
POWER[1] = 600
T:Update(GetTime())
check(#T.gains.mana == 7, "no fake gain after mana was hidden")

-- full mana hides it
POWER[1] = 3000
T:Update(GetTime())
check(not T.strip._shown, "full mana: hidden")
ns.db.ticks.hideFull = false
T:Update(GetTime())
check(T.strip._shown, "full mana shown when that box is off")
ns.db.ticks.hideFull = true

-- continuous regen: no spark, regen per second
local T2 = {}
for i = 1, 12 do T2[i] = { t = i * 0.2, amt = 3 } end
local c = T.Learn(T2)
check(c.kind == "continuous" and math.abs(c.rate - 15) < 0.5, "many small gains = continuous ~15/s: " .. tostring(c.rate))
T.model.mana = c; T.model.health = { kind = "learning", n = 0 }
POWER[1] = 500
T:Update(GetTime())
T:Draw(GetTime())
check(not T.strip.spark._shown, "continuous: no spark")

-- health can still give the beat
local hb = {}
for i = 1, 6 do hb[i] = { t = 200 + i * 2, amt = 10 } end
T.model.health = T.Learn(hb)
local _, src = T:Beat()
check(src == "health", "beat from health when mana is continuous")

-- irregular gains: no beat
local irr = { { t = 1, amt = 5 }, { t = 2.4, amt = 5 }, { t = 5.3, amt = 5 }, { t = 6.1, amt = 5 }, { t = 9.9, amt = 5 } }
check(T.Learn(irr).kind ~= "ticks", "random gains are not a beat: " .. T.Learn(irr).kind)

-- health gains in combat are not learned
local before = #T.gains.health
INCOMBAT_UNIT = true
gain("health", 50)
INCOMBAT_UNIT = false
check(#T.gains.health == before, "health gains in combat ignored")

-- floating +mana numbers
Advance(10)
POWER[1] = 500; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
T.pend = nil
Advance(2); POWER[1] = 545; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
T:Update(GetTime())
check(not T.lastFloat or T.lastFloat ~= 45 or T.pend == nil, "waits a moment to add up gains")
Advance(0.3); T:Update(GetTime())
check(T.lastFloat == 45 and T.floatVia == "WarlockPal's own text", "+45 shown in own text (game combat text off): " .. tostring(T.lastFloat) .. " " .. tostring(T.floatVia))
local shownText
for _, fs in ipairs(T.floater.pool) do if fs.born then shownText = fs._text end end
check(shownText == "+45 Mana", "says +45 Mana: " .. tostring(shownText))
-- game's combat text when it's on
local got
function GetCVar(k) return k == "enableFloatingCombatText" and "1" or nil end
COMBAT_TEXT_SCROLL_FUNCTION = function() end
CombatText_AddMessage = function(msg) got = msg end
Advance(2); POWER[1] = 590; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
Advance(0.3); T:Update(GetTime())
check(got == "+45 Mana" and T.floatVia == "the game's combat text", "joins the game's combat text when on")
ns.db.ticks.floatWhere = "own"; got = nil
Advance(2); POWER[1] = 635; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
Advance(0.3); T:Update(GetTime())
check(got == nil and T.floatVia == "WarlockPal's own text", "own-text box wins")
-- continuous trickle adds up to one number every 2s
local before = T.lastFloat
for i = 1, 10 do Advance(0.1); POWER[1] = POWER[1] + 3; Fire("UNIT_POWER_FREQUENT", "player", "MANA"); T:Update(GetTime()) end
check(T.lastFloat == before and T.pend == 30, "trickle: still adding up after 1s")
for i = 1, 10 do Advance(0.1); POWER[1] = POWER[1] + 3; Fire("UNIT_POWER_FREQUENT", "player", "MANA"); T:Update(GetTime()) end
Advance(0.1); T:Update(GetTime())
check(T.lastFloat == 57 or T.lastFloat == 60, "trickle: one number after 2s: " .. tostring(T.lastFloat))
-- Life Tap gains don't float
T.pend = nil; local lf = T.lastFloat
Advance(3); Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 1454); POWER[1] = POWER[1] + 300; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
Advance(0.5); T:Update(GetTime())
check(T.lastFloat == lf, "Life Tap mana isn't shown as regen")
ns.db.ticks.float = false
Advance(2); POWER[1] = POWER[1] + 45; Fire("UNIT_POWER_FREQUENT", "player", "MANA"); Advance(0.3); T:Update(GetTime())
check(T.lastFloat == lf, "box off: no numbers")
T:PlaceFloat()
check(T.floater.box._shown, "move button shows the spot")

-- drinking: big ticks every 2s with a trickle in between
ns.db.ticks.float = nil
T.model.mana = { kind = "continuous", n = 12, rate = 15 }; T.model.health = { kind = "learning", n = 0 }
UNITS.player.auras = { { name = "Drink", spellId = 430 } }
Fire("UNIT_AURA", "player")
check(T.drinking, "sees the Drink buff")
POWER[1] = 100; POWER[2] = 5000; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
Advance(0.6)
for tick = 1, 3 do
  for i = 1, 3 do Advance(0.4); POWER[1] = POWER[1] + 3; Fire("UNIT_POWER_FREQUENT", "player", "MANA") end
  Advance(0.8); POWER[1] = POWER[1] + 150; Fire("UNIT_POWER_FREQUENT", "player", "MANA")
end
local dm = T.model.drink
check(dm.kind == "ticks" and dm.period == 2.0 and dm.amt == 150, "drink ticks learned after 3: " .. tostring(dm.kind) .. " " .. tostring(dm.period) .. " " .. tostring(dm.amt))
local bm, bsrc = T:Beat()
check(bsrc == "drink", "beat from drinking: " .. tostring(bsrc))
check(#T.gains.mana > 0 and T.gains.mana[#T.gains.mana].amt ~= 150, "drink gains not mixed into regen")
check(type(ns.db.ticks.diag) == "table" and ns.db.ticks.diag.drink:find("^ticks 2.0s"), "diagnostics saved: " .. tostring(ns.db.ticks.diag and ns.db.ticks.diag.drink))
T.fsrEnd = 0
Advance(0.5); T:Update(GetTime()); T:Draw(GetTime())
check(T.strip.spark._shown and T.strip.count._text == "1.5", "drinking: spark + countdown 1.5: " .. tostring(T.strip.count._text))
check((T.strip.flash._alpha or 0) == 0, "no flash mid-cycle")
local function alpha(tex) return tex._alpha end
Advance(1.6); T:Draw(GetTime())
check(T.flashAt == GetTime(), "tick crossing noticed")
UNITS.player.auras = nil; Fire("UNIT_AURA", "player")
check(not T.drinking, "drink over")
-- five-second rule hides the spark, shows the gold line
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 686)
T:Draw(GetTime())
check(T.strip.fsr._shown and not T.strip.spark._shown, "5-second rule: gold line, no spark")

-- status text and switched-off tool
local ok, st = pcall(T.StatusText, T)
check(ok and st:find("Mana regen"), "status text builds")
local ok2, st2 = pcall(T.StatusText, T)
check(ok2 and st2:find("continuous"), "status says continuous")
out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
if fails > 0 then error("tests failed") end
