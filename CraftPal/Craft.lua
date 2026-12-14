-- Crafting from CraftPal's own window.
-- The game only crafts while a profession is "open", and only a click of
-- yours can open one (a secure button that casts the profession spell). So:
--   1. "Open Tailoring" in our panel is a secure button: one click opens it.
--   2. We make the game's own profession window invisible while it's open for
--      us (setting quietWindow), and bring it back whenever you open a
--      profession yourself.
--   3. "Craft" / "Craft all" then call the game's craft function directly.
-- Closing our window closes a profession we opened.
local _, ns = ...
local U = ns.U
local C = {}
ns.Craft = C

-- Spell that opens each profession's window (Mining's window is Smelting).
C.SPELL = { Mining = "Smelting" }
-- Gathering skills have no window to craft from.
C.NO_WINDOW = { Herbalism = true, Skinning = true, Fishing = true }

C.open = nil      -- name of the profession that's open right now
local quietUntil = 0 -- we asked for the open; hide the game's window when it shows
local hidden = {} -- frame -> { alpha, scale } we changed

local function S() return ns.db and ns.db.settings or {} end

function C.SpellFor(prof)
	if not prof or C.NO_WINDOW[prof] then return nil end
	return C.SPELL[prof] or prof
end

function C.IsOpen(prof) return prof ~= nil and C.open == prof end

-- ---------------------------------------------------------------- the game's window
local FRAMES = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }

local function Restore()
	for f, old in pairs(hidden) do
		pcall(f.SetScale, f, old.scale or 1)
		pcall(f.SetAlpha, f, old.alpha or 1)
		hidden[f] = nil
	end
end
C.Restore = Restore

local function HideGameWindow()
	if S().quietWindow == false then return end
	for _, name in ipairs(FRAMES) do
		local f = rawget(_G, name)
		if type(f) == "table" and f.IsShown and f:IsShown() and not hidden[f] then
			hidden[f] = { alpha = f:GetAlpha(), scale = f:GetScale() }
			pcall(f.SetAlpha, f, 0)
			pcall(f.SetScale, f, 0.01)
		end
	end
end

-- Called from the secure button's PreClick: the next window that opens is ours.
function C.WillOpen() quietUntil = GetTime() + 3 end

local function Shown(which)
	if GetTime() <= quietUntil then
		HideGameWindow()
	else
		Restore() -- you opened it yourself: show the game's window as normal
	end
end

local function Closed()
	C.open = nil
	quietUntil = 0
	Restore()
	if ns.Window then ns.Window.Refresh() end
end

-- After a scan we know which profession is open.
function C.Seen(prof)
	if prof and prof ~= C.open then
		C.open = prof
		if ns.Window then ns.Window.Refresh() end
	end
end

-- Our window closed: close a profession we opened quietly.
function C.CloseOurs()
	if not next(hidden) then return end
	if C_TradeSkillUI and C_TradeSkillUI.CloseTradeSkill then pcall(C_TradeSkillUI.CloseTradeSkill) end
	if CloseTradeSkill then pcall(CloseTradeSkill) end
	if CloseCraft then pcall(CloseCraft) end
	Closed()
end

-- ---------------------------------------------------------------- crafting
local function KeyOfLink(link)
	link = U.Clean(link)
	if type(link) ~= "string" then return nil end
	local id = link:match("item:(%d+)")
	if id then return "i" .. id end
	id = link:match("enchant:(%d+)") or link:match("spell:(%d+)")
	if id then return "s" .. id end
end

-- Classic list index of a recipe (expands collapsed headers first).
local function TradeIndex(key)
	if not (GetNumTradeSkills and GetTradeSkillInfo) then return nil end
	if ExpandTradeSkillSubClass then pcall(ExpandTradeSkillSubClass, 0) end
	for i = 1, GetNumTradeSkills() do
		local _, kind, avail = GetTradeSkillInfo(i)
		if kind and kind ~= "header" and kind ~= "subheader" then
			local k = KeyOfLink(GetTradeSkillItemLink and GetTradeSkillItemLink(i))
			local s = KeyOfLink(GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(i))
			if k == key or s == key then return i, U.Clean(avail) end
		end
	end
end

local function CraftIndex(key)
	if not (GetNumCrafts and GetCraftInfo) then return nil end
	for i = 1, GetNumCrafts() do
		local _, _, kind, avail = GetCraftInfo(i)
		if kind and kind ~= "header" then
			local k = KeyOfLink(GetCraftItemLink and GetCraftItemLink(i))
				or KeyOfLink(GetCraftRecipeLink and GetCraftRecipeLink(i))
			if k == key then return i, U.Clean(avail) end
		end
	end
end

local function RecipeID(key)
	local rid = (ns.Data.Mine().rid or {})[key]
	return rid
end

-- How many you can make right now (the game's count when it knows, else bags).
function C.Max(key, fallback)
	local T = C_TradeSkillUI
	local rid = RecipeID(key)
	if rid and T and T.GetRecipeInfo then
		local ok, info = pcall(T.GetRecipeInfo, rid)
		if ok and type(info) == "table" and info.numAvailable then return U.Clean(info.numAvailable) or fallback end
	end
	local _, avail = TradeIndex(key)
	if avail then return avail end
	_, avail = CraftIndex(key)
	return avail or fallback
end

-- Craft `count` of a recipe in the open profession. Returns ok, message.
function C.Craft(key, count)
	count = math.max(1, math.floor(tonumber(count) or 1))
	local d = ns.db and ns.db.diag
	if InCombatLockdown and InCombatLockdown() then return false, "Can't craft in combat." end
	local T = C_TradeSkillUI
	local rid = RecipeID(key)
	local how, ok, err
	if rid and T and T.CraftRecipe then
		how = "CraftRecipe"
		ok, err = pcall(T.CraftRecipe, rid, count)
	else
		local i = TradeIndex(key)
		if i and DoTradeSkill then
			how = "DoTradeSkill"
			ok, err = pcall(DoTradeSkill, i, count)
		else
			i = CraftIndex(key)
			if i and DoCraft then
				how = "DoCraft"
				if SelectCraft then pcall(SelectCraft, i) end
				ok, err = pcall(DoCraft, i)
			end
		end
	end
	if d then d.lastCraft = { when = time(), key = key, count = count, how = how or "none", ok = ok and true or false, err = err and tostring(err) or nil } end
	if not how then return false, "Open the profession first." end
	if not ok then return false, "The game refused: " .. tostring(err) end
	return true
end

function C.Init()
	local f = CreateFrame("Frame")
	for _, e in ipairs({ "TRADE_SKILL_SHOW", "CRAFT_SHOW" }) do pcall(f.RegisterEvent, f, e) end
	for _, e in ipairs({ "TRADE_SKILL_CLOSE", "CRAFT_CLOSE" }) do pcall(f.RegisterEvent, f, e) end
	f:SetScript("OnEvent", function(_, e)
		if e == "TRADE_SKILL_SHOW" or e == "CRAFT_SHOW" then
			-- the window may build a frame later (load-on-demand), so try twice
			Shown(e)
			U.After(0, function() if GetTime() <= quietUntil then HideGameWindow() end end)
		else
			Closed()
		end
	end)
end
