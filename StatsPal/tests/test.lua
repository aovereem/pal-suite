date = os.date
local passes, fails = 0, 0
local function ok(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL " .. m) end end
function InCombatLockdown() return false end
function GetCVarBool() return true end
function UnitExists() return false end
function GetCategoryList() return {} end
Fire("ADDON_LOADED", "StatsPal")
ok(StatsPalMinimapButton ~= nil, "button")
StatsPalMinimapButton._scripts.OnClick(StatsPalMinimapButton, "RightButton", true)
ok(StatsPalFrame ~= nil and StatsPalFrame:IsShown(), "panel opens")
for _, t in ipairs(StatsPalFrame.tabs) do t._scripts.OnClick(t) end
StatsPalMinimapButton._scripts.OnEnter(StatsPalMinimapButton)

io.write(("%d passed, %d failed\n"):format(passes, fails))
for _, l in ipairs(PRINTS) do io.write("print: " .. l .. "\n") end
