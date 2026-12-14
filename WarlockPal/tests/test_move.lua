-- 0.20.4: moving a protected frame in combat must not call the blocked API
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
local bar = WarlockPalBar
check(bar ~= nil, "CC bar exists")
local calls = {}
bar.IsProtected = function() return true end
bar.StartMoving = function() if INCOMBAT then calls.blocked = true end calls.start = (calls.start or 0) + 1 end
bar.StopMovingOrSizing = function() if INCOMBAT then calls.blocked = true end calls.stop = (calls.stop or 0) + 1 end
ns.db.locked = false
-- 1) drag released in combat without ever starting: no blocked call
INCOMBAT = true
bar:GetScript("OnDragStart")(bar)
bar:GetScript("OnDragStop")(bar)
check(not calls.blocked and not calls.start and not calls.stop, "combat drag touches nothing")
-- 2) start out of combat, combat begins mid-drag, release: stop waits for combat end
INCOMBAT = false
bar:GetScript("OnDragStart")(bar)
check(calls.start == 1, "drag starts out of combat")
INCOMBAT = true
bar:GetScript("OnDragStop")(bar)
check(not calls.blocked and not calls.stop, "release in combat is deferred")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
check(calls.stop == 1 and not calls.blocked, "stop finishes after combat")
-- 3) normal drag
bar:GetScript("OnDragStart")(bar)
bar:GetScript("OnDragStop")(bar)
check(calls.start == 2 and calls.stop == 2, "normal drag works")
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
