-- The band's look: glide, grow-in on a new mob, tick flash, animate off.
local addon = {}
for _, f in ipairs(ADDON_FILES) do assert(load(f.src, "@" .. f.name))("WarlockPal", addon) end
Fire("ADDON_LOADED", "WarlockPal"); Fire("PLAYER_LOGIN")
local fails = 0
local realTick = Tick
function Tick() Advance(0.1); realTick() end
local function check(c, m) if not c then fails = fails + 1; out("FAIL", m) else out("ok  ", m) end end
local ns = addon; local D = ns.Dots; local O = WarlockPalKillOverlay
UNITS.target = { guid = "M1", name = "Boar", hostile = true, hp = 3000, maxhp = 3000,
  auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 } } }
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "a1", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "a1", 25311)
Tick(); Tick()
local real = D.onUnit.M1.corruption.left
check(O.sm.corruption > 0 and O.sm.corruption < real, "grows in: " .. O.sm.corruption .. " of " .. real)
for _ = 1, 20 do Advance(0.1); D:DrawFrame(GetTime()) end
check(math.abs(O.sm.corruption - D.onUnit.M1.corruption.left) < 1, "settles on the real amount")
check(O.decor and O.decor._shown, "outline/flash/shine frame shown")
local ce = D.onUnit.M1.corruption; Advance(ce.start + 6 - GetTime()); Fire("UNIT_COMBAT", "target", "WOUND", "", 150, 32)
check(D.flashAt.M1 == GetTime(), "a tick sets the flash")
-- new mob: grows in again
UNITS.target = { guid = "M2", name = "Wolf", hostile = true, hp = 3000, maxhp = 3000,
  auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 } } }
Fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "a2", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "a2", 25311)
Tick(); Tick()
check(O.sm.corruption < D.onUnit.M2.corruption.left, "new mob grows in from nothing")
ns.db.dots.animate = false
UNITS.target.guid = "M3"; D.onUnit.M3 = D.onUnit.M2
Tick()
check(math.abs(O.sm.corruption - D.onUnit.M3.corruption.left) < 0.01, "animate off: jumps straight there")
ns.Shell.ShowPage("dots")
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
