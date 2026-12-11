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
