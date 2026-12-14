unpack = unpack or table.unpack
T = { now = 1795102393, events = {}, printed = {} }
function time() return T.now end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
local Object = {}
Object.__index = function(_, k) local v = rawget(Object, k); if v ~= nil then return v end; return function() end end
local function New(name) local o = setmetatable({ scripts = {}, shown = false }, Object); if name then _G[name] = o end; return o end
function CreateFrame(_, name) return New(name) end
function Object:CreateTexture() return New() end
function Object:CreateFontString() return New() end
function Object:SetScript(n, f) self.scripts[n] = f end
function Object:RegisterEvent(e) T.events[e] = T.events[e] or {}; table.insert(T.events[e], self) end
function Object:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Object:Hide() self.shown = false end
function Object:SetShown(v) self.shown = v and true or false end
function Object:IsShown() return self.shown end
function Object:SetText(t) self.text = t end
function Object:GetText() return rawget(self, "text") or "" end
function Object:GetWidth() return 140 end
function Object:GetCenter() return 0, 0 end
function Object:GetEffectiveScale() return 1 end
function Object:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Object:AddLine(l) self.lines = rawget(self, "lines") or {}; self.lines[#self.lines + 1] = l end
UIParent = New(); GameTooltip = New("GameTooltip"); Minimap = New("Minimap")
C_Timer = { After = function(_, f) T.timers = T.timers or {}; T.timers[#T.timers + 1] = f end, NewTicker = function(_, f) T.ticker = f end }
function T.RunTimers() local ts = T.timers or {}; T.timers = {}; for _, f in ipairs(ts) do f() end end
function print(...) local t = {}; for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end; T.printed[#T.printed + 1] = table.concat(t, " ") end
SlashCmdList = {}
UISpecialFrames = {}
math.atan2 = math.atan2 or math.atan

-- the group: units -> { name, class, level, buffs = {names}, role }
T.units = {
	player = { "Me", "WARLOCK", 31, { "Demon Skin" } },
	party1 = { "Grukk", "WARRIOR", 32, { "Power Word: Fortitude" }, "TANK" },
	party2 = { "Zul", "PRIEST", 30, { "Power Word: Fortitude", "Soulstone Resurrection" } },
	party3 = { "Kaz", "SHAMAN", 31, {} },
}
function GetNumSubgroupMembers() local n = 0; for k in pairs(T.units) do if k:find("^party") then n = n + 1 end end; return n end
function UnitExists(u) return T.units[u] ~= nil end
function UnitName(u) return T.units[u] and T.units[u][1] end
function UnitClass(u) local x = T.units[u]; return x and x[2], x and x[2] end
function UnitLevel(u) return T.units[u] and T.units[u][3] end
function UnitGroupRolesAssigned(u) return T.units[u] and T.units[u][5] or "NONE" end
function UnitIsConnected(u) return true end
function UnitIsDeadOrGhost() return false end
function UnitInRange() return true, true end
C_UnitAuras = { GetAuraDataByIndex = function(u, i) local b = T.units[u] and T.units[u][4][i]; return b and { name = b } end }

-- bags: { id, count }
T.bag = { { 6265, 3 }, { 4599, 10 }, { 2589, 20 } }
T.free = 5
C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and #T.bag or 0 end,
	GetContainerNumFreeSlots = function(bag) return bag == 0 and T.free or 0, 0 end,
	GetContainerItemInfo = function(bag, slot) local b = T.bag[slot]; local i = b and T.items[b[1]]; return b and { itemID = b[1], stackCount = b[2], quality = i and i[2] } end,
	UseContainerItem = function(b, s) T.used = (T.used or 0) + 1 end,
}
-- items: id -> { name, quality, ilvl, req, equipLoc, sell, classID, subClassID, bind }
T.items = {
	[4599] = { "Cured Ham Steak", 1, 35, 25, "", 100, 0, 5 },
	[2589] = { "Linen Cloth", 1, 5, 0, "", 13, 7, 0 },
	[6265] = { "Soul Shard", 1, 1, 0, "", 0, 15, 0 },
	[100] = { "Cloth Hood", 2, 34, 29, "INVTYPE_HEAD", 500, 4, 1, 2 },
	[101] = { "Mail Helm", 2, 34, 29, "INVTYPE_HEAD", 600, 4, 3, 2 },
	[102] = { "Old Cap", 1, 20, 15, "INVTYPE_HEAD", 50, 4, 1, 1 },
	[103] = { "Gold Ring", 2, 30, 25, "INVTYPE_FINGER", 900, 4, 0, 2 },
}
local function Id(x) return tonumber(tostring(x):match("item:(%d+)")) or tonumber(x) end
function GetItemInfo(x)
	local i = T.items[Id(x)]; if not i then return nil end
	return i[1], "item:" .. Id(x), i[2], i[3], i[4], "", "", 20, i[5], 134400, i[6], i[7], i[8], i[9] or 0
end
function GetItemInfoInstant(x) local i = T.items[Id(x)]; if not i then return nil end; return Id(x), "", "", i[5], 134400, i[7], i[8] end
T.worn = { [1] = "item:102" }
function GetInventoryItemLink(_, s) return T.worn[s] end
function GetInventoryItemDurability(s) if s == 5 then return T.chestDur or 80, 100 end end
-- quest log: { title, isHeader, complete }
T.quests = { { "Razorfen Kraul", true }, { "Blueleaf Tubers", false }, { "Willix the Importer", false, true },
	{ "The Barrens", true }, { "Wharfmaster Dizzywig", false } }
C_QuestLog = { GetNumQuestLogEntries = function() return #T.quests end,
	GetInfo = function(i) local q = T.quests[i]; return { title = q[1], isHeader = q[2], questID = i } end,
	IsComplete = function(id) return T.quests[id][3] == true end }
T.instance = nil
function IsInInstance() if T.instance then return true, "party" end; return false, "none" end
function GetInstanceInfo() return T.instance end
function GetLootRollItemLink(id) return T.rolls[id] end
T.rolls = {}

T.items[4] = { "Broken Fang", 0, 5, 0, "", 25, 15, 0 }
MerchantFrame = New("MerchantFrame")
T.repairCost = 12345
function GetRepairAllCost() return T.repairCost, true end
function CanMerchantRepair() return true end
function RepairAllItems() T.repaired = true; T.chestDur = 100 end
T.grouped = false
function IsInGroup() return T.grouped end
function IsInRaid() return false end
function InCombatLockdown() return false end
function UnitFactionGroup() return "Horde" end
function CreateVector2D(x, y) return { x = x, y = y } end
-- The Barrens (1413) is 10000 x 10000 yards in this mock
T.pos = nil
C_Map = {
	GetBestMapForUnit = function() return T.pos and T.pos[1] end,
	GetPlayerMapPosition = function(_, _) return T.pos and { x = T.pos[2] / 100, y = T.pos[3] / 100 } end,
	GetWorldPosFromMapPos = function(map, v) return 1, { x = (1 - v.y) * 10000, y = (1 - v.x) * 10000 } end,
}
