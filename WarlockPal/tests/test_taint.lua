-- 0.28.2: game tables that addon code may not read (nameplates in a
-- battleground, costs/stats in combat) must never throw from our loops.
local addon = {}
for _, f in ipairs(ADDON_FILES) do
  local chunk = assert(load(f.src, "@" .. f.name))
  chunk("WarlockPal", addon)
end
Fire("ADDON_LOADED", "WarlockPal")
Fire("PLAYER_LOGIN")
local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; out("FAIL", msg) else out("ok  ", msg) end end
local ns, C = addon, addon.C

local MSG = "attempted to iterate a table that cannot be accessed while tainted"
local function Locked()
  return setmetatable({}, { __index = function() error(MSG) end, __pairs = function() error(MSG) end,
    __len = function() error(MSG) end })
end
local locked = {}
canaccesstable = function(t) return not locked[t] end

-- C.Copy: plain tables copy, locked ones give nil without throwing
local c = C.Copy({ 1, 2, 3 })
check(c and #c == 3, "plain list copies")
local m = C.Copy({ a = 1, b = 2 }, true)
check(m and m.a == 1 and m.b == 2, "plain map copies")
local t = Locked(); locked[t] = true
check(C.Copy(t) == nil, "canaccesstable false -> nil")
canaccesstable = nil
check(C.Copy(Locked()) == nil, "no canaccesstable, iteration throws -> nil, no error")
check(C.Field(Locked(), "x") == nil, "Field on locked table -> nil")
check(C.Field(nil, "x") == nil, "Field on nil -> nil")

-- nameplates: every plate list is locked (battleground)
C_NamePlate.GetNamePlates = function() return Locked() end
C_NamePlate.GetNamePlateForUnit = nil
local ok, err = pcall(function() return ns.Dots:PlateUnits() end)
check(ok, "Dots:PlateUnits survives locked plates " .. tostring(err))
-- plates readable but each plate locked
C_NamePlate.GetNamePlates = function() return { Locked(), Locked() } end
ok, err = pcall(function() return ns.Dots:PlateUnits() end)
check(ok, "Dots:PlateUnits survives locked plate frames " .. tostring(err))
-- normal plates still work
C_NamePlate.GetNamePlates = function() return { { namePlateUnitToken = "nameplate1" } } end
local units = ns.Dots:PlateUnits()
check(#units == 1 and units[1].token == "nameplate1", "readable plates still listed")

-- spell costs locked: unknown, not an error
local oldCost = C_Spell and C_Spell.GetSpellPowerCost
C_Spell = C_Spell or {}
C_Spell.GetSpellPowerCost = function() return Locked() end
ok, err = pcall(ns.Ticks.CostsMana, 99991)
check(ok and err == nil, "CostsMana with locked costs -> nil " .. tostring(err))
C_Spell.GetSpellPowerCost = oldCost

-- item stats locked
ITEMS = ITEMS or {}
local oldGIS = C_Item and C_Item.GetItemStats
if C_Item then C_Item.GetItemStats = function() return Locked() end end
GetItemStats = function() return Locked() end

out(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
