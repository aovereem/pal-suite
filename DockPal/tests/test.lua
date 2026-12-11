local fails = 0
local function ok(c, msg) if c then out("ok  " .. msg) else fails = fails + 1; out("FAIL " .. msg) end end

-- buttons other addons make before login
local bag = CreateFrame("Button", "BagPalMinimapButton", Minimap); bag:SetPoint("CENTER", Minimap, "CENTER", 10, 20)
local stats = CreateFrame("Button", "StatsPalMinimapButton", Minimap); stats:SetPoint("CENTER", Minimap, "CENTER", -5, 5)
local lib = CreateFrame("Button", "LibDBIcon10_OtherAddon", Minimap)
local zoom = CreateFrame("Button", "MinimapZoomIn", Minimap)

fire("ADDON_LOADED", "DockPal")
fire("PLAYER_LOGIN")
runTimers()
local flyout = DockPalFlyout
ok(DockPalButton ~= nil, "dock button made")
ok(bag:GetParent() == flyout and stats:GetParent() == flyout, "our buttons moved into the flyout")
ok(lib:GetParent() == Minimap, "other addon's button left on the minimap by default")
ok(zoom:GetParent() == Minimap, "Blizzard button untouched")
ok(not bag._drag, "dragging off while docked")
ok(DockPalButton.count._text == 2, "count shows 2")

-- the addon re-places its own button (drag or resize): dock puts it back
bag:ClearAllPoints(); bag:SetPoint("CENTER", Minimap, "CENTER", 99, 99)
runTimers()
ok(select(2, bag:GetPoint(1)) == flyout, "re-placed into the flyout after its addon moved it")

-- a late button (addon loaded on demand)
local late = CreateFrame("Button", "QuestPalMinimapButton", Minimap)
fire("ADDON_LOADED", "QuestPal"); runTimers()
ok(late:GetParent() == flyout, "late button docked")

-- undock from settings
DockPal.ToggleSettings(); runTimers()
ok(DockPalSettings:IsShown(), "settings open")
DockPal.SetDocked("BagPalMinimapButton", false)
ok(bag:GetParent() == Minimap, "undocked back to minimap")
local _, rel, _, x, y = bag:GetPoint(1)
ok(rel == Minimap and x == 10 and y == 20, "back at its old ring spot")
ok(bag._drag, "dragging back on")
ok(DockPalDB.docked.BagPalMinimapButton == false, "choice saved")

-- dock an other-addon button
DockPal.SetDocked("LibDBIcon10_OtherAddon", true)
ok(lib:GetParent() == flyout, "other addon's button docked when ticked")

-- combat: changes wait
combat = true
DockPal.SetDocked("StatsPalMinimapButton", false)
ok(stats:GetParent() == flyout, "no move in combat")
combat = false
fire("PLAYER_REGEN_ENABLED")
ok(stats:GetParent() == Minimap, "moved after combat")

-- reload keeps choices
ok(DockPalDB.docked.StatsPalMinimapButton == false and DockPalDB.docked.LibDBIcon10_OtherAddon == true, "saved choices")
ok(DockPalButton:GetAttribute("_onclick"):find("GetFrameRef", 1, true) ~= nil, "secure toggle snippet set")

out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
