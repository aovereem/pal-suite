local now = 100
function GetTime() return now end
function Advance(dt) now = now + dt end
CHAT = {}
function print(...) local t = {} for i=1,select('#',...) do t[#t+1]=tostring((select(i,...))) end CHAT[#CHAT+1]=table.concat(t,' ') end
local frames, events = {}, {}
local function Mock(name)
  local f = { _shown = true, _attr = {}, _scripts = {}, _name = name }
  return setmetatable(f, { __index = function(t, k)
    if not k:match("^%u") then return nil end
    local fn
    if k == "CreateFontString" or k == "CreateTexture" then fn = function() return Mock() end
    elseif k == "IsShown" then fn = function(self) return self._shown end
    elseif k == "SetShown" then fn = function(self, v) self._shown = v and true or false end
    elseif k == "Show" then fn = function(self) self._shown = true end
    elseif k == "Hide" then fn = function(self) self._shown = false end
    elseif k == "SetScript" then fn = function(self, s, f) self._scripts[s] = f end
    elseif k == "GetScript" then fn = function(self, s) return self._scripts[s] end
    elseif k == "HookScript" then fn = function(self, s, f) local old = self._scripts[s]; self._scripts[s] = old and function(...) old(...); f(...) end or f end
    elseif k == "RegisterEvent" then fn = function(self, e) events[e] = events[e] or {}; table.insert(events[e], self) end
    elseif k == "SetAttribute" then fn = function(self, a, v) self._attr[a] = v end
    elseif k == "GetAttribute" then fn = function(self, a) return self._attr[a] end
    elseif k == "SetText" then fn = function(self, v) self._text = v end
    elseif k == "GetText" then fn = function(self) return self._text end
    elseif k == "GetPoint" then fn = function() return "TOP", nil, "CENTER", 0, 0 end
    elseif k == "GetFrameLevel" then fn = function() return 1 end
    elseif k == "NumLines" then fn = function() return 0 end
    elseif k == "GetLeft" or k == "GetBottom" then fn = function() return 100 end
    elseif k == "GetWidth" then fn = function(self) return self._w or 120 end
    elseif k == "GetHeight" then fn = function(self) return self._h or 12 end
    elseif k == "SetSize" then fn = function(self, w, h) self._w, self._h = w, h end
    elseif k == "GetEffectiveScale" then fn = function() return 1 end
    elseif k == "GetCenter" then fn = function() return 160, 106 end
    elseif k == "SetAlpha" then fn = function(self, v) self._alpha = v end
    elseif k == "GetAlpha" then fn = function(self) return self._alpha or 1 end
    elseif k == "SetScale" then fn = function(self, v) self._scale = v end
    elseif k == "GetScale" then fn = function(self) return self._scale or 1 end
    elseif k == "SetVertexColor" then fn = function(self, r, g, b) self._color = { r, g, b } end
    else fn = function() end end
    rawset(t, k, fn); return fn
  end })
end
function CreateFrame(_, name) local f = Mock(name); if name then _G[name] = f end; frames[#frames+1]=f; return f end
function Fire(e, ...) for _, f in ipairs(events[e] or {}) do f._scripts.OnEvent(f, e, ...) end end
function Tick() for _, f in ipairs(frames) do if f._scripts.OnUpdate and f._shown then f._scripts.OnUpdate(f, 0.1) end end end
Minimap = Mock(); GameTooltip = Mock()
UIParent = Mock(); WorldFrame = Mock(); GameTooltip = Mock(); ItemRefTooltip = Mock()
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT[#CHAT+1] = m end }
C_Timer = { After = function(_, f) f() end }
SlashCmdList = {}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function InCombatLockdown() return INCOMBAT or false end
function UnitClass() return "Warlock", "WARLOCK" end
LEVEL = 60
function UnitLevel() return LEVEL end
function GetMaxPlayerLevel() return 60 end
function PlaySound() SOUND = (SOUND or 0) + 1 end
SOUNDKIT = { RAID_WARNING = 8959 }
SPELLS = { [5782]="Fear",[6213]="Fear",[6215]="Fear",[710]="Banish",[18647]="Banish",[6358]="Seduction",
  [1098]="Enslave Demon",[11725]="Enslave Demon",[11726]="Enslave Demon",[6789]="Death Coil",[17925]="Death Coil",[17926]="Death Coil",[5484]="Howl of Terror",[17928]="Howl of Terror" }
KNOWN = { Fear = true, Banish = true }
C_Spell = {
  GetSpellName = function(id) return SPELLS[id] end,
  GetSpellTexture = function(id) return 1 end,
  GetSpellInfo = function(n) return KNOWN[n] and {} or nil end,
}
function IsPlayerSpell() return false end
UNITS = {}
function UnitExists(u) return UNITS[u] ~= nil end
function UnitGUID(u) return UNITS[u] and UNITS[u].guid end
function UnitName(u) return UNITS[u] and UNITS[u].name end
function UnitCanAttack(_, u) return UNITS[u] and UNITS[u].hostile end
function UnitIsDeadOrGhost(u) return UNITS[u] and UNITS[u].dead end
function UnitIsDead(u) return UNITS[u] and UNITS[u].dead end
function UnitAffectingCombat(u) return true end
function GetRaidTargetIndex(u) return UNITS[u] and UNITS[u].icon end
function SetRaidTarget(u, i) UNITS[u].icon = i end
C_UnitAuras = { GetAuraDataByIndex = function(u, i, f)
  local list = UNITS[u] and UNITS[u].auras or {}
  return list[i]
end }
C_NamePlate = { GetNamePlates = function() return {} end }
function GetTalentTabInfo(i) local pts = { 10, 0, 41 } return "Tree"..i, 123, pts[i] end
function GetSpellHitModifier() return 3 end
ITEMS = {
  ["item:1"] = { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 20, ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_CRIT_SPELL_RATING = 1 },
  ["item:2"] = { ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 10 },
  ["item:3"] = { ITEM_MOD_CRIT_RATING = 28 },
}
C_Item = {
  GetItemStats = function(l) return ITEMS[l] or ITEMS[l:match("^item:%d+")] end,
  GetItemInfoInstant = function(l) if l == "item:9" then return 9, "", "", "INVTYPE_CHEST", 1, 4, 4 end return 1, "", "", "INVTYPE_HEAD", 1, 4, 1 end,
}
function GetInventoryItemLink(_, slot) if slot == 1 then return "item:2" end end
function IsShiftKeyDown() return true end
function GetLocale() return "enUS" end

function UnitHealth(u) return UNITS[u] and UNITS[u].hp end
function UnitHealthMax(u) return UNITS[u] and UNITS[u].maxhp end
function GetSpellBonusDamage(i) return 100 end
SPELLS[172] = "Corruption"; SPELLS[25311] = "Corruption"; SPELLS[980] = "Curse of Agony"; SPELLS[603] = "Curse of Doom"
SPELLS[348] = "Immolate"; SPELLS[18265] = "Siphon Life"; SPELLS[686] = "Shadow Bolt"
DESC = { [25311] = "Corrupts the target, causing 822 Shadow damage over 18 sec.",
  [980] = "Curses the target with agony, causing 84 Shadow damage over 24 sec.",
  [603] = "Curses the target with impending doom, causing 3,200 Shadow damage after 1 min." }
C_Spell.GetSpellDescription = function(id) return DESC[id] or "" end
TargetFrame = Mock(); TargetFrameHealthBar = Mock(); TargetFramePortrait = Mock()
bit = { band = function(a, b) return a & b end }
BAGS = { [0] = { size = 16, items = {} }, [1] = { size = 20, items = {}, family = 4 } }
CURSOR = nil; DELETED = 0
C_Container = {
  GetContainerNumSlots = function(b) return BAGS[b] and BAGS[b].size or 0 end,
  GetContainerItemInfo = function(b, s) local it = BAGS[b] and BAGS[b].items[s]; if it then return { itemID = it.id, hyperlink = "|cff|Hitem:"..it.id.."|h["..it.name.."]|h|r" } end end,
  GetContainerNumFreeSlots = function(b) return 0, BAGS[b] and BAGS[b].family or 0 end,
  PickupContainerItem = function(b, s)
    local it = BAGS[b].items[s]
    if CURSOR then BAGS[b].items[s] = CURSOR; CURSOR = it else CURSOR = it; BAGS[b].items[s] = nil end
  end,
}
function CursorHasItem() return CURSOR ~= nil end
function DeleteCursorItem() CURSOR = nil; DELETED = DELETED + 1 end
function ClearCursor() end
function time() return os.time() end
function RegisterStateDriver(f, s, v) f._driver = v end
function UnregisterStateDriver(f) f._driver = nil end
function UnitIsTrivial() return false end
POWER = { 50, 100 }
function UnitPower() return POWER[1] end
function UnitPowerMax() return POWER[2] end
C_Timer.NewTicker = function() end
