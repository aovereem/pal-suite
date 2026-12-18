unpack = unpack or table.unpack
T = { now = 1795102393, events = {}, printed = {} }
function time() return T.now end
function date(fmt, t) return os.date(fmt, t) end
local Object = {}
Object.__index = function(_, k) local v = rawget(Object, k); if v ~= nil then return v end; if type(k) == "string" and k:find("^resellPal") then return nil end; return function() end end
local function New(name) local o = setmetatable({ scripts = {}, shown = false, w = 100, h = 100 }, Object); if name then _G[name] = o end; return o end
function CreateFrame(_, name) return New(name) end
function Object:CreateTexture() return New() end
function Object:CreateFontString() return New() end
function Object:CreateLine() return New() end
function Object:SetScript(n, f) self.scripts[n] = f end
function Object:HookScript(n, f) local old = self.scripts[n]; self.scripts[n] = old and function(...) old(...); f(...) end or f end
function Object:RegisterEvent(e) T.events[e] = self end
function Object:Show() self.shown = true end
function Object:Hide() self.shown = false end
function Object:IsShown() return self.shown end
function Object:SetText(t) self.text = t end
function Object:GetText() return rawget(self, "text") or "" end
function Object:GetWidth() return 266 end
function Object:GetHeight() return 120 end
function Object:HasFocus() return false end
function Object:NumLines() return #(rawget(self, "lines") or {}) end
function Object:AddLine(l) self.lines = rawget(self, "lines") or {}; self.lines[#self.lines + 1] = l end
function Object:AddDoubleLine(a, b) self.lines = rawget(self, "lines") or {}; self.lines[#self.lines + 1] = a .. " = " .. b end
function Object:GetName() return self.name end
UIParent = New()
GameTooltip = New("GameTooltip"); GameTooltip.name = "GameTooltip"
ItemRefTooltip = New("ItemRefTooltip")
C_Timer = { After = function(_, f) T.timers = T.timers or {}; T.timers[#T.timers + 1] = f end,
	NewTimer = function(_, f) T.timers = T.timers or {}; T.timers[#T.timers + 1] = f; return { Cancel = function() end } end,
	NewTicker = function() end }
function T.RunTimers() local ts = T.timers or {}; T.timers = {}; for _, f in ipairs(ts) do f() end end
function GetRealmName() return "Forever" end
function UnitFactionGroup() return "Horde" end
function UnitName() return "Me" end
-- items: [id] = { name, quality, level, classID, sell }
T.items = { [2589] = { "Linen Cloth", 1, 5, 7, 13 }, [1000] = { "Green Sword", 2, 22, 2, 150 },
	[10940] = { "Strange Dust", 1, 20, 7, 0 }, [10998] = { "Lesser Astral Essence", 2, 20, 7, 0 }, [10978] = { "Small Glimmering Shard", 2, 20, 7, 0 } }
function GetItemInfo(id)
	local i = T.items[id]; if not i then return nil end
	return i[1], "item:" .. id, i[2], i[3], 1, "", "", 20, "", 134400, i[5], i[4]
end
function print(...) local t = {}; for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end; T.printed[#T.printed + 1] = table.concat(t, " ") end
debugstack = function() return "" end
ITEM_SOULBOUND = "Soulbound"
SlashCmdList = {}
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
	GetContainerItemInfo = function(bag, slot) if slot == 1 then return { itemID = 2589, stackCount = 5 } end end }
Minimap = New("Minimap")
function Object:GetCenter() return 0, 0 end
function Object:GetEffectiveScale() return 1 end
UISpecialFrames = {}
math.atan2 = math.atan2 or math.atan
T.rep = {}
C_AuctionHouse = { ReplicateItems = function() T.replicated = true end,
	GetNumReplicateItems = function() return #T.rep end,
	GetReplicateItemInfo = function(i) local r = T.rep[i + 1]; return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, "x", nil, nil, r[1] end }
function Object:SetItemByID(id) self.lines = {} end
function Object:GetItem() return nil end
function GetMoney() return 1000 * 10000 end
function GetServerTime() return T.now end
function GetItemInfoInstant(id) local i = T.items[id]; if not i then return nil end; return id, "", "", "", 134400, i[4] end
function GetItemCount() return 0 end
C_AddOns = { IsAddOnLoaded = function() return false end }
C_AuctionHouse.GetReplicateItemInfo = function(i) local r = T.rep[i + 1]; return nil, nil, r[2], nil, nil, nil, nil, nil, nil, r[3], nil, nil, nil, r[4] or "x", nil, nil, r[1] end
ITEM_QUALITY_COLORS = {}
function tinsert(t, v) table.insert(t, v) end
C_AuctionHouse.GetReplicateItemLink = function(i) local r = T.rep[i + 1]; return r[5] end
function Object:SetHyperlink() end
function strsplit(sep, s)
	local out, i = {}, 1
	while true do
		local j = s:find(sep, i, true)
		if not j then out[#out + 1] = s:sub(i); break end
		out[#out + 1] = s:sub(i, j - 1); i = j + 1
	end
	return unpack(out)
end
function Object:SetShown(v) self.shown = v and true or false end
