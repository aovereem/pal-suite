-- Minimal WoW API mock: frames accept any method call.
local function newObj(kind)
	local o = { _scripts = {}, _shown = kind ~= "Frame-hidden", _text = "", _points = {} }
	return setmetatable(o, { __index = function(t, k)
		return function(self, ...) return nil end
	end })
end
local frameMethods = {}
function frameMethods.SetScript(self, n, f) self._scripts[n] = f end
function frameMethods.HookScript(self, n, f) local old = self._scripts[n]; self._scripts[n] = function(...) if old then old(...) end f(...) end end
function frameMethods.GetScript(self, n) return self._scripts[n] end
function frameMethods.Show(self) local was = self._shown; self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
function frameMethods.Hide(self) local was = self._shown; self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function frameMethods.SetShown(self, v) if v then self:Show() else self:Hide() end end
function frameMethods.IsShown(self) return self._shown end
function frameMethods.IsVisible(self) return self._shown end
function frameMethods.GetWidth() return 320 end
function frameMethods.GetHeight() return 420 end
function frameMethods.GetStringWidth() return 60 end
function frameMethods.GetStringHeight() return 24 end
function frameMethods.SetText(self, t) self._text = t end
function frameMethods.GetText(self) return self._text end
function frameMethods.RegisterEvent(self, e) EVENTS[e] = EVENTS[e] or {}; table.insert(EVENTS[e], self) end
function frameMethods.CreateTexture(self) return MakeFrame() end
function frameMethods.CreateFontString(self) return MakeFrame() end
function frameMethods.Click(self) self._scripts.OnClick(self, "LeftButton") end
function frameMethods.GetCenter() return 100, 100 end
EVENTS = {}
ALL = {}
function MakeFrame()
	local o = { _scripts = {}, _shown = true, _text = "" }
	ALL[#ALL + 1] = o
	return setmetatable(o, { __index = function(t, k) return frameMethods[k] or function() end end })
end
function CreateFrame(kind, name, parent)
	local f = MakeFrame()
	if name then _G[name] = f end
	return f
end
function Fire(e, ...) for _, f in ipairs(EVENTS[e] or {}) do f._scripts.OnEvent(f, e, ...) end end
UIParent = MakeFrame(); Minimap = MakeFrame(); QuestFrame = MakeFrame(); QuestLogFrame = MakeFrame()
UIErrorsFrame = MakeFrame(); GameTooltip = MakeFrame()
UIErrors = {}
UIErrorsFrame.AddMessage = function(_, m) UIErrors[#UIErrors + 1] = m end
UISpecialFrames = {}
C_Timer = { After = function(_, f) f() end }
hooks = {}
function hooksecurefunc(a, b, c)
	if type(a) == "table" then
		local orig = a[b]
		a[b] = function(...) local r = orig(...) c(...) return r end
	else hooks[a] = b end
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function UnitRace() return "Orc", "Orc", 2 end
function UnitClass() return "Warlock", "WARLOCK", 9 end
DONE = {}
C_QuestLog = { IsQuestFlaggedCompleted = function(id) return DONE[id] or false end }
LOG = {}
function GetNumQuestLogEntries() return #LOG end
function GetQuestLogTitle(i) local e = LOG[i]; if not e then return end; return e.title, e.level, nil, e.header, nil, nil, nil, e.id end
SELECTED = 1
function GetQuestLogSelection() return SELECTED end
QUESTID = 0
function GetQuestID() return QUESTID end
function GetItemIcon() return 134400 end
function GetFactionInfoByID(id) return "Faction" .. id end
PRINTS = {}
function print(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end PRINTS[#PRINTS + 1] = table.concat(t, " ") end
math.atan2 = math.atan2 or math.atan
function SelectQuestLogEntry() end; function QuestLog_Update() end

function QuestLogQuests_Update() end
function QuestMapFrame_ShowQuestDetails() end
function QuestMapFrame_CloseQuestDetails() end
WorldMapFrame = MakeFrame()
ROWS = {}
QuestScrollFrame = { titleFramePool = { EnumerateActive = function() local i = 0 return function() i = i + 1 return ROWS[i] end end } }
LEVEL = 18
function UnitLevel() return LEVEL end
function GetRealZoneText() return "The Barrens" end
PINS = {}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
C_Map = { SetUserWaypoint = function(p) PINS[#PINS + 1] = p end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end }
C_QuestLog.GetAllCompletedQuestIDs = function() local t = {} for id, v in pairs(DONE) do if v then t[#t + 1] = id end end return t end
WATCHED = {}
CVARS = {}
function SetCVar(k, v) CVARS[k] = v end
C_QuestLog.GetQuestWatchType = function(id) return WATCHED[id] and 0 or nil end
C_QuestLog.RemoveQuestWatch = function(id) WATCHED[id] = nil end
C_QuestLog.AddQuestWatch = function(id) WATCHED[id] = true end
-- world positions: pretend every map is one 10000-yard square on continent 1
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
C_Map.GetWorldPosFromMapPos = function(mapID, v) return 1, CreateVector2D(v.x * 10000 + (mapID % 7) * 3000, v.y * 10000) end
C_Map.GetBestMapForUnit = function() return 1413 end
PLAYERPOS = { x = 0.5, y = 0.5 }
C_Map.GetPlayerMapPosition = function() return CreateVector2D(PLAYERPOS.x, PLAYERPOS.y) end
COMPLETE = {}
C_QuestLog.IsComplete = function(id) return COMPLETE[id] or false end
function GetItemCount() return 1 end
function GetItemCooldown() return 0, 0 end
function GetTime() return 100 end
function GetBindLocation() return "Orgrimmar" end
NOTES = {}
NotePalAPI = { version = 1, Set = function(src, key, t) NOTES[key] = t end, Clear = function(src, g) for k in pairs(NOTES) do NOTES[k] = nil end end }
ALT = false
function IsAltKeyDown() return ALT end
ROUTED = {}
MapPalAPI = { version = 1, RouteTo = function(m, x, y, name) ROUTED[#ROUTED + 1] = { m, x, y, name }; return true end }

BINDS = {}; INCOMBAT = false
GetBindingKey = function(a) if a == "TOGGLEQUESTLOG" then return "L" end end
SetOverrideBinding = function(owner, prio, key, cmd) BINDS[key] = cmd end
ClearOverrideBindings = function(owner) BINDS = {} end
InCombatLockdown = function() return INCOMBAT end
