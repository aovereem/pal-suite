unpack = unpack or table.unpack
T = { events = {}, printed = {}, timers = {} }
local Object = {}
Object.__index = function(_, k) local v = rawget(Object, k); if v ~= nil then return v end; if type(k) == "string" and (k:find("^bagPal") or k:find("^cashPal") or k == "plain" or k == "bagID" or k == "family") then return nil end; return function() end end
local function New(name, parent) local o = setmetatable({ scripts = {}, shown = true, parent = parent, id = 0, points = {} }, Object); if name then _G[name] = o; o.name = name end; return o end
T.New = New
T.frames = {}
function CreateFrame(kind, name, parent, template) local o = New(name, parent); o.kind = kind; o.template = template; table.insert(T.frames, o); return o end
function Object:CreateTexture() return New() end
function Object:CreateFontString() return New() end
function Object:SetScript(n, f) self.scripts[n] = f end
function Object:HookScript(n, f) self.scripts[n] = f end
function Object:RegisterEvent(e) T.events[e] = T.events[e] or {}; table.insert(T.events[e], self) end
function Object:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function Object:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function Object:SetShown(v) if v then self:Show() else self:Hide() end end
function Object:IsShown() return self.shown end
function Object:SetText(t) self.text = t end
function Object:GetText() return rawget(self, "text") or "" end
function Object:SetID(i) self.id = i end
function Object:GetID() return self.id end
function Object:GetParent() return self.parent end
function Object:SetParent(p) self.parent = p end
function Object:GetName() return self.name end
function Object:SetPoint(...) self.points = { ... } end
function Object:ClearAllPoints() self.points = {} end
function Object:SetSize(w, h) self.w, self.h = w, h end
function Object:SetAlpha(a) self.alpha = a end
function Object:GetWidth() return 140 end
function Object:GetCenter() return 0, 0 end
function Object:GetEffectiveScale() return 1 end
function Object:IsProtected() return false end
function Object:GetFrameLevel() return 1 end
UIParent = New("UIParent")
Minimap = New("Minimap")
GameTooltip = New("GameTooltip")
UISpecialFrames = {}
C_Timer = { After = function(_, f) table.insert(T.timers, f) end }
function T.RunTimers() local ts = T.timers; T.timers = {}; for _, f in ipairs(ts) do f() end end
function print(...) local t = {}; for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end; T.printed[#T.printed + 1] = table.concat(t, " ") end
function GetMoney() return 123456 end
function GetTime() return 100 end
function InCombatLockdown() return false end
math.atan2 = math.atan2 or math.atan
NUM_BAG_SLOTS = 4
-- items: [id] = { name, classID, subclassID, quality, spell }
T.items = {
	[4536] = { "Shiny Red Apple", 0, 0, 1, "Food" },
	[1179] = { "Ice Cold Milk", 0, 0, 1, "Drink" },
	[929] = { "Healing Potion", 0, 0, 1, "Healing Potion" },
	[5512] = { "Healthstone", 0, 0, 1 },
	[1251] = { "Linen Bandage", 0, 0, 1 },
	[6265] = { "Soul Shard", 15, 0, 1 },
	[2589] = { "Linen Cloth", 7, 0, 1 },
	[1000] = { "Green Sword", 2, 7, 2 },
	[6948] = { "Hearthstone", 15, 0, 1 },
	[3300] = { "Rabbit's Foot", 15, 0, 0 },
	[5000] = { "Bloodscalp Tusk", 12, 0, 1 },
	[2996] = { "Bolt of Linen Cloth", 7, 0, 1 },
}
-- bags: [bag] = { size, family, { [slot] = { id, count } } }
T.bags = {
	[0] = { 16, 0, { [1] = { 4536, 5 }, [2] = { 929, 2 }, [3] = { 2589, 20 }, [4] = { 1000, 1 }, [5] = { 6948, 1 },
		[6] = { 3300, 1 }, [7] = { 5000, 3 }, [8] = { 1179, 10 }, [9] = { 5512, 1 }, [10] = { 1251, 4 }, [11] = { 2996, 2 } } },
	[1] = { 20, 4, { [1] = { 6265, 1 }, [2] = { 6265, 1 } } },
}
C_Container = {
	GetContainerNumSlots = function(bag) return T.bags[bag] and T.bags[bag][1] or 0 end,
	GetContainerNumFreeSlots = function(bag)
		local b = T.bags[bag]; if not b then return 0, 0 end
		local n = 0; for _ in pairs(b[3]) do n = n + 1 end
		return b[1] - n, b[2]
	end,
	GetContainerItemInfo = function(bag, slot)
		local b = T.bags[bag]; local s = b and b[3][slot]; if not s then return nil end
		local i = T.items[s[1]]
		return { itemID = s[1], stackCount = s[2], iconFileID = 1, quality = i[4], hyperlink = "|Hitem:" .. s[1] .. "|h[" .. i[1] .. "]|h", isLocked = false }
	end,
	GetContainerItemQuestInfo = function(bag, slot) return { isQuestItem = false } end,
	GetContainerItemCooldown = function() return 0, 0, 1 end,
	PickupContainerItem = function(bag, slot) T.picked = { bag, slot } end,
}
C_Item = {
	GetItemInfoInstant = function(id) local i = T.items[id]; return id, "", "", "", 1, i[2], i[3] end,
	GetItemSpell = function(id) return T.items[id][5] end,
}
function CursorHasItem() return true end
-- default bag frames
ContainerFrameCombinedBags = New("ContainerFrameCombinedBags", UIParent); ContainerFrameCombinedBags.shown = false
for i = 1, 13 do local f = New("ContainerFrame" .. i, UIParent); f.shown = false; f.id = i - 1 end
function ToggleAllBags() local f = ContainerFrameCombinedBags; if f.shown then f:Hide() else f:Show() end end
function CloseAllBags() ContainerFrameCombinedBags:Hide() end

function Object:SetAttribute(k, v) self.attrs = rawget(self, "attrs") or {}; self.attrs[k] = v end
function Object:IsVisible() return self.shown end
C_Container.GetContainerItemLink = function(bag, slot) local s = T.bags[bag] and T.bags[bag][3][slot]; return s and ("|Hitem:" .. s[1] .. "|h[x]|h") end

function hooksecurefunc(t, k, f) local orig = t[k]; t[k] = function(...) local r = orig and orig(...); f(...); return r end end

T.bound = {}
function ClearOverrideBindings() T.bound = {} end
function GetBindingKey(a) if a == "OPENALLBAGS" then return "B" end end
function SetOverrideBindingClick(_, _, key, name) T.bound[key] = name end
function Object:SetFrameRef(k, f) self.refs = rawget(self, "refs") or {}; self.refs[k] = f end
function IsEquippableItem(id) local i = T.items[id]; return i and (i[2] == 2 or i[2] == 4) end
function SpellIsTargeting() return false end
function IsShiftKeyDown() return false end
