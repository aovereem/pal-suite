-- Minimal WoW API mock for CraftPal's offline tests.
local frameMethods = {}
function frameMethods.SetScript(self, n, f) self._scripts[n] = f end
function frameMethods.HookScript(self, n, f) local old = self._scripts[n]; self._scripts[n] = function(...) if old then old(...) end f(...) end end
function frameMethods.GetScript(self, n) return self._scripts[n] end
function frameMethods.Show(self) local was = self._shown; self._shown = true; if not was and self._scripts.OnShow then self._scripts.OnShow(self) end end
function frameMethods.Hide(self) local was = self._shown; self._shown = false; if was and self._scripts.OnHide then self._scripts.OnHide(self) end end
function frameMethods.SetShown(self, v) if v then self:Show() else self:Hide() end end
function frameMethods.IsShown(self) return self._shown end
function frameMethods.GetWidth() return 140 end
function frameMethods.SetTexture(self, t) self._tex = t end
function frameMethods.SetText(self, t) self._text = t end
function frameMethods.GetText(self) return self._text end
function frameMethods.SetChecked(self, v) self._checked = v end
function frameMethods.GetChecked(self) return self._checked end
function frameMethods.Insert(self, t) self._text = (self._text or "") .. t end
function frameMethods.RegisterEvent(self, e) EVENTS[e] = EVENTS[e] or {}; table.insert(EVENTS[e], self) end
function frameMethods.CreateTexture(self) return MakeFrame() end
function frameMethods.CreateFontString(self) return MakeFrame() end
function frameMethods.Click(self, btn) self._scripts.OnClick(self, btn or "LeftButton") end
function frameMethods.GetCenter() return 100, 100 end
function frameMethods.GetEffectiveScale() return 1 end
function frameMethods.AddLine(self, t) self._lines = self._lines or {}; self._lines[#self._lines + 1] = t end
EVENTS = {}
function MakeFrame()
	local o = { _scripts = {}, _shown = true, _text = "" }
	return setmetatable(o, { __index = function(t, k) if frameMethods[k] then return frameMethods[k] end if type(k) == "string" and k:match("^%u") then return function() end end end })
end
function CreateFrame(kind, name, parent)
	local f = MakeFrame()
	if name then _G[name] = f end
	return f
end
function Fire(e, ...) for _, f in ipairs(EVENTS[e] or {}) do f._scripts.OnEvent(f, e, ...) end end
UIParent = MakeFrame(); Minimap = MakeFrame(); GameTooltip = MakeFrame(); ItemRefTooltip = MakeFrame()
UISpecialFrames = {}
NOW = 1000
function GetTime() NOW = NOW + 0.5; return NOW end
C_Timer = { After = function(_, f) f() end }
function time() return 1700000000 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
math.atan2 = math.atan2 or math.atan
PRINTS = {}
function print(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end PRINTS[#PRINTS + 1] = table.concat(t, " ") end

function UnitName() return "Ann" end
function GetNormalizedRealmName() return "Testrealm" end
IN_GUILD = true
function IsInGuild() return IN_GUILD end
function GetGuildInfo() return IN_GUILD and "Rabid Wookies" or nil end
ROSTER = { { "Ann-Testrealm", true, "WARLOCK" }, { "Bob-Testrealm", true, "MAGE" }, { "Alice-Testrealm", false, "PRIEST" } }
function GetNumGuildMembers() return #ROSTER end
function GetGuildRosterInfo(i) local r = ROSTER[i]; return r[1], nil, nil, 60, nil, nil, nil, nil, r[2], nil, r[3] end
C_GuildInfo = { GuildRoster = function() end }
RAID_CLASS_COLORS = { MAGE = { colorStr = "ff3fc7eb" } }

PROFS = { { "Alchemy", 230, 300 }, { "Herbalism", 250, 300 } }
function GetProfessions() return PROFS[1] and 1 or nil, PROFS[2] and 2 or nil end
function GetProfessionInfo(i) local p = PROFS[i]; return p[1], 0, p[2], p[3], 0, 0, 171 end

BAGS = { [2447] = 3, [2449] = 1 }
function GetItemCount(id) return BAGS[id] or 0 end
function GetRealmName() return "Testrealm" end
function UnitFactionGroup() return "Horde" end
CashPalApiData = { t = 1699990000, house = 114, items = { [3382] = "5000,5000,3", [2447] = "100,100,9", [2449] = "300,300,9", [3371] = "40,40,9", [765] = "80,80,9",
	[2555] = "90000,90000,1", [6053] = "5000,5000,1" } }
CashPalDB = { realms = { ["Testrealm-Horde"] = { prices = { [2449] = "250,250,9,1699999999,1699999999,s" } } } }
INSTANT = { [2555] = { 9, 6 }, [6053] = { 9, 6 }, [3382] = { 0, 1 } }
ITEMS_EXTRA = { [2555] = "Recipe: Swiftness Potion", [6053] = "Recipe: Weak Troll's Blood Elixir", [2447] = "Peacebloom", [2449] = "Earthroot", [3371] = "Empty Vial", [765] = "Silverleaf", [3575] = "Iron Bar", [3577] = "Gold Bar" }
ITEMS = { [3382] = "Weak Troll's Blood Elixir", [2454] = "Elixir of Lion's Strength", [5997] = "Elixir of Minor Defense", [929] = "Healing Potion" }
C_Item = { GetItemInfoInstant = function(id) local e = INSTANT[id]; if e then return id, "", "", "", 1, e[1], e[2] end return id, "", "", "", 1, 0, 0 end,
	GetItemInfo = function(id) local n = ITEMS[id] or ITEMS_EXTRA[id]; if n then return n, "|cffffffff|Hitem:" .. id .. "|h[" .. n .. "]|h|r", 1, 1, 1, "", "", 1, "", 134400 end end,
	RequestLoadItemDataByID = function() end }
function GetItemIcon() return 134400 end
SPELLNAMES = { [11479] = "Transmute: Iron to Gold", [11480] = "Transmute: Mithril to Truesilver" }
SPELLCD = {}
C_Spell = { GetSpellName = function(id) return SPELLNAMES[id] or ("Enchant Bracer - Minor Health " .. id) end,
	GetSpellCooldown = function(id) local d = SPELLCD[id]; if d then return { startTime = NOW - 1, duration = d } end return { startTime = 0, duration = 0 } end, GetSpellTexture = function() return 1 end,
	GetSpellLink = function(id) return "|Hspell:" .. id .. "|h[x]|h" end }

-- modern trade skill API, showing our Alchemy
RECIPES = { [100] = { learned = true, out = 3382, name = "Weak Troll's Blood Elixir", mats = { { 2447, 1 }, { 2449, 2 }, { 3371, 1 } } },
	[101] = { learned = true, out = 2454, name = "Elixir of Lion's Strength", mats = { { 2449, 1 }, { 765, 1 } } },
	[102] = { learned = false, out = 5997, name = "Elixir of Minor Defense", mats = { { 765, 2 } } },
	[11479] = { learned = true, name = "Transmute: Iron to Gold", mats = { { 3575, 1 } }, cd = 80000 } }
C_TradeSkillUI = {
	IsTradeSkillLinked = function() return false end,
	GetBaseProfessionInfo = function() return { professionName = "Alchemy" } end,
	GetAllRecipeIDs = function() local t = {} for id in pairs(RECIPES) do t[#t + 1] = id end table.sort(t) return t end,
	GetRecipeInfo = function(id) return { learned = RECIPES[id].learned, name = RECIPES[id].name } end,
	GetRecipeSchematic = function(id)
		local r = RECIPES[id]
		local slots = {}
		for _, m in ipairs(r.mats) do slots[#slots + 1] = { reagentType = 1, quantityRequired = m[2], reagents = { { itemID = m[1] } } } end
		slots[#slots + 1] = { reagentType = 0, quantityRequired = 1, reagents = { { itemID = 9999 } } } -- optional: ignored
		return { outputItemID = r.out or 0, quantityMin = 1, reagentSlotSchematics = slots }
	end,
	GetRecipeCooldown = function(id) return RECIPES[id].cd or 0 end,
}

SENT = {}
C_ChatInfo = {
	RegisterAddonMessagePrefix = function() return true end,
	SendAddonMessage = function(prefix, text, channel, target)
		assert(#text + #prefix < 255, "message too long: " .. #text)
		SENT[#SENT + 1] = { text = text, channel = channel, target = target }
		return SEND_RESULT or 0
	end,
}
TELL = nil
function ChatFrame_SendTell(name) TELL = name; EDITBOX = MakeFrame() end
function ChatEdit_GetActiveWindow() return EDITBOX end
SlashCmdList = {}; function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end; strlower = string.lower; function UnitLevel() return 20 end; function UnitClass() return "Warlock", "WARLOCK" end; function UnitRace() return "Orc", "Orc" end; function GetCursorPosition() return 0,0 end
for _, k in ipairs({ "GetFrameLevel", "GetHeight", "GetStringHeight", "GetStringWidth", "GetNumLines", "GetLeft", "GetTop", "GetBottom", "GetRight" }) do
	frameMethods[k] = function() return 10 end
end
frameMethods.GetWidth = function() return 300 end
frameMethods.GetPoint = function() return "CENTER", UIParent, "CENTER", 0, 0 end
function frameMethods.SetPoint(self, ...) self._pt = { ... } end
function geterrorhandler() return function(e) print("ERR " .. tostring(e)) end end
