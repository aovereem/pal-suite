-- Character sheet: gear cells with best-in-slot badges, stats, C-key takeover.
CharacterFrame = nil
local cf = CreateFrame("Frame", "CharacterFrame"); cf._shown = false; cf.numTabs = 3
local pd = CreateFrame("Frame", "PaperDollFrame")
local t2 = CreateFrame("Button", "CharacterFrameTab2"); t2:SetText("Reputation")
local t3 = CreateFrame("Button", "CharacterFrameTab3"); t3:SetText("Skills")
local clicked
t3.Click = function() clicked = 3 end
function ShowUIPanel(f) f._shown = true end
function HideUIPanel(f) f._shown = false end
function UnitStat(_, i) return 50, 60 + i, i == 4 and 5 or 0, 0 end
function GetSpellCritChance() return 7.5 end
function GetInventoryItemTexture(_, s) if s == 1 then return "tex" end end
function GetInventoryItemDurability(s) if s == 1 then return 10, 100 end end

CreateFrame("Button", "CharacterMainHandSlot")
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
local S = ns.Sheet
check(S.loaded, "sheet module loaded")
for _, l in ipairs(CHAT) do if l:find("error") then check(false, "chat error: " .. l) end end
local f = WarlockPalSheet
check(f ~= nil and not f:IsShown(), "window built, hidden")
check(ns.db.sheet.replace and ns.db.sheet.bis, "defaults on")

-- BiS per slot
local info = ns.Bis:SlotInfo()
check(info[1] and info[1].pick, "head has a pick")
check(info[11] and info[12] and info[11].pick.item.name ~= info[12].pick.item.name, "two different ring picks on the two ring slots")
check(info[4] == nil and info[19] == nil, "no pick for shirt/tabard")

S:Open("char")
f._scripts.OnShow(f)
check(f:IsShown(), "opens")
local head
for _, c in ipairs({}) do end
-- find the head cell by walking created frames: cells are local, so read the badge via info
check(f.footer._text and f.footer._text:find("Best in slot"), "footer: " .. tostring(f.footer._text))
check(f.footer._text:find("Durability |cffff333310%%"), "durability shows lowest")
check(f.title._text ~= nil and f.sub._text:find("Level 60"), "header: " .. tostring(f.sub._text))
local stats = 0
for _, sec in ipairs(S.SECTIONS) do stats = stats + #sec[2] end
check(stats >= 15, "stat rows: " .. stats)

-- tabs
S:Open("bis")
check(f.bis:IsShown() and not f.char:IsShown(), "bis tab")
check(ns.Bis.rowsUI and ns.Bis.rowsUI[1].name._text, "bis list rendered in the sheet")
S:Open("char")
check(f.char:IsShown(), "back to character tab")

-- C key: game window opens on paperdoll -> ours instead
f:Hide()
cf._shown = true; pd._shown = true
cf._scripts.OnShow(cf)
check(not cf:IsShown() and f:IsShown(), "C opens ours and closes the game's")
cf._shown = true; pd._shown = true
cf._scripts.OnShow(cf)
check(not cf:IsShown() and not f:IsShown(), "C again closes ours")
-- reputation tab: paperdoll hidden -> leave the game's window
cf._shown = true; pd._shown = false
cf._scripts.OnShow(cf)
check(cf:IsShown() and not f:IsShown(), "other tabs stay the game's")
-- in combat: leave it
INCOMBAT = true; pd._shown = true
pd._scripts.OnShow(pd)
check(cf:IsShown(), "combat: game's window stays")
INCOMBAT = false
-- replace off
ns.db.sheet.replace = false; cf._shown = true
cf._scripts.OnShow(cf)
check(cf:IsShown(), "replace off: game's window stays")
ns.db.sheet.replace = true
cf._shown = false

-- game tab button opens the game's window on that tab without being taken over
S:Open("char")
local opened
function ToggleCharacter(sub) opened = sub; cf._shown = true; pd._shown = false; cf._scripts.OnShow(cf) end
S.OpenGameTab("ReputationFrame")
check(opened == "ReputationFrame" and cf:IsShown() and not f:IsShown(), "Reputation tab opens the game's window on that tab")
check(#S.GAME_TABS == 5, "five game tabs")

-- slot with a game button is a secure click-through; combat closes the sheet
local found
for _, fr in pairs(_G) do end
S:Open("char"); f._shown = true
Fire("PLAYER_REGEN_DISABLED")
check(not f:IsShown() and S.reopen, "combat start hides the sheet")
INCOMBAT = true
S:Open("char")
check(not f:IsShown(), "can't open in combat")
INCOMBAT = false
Fire("PLAYER_REGEN_ENABLED")
check(f:IsShown(), "reopens after combat")

-- settings page builds
ns.Shell.ShowPage("sheet")
check(true, "settings page built")
Fire("PLAYER_EQUIPMENT_CHANGED")
for _, l in ipairs(CHAT) do if l:find("error") then check(false, "chat error: " .. l) end end

if fails > 0 then error(fails .. " failures") end
out("all sheet tests passed")
