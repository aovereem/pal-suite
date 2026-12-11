-- Summon dial: only learned summons, layout, right-click last demon, combat waits.
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
SPELLS[688] = "Summon Imp"; SPELLS[697] = "Summon Voidwalker"; SPELLS[712] = "Summon Succubus"
SPELLS[698] = "Ritual of Summoning"; SPELLS[18708] = "Fel Domination"; SPELLS[5784] = "Summon Felsteed"
KNOWN["Summon Imp"] = true; KNOWN["Summon Voidwalker"] = true; KNOWN["Ritual of Summoning"] = true
local WRAPS = 0
-- the dial header must get the secure snippets
local realCreate = CreateFrame
function CreateFrame(kind, name, parent, template)
  local f = realCreate(kind, name, parent, template)
  if template == "SecureHandlerBaseTemplate" then
    f.WrapScript = function(_, target, script, body) WRAPS = WRAPS + 1; target._wrap = body end
  end
  return f
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
local S = ns.Summon
check(S.loaded, "summon dial loaded")
local names = {}
for _, s in ipairs(S.list) do names[#names + 1] = s.name end
check(table.concat(names, ",") == "Summon Imp,Summon Voidwalker,Ritual of Summoning", "only learned summons: " .. table.concat(names, ","))
check(WarlockPalSummon1._attr.macrotext == "/cast Summon Imp" and WarlockPalSummon3._attr.macrotext == "/cast Ritual of Summoning", "dial buttons cast them")
check(WarlockPalSummon._attr.type2 == "macro" and WarlockPalSummon._attr.macrotext2 == "/cast Summon Imp", "right-click = first demon")
check(WarlockPalSummon._attr.type == nil, "left-click casts nothing itself")
check(WarlockPalSummon._wrap and WarlockPalSummon._wrap:find("owner:Show") and WarlockPalSummon1._wrap:find("owner:Hide"), "open/close snippets wrapped")
check(WarlockPalSummonDial._attr.closeafter == true and not WarlockPalSummonDial._shown, "dial starts closed, closes after a pick")
check(WarlockPalSummon._shown, "button shown")

-- learn more in combat: nothing changes until combat ends
INCOMBAT = true
KNOWN["Summon Succubus"] = true; KNOWN["Fel Domination"] = true
Fire("SPELLS_CHANGED")
check(#S.list == 3, "no layout change in combat")
-- summoning the voidwalker in combat updates the icon now, the right-click later
Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 697)
check(ns.db.summon.last == "voidwalker", "last demon remembered")
check(WarlockPalSummon._attr.macrotext2 == "/cast Summon Imp", "right-click untouched in combat")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
check(#S.list == 5 and S.list[1].name == "Fel Domination", "new summons added after combat: " .. #S.list)
check(WarlockPalSummon._attr.macrotext2 == "/cast Summon Voidwalker", "right-click = voidwalker after combat")

-- Incubus replaces Succubus once learned
check(S.list[4].name == "Summon Succubus", "succubus while no incubus")
SPELLS[365349] = "Summon Incubus"; KNOWN["Summon Incubus"] = true
S:Apply()
local inc, suc = false, false
for _, s in ipairs(S.list) do if s.name == "Summon Incubus" then inc = true elseif s.name == "Summon Succubus" then suc = true end end
check(inc and not suc and #S.list == 5, "incubus on the dial, succubus gone")

-- hide one, switch layout
ns.db.summon.hide.ritual = true
ns.db.summon.layout = "up"
S:Apply()
check(#S.list == 4 and not WarlockPalSummon5._shown, "ritual taken off the dial")
ns.db.summon.close = false
S:Apply()
check(WarlockPalSummonDial._attr.closeafter == nil, "stay-open option")

-- options page builds
-- opening the dial fades the rest of the dock, closing brings it back
local D = ns.Dock
WarlockPalShards:SetAlpha(1)
WarlockPalSummonDial._scripts.OnShow(WarlockPalSummonDial)
check(D.dimmed and WarlockPalShards._alpha and WarlockPalShards._alpha < 0.5, "dial open: dock faded")
WarlockPalSummonDial._scripts.OnHide(WarlockPalSummonDial)
check(not D.dimmed and WarlockPalShards._alpha == 1, "dial closed: dock back")
check(WarlockPalSummon1 == nil or WarlockPalSummon1.round, "dial buttons are round (thin rim glow)")
WarlockPalMinimapButton._scripts.OnClick(WarlockPalMinimapButton, "LeftButton")
ns.Shell.ShowPage("summon")
Tick()
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
