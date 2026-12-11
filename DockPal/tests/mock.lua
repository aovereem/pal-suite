-- permissive WoW API mock for DockPal
unpack = table.unpack
local Frame = {}
local children = {}
local function newframe(otype, name, parent)
	local f = { _type = otype, _name = name, _shown = true, _points = {}, _scripts = {}, _hooks = {}, _attr = {},
		_w = 31, _h = 31, _checked = false, _parent = false, icon = false, _level = 1, _strata = "MEDIUM", _drag = true, _events = {} }
	setmetatable(f, { __index = function(t, k)
		if Frame[k] then return Frame[k] end
		return function() end
	end })
	f:SetParent(parent)
	if name then _G[name] = f end
	return f
end
function Frame:SetParent(p)
	if self._parent and children[self._parent] then
		local c = children[self._parent]
		for i = #c, 1, -1 do if c[i] == self then table.remove(c, i) end end
	end
	self._parent = p
	if p then children[p] = children[p] or {}; table.insert(children[p], self) end
end
function Frame:GetParent() return self._parent end
function Frame:GetChildren() return unpack(children[self] or {}) end
function Frame:GetName() return self._name end
function Frame:GetObjectType() return self._type end
function Frame:Show() local was = self:IsShown(); self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
function Frame:Hide() local was = self:IsShown(); self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:IsShown() return self._shown end
function Frame:SetSize(w, h) self._w, self._h = w, h end
function Frame:SetWidth(w) self._w = w end
function Frame:SetHeight(h) self._h = h end
function Frame:GetSize() return self._w, self._h end
function Frame:GetWidth() return self._w end
function Frame:GetHeight() return self._h end
function Frame:ClearAllPoints() self._points = {} end
function Frame:SetPoint(...) table.insert(self._points, { ... }) end
function Frame:GetNumPoints() return #self._points end
function Frame:GetPoint(i) return unpack(self._points[i]) end
function Frame:GetCenter() return 900, 700 end
function Frame:GetEffectiveScale() return 1 end
function Frame:SetFrameLevel(l) self._level = l end
function Frame:GetFrameLevel() return self._level end
function Frame:SetFrameStrata(s) self._strata = s end
function Frame:GetFrameStrata() return self._strata end
function Frame:SetScript(k, fn) self._scripts[k] = fn end
function Frame:GetScript(k) return self._scripts[k] end
function Frame:HookScript(k, fn) local old = self._scripts[k]; self._scripts[k] = function(...) if old then old(...) end fn(...) end end
function Frame:SetAttribute(k, v) self._attr[k] = v end
function Frame:GetAttribute(k) return self._attr[k] end
function Frame:SetFrameRef(k, v) self._attr["frameref-" .. k] = v end
function Frame:RegisterForDrag(...) self._drag = select("#", ...) > 0 end
function Frame:SetChecked(v) self._checked = v end
function Frame:GetChecked() return self._checked end
function Frame:CreateTexture() return newframe("Texture") end
function Frame:CreateFontString() local t = newframe("FontString"); t._text = false; t.SetText = function(s, v) s._text = v end; return t end
function Frame:GetRegions() return end
allEventFrames = {}
function Frame:RegisterEvent(e) self._events[e] = true; allEventFrames[self] = true end

function CreateFrame(otype, name, parent) return newframe(otype, name, parent) end
UIParent = newframe("Frame", "UIParent")
Minimap = newframe("Frame", "Minimap", UIParent); Minimap._w, Minimap._h = 140, 140
function UIParent:GetCenter() return 800, 600 end
GameTooltip = newframe("GameTooltip", "GameTooltip", UIParent)
UISpecialFrames = {}
tinsert = table.insert
combat = false
function InCombatLockdown() return combat end
timers = {}
C_Timer = { After = function(t, fn) table.insert(timers, fn) end }
function runTimers() local t = timers; timers = {}; for _, fn in ipairs(t) do fn() end end
function hooksecurefunc(t, name, fn) local old = t[name]; t[name] = function(...) local r = { old(...) }; fn(...); return unpack(r) end end
function GetCursorPosition() return 0, 0 end
printed = {}
function print(...) table.insert(printed, table.concat({ ... }, " ")) end
function fire(event, ...) for f in pairs(allEventFrames) do if f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end end end
