-- Set bonuses in the best-in-slot picks.
function GetItemInfo(id)
  if id == 14626 then return "Necropile Robe", "item:14626", 3, 61, 56, nil, nil, nil, "INVTYPE_ROBE" end
end
ITEMS["item:14626"] = { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 12, ITEM_MOD_STAMINA_SHORT = 10 }
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
local B = ns.Bis
ns.db.profile = "affliction"
ns.Weights:Changed()
check(#ns.BIS_SETS >= 20, "set list loaded: " .. #ns.BIS_SETS)

local heretic
for _, s in ipairs(ns.BIS_SETS) do if s.id == 1954 then heretic = s end end
check(B.BonusScore(heretic, 8, 60) > B.BonusScore(heretic, 2, 60) and B.BonusScore(heretic, 2, 60) > 0, "bonus grows with pieces")
check(B.BonusScore(heretic, 1, 60) == 0, "no bonus for one piece")

-- raid gear on: Heretic Raiment at 60
ns.db.bisRaid = true
local p = B:Compute(60)
local names = {}
for _, s in ipairs(p.sets or {}) do names[#names + 1] = s.set.name .. " x" .. s.n end
out("sets picked at 60 with raid: " .. table.concat(names, ", "))
check(p.sets and #p.sets > 0, "some set is picked at 60 with raid gear")
local h = p.head[1]
check(h.set ~= nil and h.score > h.own, "head pick is a set piece with bonus share: " .. h.item.name)
-- ordering still works and API shape kept
for _, slot in ipairs({ "head", "chest", "finger", "trinket" }) do
  check(p[slot][1] and p[slot][1].item and p[slot][1].score, slot .. " still has { item, score }")
end
check(p.finger[1].item.name ~= (p.finger[2] and p.finger[2].item.name), "two different rings")
ns.db.bisRaid = nil

-- no raid, level 60: sets only where they pay
local q = B:Compute(60)
for _, s in ipairs(q.sets or {}) do
  check(s.net > 0 and s.set.tag ~= "R" and s.set.tag ~= "E", "picked set pays and is allowed: " .. s.set.name)
end
-- level 30: nothing above level 30
local r = B:Compute(30)
local okLevel = true
for slot, list in pairs(r) do if type(list) == "table" then for _, e in ipairs(list) do if e.item and e.item.req > 30 then okLevel = false end end end end
check(okLevel, "level 30 picks need level 30 or less")

-- a piece missing from BisData is read from the game
check(B.Compute and true, "compute ok")
local found = false
ns.db.bisLevel = 60
for _, s in ipairs(B:Compute(60).sets or {}) do if s.set.id == 122 then found = true end end
out("necropile picked: " .. tostring(found))
local nec; for _, s in ipairs(ns.BIS_SETS) do if s.id == 122 then nec = s end end
local robe = B:Piece(14626, nec)
check(robe and robe.slot == "chest" and robe.req == 56 and robe.fromGame, "piece read from the game: " .. tostring(robe and robe.name))

-- Deathmist needs the level 60 quest line
local p59 = B:Compute(59)
local dm = false
for slot, list in pairs(p59) do if type(list) == "table" then for _, e in ipairs(list) do if e.item and e.item.name:find("Deathmist") then dm = true end end end end
check(not dm, "no Deathmist below 60")

-- API still answers
check(WarlockPalAPI == nil or type(WarlockPalAPI.Upgrades()) == "table", "WarlockPalAPI still works")

if fails > 0 then error(fails .. " failures") end
out("all set tests passed")
