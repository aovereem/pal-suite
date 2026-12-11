local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local function lastChat() return CHAT[#CHAT] end
check(lastChat():find("loaded"), "loads for warlock")
check(WarlockPalCast_fear._attr.macrotext:find("^/cast %[@mouseover,harm,nodead%]%[@focus,harm,nodead%]%[%] Fear"), "fear button macro")

-- Fear the focus via the button, debuff visible, then gone early -> broke alert
UNITS.focus = { guid = "G1", name = "Scout", hostile = true, auras = { { name = "Fear", duration = 20, expirationTime = 120, spellId = 6215 } } }
UNITS.target = { guid = "G2", name = "Other", hostile = true, auras = {} }
WarlockPalCast_fear._scripts.PreClick()
Fire("UNIT_SPELLCAST_SENT", "player", "Scout", "c1", 6215)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 6215)
local ns = addon
check(#ns.CCT.active == 1 and ns.CCT.active[1].guid == "G1", "fear tracked on focus")
Advance(0.3); Tick(); Tick()
check(ns.CCT.active[1].seen, "debuff seen")
check(WarlockPalBar.focus._text and WarlockPalBar.focus._text:find("Fear"), "focus line shows fear: " .. tostring(WarlockPalBar.focus._text))
UNITS.focus.auras = {}
Advance(1); Tick(); Tick()
check(#ns.CCT.active == 0, "fear removed when debuff gone")
local alerted = false
SOUND = 0
-- find alert text: the alert frame's fontstring; check via chat-free path: re-run with sound counter
check(WarlockPalBar.focus._text:find("FREE"), "focus FREE shown")

-- resisted: no debuff at all
Fire("UNIT_SPELLCAST_SENT", "player", "Scout", "c2", 6215)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 6215)
Advance(1); Tick(); Tick()
check(#ns.CCT.active == 0 and SOUND > 0, "resist detected with sound")

-- Banish, auras hidden in combat (secret): timer runs out
issecretvalue = function(v) return v == "SECRET" end
C_Secrets = { ShouldAurasBeSecret = function() return true end, ShouldUnitAuraIndexBeSecret = function() return true end }
UNITS.target = { guid = "G3", name = "Imp", hostile = true, auras = {} }
Fire("UNIT_SPELLCAST_SENT", "player", "Imp", "c3", 18647)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c3", 18647)
Advance(5); Tick(); Tick()
check(#ns.CCT.active == 1, "banish kept while auras hidden")
Advance(22); Tick(); Tick()
check(ns.CCT.active[1].warned, "banish ending warning")
Advance(5); Tick(); Tick()
check(#ns.CCT.active == 0, "banish expires on timer")
C_Secrets = nil; issecretvalue = nil

-- death removes
UNITS.target.auras = { { name = "Fear", duration = 20, expirationTime = GetTime() + 20 } }
Fire("UNIT_SPELLCAST_SENT", "player", "Imp", "c4", 6215)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c4", 6215)
Fire("UNIT_DIED", "G3")
check(#ns.CCT.active == 0, "death clears")

-- seduction channel
UNITS.pettarget = { guid = "G5", name = "Rogue", hostile = true, auras = {} }
Fire("UNIT_SPELLCAST_CHANNEL_START", "pet", "p1", 6358)
check(#ns.CCT.active == 1 and ns.CCT.active[1].guid == "G5", "seduce tracked")
Advance(4); Tick(); Tick()
check(#ns.CCT.active == 1, "seduce kept during channel even without debuff")
Fire("UNIT_SPELLCAST_CHANNEL_STOP", "pet", "p1", 6358)
check(#ns.CCT.active == 0, "seduce ends with channel")

-- weights
local W = ns.Weights
check(W:Profile() == "destruction", "auto profile destruction: " .. W:Profile())
local s1 = W:Score("item:1"); local s2 = W:Score("item:2")
out("scores", s1, s2)
check(s1 > s2, "item 1 beats item 2")
local s3 = W:Score("item:3")
out("rating item 28 crit ->", s3)
check(math.abs(s3 - 2 * 11) < 0.01, "28 crit rating = 2% at 14/1%")
local tip = Mock and nil
local lines = {}
local T = setmetatable({}, { __index = function(t, k) return function(self, a, b) if k == "AddLine" or k == "AddDoubleLine" then lines[#lines+1] = tostring(a) .. " | " .. tostring(b) end end end })
W:Fill(T, "item:1")
for _, l in ipairs(lines) do out("   tip:", l) end
check(lines[1] and lines[1]:find("Destruction"), "tooltip line")
lines = {}
W:Fill(T, "item:9")
check(lines[1] and lines[1]:find("can't use"), "plate not usable")
Fire("UNIT_SPELLCAST_SENT", "player", "x", "c9", 17928)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c9", 17928)
check(#ns.CCT.active == 1 and ns.CCT.active[1].guid == nil, "howl tracked as area")
SlashCmdList.WARLOCKPAL("weights")
SlashCmdList.WARLOCKPAL("weight crit 5")
SlashCmdList.WARLOCKPAL("profile aff")
SlashCmdList.WARLOCKPAL("test")
SlashCmdList.WARLOCKPAL("")
-- level 31 Affliction: the screenshot's wands and off-hand
LEVEL = 31
SlashCmdList.WARLOCKPAL("weight reset")
W:Changed()
ITEMS["item:20"] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 29.7, ITEM_MOD_STAMINA_SHORT = 4 }
ITEMS["item:21"] = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 22.2, ITEM_MOD_INTELLECT_SHORT = 2, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 2 }
local core = W:Score("item:20", true); local charred = W:Score("item:21", true)
out("lvl31 aff wands", W:ProfileLabel(), core, charred)
check(W:ProfileLabel() == "Affliction, leveling", "label shows leveling")
check(core > charred * 1.15, "Unstable Power Core clearly beats Charred Wand while leveling")
ITEMS["item:30"] = {}
check(W:Score("item:30") == nil, "unloaded item gives no score")
ITEMS["item:30"] = { ITEM_MOD_STAMINA_SHORT = 2, ITEM_MOD_INTELLECT_SHORT = 4, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 2 }
check((W:Score("item:30") or 0) > 3, "same item scores once loaded (not cached empty)")
GetInventoryItemLink = function(_, slot) if slot == 1 then return "item:30:0:0:0:0:0:0:0:31" end end
lines = {}
W:Fill(T, "item:30:0:0:0:0:0:0:0:0")
for _, l in ipairs(lines) do out("   tip:", l) end
check(lines[2] and lines[2]:find("equipped") and not lines[2]:find("vs"), "equipped item matched by ID")
-- options window
check(WarlockPalOptions ~= nil, "options window built")
WarlockPalOptions:Hide()
SlashCmdList.WARLOCKPAL("")
check(WarlockPalOptions._shown, "/wlp opens options")
WarlockPalOptions._scripts.OnShow()
WarlockPal_OnAddonCompartmentClick()
check(not WarlockPalOptions._shown, "compartment toggles it closed")
check(WarlockPalMinimapButton ~= nil, "minimap button built")
WarlockPalMinimapButton._scripts.OnClick(WarlockPalMinimapButton, "LeftButton")
check(WarlockPalOptions._shown, "minimap left-click opens options")
-- DoT kill bar
local D = ns.Dots
check(D.loaded, "dots tool loaded by default")
ns.db.dots.animate = false -- exact drawing here; test_look.lua covers the glide
UNITS.target = { guid = "M1", name = "Boar", hostile = true, hp = 1500, maxhp = 2000, auras = {} }
UNITS.mouseover = nil; UNITS.focus = nil
issecretvalue = nil; C_Secrets = nil
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "d1", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "d1", 25311)
local e = D.onUnit.M1 and D.onUnit.M1.corruption
check(e and e.n == 6, "corruption tracked with 6 ticks")
local tick = D:TickSize(e)
check(tick and math.abs(tick - (822 + 100) / 6) < 0.01, "estimated tick from tooltip + bonus: " .. tostring(tick))
local rem = D:Remaining("M1", GetTime())
check(math.abs(rem - 922) < 0.5, "remaining = whole dot: " .. tostring(rem))
-- debuff visible on target so it isn't dropped
UNITS.target.auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 } }
Tick()
check(WarlockPalKillOverlay._shown, "band shown")
check(not D.lethalNow, "not lethal while hp 1500 > 922")
-- a tick lands 3s later: 160 shadow
Advance(3)
Fire("UNIT_COMBAT", "target", "WOUND", "", 160, 32)
check(math.abs(D:TickSize(D.onUnit.M1.corruption) - 160) < 1, "tick learned: " .. tostring(D:TickSize(D.onUnit.M1.corruption)))
-- shadow bolt hit (way bigger) at a non-tick time is ignored
Advance(1.4)
Fire("UNIT_COMBAT", "target", "WOUND", "", 900, 32)
check(math.abs(D:TickSize(D.onUnit.M1.corruption) - 160) < 1, "off-tick hit ignored")
-- 5 ticks left x 160 = 800 vs hp 700 -> lethal
UNITS.target.hp = 700
Tick(); Tick()
check(math.abs(D:Remaining("M1", GetTime()) - 800) < 0.5, "remaining 5 ticks x 160")
check(D.lethalNow and WarlockPalKillSkull._shown and WarlockPalKillAlert._shown, "skull + alert fed when DoTs out-damage health")
check(WarlockPalKillOverlay.lethal and WarlockPalKillOverlay.gold[1]._shown, "gold frame when lethal")
check(next(D.plateOverlays) == nil, "no nameplate band without nameplates")
local platebar = CreateFrame("StatusBar")
local plate1 = { namePlateUnitToken = "nameplate1", UnitFrame = { healthBar = platebar } }
local otherbar = CreateFrame("StatusBar")
local plate2 = { namePlateUnitToken = "nameplate2", UnitFrame = { healthBar = otherbar } }
UNITS.nameplate1 = UNITS.target
UNITS.nameplate2 = { guid = "M9", name = "Other", hostile = true, hp = 900, maxhp = 900, auras = {} }
C_NamePlate.GetNamePlates = function() return { plate1, plate2 } end
Tick(); Tick()
PO = D.plateOverlays[plate1]
check(PO and PO._shown and PO.unit == "nameplate1", "band on the target's nameplate")
check(PO.lethal and PO.skull._shown, "skull on nameplate when lethal")
check(D.plateOverlays[plate2] == nil, "no band on a mob without our DoTs")
check(D:StatusText():find("nameplates with a band: 1/2"), "status counts plates: " .. D:StatusText():match("nameplates[^\n]*"))
ns.db.dots.onFrame = false; Tick()
check(not WarlockPalKillOverlay._shown and PO._shown, "nameplate only")
ns.db.dots.onFrame = nil
ns.db.dots.onPlate = false; Tick()
check(not PO._shown, "nameplates off")
ns.db.dots.onPlate = nil; Tick()
-- curse swap: agony replaces doom
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "d2", 603)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "d2", 603)
check(D.onUnit.M1.doom and D.onUnit.M1.doom.n == 1, "doom is one 60s tick")
check(D:TickSize(D.onUnit.M1.doom) == 3200 + 200, "doom size parsed with comma")
Fire("UNIT_SPELLCAST_SENT", "player", "Boar", "d3", 980)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "d3", 980)
check(D.onUnit.M1.agony and not D.onUnit.M1.doom, "one curse at a time")
-- auras readable and agony not there -> resisted, dropped
Advance(1.5); Tick(); Tick(); Tick(); Tick(); Tick()
check(not D.onUnit.M1.agony, "resisted curse dropped")
-- auras hidden in combat: keep timers
issecretvalue = function(v) return v == "SECRET" end
C_Secrets = { ShouldAurasBeSecret = function() return true end, ShouldUnitAuraIndexBeSecret = function() return true end }
UNITS.target.auras = {}
Advance(0.6); Tick(); Tick(); Tick(); Tick(); Tick()
check(D.onUnit.M1 and D.onUnit.M1.corruption, "corruption kept while auras hidden")
-- health hidden: no crash, no skull
UnitHealth = function() return "SECRET" end
Tick()
check(not D.lethalNow, "lua cannot call it lethal when health hidden")
check(PO._shown and PO.hpBar._shown and PO.bars[1] and PO.bars[1]._shown, "band drawn by status bars when health hidden")
UnitHealth = function(u) return UNITS[u] and UNITS[u].hp end
issecretvalue = nil; C_Secrets = nil
-- death clears
Fire("UNIT_DIED", "M1")
check(D.onUnit.M1 == nil, "death clears dots")
Tick()
check(not WarlockPalKillOverlay._shown, "overlay hidden after death")
-- learning tick sizes from the damage meter after a fight
do
  ns.db.dots.learned = {}; ns.db.dots.factor = {}
  UNITS.target = { guid = "M5", name = "Raptor", hostile = true, hp = 5000, maxhp = 5000,
    auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 } } }
  UNITS.nameplate1 = UNITS.target
  Fire("PLAYER_REGEN_DISABLED")
  Fire("UNIT_SPELLCAST_SENT", "player", "Raptor", "m1", 25311)
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "m1", 25311)
  Advance(9.1); Tick()          -- 3 ticks of Corruption
  Fire("UNIT_DIED", "M5")
  C_DamageMeter = { GetCombatSessionSourceFromType = function() return { combatSpells = { { spellID = 25311, totalAmount = 600 } } } end }
  Fire("PLAYER_REGEN_ENABLED")
  local fake = { spellId = 25311, def = D.byName.Corruption, n = 6 }
  local got = D:TickSize(fake)
  check(ns.db.dots.factor.Corruption and math.abs(got - 200) < 1, "meter: 600 over 3 ticks = 200, got " .. tostring(got))
  -- gear: more spell damage raises the learned tick at once
  local before = got
  D.bonus[32] = (D.bonus[32] or 0) + 300
  check(D:TickSize(fake) > before + 10, "gear change shows at once: " .. before .. " -> " .. D:TickSize(fake))
  D.bonus[32] = D.bonus[32] - 300
  check(D:StatusText():find("learned Corruption"), "status says what it learned")
  C_DamageMeter = nil
end
-- dungeon: mob GUIDs hidden -> tracked by nameplate
do
  local realGUID = UnitGUID
  issecretvalue = function(v) return v == "SECRET" end
  UnitGUID = function(u) if u == "player" then return "P1" end return UNITS[u] and "SECRET" end
  UNITS.target = { guid = "M7", name = "Mana Fiend", hostile = true, hp = 3000, maxhp = 3000,
    auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18, spellId = 25311 } } }
  UNITS.nameplate1 = UNITS.target
  local p1 = { namePlateUnitToken = "nameplate1", UnitFrame = { healthBar = CreateFrame("StatusBar") } }
  C_NamePlate.GetNamePlates = function() return { p1 } end
  C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" or u == "nameplate1" then return p1 end end
  Fire("UNIT_SPELLCAST_SENT", "player", "Mana Fiend", "g1", 25311)
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g1", 25311)
  check(D.onUnit["plate:nameplate1"] and D.onUnit["plate:nameplate1"].corruption, "hidden GUID: DoT filed under the nameplate")
  Tick(); Tick()
  check(D.plateOverlays[p1] and D.plateOverlays[p1]._shown, "hidden GUID: band on the nameplate")
  check(WarlockPalKillOverlay._shown, "hidden GUID: band on the target frame")
  check(D:StatusText():find("Mob IDs are hidden"), "status explains hidden IDs")
  -- plate list hides tokens in dungeons; asking by token still works
  C_NamePlate.GetNamePlates = function() return { {} } end
  Tick(); Tick()
  check(D.plateOverlays[p1] and D.plateOverlays[p1]._shown, "plates found by token when the list hides them")
  ns.Tracker:Update(GetTime())
  check(WarlockPalTracker.rows[1].name._text == "Mana Fiend", "tracker shows the hidden name via SetText: " .. tostring(WarlockPalTracker.rows[1].name._text))
  Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
  check(D.onUnit["plate:nameplate1"] == nil and D.recent["plate:nameplate1"] == nil, "plate gone: its DoTs are dropped")
  -- no nameplate at all: falls back to the current target
  C_NamePlate.GetNamePlateForUnit = function() return nil end
  C_NamePlate.GetNamePlates = function() return {} end
  Fire("UNIT_SPELLCAST_SENT", "player", "Mana Fiend", "g2", 25311)
  Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g2", 25311)
  check(D.onUnit.target and D.onUnit.target.corruption, "no plate: filed under target")
  Fire("PLAYER_TARGET_CHANGED")
  check(D.onUnit.target == nil, "target change drops the target-only DoTs")
  UnitGUID = realGUID; issecretvalue = nil
end
-- generic DoT (a Forever spell we don't list) is picked up from its tooltip
SPELLS[99001] = "Blight"
DESC[99001] = "Blights the target, causing 300 Shadow damage over 12 sec."
UNITS.target = { guid = "M2", name = "Wolf", hostile = true, hp = 5000, maxhp = 6000, auras = {} }
Fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "w1", 99001)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "w1", 99001)
check(D.onUnit.M2 and D.onUnit.M2.Blight and D.onUnit.M2.Blight.n == 4, "Blight tracked as a DoT (4 ticks)")
check(ns.db.dots.seen.Blight ~= nil, "Blight remembered for the colour list")
-- a non-DoT spell is ignored and remembered as such
SPELLS[686] = "Shadow Bolt"; DESC[686] = "Sends a shadowy bolt at the enemy, causing 455 Shadow damage."
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "s1", 686)
check(D.byName["Shadow Bolt"] == false, "Shadow Bolt not a DoT")
-- Drain Soul (channel) not tracked
SPELLS[1120] = "Drain Soul"; DESC[1120] = "Drains the soul, causing 55 Shadow damage over 15 sec."
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "s2", 1120)
check(not D.onUnit.M2["Drain Soul"], "channel not tracked")
-- combined view by default: every slice the band colour
Fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "w2", 25311)
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "w2", 25311)
UNITS.target.auras = { { name = "Corruption", duration = 18, expirationTime = GetTime() + 18 }, { name = "Blight", duration = 12, expirationTime = GetTime() + 12 } }
Tick()
local sl = WarlockPalKillOverlay.slices
check(#sl == 2 and sl[1]._shown and sl[2]._shown, "two slices drawn")
check(not ns.db.dots.split and sl[1]._color[1] == sl[2]._color[1] and sl[1]._color[1] == 0.7, "combined: one colour")
ns.db.dots.split = true
Tick()
check(sl[1]._color[1] ~= sl[2]._color[1], "split: each DoT its own colour")
ns.db.dots.colors.corruption = { 0.1, 0.2, 0.3 }
Tick()
local found = false
for _, t in ipairs(sl) do if t._color[1] == 0.1 then found = true end end
check(found, "picked colour used")
-- colour picker
local picked
ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) picked = info end, GetColorRGB = function() return 0.5, 0.6, 0.7 end }
ns.Shell.ShowPage("dots")
local gotSet
ns.Shell.ui.PickColor(1, 0, 0, function(r, g, b) gotSet = { r, g, b } end)
picked.swatchFunc()
check(gotSet and gotSet[1] == 0.5, "picker change applied")
picked.cancelFunc()
check(gotSet[1] == 1, "picker cancel restores")
ns.db.dots.split = false
Fire("UNIT_DIED", "M2")
-- tool switch: off in db -> after reload module isn't loaded
ns.db.tools.dots = false
check(ns.Shell:NeedsReload(), "switching a tool off asks for a reload")
ns.db.tools.dots = nil
check(not ns.Shell:NeedsReload(), "back on: no reload needed")
-- every options page builds without errors
for _, p in ipairs(ns.Shell.pages) do ns.Shell.ShowPage(p.key) end
check(#ns.Shell.pages == 20, "20 pages: general + dock + best in slot + 16 tools + debug")
check(ns.Debug:Probe():find("Nameplates:"), "debug probe runs")
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
