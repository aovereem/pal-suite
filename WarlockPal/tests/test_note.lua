-- Alt+click a best-in-slot pick -> NotePal task.
local ALT = false
function IsAltKeyDown() return ALT end
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local N = addon.BisNote

local gloves = { id = 18306, name = "Gloves of Shadowy Mist", quality = 3, source = "Zevrim Thornhoof, Dire Maul" }
local t, map = N.Task(gloves)
check(t:find("^Get |cff0070dd|Hitem:18306") and t:find("from Zevrim Thornhoof in Dire Maul$"), "dungeon task: " .. t)
check(map and map.mapID == 1444 and math.abs(map.x - 0.592) < 1e-6, "dungeon door spot")
t, map = N.Task({ id = 1, name = "X", quality = 4, source = "Vendor: Meilosh (Felwood)" })
check(t:find("^Buy .* from Meilosh in Felwood$") and not map, "vendor task: " .. t)
t = N.Task({ id = 1, name = "X", quality = 4, source = "Vendor (Eastern Plaguelands)" })
check(t:find("from a vendor in Eastern Plaguelands$"), "vendor zone task: " .. t)
t = N.Task({ id = 1, name = "X", quality = 4, source = "Quest: In Dreams" })
check(t:find("from the quest In Dreams$"), "quest task: " .. t)
t = N.Task({ id = 1, name = "X", quality = 4, source = "Crafted" })
check(t:find("%(crafted%)$"), "crafted task: " .. t)
t, map = N.Task({ id = 1, name = "X", quality = 4, source = "Stratholme" })
check(t:find("in Stratholme$") and map and map.mapID == 1423, "place-only task with door: " .. t)
t = N.Task({ id = 1, name = "X", quality = 4, source = "Lord Y, Krol'dok Stronghold" })
check(t:find("in Krol'dok Stronghold$"), "unknown dungeon still named: " .. t)
t = N.Task({ id = 1, name = "Deathmist Wraps", quality = 3, source = "Quest (Eastern Plaguelands) (level 60 quest line)" })
check(t:find("from a quest in Eastern Plaguelands$"), "level note dropped: " .. t)

-- no NotePal: nothing breaks
ALT = true
check(N.Click({ item = gloves }) == true and N.Toggle({ item = gloves }) == nil, "no NotePal: handled, nothing added")
ALT = false
check(N.Click({ item = gloves }) == false, "plain click is not ours")

-- fake NotePal
local tasks = {}
NotePalAPI = {
  Set = function(src, key, f)
    local k = src .. "|" .. key
    tasks[k] = tasks[k] or {}
    for a, b in pairs(f) do tasks[k][a] = b end
  end,
  Get = function(src, key) local x = tasks[src .. "|" .. key]; return x and { text = x.text, done = x.done or false } end,
  Remove = function(src, key) tasks[src .. "|" .. key] = nil end,
}
ALT = true
check(N.Click({ item = gloves }) and tasks["WarlockPal|bis:18306"], "Alt+click adds the task")
local tk = tasks["WarlockPal|bis:18306"]
check(tk and tk.group == "Best in slot" and tk.map and tk.map.mapID == 1444, "task has group and door")
check(N.Has(gloves), "Has sees it")
N.Click({ item = gloves })
check(not tasks["WarlockPal|bis:18306"], "Alt+click again takes it off")

-- ticks when worn
N.Toggle({ item = gloves })
function GetInventoryItemID(unit, slot) if slot == 10 then return 18306 end end
Fire("PLAYER_EQUIPMENT_CHANGED", 10)
check(tasks["WarlockPal|bis:18306"].done == true, "ticks itself once worn")

out(("%d failures"):format(fails))
