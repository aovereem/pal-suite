-- Small helpers: chat output, errors reported once, distances.
local _, ns = ...
local U = {}
ns.U = U

local floor = math.floor

function U.Print(msg)
	print("|cffffd100MapPal|r " .. tostring(msg))
end

-- Runs fn; an error goes to chat once per place, since this client may have
-- Lua errors switched off and a silent failure looks like the addon doing nothing.
local reported = {}
function U.Guard(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		U.Print(("something went wrong in %s (shown once): %s"):format(where, tostring(err)))
		-- also hand it to the error handler so ErrorPal saves it with a stack
		if geterrorhandler then pcall(geterrorhandler(), "MapPal (" .. where .. "): " .. tostring(err)) end
	end
	return ok, err
end

function U.Dist(ax, ay, bx, by)
	local dx, dy = ax - bx, ay - by
	return math.sqrt(dx * dx + dy * dy)
end

-- 1234 -> "1,234 yd"; long distances in miles would be odd in Azeroth, so yards it is.
function U.Yards(y)
	y = floor(y + 0.5)
	local s = tostring(y)
	while true do
		local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		s = r
		if k == 0 then break end
	end
	return s .. " yd"
end

-- seconds -> "0:35" / "4:05" / "1:02:10"
function U.Clock(s)
	s = floor(s + 0.5)
	if s >= 3600 then return ("%d:%02d:%02d"):format(floor(s / 3600), floor(s % 3600 / 60), s % 60) end
	return ("%d:%02d"):format(floor(s / 60), s % 60)
end

-- A pin's picture. Spell/item icons get their ragged edge trimmed and a thin
-- dark frame, like icons on the action bar; shaped pictures (raid marks, the
-- quest "!") are shown as they are. No masks: they came out garbled on Forever.
function ns.SetIcon(b, tex)
	local isIcon = type(tex) == "string" and tex:find("^Interface\\Icons\\") and true or false
	b.icon:SetTexture(tex)
	if isIcon then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else b.icon:SetTexCoord(0, 1, 0, 1) end
	b.bg:SetShown(isIcon)
end

-- Forever hides some numbers in combat ("secret values"): they can be shown but
-- not compared or used in maths. True when v is one of those.
function U.Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end
