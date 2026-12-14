-- 0.20.8: Banish / Subjugate Demon on the dock ring, only on demons (and elementals for Banish)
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
local M = ns.CCT
local ban, ens = WarlockPalRing_banish, WarlockPalRing_enslave
check(ban and ens, "ring buttons exist")
check(ns.Dock:Holds("banish") and ns.Dock:Holds("enslave"), "docked by default")
ns.known.banish, ns.known.enslave = true, true
local kind = nil
UnitExists = function(u) return u == "target" and kind ~= nil end
UnitCanAttack = function() return true end
UnitIsDeadOrGhost = function() return false end
UnitCreatureType = function() return kind end
INCOMBAT = false
kind = "Beast"; Fire("PLAYER_TARGET_CHANGED")
check(not ban._shown and not ens._shown, "beast: both hidden")
kind = "Elemental"; Fire("PLAYER_TARGET_CHANGED")
check(ban._shown and not ens._shown, "elemental: banish only")
kind = "Demon"; Fire("PLAYER_TARGET_CHANGED")
check(ban._shown and ens._shown, "demon: both")
-- fight starts on a beast: shown but invisible, then a demon fades them in
kind = "Beast"; Fire("PLAYER_TARGET_CHANGED")
Fire("PLAYER_REGEN_DISABLED"); INCOMBAT = true
check(ban._shown and ban:GetAlpha() == 0, "combat: shown but invisible")
kind = "Demon"; Fire("PLAYER_TARGET_CHANGED")
check(ens._shown and ens:GetAlpha() == 1, "combat demon: visible")
INCOMBAT = false; kind = nil; Fire("PLAYER_REGEN_ENABLED")
check(not ban._shown, "after combat, no target: hidden")
ns.db.dock.items.banish = false; ns.Dock:Apply()
kind = "Demon"; Fire("PLAYER_TARGET_CHANGED")
check(not ban._shown and ens._shown, "undocked banish never shows")
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
-- 0.21.0 stones popout
local R = ns.Reminders
check(WarlockPalStones and WarlockPalStonesDial, "stones button and dial exist")
check(ns.Dock:Holds("stones"), "stones docked by default")
check(R.stoneButtons.healthstone and R.stoneButtons.soulstone, "healthstone and soulstone in the popout")
-- 0.21.1 two dials in any order never leave a button faded
local D = ns.Dock
local sm, st = D.members.summon, D.members.stones
check(sm and st, "summon and stones are dock members")
D:Dim(true, "stones"); D:Dim(true, "summon")
check(sm:GetAlpha() == 1 and st:GetAlpha() == 1, "both open: both bright")
D:Dim(false, "stones")
check(sm:GetAlpha() == 1 and st:GetAlpha() < 1, "stones closed: summon bright, stones faded")
D:Dim(false, "summon")
check(sm:GetAlpha() == 1 and st:GetAlpha() == 1, "all closed: all bright")
-- 0.21.2 right-click the Stones button = the stone you made last
SPELLS[2362] = "Create Spellstone"
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 2362)
check(ns.db.reminders.lastStone == "spellstone", "last stone remembered")
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
