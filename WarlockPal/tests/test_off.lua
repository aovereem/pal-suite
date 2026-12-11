-- Tools switched off: they must not load, and nothing else may break.
local addon = {}
WarlockPalDB = { tools = { cc = false, gear = false, shards = false, procs = false, tracker = false, reminders = false, pet = false, lifetap = false } }
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns = addon
check(not ns.CCT.loaded and not ns.Weights.loaded, "cc and gear not loaded")
check(ns.Dots.loaded and ns.Options.loaded, "dots and options loaded")
check(WarlockPalBar == nil, "no CC bar built")
SlashCmdList.WARLOCKPAL("lock")
check(CHAT[#CHAT]:find("tool is off"), "/wlp lock explains the tool is off")
WarlockPalMinimapButton._scripts.OnClick(WarlockPalMinimapButton, "RightButton")
WarlockPalMinimapButton._scripts.OnClick(WarlockPalMinimapButton, "LeftButton")
check(WarlockPalOptions._shown, "options open")
for _, p in ipairs(ns.Shell.pages) do ns.Shell.ShowPage(p.key) end
Tick(); Tick()
check(not ns.Shell:NeedsReload(), "no reload needed")
ns.db.tools.cc = true
check(ns.Shell:NeedsReload(), "turning cc on asks for reload")
for _, l in ipairs(CHAT) do if l:find("error") then out("CHAT ERR", l); fails = fails + 1 end end
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
