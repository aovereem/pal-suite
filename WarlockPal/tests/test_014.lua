-- 0.14.0: trade Healthstone button, expiry reminders + weapon stone, channel tick marks, cooldown bar
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
SPELLS[706] = "Demon Armor"; SPELLS[689] = "Drain Life"; SPELLS[1949] = "Hellfire"; SPELLS[6229] = "Shadow Ward"
SPELLS[6201] = "Create Healthstone"
KNOWN["Demon Armor"] = true; KNOWN["Death Coil"] = true; KNOWN["Shadow Ward"] = true
BOOK = { "Create Healthstone (Major)" }
function GetNumSpellTabs() return 1 end
function GetSpellTabInfo() return "", "", 0, #BOOK end
function GetSpellBookItemName(i) return BOOK[i], "", 1000 + i end
CD = {}
C_Spell.GetSpellCooldown = function(n) local c = CD[n]; if c == "secret" then error("secret") end; return c and { startTime = c[1], duration = c[2] } or { startTime = 0, duration = 0 } end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon

-- Trade
local T = ns.Trade
check(T.loaded and WarlockPalTradeStone, "trade module + button")
TradeFrame = { IsShown = function() return TRADING end }
TRADEITEMS = {}
function GetTradePlayerItemInfo(i) return TRADEITEMS[i] end
function ClickTradeButton(i) TRADEITEMS[i] = CURSOR and CURSOR.name; CURSOR = nil end
TRADING = true
BAGS[0].items = {}
check(T:Mode() == "make", "no stone: make one")
T:Paint()
check(WarlockPalTradeStone._shown and WarlockPalTradeStone._attr.macrotext == "/cast Create Healthstone (Major)", "button casts Create Healthstone")
WarlockPalTradeStone._scripts.OnClick(WarlockPalTradeStone, "LeftButton", false)
check(T.wantPut, "waiting for the new stone")
BAGS[0].items[2] = { id = 5510, name = "Greater Healthstone" }
BAGS[0].items[3] = { id = 9421, name = "Major Healthstone" }
Fire("BAG_UPDATE_DELAYED")
check(TRADEITEMS[1] == "Major Healthstone" and not T.wantPut, "made stone (best one) goes in")
check(T:Mode() == "in", "then: already in")
TRADEITEMS = {}
T:Paint()
check(T:Mode() == "add" and WarlockPalTradeStone._attr.macrotext == "", "carry one: click adds, no cast")
WarlockPalTradeStone._scripts.OnClick(WarlockPalTradeStone, "LeftButton", true)
check(TRADEITEMS[1] == nil, "press half ignored")
WarlockPalTradeStone._scripts.OnClick(WarlockPalTradeStone, "LeftButton", false)
check(TRADEITEMS[1] == "Greater Healthstone", "click puts it in")
TRADING = false
BAGS[0].items = {}

-- Reminders: armor running out
local R = ns.Reminders
UNITS.player = { auras = { { name = "Demon Armor", spellId = 706, duration = 1800, expirationTime = GetTime() + 1000 } } }
R:Refresh()
local function has(txt) for _, r in ipairs(R.todo) do if r.text:find(txt, 1, true) then return r end end end
check(not has("Demon Armor"), "armor with 1000s left: quiet")
UNITS.player.auras[1].expirationTime = GetTime() + 45
R:Refresh()
local r = has("Demon Armor: 45 left")
check(r and r.soon, "armor 45s left: reminds with time")
ns.db.reminders.before = 0
R:Refresh()
check(not has("Demon Armor"), "warning time 0: quiet until gone")
ns.db.reminders.before = 60
-- soulstone timer
ns.db.reminders.soulstoneAt = time() - (30 * 60 - 50)
BAGS[0].items[4] = { id = 16896, name = "Major Soulstone" }
R:Refresh()
check(has("Soulstone: 50 left"), "soulstone about to run out")
ns.db.reminders.soulstoneAt = nil
-- weapon stone
WEAP = nil
C_Item.GetWeaponEnchantInfo = function() return WEAP end
WEAP = {}
R:Refresh()
check(not has("weapon stone") and not has("Weapon stone"), "never used stones: no nag")
WEAP = { { hasEnchant = true, timeLeft = 30000 } }
BAGS[0].items[5] = { id = 13701, name = "Major Firestone" }
R:Refresh()
r = has("Weapon stone: 30 left")
check(r and ns.db.reminders.weaponSeen, "stone running out: reminds")
WEAP = {}
R:Refresh()
check(has("No weapon stone"), "stone gone, one in bags: reminds")
BAGS[0].items = {}

-- Channel ticks
local CH = ns.Channel
PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame")
PlayerCastingBarFrame:SetSize(200, 10)
function UnitChannelInfo() return CHAN end
CHAN = "Hellfire"
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 1949)
check(CH.current and CH.current.ticks == 15, "Hellfire: 15 ticks")
CHAN = "Drain Life"
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 689)
check(CH.current.key == "drainLife", "Drain Life found")
CHAN = "Shadow Bolt"
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 686)
check(CH.current == nil, "other channels: no marks")
CHAN = nil
Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "g", 689)
check(CH.current and CH.current.key == "drainLife", "name hidden: found by spell ID")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
check(CH.current == nil, "stop hides")

-- Cooldowns
local CD_ = ns.Cooldowns
CD_:RefreshKnown()
check(CD_.known.deathCoil and CD_.known.shadowWard and not CD_.known.howl, "known cooldown spells only")
CD_:Update(GetTime())
check(not WarlockPalCooldowns._shown or true, "updates without error")
local shown = 0
CD["Death Coil"] = { GetTime() - 10, 120 }
CD_:Update(GetTime())
check(math.floor(CD_:Left({ key = "deathCoil" }, GetTime()) + 0.5) == 110, "death coil 110s left")
check(ns.db.cooldowns.lens.deathCoil == 120, "length learned")
-- hidden in combat: counts from the cast
CD["Shadow Ward"] = "secret"
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g", 6229)
local left = CD_:Left({ key = "shadowWard" }, GetTime())
check(left and left > 29 and left <= 30, "secret cooldown: from the cast, default length")
CD["Death Coil"] = { 0, 1.5 }
check(CD_:Left({ key = "deathCoil" }, GetTime()) == 0, "GCD only: ready")

if fails > 0 then out(fails .. " FAILED") else out("ALL PASS") end
