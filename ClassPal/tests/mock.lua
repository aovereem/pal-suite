-- A small stand-in for the game, enough for ClassPal's files to load and run.
unpack = unpack or table.unpack
math.atan2 = math.atan2 or math.atan
T = { now = 100, events = {}, frames = {} }
function GetTime() return T.now end
function time() return 1795102393 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function strtrim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Mock(name)
	local f = { _shown = false, _scripts = {}, _name = name, lines = {} }
	return setmetatable(f, { __index = function(t, k)
		if type(k) ~= "string" or not k:match("^%u") then return nil end
		local fn
		if k == "CreateFontString" or k == "CreateTexture" then fn = function() return Mock() end
		elseif k == "IsShown" then fn = function(self) return self._shown end
		elseif k == "SetShown" then fn = function(self, v) self._shown = v and true or false end
		elseif k == "Show" then fn = function(self) local was = self._shown; self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
		elseif k == "Hide" then fn = function(self) self._shown = false end
		elseif k == "SetScript" then fn = function(self, s, f2) self._scripts[s] = f2 end
		elseif k == "GetScript" then fn = function(self, s) return self._scripts[s] end
		elseif k == "HookScript" then fn = function(self, s, f2) local old = self._scripts[s]; self._scripts[s] = old and function(...) old(...); f2(...) end or f2 end
		elseif k == "RegisterEvent" then fn = function(self, e) T.events[e] = T.events[e] or {}; table.insert(T.events[e], self) end
		elseif k == "SetText" then fn = function(self, v) self._text = v end
		elseif k == "GetText" then fn = function(self) return self._text end
		elseif k == "AddLine" then fn = function(self, l) self.lines[#self.lines + 1] = l end
		elseif k == "AddDoubleLine" then fn = function(self, l, r) self.lines[#self.lines + 1] = tostring(l) .. " | " .. tostring(r) end
		elseif k == "GetPoint" then fn = function() return "CENTER", nil, "CENTER", 0, 0 end
		elseif k == "GetWidth" then fn = function() return 140 end
		elseif k == "GetCenter" then fn = function() return 0, 0 end
		elseif k == "GetEffectiveScale" then fn = function() return 1 end
		else fn = function() end end
		rawset(t, k, fn); return fn
	end })
end
T.Mock = Mock
function CreateFrame(_, name) local f = Mock(name); if name then _G[name] = f end; T.frames[#T.frames + 1] = f; return f end
function Fire(e, ...) for _, f in ipairs(T.events[e] or {}) do if f._scripts.OnEvent then f._scripts.OnEvent(f, e, ...) end end end
UIParent = Mock(); Minimap = Mock(); GameTooltip = Mock("GameTooltip"); ItemRefTooltip = Mock("ItemRefTooltip")
UIErrorsFrame = { AddMessage = function(_, m) T.said = m end }
C_Timer = { After = function(_, f) f() end, NewTicker = function() return {} end }
UISpecialFrames = {}
function InCombatLockdown() return false end
T.bound = {}
function SetOverrideBindingClick(_, _, key, button) T.bound[key] = button end
function SetOverrideBinding(_, _, key, action) T.bound[key] = action end
function GetCursorPosition() return 0, 0 end
function GetMaxPlayerLevel() return 60 end

-- the player
T.class, T.level, T.faction, T.race = "MAGE", 60, "Horde", 5
function UnitClass() return T.class, T.class end
function UnitLevel() return T.level end
function UnitFactionGroup() return T.faction end
function UnitRace() return "Undead", "Scourge", T.race end
function UnitName() return "Me" end
T.talents = { 0, 0, 31 }
function GetNumTalents(tab) return tab == 1 and T.talentList and #T.talentList or 0 end
function GetTalentInfo(tab, i) return T.talentList and T.talentList[i] end
function GetTalentTabInfo(i) return "Tree" .. i, 123, T.talents[i] end

-- spells: names for every id the trainer lists (the game knows them all), known set
T.known = {}
C_Spell = {
	GetSpellName = function(id) return T.spellNames and T.spellNames[id] or ("Spell" .. id) end,
	GetSpellInfo = function(n) return T.knownNames and T.knownNames[n] and {} or nil end,
}
function IsPlayerSpell(id) return T.known[id] == true end

-- gear worn: slot -> item link; item stats by id
T.worn = {}
function GetInventoryItemLink(_, s) return T.worn[s] end
function GetInventoryItemID(_, s) local l = T.worn[s]; return l and tonumber(l:match("item:(%d+)")) end
T.cached = {}
T.names = {}
C_Item = {
	IsItemDataCachedByID = function(id) return T.cached[id] == true end,
	GetItemNameByID = function(id) return T.names[id] end,
	RequestLoadItemDataByID = function(id) T.asked = (T.asked or 0) + 1 end,
}
function GetItemStats() return nil end
-- Forever's client: only C_Item.GetItemInfoInstant (no global)
function C_Item.GetItemInfoInstant(x)
	local id = tonumber(tostring(x):match("item:(%d+)")) or tonumber(x)
	local i = T.instant and T.instant[id]
	if not i then return nil end
	return id, "", "", i[1], 134400, i[2], i[3]
end
function IsAltKeyDown() return T.alt == true end

-- NotePal stand-in (removed for the works-alone block)
function T.NotePal()
	local np = { tasks = {}, tips = {} }
	function np.Set(src, key, f)
		local k = src .. "|" .. key
		local t = np.tasks[k] or {}
		for a, b in pairs(f) do t[a] = b end
		np.tasks[k] = t
		return true
	end
	function np.Get(src, key) return np.tasks[src .. "|" .. key] end
	function np.Remove(src, key) np.tasks[src .. "|" .. key] = nil end
	function np.RegisterTips(src, fn, opts) np.tips[src] = { fn = fn, opts = opts } end
	NotePalAPI = np
	return np
end

function GetSpellHitModifier() return T.spellHit end
function GetHitModifier() return T.meleeHit end
function GetCombatRatingBonus(cr) return nil end
function UnitDefense() if T.defense then return T.defense[1], T.defense[2] end end
