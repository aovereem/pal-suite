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
check(b._attr.type == "macro" and b._attr.macrotext == "/cast [mod:alt] Sacrifice", "only Alt-click casts: " .. tostring(b._attr.macrotext))
check(ns.db.pos.panic == nil, "default spot used (out of the way)")
check(b._driver == "[@pet,dead] hide; [pet:Voidwalker] show; hide", "shown only with a living Voidwalker")

UNITS.player = { hp = 900, maxhp = 1000, name = "Me" }
UNITS.pet = { hp = 800, maxhp = 1000, name = "Voidwalker" }
Tick()
check(not b.glow._shown and (b.label._text or "") == "", "nobody low: no glow")
UNITS.pet.hp = 250
local s0 = SOUND or 0
Tick()
check(b.glow._shown and b.label._text == "pet low!\nAlt-click", "pet at 25%: lit, says pet low")
check((SOUND or 0) > s0, "alert sound on lighting up")
UNITS.pet.hp = 800; UNITS.player.hp = 300
Tick()
check(b.glow._shown and b.label._text == "you're low!\nAlt-click", "me at 30%: lit")
UNITS.pet.hp = 100
Tick()
check(b.label._text == "both low!\nAlt-click", "both low")
ns.db.panic.usePlayer = false
UNITS.pet.hp = 800
Tick()
check(not b.glow._shown, "my health ignored when that box is off")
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

-- keybind casts without Alt
check(b._attr["macrotext-Keybind"] == "/cast Sacrifice", "keybind casts with one press")
-- options page builds
WarlockPalMinimapButton._scripts.OnClick(WarlockPalMinimapButton, "LeftButton")
ns.Shell.ShowPage("panic")
Tick()
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
