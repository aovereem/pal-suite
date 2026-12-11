local fails = 0
local function check(ok, what) if not ok then fails = fails + 1; out("FAIL " .. what) else out("ok   " .. what) end end
local f
for _, o in ipairs(FRAMES) do if o.events.ADDON_LOADED then f = o end end
local OnEvent = f.scripts.OnEvent
local h = geterrorhandler()
h("Interface/AddOns/CashPal/Tooltip.lua:12: attempt to index nil") -- before saved variables load
OnEvent(f, "ADDON_LOADED", "!ErrorPal")
OnEvent(f, "PLAYER_LOGIN")
h("Interface/AddOns/CashPal/Tooltip.lua:12: attempt to index nil")
h("Interface/AddOns/BagPal/Core.lua:3: boom")
check(#ErrorPalDB.errors == 2, "same error merged, two kept")
check(ErrorPalDB.errors[1].count == 2, "early error counted with the later one")
check(CHAT and CHAT:find("Click the red bug", 1, true), "chat says how to report")
check(not (CHAT or ""):find("reload", 1, true), "chat no longer asks for a reload")
local r = ErrorPal_Report()
check(r:find("Pals: BagPal 2.2.2, CashPal 1.5.1", 1, true), "report lists Pal versions only")
check(not r:find("OtherAddon", 1, true), "other addons left out of versions")
check(r:find("#1 BagPal", 1, true) and r:find("#2 CashPal", 1, true), "newest error first")
check(r:find("CashPal/Tooltip.lua:12", 1, true) and not r:find("ErrorPal.lua:5", 1, true), "stack kept, ErrorPal's own lines dropped")
check(not r:find("Tester", 1, true) and not r:find("Realm", 1, true), "no character or realm in the report")
ErrorPal_ToggleReport()
check(ErrorPalReportFrame and ErrorPalReportFrame:IsShown(), "click opens the report window")
ErrorPal_ToggleReport()
check(not ErrorPalReportFrame:IsShown(), "click again closes it")
check(UISpecialFrames[1] == "ErrorPalReportFrame", "Escape closes the window")
wipe(ErrorPalDB.errors)
check(ErrorPal_Report():find("No errors caught", 1, true), "empty report says so")
out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
