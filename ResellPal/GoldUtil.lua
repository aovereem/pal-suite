-- Gold autopilot helpers (the Farm and Run tabs): chat output, money text, errors reported once.
local _, ns = ...
ns.Gold = ns.Gold or {}
local U = {}
ns.Gold.U = U

local floor = math.floor

function U.Print(msg)
	print("|cffffd100ResellPal|r " .. tostring(msg))
end

function U.Money(copper)
	if not copper then return "-" end
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(copper) end
	copper = floor(copper + 0.5)
	local g, s, c = floor(copper / 10000), floor((copper % 10000) / 100), copper % 100
	local out = {}
	if g > 0 then out[#out + 1] = g .. "g" end
	if s > 0 then out[#out + 1] = s .. "s" end
	if c > 0 or #out == 0 then out[#out + 1] = c .. "c" end
	return table.concat(out, " ")
end

-- "12g/h" style short money for chat
function U.Short(copper)
	copper = floor((copper or 0) + 0.5)
	if copper >= 10000 then return floor(copper / 10000 + 0.5) .. "g" end
	if copper >= 100 then return floor(copper / 100 + 0.5) .. "s" end
	return copper .. "c"
end

function U.Mins(secs)
	secs = secs or 0
	if secs < 60 then return floor(secs) .. "s" end
	if secs < 3600 then return floor(secs / 60 + 0.5) .. " min" end
	return ("%dh %02dm"):format(floor(secs / 3600), floor(secs % 3600 / 60))
end

function U.Ago(seconds)
	if seconds < 60 then return "just now" end
	if seconds < 3600 then return ("%dm ago"):format(floor(seconds / 60)) end
	if seconds < 86400 then return ("%dh ago"):format(floor(seconds / 3600)) end
	return ("%dd ago"):format(floor(seconds / 86400))
end

-- Forever hides some values from addons; comparing one throws.
function U.Secret(v) return issecretvalue and issecretvalue(v) or false end
function U.Clean(v) if U.Secret(v) then return nil end return v end

local reported = {}
function U.Guard(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		U.Print(("something went wrong in %s (shown once): %s"):format(where, tostring(err)))
	end
	return ok, err
end

U.GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local asked = {}
function U.Ask(id)
	local now = GetTime and GetTime() or 0
	if asked[id] and now - asked[id] < 60 then return end
	asked[id] = now
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

function U.Icon(id)
	local tex = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
	if not tex and GetItemIcon then tex = GetItemIcon(id) end
	return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end

function U.Now() return (GetServerTime and GetServerTime()) or time() end
