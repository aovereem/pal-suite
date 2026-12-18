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

-- with stats: overview and list paint through the kit pieces
local NAMES = { "Total deaths", "Killing blows", "Gold looted", "Number of hugs" }
function GetStatisticsCategoryList() return { 1 } end
function GetCategoryNumAchievements() return #NAMES end
function GetCategoryInfo() return "General" end
function GetStatistic(cat, i) if i then return tostring(i * 7), nil, 100 + i end end
function GetAchievementInfo(a, b) if b then return nil end return a, NAMES[a - 100] end
StatsPalFrame:Hide()
StatsPalMinimapButton._scripts.OnClick(StatsPalMinimapButton, "RightButton", true)
ok(StatsPalFrame:IsShown(), "panel opens again")
for _, t in ipairs(StatsPalFrame.tabs) do t._scripts.OnClick(t) end
ok(StatsPalFrame.list.rows[1].head.text._text == "General", "list shows the category as a gold section")
StatsPalFrame.tabs[1]._scripts.OnClick(StatsPalFrame.tabs[1])
local shown
for _, sec in ipairs(StatsPalFrame.sections) do for _, r in ipairs(sec.rows) do if r.label._text == "Killing blows" then shown = r.value._text end end end
ok(shown == "14", "overview row shows the value: " .. tostring(shown))

-- kit pieces
local Kit = NS.Kit
local m = Kit.Money(UIParent)
m:Set(120500)
ok(m.cols[1]._text:match("^12") and m.cols[2]._text:match("^05") and m.cols[3]._text:match("^00"), "money: gold, silver, copper in columns")
m:Set(4510)
ok(m.cols[1]._text == "" and m.cols[2]._text:match("^45") and m.cols[3]._text:match("^10"), "money: no gold column when under 1g")
ok(Kit.Trend(115, 100):find("rising"), "trend rising")
ok(Kit.Trend(85, 100):find("falling"), "trend falling")
ok(Kit.Trend(105, 100) == "", "steady says nothing")
ok(Kit.Badge("best"):find("BiS"), "best badge")

-- docked beside the character sheet: always your own stats, the sheet stays, closes with the sheet
local sheet = MakeFrame(); sheet:Show()
StatsPalFrame:Hide()
StatsPal_ShowBeside(sheet)
ok(StatsPalFrame:IsShown() and sheet:IsShown(), "docked: panel opens, sheet stays open")
ok(StatsPalFrame._pt[2] == sheet, "docked: anchored to the sheet")
StatsPal_ShowBeside(sheet)
ok(not StatsPalFrame:IsShown(), "docked: second click closes it")
StatsPal_ShowBeside(sheet)
sheet:Hide()
ok(not StatsPalFrame:IsShown(), "docked: closes with the sheet")
sheet:Show()
StatsPal_ShowBeside(sheet)
ok(StatsPalFrame.desc and not tostring(StatsPalFrame.status._text or ""):find("Asking"), "docked: shows you, not a pending target")

io.write(("%d passed, %d failed\n"):format(passes, fails))
for _, l in ipairs(PRINTS) do io.write("print: " .. l .. "\n") end
