local fails = 0
local function ok(c, m) if not c then fails = fails + 1; out("FAIL " .. m) else out("ok   " .. m) end end
local function strip(s)
	s = s:gsub("|TInterface\\MoneyFrame\\UI%-(%a)%a-Icon[^|]*|t", function(l) return l:lower() end):gsub("|T[^|]*|t ?", "")
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function fire(e, ...) T.events[e].scripts.OnEvent(nil, e, ...) end
local function hover(id)
	GameTooltip.lines = {}; GameTooltip.dropPalFor = nil
	NS.Tooltip.Fill(GameTooltip, id)
	return strip(table.concat(GameTooltip.lines, "\n"))
end
fire("ADDON_LOADED", "DropPal")
ok(DropPalDB and DropPalDB.settings.tip == true, "defaults filled")
ok(DropPalMinimapButton ~= nil, "minimap button made")

local t = hover(5191)
out(t)
ok(t:find("Best drop"), "header")
ok(t:find("Edwin VanCleef The Deadmines, level 21 elite = 20%%"), "VanCleef 20% in Deadmines")

t = hover(2589)
out(t)
ok(select(2, t:gsub("\n", "")) == 1, "one source without shift")
ok(t:find("Shift: 2 more"), "shift hint")
T.shift = true
t = hover(2589)
out(t)
ok(t:find("Drops from"), "header with many")
ok(select(2, t:gsub("\n", "")) >= 3, "more sources with shift")
T.shift = false

t = hover(2772)
out(t)
ok(t:find("314 opened"), "Forever observed count shown")

-- a Forever-only item
local fid
for id, raw in pairs(NS.items) do if id > 200000 and raw:find("^u") then fid = id; break end end
t = hover(fid)
out(fid, t)
ok(t:find("Best drop"), "Forever-only item has a source")

-- world drop only
local wid
for id, raw in pairs(NS.items) do if raw:find("^w") then wid = id; break end end
t = hover(wid)
out(wid, t)
ok(t:find("Any creature levels? [%d%-]+ = [<%d]"), "world drop line")
DropPalDB.settings.world = false
ok(hover(wid) == "", "world drops can be switched off")
DropPalDB.settings.world = true

DropPalDB.settings.tip = false
ok(hover(5191) == "", "tooltip switch off hides all")
DropPalDB.settings.tip = true
ok(hover(17) == "", "item with no source adds nothing")

-- every entry parses and describes
local n, bad = 0, 0
for id in pairs(NS.items) do
	local list = NS.Tooltip.Sources(id)
	if not list or #list == 0 then bad = bad + 1 end
	for _, s in ipairs(list or {}) do
		local name = NS.Tooltip.Describe(s)
		if not name or name:find("^creature %d") or name:find("^object %d") then bad = bad + 1 end
	end
	n = n + 1
end
out(n, "items,", bad, "unnamed")
ok(bad < n / 100, "nearly every source has a name")

NS.Minimap.ToggleMenu(nil)
ok(DropPalMenu ~= nil, "menu builds")

-- enemy window
function strsplit(sep, s) local t = {} for p in (s .. sep):gmatch("(.-)%" .. sep) do t[#t + 1] = p end return table.unpack(t) end
TARGET = "npc"
function SetPortraitTexture() end
function UnitExists(u) return u == "target" and TARGET ~= nil end
function UnitIsPlayer(u) return false end
function UnitGUID(u) if u == "target" then return "Creature-0-5250-1-37-7118-0000123456" end end
function UnitPlayerControlled() return false end
function UnitClassification() return "elite" end
function UnitCreatureType() return "Humanoid" end
function UnitName(u) if u == "target" then return "Jaedenar Darkweaver" end return "Me" end
function UnitLevel() return 54 end
function GetSpellInfo(id) return "Spell" .. id, nil, 136197 end
T.items[11515] = { "Corrupted Soul Shard", 1, 50, 12, 0 }
function IsModifiedClick() return true end
function ChatEdit_InsertLink(l) LINKED = l end
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "LeftButton")
local W = DropPalEnemyFrame
ok(W and W:IsShown(), "left click opens enemy window")
local e = W.enemy
ok(W.who:GetText() == "Jaedenar Darkweaver", "header name")
ok(W.desc:GetText() == "Level 54 Elite Humanoid", "desc " .. W.desc:GetText())
ok(e.spells[1]:IsShown() and e.spells[1].id == 11962, "first ability Immolate")
ok(e.drops[1].name:GetText():find("Corrupted Soul Shard"), "first drop named")
ok(e.drops[1].right:GetText() == "35%", "35%")
e.drops[1].scripts.OnClick(e.drops[1]); ok(LINKED == "item:11515", "shift-click links")
e.drops[1].scripts.OnEnter(e.drops[1]); e.spells[1].scripts.OnEnter(e.spells[1])
T.events.UNIT_SPELLCAST_CHANNEL_START.scripts.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "target", "c", 12345)
ok(DropPalDB.seen[7118][12345], "learned a cast")
T.RunTimers()
local found
for _, r in ipairs(e.spells) do if r:IsShown() and r.id == 12345 then found = r end end
ok(found, "learned cast shows")
function UnitGUID() return nil end
function UnitName(u) return "Hogger" end
fire("PLAYER_TARGET_CHANGED")
ok(e.spells[1].id == 6730, "follows target, found by name")
issecretvalue = function(v) return v == "Hogger" end
fire("PLAYER_TARGET_CHANGED")
ok(e.empty:GetText():find("hides"), "hidden creature explained")
issecretvalue = nil
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "LeftButton")
ok(not W:IsShown(), "second click closes")
local was = DropPalMenu:IsShown()
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "RightButton")
ok(DropPalMenu:IsShown() ~= was, "right click toggles settings")

-- gold per kill / hour
function GetTime() return 0 end
function UnitGUID(u) return "Creature-0-5250-1-37-7118-0000123456" end
function UnitName(u) return "Jaedenar Darkweaver" end
T.items[14047] = { "Runecloth", 1, 50, 7, 1000 }
CashPalAPI = { AuctionPrice = function(id) if id == 14047 then return 3000 end end }
issecretvalue = nil
fire("PLAYER_TARGET_CHANGED")
DropPalMinimapButton.scripts.OnClick(DropPalMinimapButton, "LeftButton")
ok(W:IsShown(), "reopened")
local v = strip(e.value:GetText())
out("value:", v, "|", strip(e.gph:GetText()))
-- coin 341 + runecloth 24.6% x 1.5 x 2850 = 1051.6 -> ~13s 93c
ok(v == "~13s 93c per kill", "value per kill " .. v)
ok(strip(e.gph:GetText()):find("^~8g 35s per hour at a kill a minute"), "gph default")
e.valueBtn.scripts.OnEnter(e.valueBtn)
-- pace from loot windows
local t0 = 0
function GetTime() return t0 end
function GetNumLootItems() return 1 end
local corpse = 0
function GetLootSourceInfo() return "Creature-0-1-1-1-7118-" .. corpse, 1 end
for i = 1, 4 do corpse = i; t0 = i * 120; T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED") end
T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED") -- same corpse again: not a new kill
T.RunTimers()
out("gph:", strip(e.gph:GetText()))
ok(strip(e.gph:GetText()):find("at your pace") and strip(e.gph:GetText()):find("4 kills"), "pace from loot")
function GetLootSourceInfo() return "GameObject-0-1-1-1-1731-9", 1 end
T.events.LOOT_OPENED.scripts.OnEvent(nil, "LOOT_OPENED"); T.RunTimers()
ok(strip(e.gph:GetText()):find("4 kills"), "ore node not a kill")
out(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))

-- Works alone: no other Pal loaded. Every settings row must still read and say what's missing.
do
	local others = { "BagPalAPI", "CashPalAPI", "CashPalDB", "CashPalApiData", "CashPalBags", "CraftPalDB", "NotePalAPI", "QuestPalAPI" }
	for _, g in ipairs(others) do if g:sub(1, 7) ~= "DropPal" then _G[g] = nil end end
	local m = _G["DropPalMenu"]
	if not (m and m.rows) then NS.Minimap.ToggleMenu(nil); m = _G["DropPalMenu"] end
	assert(m and m.rows and #m.rows > 0, "DropPal: settings menu did not open")
	for _, row in ipairs(m.rows) do
		local item = row.item
		if item[2] then
			local ok, v = pcall(item[2])
			if not ok then error("DropPal alone: row '" .. tostring(item[1]) .. "' failed: " .. tostring(v)) end
		end
	end
	(out or function(s) io.write(s .. "\n") end)("ok   DropPal settings work with no other Pal loaded")
end
