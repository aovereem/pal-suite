-- Sacrifice panic button: secure macro, Voidwalker-only driver, lights when low, secret fallback.
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
SPELLS[7812] = "Sacrifice"
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
local P = ns.Panic
local b = WarlockPalSacrifice
check(P.loaded and b, "panic module loaded, button made")
check(b._attr.type == "macro" and b._attr.macrotext == "/cast [nomod] Sacrifice", "casts Sacrifice, never with a modifier: " .. tostring(b._attr.macrotext))
check(ns.db.pos.panic == nil, "default spot used (out of the way)")
check(b._driver == "[@pet,dead] hide; [pet:Voidwalker] show; hide", "shown only with a living Voidwalker")

UNITS.player = { hp = 900, maxhp = 1000, name = "Me" }
UNITS.pet = { hp = 800, maxhp = 1000, name = "Voidwalker" }
Tick()
check(not b.glow._shown and (b.label._text or "") == "", "nobody low: no glow")
check(P.shield._shown, "nobody low: click guard up")
UNITS.pet.hp = 250
local s0 = SOUND or 0
Tick()
check(b.glow._shown and b.label._text == "pet low!", "pet at 25%: lit, says pet low")
check(not P.shield._shown, "lit: guard down, clicks go through")
check((SOUND or 0) > s0, "alert sound on lighting up")
UNITS.pet.hp = 800; UNITS.player.hp = 300
Tick()
check(b.glow._shown and b.label._text == "you're low!", "me at 30%: lit")
UNITS.pet.hp = 100
Tick()
check(b.label._text == "both low!", "both low")
ns.db.panic.usePlayer = false
UNITS.pet.hp = 800
Tick()
check(not b.glow._shown, "my health ignored when that box is off")
ns.db.panic.guard = false; Tick()
check(not P.shield._shown, "guard option off: always clickable")
ns.db.panic.guard = true; Tick()
check(P.shield._shown, "guard back on")
ns.db.panic.usePlayer = true

-- secret health: numbers hidden -> reveal bars take over, no comparing
local realSecret = _G.issecretvalue
SECRETS = {}
_G.issecretvalue = function(v) return type(v) == "table" and v.secret == true end
UNITS.player.hp = { secret = true }; UNITS.pet.hp = { secret = true }
local fed = 0
local rp = P and nil
Tick()
check(not b.glow._shown, "secret health: no direct glow (can't compare)")
check(not P.shield._shown, "secret health: guard down (can't tell, don't block)")
_G.issecretvalue = realSecret
UNITS.player.hp = 900; UNITS.pet.hp = 900

-- thresholds change in combat wait for combat to end
INCOMBAT = true
ns.db.panic.player = 50
P:Apply()
check(P.pendingApply, "apply waits in combat")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
check(not P.pendingApply, "applied after combat")

-- moving mode shows it without a pet
P:SetPreview(true)
check(b._driver == nil and b._shown, "preview: driver off, shown")
P:SetPreview(false)
check(b._driver ~= nil, "preview off: driver back")

-- double-click lock (secure snippet, run here as plain Lua)
check(P.lock and P.lock._attr.double == true, "double-click lock on by default")
local snip = assert(load("local self, button, down, owner = ...\n" .. P.CLICK_SNIPPET))
local disarm = assert(load("local self = ...\n" .. P.DISARM_SNIPPET))
local function press(btn, down) return snip(b, btn, down, P.lock) ~= false end
check(not press("LeftButton", true) and not press("LeftButton", false), "first click (press+release) cancelled")
check(b._attr.armed == true, "first click arms it")
Tick()
check(b.label._text == "click again!", "says click again")
check(press("LeftButton", true) and press("LeftButton", false), "second click goes through")
check(not b._attr.armed, "disarmed after casting")
press("LeftButton", true); press("LeftButton", false)
disarm(b)
check(not press("LeftButton", true), "moving off the button disarms")
press("LeftButton", false); disarm(b)
-- only releases delivered
check(not press("LeftButton", false) and press("LeftButton", false), "works when only releases arrive")
check(press("Keybind", true), "keybind casts at once")
ns.db.panic.double = false; P:Apply()
check(press("LeftButton", true), "lock off: one click casts")
ns.db.panic.double = true; P:Apply()

-- options page builds
WarlockPalMinimapButton._scripts.OnClick(WarlockPalMinimapButton, "LeftButton")
ns.Shell.ShowPage("panic")
Tick()
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
