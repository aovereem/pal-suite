-- Small helpers: chat output, errors reported once, names, items, spells.
local _, ns = ...
local U = {}
ns.U = U

function U.Print(msg)
	print("|cff33ddaaCraftPal|r " .. tostring(msg))
end

-- An error goes to chat once per place: a silent failure looks like the addon
-- doing nothing.
local reported = {}
function U.Guard(where, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok and not reported[where] then
		reported[where] = true
		U.Print(("something went wrong in %s (shown once): %s"):format(where, tostring(err)))
	end
	return ok, err
end

-- Forever hides some values from addons ("secret values"); comparing one throws.
function U.Secret(v)
	return type(issecretvalue) == "function" and issecretvalue(v) or false
end
function U.Clean(v)
	if U.Secret(v) then return nil end
	return v
end

function U.Realm()
	local r = GetNormalizedRealmName and GetNormalizedRealmName()
	if not r or r == "" then r = (GetRealmName and GetRealmName() or ""):gsub("[%s%-]", "") end
	return r
end

-- Everyone is keyed "Name-Realm", the way addon messages name their sender.
function U.Full(name)
	name = U.Clean(name)
	if type(name) ~= "string" or name == "" then return nil end
	if name:find("-", 1, true) then return name end
	return name .. "-" .. U.Realm()
end

function U.Me()
	return U.Full(UnitName("player"))
end

-- "Bob-Realm" -> "bob"
function U.NamePart(full)
	return ((full or ""):match("^([^-]+)") or ""):lower()
end

-- Our own messages come back to us with the realm spelled the way the server
-- spells it, which may not match GetNormalizedRealmName; compare names only.
function U.IsMe(who)
	return who ~= nil and U.NamePart(who) == (UnitName("player") or ""):lower()
end

-- Name without the realm when it's ours.
function U.Short(full)
	if not full then return "?" end
	local name, realm = full:match("^([^-]+)-(.+)$")
	if name and realm == U.Realm() then return name end
	return full
end

-- Numbers in base 36 keep addon messages short.
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
function U.Enc(n)
	n = math.floor(n)
	if n <= 0 then return "0" end
	local s = ""
	while n > 0 do
		local r = n % 36
		s = DIGITS:sub(r + 1, r + 1) .. s
		n = (n - r) / 36
	end
	return s
end
function U.Dec(s) return tonumber(s, 36) end

-- A short checksum of a string (no bit library needed).
function U.Hash(s)
	local h = #s
	for i = 1, #s do h = (h * 31 + s:byte(i)) % 2147483629 end
	return U.Enc(h)
end

function U.Ago(sec)
	if not sec then return "never" end
	if sec < 90 then return "just now" end
	if sec < 5400 then return ("%d min ago"):format(sec / 60) end
	if sec < 129600 then return ("%d h ago"):format(sec / 3600) end
	return ("%d days ago"):format(sec / 86400)
end

-- name, link, icon of an item; asks the client to load it when it isn't cached
-- (GET_ITEM_INFO_RECEIVED then fires and the window redraws).
function U.Item(id)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name, link, _, _, _, _, _, _, _, icon = get(id)
	if not name then
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
		icon = icon or (GetItemIcon and GetItemIcon(id))
	end
	return name, link, icon
end

function U.Spell(id)
	local name, icon
	if C_Spell and C_Spell.GetSpellName then
		name = C_Spell.GetSpellName(id)
		icon = C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
	elseif GetSpellInfo then
		local n, _, i = GetSpellInfo(id)
		name, icon = n, i
	end
	return name, icon
end

function U.Link(kind, id)
	if kind == "i" then
		local _, link = U.Item(id)
		return link
	end
	if C_Spell and C_Spell.GetSpellLink then return C_Spell.GetSpellLink(id) end
	if GetSpellLink then return GetSpellLink(id) end
end

function U.After(sec, fn)
	if C_Timer and C_Timer.After then C_Timer.After(sec, fn) end
end

function U.Now()
	return (GetServerTime and GetServerTime()) or time()
end

-- 12345 copper -> "1g 23s 45c" with coin colours
function U.Money(c)
	if not c then return "?" end
	if ns.Kit and ns.Kit.Coins then return ns.Kit.Coins(c) end
	c = math.floor(c + 0.5)
	local neg = c < 0
	if neg then c = -c end
	local g, s, cu = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = ("%d|cffffd700g|r"):format(g) end
	if s > 0 then parts[#parts + 1] = ("%d|cffc7c7cfs|r"):format(s) end
	if cu > 0 or #parts == 0 then parts[#parts + 1] = ("%d|cffeda55fc|r"):format(cu) end
	return (neg and "-" or "") .. table.concat(parts, " ")
end

-- 90061 -> "1d 1h", 3700 -> "1h 1m", 59 -> "1m"
function U.Duration(sec)
	sec = math.max(0, math.floor(sec))
	local d, h, m = math.floor(sec / 86400), math.floor(sec / 3600) % 24, math.floor(sec / 60) % 60
	if d > 0 then return ("%dd %dh"):format(d, h) end
	if h > 0 then return ("%dh %dm"):format(h, m) end
	return ("%dm"):format(math.max(1, m))
end

-- Text that travels inside an addon message: no separators, no escape codes.
function U.Safe(s, max)
	s = tostring(s or ""):gsub("[|:\r\n%^~]", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return s:sub(1, max or 80)
end
