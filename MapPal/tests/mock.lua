unpack = unpack or table.unpack
T = { now = 1795102393, events = {}, printed = {}, t = 0 }
function time() return T.now end
local Object = {}
Object.__index = function(_, k) local v = rawget(Object, k); if v ~= nil then return v end; return function() end end
local function New(name) local o = setmetatable({ scripts = {}, shown = false }, Object); if name then _G[name] = o end; return o end
function CreateFrame(_, name) return New(name) end
function Object:CreateTexture() return New() end
function Object:CreateFontString(name) return New(type(name) == "string" and name or nil) end
function Object:SetScript(n, f) self.scripts[n] = f end
function Object:HookScript(n, f) self.scripts[n] = f end
function Object:RegisterEvent(e) T.events[e] = T.events[e] or {}; table.insert(T.events[e], self) end
function Object:Show() self.shown = true end
function Object:Hide() self.shown = false end
function Object:SetShown(v) self.shown = v and true or false end
function Object:IsShown() return self.shown end
function Object:SetText(t) self.text = t end
function Object:GetText() return rawget(self, "text") or "" end
function Object:GetWidth() return 140 end
function Object:GetHeight() return 140 end
function Object:GetFrameLevel() return 1 end
function Object:SetTexture(t) self.tex = t end
function Object:SetPoint(a, rel, b, x, y) self.pt = { a, rel, b, x, y } end
function Object:SetScale(s) self.scale = s end
function Object:GetScale() return rawget(self, "scale") or 1 end
function Object:GetCenter() return 0, 0 end
function Object:GetEffectiveScale() return 1 end
function Object:AddLine(l) self.lines = rawget(self, "lines") or {}; self.lines[#self.lines + 1] = l end
UIParent = New()
GameTooltip = New("GameTooltip")
Minimap = New("Minimap")
T.zoom = 0
function Minimap:GetZoom() return T.zoom end
C_Timer = { After = function(_, f) f() end }
function UnitFactionGroup() return "Horde" end
function UnitClass() return "Warlock", "WARLOCK" end
function GetTime() return T.t end
function print(...) local t = {}; for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end; T.printed[#T.printed + 1] = table.concat(t, " ") end
UISpecialFrames = {}
math.atan2 = math.atan2 or math.atan
function GetCVar() return "0" end
function IsIndoors() return false end
function GetUnitSpeed() return 14 end
function IsInInstance() return false end

-- Fake maps: each is a rectangle of the world (WoW style: world x grows north, y grows west).
-- [mapID] = { inst, top (world x of the north edge), left (world y of the west edge), width yd, height yd }
T.maps = { [1411] = { 1, 1000, 5000, 4000, 3000 }, [1454] = { 1, 600, 4000, 1000, 800 }, [1413] = { 1, -2000, 5000, 4000, 5000 } }
T.player = { map = 1411, x = 0.5, y = 0.5 }
local function V(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
CreateVector2D = V
C_Map = {
	GetWorldPosFromMapPos = function(m, p) local r = T.maps[m]; if not r then return nil end
		return r[1], V(r[2] - p.y * r[5], r[3] - p.x * r[4]) end,
	GetMapPosFromWorldPos = function(inst, p, m) local r = T.maps[m]; if not r or r[1] ~= inst then return nil end
		return m, V((r[3] - p.y) / r[4], (r[2] - p.x) / r[5]) end,
	GetBestMapForUnit = function() return T.player.map end,
	GetPlayerMapPosition = function(m) if T.player.map ~= m then return nil end return V(T.player.x, T.player.y) end,
	GetMapInfo = function(id) return { mapID = id, name = "Map" .. id, mapType = 3 } end,
}
-- World map
WorldMapFrame = New("WorldMapFrame")
WorldMapFrame.shown = true
T.shownMap = 1454
T.canvas = New()
function WorldMapFrame:GetMapID() return T.shownMap end
function WorldMapFrame:GetCanvas() return T.canvas end
function WorldMapFrame:GetCanvasScale() return 2 end
function WorldMapFrame:OnMapChanged() end
function WorldMapFrame:AddCanvasClickHandler(f) T.click = f end
WorldMapFrame.ScrollContainer = New()
function WorldMapFrame.ScrollContainer:HookScript(ev, f) if ev == "OnMouseUp" then T.click = function(_, b) f(self, b) end end end
T.cursor = { 0.3, 0.4 }
function WorldMapFrame.ScrollContainer:GetNormalizedCursorPosition() return T.cursor[1], T.cursor[2] end
T.alt = false
function IsAltKeyDown() return T.alt end
function hooksecurefunc(t, k, f) if type(t) == "string" then t, k, f = _G, t, k end local o = t[k]; t[k] = function(...) o(...); f(...) end end
function HandleModifiedItemClick(link) return false end
function GetCursorPosition() return 100, 100 end
C_Map.GetMapPosFromWorldPos = function() return nil end -- Forever gave nothing back
