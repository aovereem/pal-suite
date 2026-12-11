-- Best in slot page: per-level picks from BisData with WarlockPal weights.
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

check(#ns.BIS_ITEMS > 400, "item list loaded: " .. #ns.BIS_ITEMS)

local p60 = B:Compute(60)
check(p60.head[1] and p60.head[1].item.tag == "D", "60 head is dungeon gear without raid/pvp: " .. (p60.head[1] and p60.head[1].item.name or "none"))
for _, slot in ipairs({ "head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger", "trinket", "wand", "mainhand" }) do
  check(p60[slot][1] ~= nil, "60 has a " .. slot)
end
check(p60.finger[2] and p60.finger[1].item.name ~= p60.finger[2].item.name, "two different rings")
for i = 2, #p60.chest do check(p60.chest[i - 1].score >= p60.chest[i].score, "chest sorted " .. i) ; if i > 3 then break end end

local p20 = B:Compute(20)
local ok = true
for slot, list in pairs(p20) do
  if type(list) == "table" then for _, r in ipairs(list) do if r.item.req > 20 then ok = false end end end
end
check(ok, "level 20 only shows items you can wear at 20")
check(p20.chest[1] and p20.chest[1].item.req <= 20, "level 20 chest: " .. (p20.chest[1] and p20.chest[1].item.name or "none"))

-- raid/pvp toggles
ns.db.bisRaid = true
local r60 = B:Compute(60)
check(r60.head[1].item.tag == "R" or r60.head[1].item.tag == "E", "raid on: head is raid/endgame: " .. r60.head[1].item.name)
ns.db.bisRaid = nil

-- weapons: two-hander leaves off hand empty, else 1h + off hand
if p60.twoHander then check(#p60.offhand == 0, "two-hander: no off hand")
else check(p60.offhand[1] ~= nil, "1h + off hand pair") end

-- leveling weights change with the level: stamina is weighted differently below 60
check(ns.Weights:Weight("stam", "affliction", 30) ~= ns.Weights:Weight("stam", "affliction", 60), "level 30 uses leveling weights")
ns.db.levelingAdjust = false
check(ns.Weights:Weight("stam", "affliction", 30) == ns.Weights:Weight("stam", "affliction", 60), "leveling adjust off: same weights")
ns.db.levelingAdjust = true
-- user override wins at any level
ns.db.weights.affliction = { stam = 5 }
check(ns.Weights:Weight("stam", "affliction", 30) == 5, "override wins at level 30")
ns.db.weights.affliction = nil

-- worn compare: slot 1 wears item:2 (10 sp, 10 stam)
local row = B.ROWS[1]
local pick, worn, isWorn = B:Row(p60, row)
check(worn.id == 2 and worn.score > 0, "head compares to what you wear: " .. tostring(worn.score))
check(not isWorn, "not wearing the pick")

-- the page builds and renders
ns.Shell.ShowPage("bis")
check(B.rowsUI and #B.rowsUI == #B.ROWS, "page rows built")
B:Render(B.rowsUI, B.info)
check(B.rowsUI[1].name._text and B.rowsUI[1].name._text:find(p60.head[1].item.name, 1, true), "row 1 shows the head pick")
check(B.rowsUI[1].delta._text and B.rowsUI[1].delta._text:find("+", 1, true), "row 1 shows gain vs worn: " .. tostring(B.rowsUI[1].delta._text))
check(B.info._text and B.info._text:find("Level 60"), "info line: " .. tostring(B.info._text))
ns.db.bisLevel = 25
B:Render(B.rowsUI, B.info)
check(B.info._text:find("Level 25") and B.info._text:find("leveling"), "level picker: " .. B.info._text)
Fire("PLAYER_EQUIPMENT_CHANGED")

if fails > 0 then error(fails .. " failures") end
out("all bis tests passed")
