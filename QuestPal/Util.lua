-- Small helpers: chat output and errors reported once.
local _, ns = ...
local U = {}
ns.U = U

function U.Print(msg)
	print("|cffffd200QuestPal|r " .. tostring(msg))
end

-- An error goes to chat once per place: this client may have Lua errors
-- switched off, and a silent failure looks like the addon doing nothing.
local reported = {}
function U.Guard(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		U.Print(("something went wrong in %s (shown once): %s"):format(where, tostring(err)))
	end
	return ok, err
end

-- Bit test that works past 32 bits (Forever's Skyborne races are bits 32/33),
-- which the client's bit library would truncate.
function U.HasBit(mask, bitValue)
	return math.floor(mask / bitValue) % 2 == 1
end

function U.CommaNumber(n)
	local s = tostring(math.floor(n or 0))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

-- Combat: the game's own quest log and map are protected while you fight,
-- and addon code touching them then gets blocked ("QuestPal tried
-- Button:SetPassThroughButtons()"). Such work waits for combat to end;
-- the same key queued twice runs once.
function U.InCombat() return InCombatLockdown and InCombatLockdown() and true or false end
local waiting, order, waitFrame = {}, {}, nil
function U.AfterCombat(key, fn)
	if not U.InCombat() then return fn() end
	if not waiting[key] then order[#order + 1] = key end
	waiting[key] = fn
	if not waitFrame and CreateFrame then
		waitFrame = CreateFrame("Frame")
		waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
		waitFrame:SetScript("OnEvent", function()
			local list, keys = waiting, order
			waiting, order = {}, {}
			for _, k in ipairs(keys) do U.Guard("catching up after combat", list[k]) end
		end)
	end
end

-- Clickable chat links: "[Quest name]" opens QuestPal on that quest, and
-- "[What's next]" opens the What's next tab. Uses the game's addon link
-- type (|Haddon:QuestPal:...|h), handled through EventRegistry "SetItemRef"
-- where the client has it, else a hook on SetItemRef.
function U.QuestLink(id, name)
	return ("|cffffd200|Haddon:QuestPal:q:%d|h[%s]|h|r"):format(id, name or ("quest " .. id))
end
function U.TabLink(tab, text)
	return ("|cff66ccff|Haddon:QuestPal:t:%s|h[%s]|h|r"):format(tab, text)
end
function U.OnLink(link)
	if type(link) ~= "string" then return false end
	local kind, arg = link:match("^addon:QuestPal:(%a+):([^|]+)")
	if not kind then return false end
	if kind == "q" then U.Guard("opening QuestPal", ns.Window.ShowQuest, tonumber(arg))
	elseif kind == "t" then U.Guard("opening QuestPal", ns.Window.ShowTab, arg) end
	return true
end
function U.InitLinks()
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("SetItemRef", function(_, link) U.OnLink(link) end, U)
	elseif type(SetItemRef) == "function" then
		hooksecurefunc("SetItemRef", function(link) U.OnLink(link) end)
	end
end
