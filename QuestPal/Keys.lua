-- "Quest log key opens QuestPal": whatever key opens the game's quest log
-- (L by default) opens the QuestPal window instead. Done with an override
-- binding owned by our own button, so nothing of Blizzard's is changed: the
-- game's quest log is still there inside the world map (open the map, M).
-- Bindings can't change in combat, so changes made then wait until combat ends.
local _, ns = ...
local U = ns.U
local Keys = {}
ns.Keys = Keys

local function S() return ns.db.settings end

local button = CreateFrame("Button", "QuestPalToggleButton", UIParent)
button:SetScript("OnClick", function() U.Guard("the QuestPal window", ns.Window.Toggle, "log") end)

local applied = {}   -- keys we've taken over, as a list
local waiting = false

local function Same(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do if a[i] ~= b[i] then return false end end
	return true
end

function Keys.Apply()
	if InCombatLockdown and InCombatLockdown() then waiting = true return end
	waiting = false
	local want = {}
	if S().questKey and GetBindingKey then
		for _, k in ipairs({ GetBindingKey("TOGGLEQUESTLOG") }) do
			if type(k) == "string" then want[#want + 1] = k end
		end
	end
	if Same(want, applied) then return end
	if ClearOverrideBindings then ClearOverrideBindings(button) end
	for _, k in ipairs(want) do
		SetOverrideBinding(button, false, k, "CLICK QuestPalToggleButton:LeftButton")
	end
	applied = want
end

-- The keys taken over, for the settings tooltip ("L").
function Keys.Names()
	return #applied > 0 and table.concat(applied, ", ") or nil
end

function Keys.Init()
	local f = CreateFrame("Frame")
	f:RegisterEvent("PLAYER_LOGIN")
	f:RegisterEvent("UPDATE_BINDINGS")
	f:RegisterEvent("PLAYER_REGEN_ENABLED")
	f:SetScript("OnEvent", function(_, e)
		if e == "PLAYER_REGEN_ENABLED" and not waiting then return end
		U.Guard("the quest log key", Keys.Apply)
	end)
end
