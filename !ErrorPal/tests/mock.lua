-- A forgiving WoW API: frames accept any method, events are fired by hand.
local function Obj(name)
	local o = { scripts = {}, events = {}, name = name, shown = true, text = "" }
	return setmetatable(o, { __index = function(t, k)
		local f = function(self, ...) return nil end
		if k == "SetScript" then f = function(self, s, fn) self.scripts[s] = fn end
		elseif k == "GetScript" then f = function(self, s) return self.scripts[s] end
		elseif k == "RegisterEvent" then f = function(self, e) self.events[e] = true end
		elseif k == "Show" then f = function(self) self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
		elseif k == "Hide" then f = function(self) self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
		elseif k == "IsShown" then f = function(self) return self.shown end
		elseif k == "SetText" then f = function(self, s) self.text = s end
		elseif k == "GetText" then f = function(self) return self.text end
		elseif k == "CreateFontString" or k == "CreateTexture" then f = function() return Obj() end
		elseif k == "GetWidth" then f = function() return 140 end
		elseif k == "GetCenter" then f = function() return 0, 0 end
		end
		rawset(t, k, f)
		return f
	end })
end
FRAMES = {}
function CreateFrame(kind, name) local o = Obj(name); FRAMES[#FRAMES + 1] = o; if name then _G[name] = o end; return o end
UIParent, Minimap, GameTooltip = Obj(), Obj(), Obj()
UISpecialFrames = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) CHAT = (CHAT or "") .. m .. "\n" end }
C_Timer = { After = function(_, fn) fn() end }
local handler
function seterrorhandler(h) handler = h end
function geterrorhandler() return handler or function() end end
function debugstack() return "Interface/AddOns/CashPal/Tooltip.lua:12: in function 'X'\nInterface/AddOns/!ErrorPal/ErrorPal.lua:5: in handler" end
function GetBuildInfo() return "1.16.1", "99999", "", 16001 end
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
date = os.date
ADDONS = { { "CashPal", "1.5.1" }, { "BagPal", "2.2.2" }, { "Leatrix_Plus", "1" } }
C_AddOns = {
	GetNumAddOns = function() return #ADDONS end,
	GetAddOnInfo = function(i) return ADDONS[i][1], "", "", true, nil end,
	IsAddOnLoaded = function() return true end,
	GetAddOnMetadata = function(n, f) for _, a in ipairs(ADDONS) do if a[1] == n then return a[2] end end end,
}
