-- 0.15.0 dock: frames gathered into WarlockPalDock, drag moves the dock, items can leave
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
Fire("PLAYER_ENTERING_WORLD")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
local D = ns.Dock
check(WarlockPalDock and WarlockPalDock._shown, "dock built and shown")
for _, k in ipairs({ "shards", "lifetap", "panic", "summon", "cooldowns", "reminders", "trance" }) do
  check(D.members[k] ~= nil, k .. " in the dock")
end
check(D.members.pet == nil and D.members.tracker == nil, "pet bar and tracker stay out by default")
-- drag the shard counter: the dock moves, not the counter
local moved
WarlockPalDock.StartMoving = function() moved = "dock" end
WarlockPalShards.StartMoving = function() moved = "shards" end
WarlockPalShards._scripts.OnDragStart(WarlockPalShards)
check(moved == "dock", "dragging a docked button moves the dock")
WarlockPalShards._scripts.OnDragStop(WarlockPalShards)
check(ns.db.pos.dock ~= nil and ns.db.pos.shards == nil, "dock position saved")
-- take the counter out
ns.db.dock.items.shards = false
D:Apply()
check(D.members.shards == nil, "counter left the dock")
moved = nil
WarlockPalShards._scripts.OnDragStart(WarlockPalShards)
check(moved == "shards", "then it drags on its own")
WarlockPalShards._scripts.OnDragStop(WarlockPalShards)
ns.db.dock.items.shards = nil
-- in combat: wait
INCOMBAT = true
D:Apply()
check(D.pending, "in combat the layout waits")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
check(not D.pending and D.members.shards, "after the fight: counter back in")
-- ring look (default): orb shown, counter in the middle at 1.4x
check((ns.db.dock.style or "ring") == "ring" and WarlockPalDock.rim and WarlockPalShards._w == 40, "ring look: counter is the orb's heart (40px)")
check(WarlockPalSacrifice._w == 30 and WarlockPalLifeTap._w == 30 and WarlockPalSummon._w == 30, "ring buttons all one size (30)")
-- gauge: one pip per kept shard, lit for held
local S = ns.Shards
S.count = 3; S.Limit = function() return 10 end; ns.db.shards.low = 5
D:Gauge()
local shown = 0 for _, p in ipairs(D.pips) do if p._shown then shown = shown + 1 end end
check(shown == 10, "10 pips for a cap of 10: " .. shown)
check(D.pips[1]._color[1] == 1 and D.pips[1]._color[2] == 0.25, "under the low warning: held pips red")
check(D.pips[4]._color[1] == 0.25, "empty pip dim")
S.count = 12; D:Gauge()
check(D.pips[11]._shown and D.pips[11]._color[3] == 0.2, "over the cap: gold extra pips")
check(D.pips[2]._color[1] == 0.75, "not low: held pips purple")
check(WarlockPalShards.round and WarlockPalShards.rim, "shard counter is round")
check(WarlockPalSacrifice.round and WarlockPalSummon.round, "Sacrifice and summon round")
ns.db.dock.style = "panel"; D:Layout()
check(not D.pips[1]._shown, "box look: no pips")
check(WarlockPalShards._w == 34 and WarlockPalSacrifice._w == (ns.db.panic.size or 44), "box look: own sizes back")
ns.db.dock.style = "ring"; D:Layout()
-- dock off: everything back
ns.db.dock.on = false
D:Apply()
check(not WarlockPalDock._shown and next(D.members) == nil, "dock off: frames go back")
if fails > 0 then out(fails .. " FAILED") else out("ALL PASS") end
