local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function fire(e, ...) for _, f in ipairs(T.events[e] or {}) do f.scripts.OnEvent(f, e, ...) end end

-- old saved data is kept
BagPalDB = { settings = { enabled = true, columns = 10 }, lockedItems = { [1000] = true }, questSources = { [9999] = "Old Quest" } }
fire("ADDON_LOADED", "BagPal")
ok(BagPalDB.lockedItems[1000] and BagPalDB.questSources[9999] == "Old Quest", "old locks and quest sources kept")
ok(BagPalDB.settings.questMarks and BagPalDB.settings.freeCount, "new defaults")
ok(BagPalMinimapButton ~= nil, "minimap button")
ok(BagPalFrame == nil, "no sorted window any more")

-- default bag buttons
ContainerFrame1.EnumerateValidItems = false; ContainerFrame1.shown = true; ContainerFrame1.name = "ContainerFrame1"; ContainerFrame1.id = 0
for j = 1, 16 do local b = T.New("ContainerFrame1Item" .. j, ContainerFrame1); b.id = 17 - j; b.GetBagID = false end -- classic: Item1 is the last slot
local function btn(slot) return _G["ContainerFrame1Item" .. (17 - slot)] end

-- a quest in the log needs the tusk
GetNumQuestLogEntries = function() return 1 end
GetQuestLogTitle = function() return "Bloodscalp Tusks", 20, nil, false end
GetNumQuestLeaderBoards = function() return 1 end
GetQuestLogLeaderBoard = function() return "Bloodscalp Tusk: 3/10", "item" end
NS.Quests.Rebuild()
NS.Decor.Paint()
local tusk, sword, apple = btn(7), btn(4), btn(1)
ok(tusk.bagPalLayer and tusk.bagPalLayer.border.shown and not tusk.bagPalLayer.orphan.shown, "quest item: gold border, no ?")
ok(sword.bagPalLayer and sword.bagPalLayer.lock.shown, "locked sword shows a padlock")
ok(not apple.bagPalLayer, "plain apple untouched")
ok(not sword.bagPalGuard, "no click-catcher away from a vendor")

-- tooltip
GameTooltip.lines = {}
function GameTooltip:AddLine(l) self.lines[#self.lines + 1] = l end
C_Container.GetContainerItemLink = function(bag, slot) local s = T.bags[bag] and T.bags[bag][3][slot]; return s and ("|Hitem:" .. s[1] .. "|h[" .. T.items[s[1]][1] .. "]|h") end
GameTooltip:SetBagItem(0, 7)
ok(GameTooltip.lines[1] == "Quest: Bloodscalp Tusks (3/10)", "tooltip names the quest")

-- quest gone: red ?
GetNumQuestLogEntries = function() return 0 end
NS.Quests.Rebuild(); NS.Decor.Paint()
ok(tusk.bagPalLayer.orphan.shown, "no quest needs it: red ?")

-- vendor: locked sword covered, apple not
MerchantFrame = T.New("MerchantFrame")
NS.Decor.Paint()
ok(sword.bagPalGuard and sword.bagPalGuard.shown, "vendor: locked item covered")
ok(not apple.bagPalGuard, "vendor: unlocked item free")
-- combat: never covered
InCombatLockdown = function() return true end
fire("PLAYER_REGEN_DISABLED")
ok(not sword.bagPalGuard.shown, "combat: nothing covers any item")
InCombatLockdown = function() return false end
MerchantFrame.shown = false
NS.Decor.Paint()
ok(not sword.bagPalGuard.shown, "vendor closed: cover gone")

-- lock mode
NS.Decor.ToggleLockMode()
ok(apple.bagPalGuard and apple.bagPalGuard.shown, "lock mode covers every item")
apple.bagPalGuard.scripts.OnClick(apple.bagPalGuard)
ok(BagPalAPI.IsLocked(4536) and apple.bagPalLayer.lock.shown, "click locks the apple")
NS.Decor.ToggleLockMode()
ok(not apple.bagPalGuard.shown, "lock mode off")

-- free count
ok(NS.Decor.FreeText() == "5/16 free   |cffb48cffSoul bag 18/20|r", "free text: " .. NS.Decor.FreeText())

BagPal_OnAddonCompartmentClick(nil, "RightButton")
ok(BagPalMenu ~= nil and BagPalMenu:IsShown(), "settings menu opens on right-click")
for _, r in ipairs(BagPalMenu.rows) do if r.label:GetText() ~= "Open / close bags" then r.scripts.OnClick() end end
ok(#BagPalMenu.heads == 3, "menu has section headers")

for _, p in ipairs(T.printed) do out("chat: " .. p) end
out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 6) ~= "BagPal" then _G[g] = nil end end
	local m = _G["BagPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["BagPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "BagPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("BagPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   BagPal settings work with no other Pal loaded")
end
