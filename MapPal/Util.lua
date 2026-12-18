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

-- Item info that works on Forever: the old global GetItemInfo is missing there
-- (tooltips errored 569 times), so C_Item first, never an error.
-- Returns what GetItemInfo would (name, link, quality, ..., classID as the 12th).
function U.ItemInfo(id)
	if not id then return nil end
	local f = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
	if type(f) ~= "function" then return nil end
	local r = { pcall(f, id) }
	if not r[1] then return nil end
	return unpack(r, 2, 15)
end
-- The item's class (12 = quest item) without waiting for the game to load it.
function U.ItemClass(id)
	local f = C_Item and C_Item.GetItemInfoInstant or rawget(_G, "GetItemInfoInstant")
	if type(f) == "function" then
		local ok, _, _, _, _, _, classID = pcall(f, id)
		if ok and classID then return classID end
	end
	return (select(12, U.ItemInfo(id)))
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
-- Art that needs cropping to the picture (the ferry cursor has an arrow in its corner).
U.ICON_COORDS = { [2150419] = { 0.2, 1, 0.3, 1 } }
-- A route target with no icon of its own (Alt+click routes, map pins): a small
-- plain dot in the route colour with a dark rim, not the big framed map icon.
U.PLAIN = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
function U.TargetTex(tex)
	if tex == nil or tex == "Interface\\Icons\\INV_Misc_Map_01" then return U.PLAIN end
	return tex
end
function ns.SetIcon(b, tex)
	local isIcon = type(tex) == "string" and tex:find("^Interface\\Icons\\") and true or false
	local plain = tex == U.PLAIN
	local rim = rawget(b, "plainRim")
	if plain and not rim then
		rim = b:CreateTexture(nil, "BORDER")
		rim:SetTexture(U.PLAIN)
		rim:SetPoint("CENTER")
		b.plainRim = rim
	end
	if rim then
		rim:SetShown(plain)
		if plain then
			local w = b:GetWidth() or 10
			rim:SetSize(w * 1.5, w * 1.5)
			rim:SetVertexColor(0, 0, 0, 0.9)
		end
	end
	if plain then
		local r, g, bl = U.RouteStyle(false)
		b.icon:SetVertexColor(r, g, bl, 1)
	else
		b.icon:SetVertexColor(1, 1, 1, 1)
	end
	b.icon:SetTexture(tex) -- a path, or a file number (the game's own map art)
	local c = U.ICON_COORDS[tex]
	if isIcon then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) elseif c then b.icon:SetTexCoord(c[1], c[2], c[3], c[4]) else b.icon:SetTexCoord(0, 1, 0, 1) end
	b.bg:SetShown(isIcon)
end

-- Forever hides some numbers in combat ("secret values"): they can be shown but
-- not compared or used in maths. True when v is one of those.
function U.Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- A min-heap kept in two flat lists (no table per entry: searches push ~100k of them).
function U.NewHeap() return { f = {}, id = {}, n = 0 } end
function U.HPush(h, f, id)
	local F, I = h.f, h.id
	local i = h.n + 1
	h.n = i
	while i > 1 do
		local p = (i - i % 2) / 2
		if F[p] <= f then break end
		F[i], I[i] = F[p], I[p]; i = p
	end
	F[i], I[i] = f, id
end
function U.HPop(h)
	local F, I, n = h.f, h.id, h.n
	if n == 0 then return nil end
	local top = I[1]
	local lf, lid = F[n], I[n]
	F[n], I[n] = nil, nil
	n = n - 1; h.n = n
	if n > 0 then
		local i = 1
		while true do
			local l = i * 2
			if l > n then break end
			if l < n and F[l + 1] < F[l] then l = l + 1 end
			if lf <= F[l] then break end
			F[i], I[i] = F[l], I[l]; i = l
		end
		F[i], I[i] = lf, lid
	end
	return top
end

-- How the route is drawn (settings menu "Route look").
U.ROUTE_COLORS = {
	{ key = "cyan", label = "Cyan", 0.25, 0.95, 1 }, -- stands out on the tan and gold maps (Undercity, Barrens)
	{ key = "gold", label = "Gold", 1, 0.82, 0.2 }, { key = "white", label = "White", 1, 1, 1 },
	{ key = "green", label = "Green", 0.35, 1, 0.35 }, { key = "blue", label = "Blue", 0.35, 0.7, 1 },
	{ key = "red", label = "Red", 1, 0.35, 0.3 }, { key = "purple", label = "Purple", 0.8, 0.45, 1 },
}
U.ROUTE_SIZES = { { key = "small", label = "Small", 4 }, { key = "medium", label = "Medium", 5.5 }, { key = "large", label = "Large", 7 } }
U.ROUTE_ALPHAS = { 0.45, 0.65, 0.85, 1 }
local function Find(list, key) for _, e in ipairs(list) do if e.key == key then return e end end return list[1] end
-- r, g, b, alpha, dot size (screen px) for real paths; guess = straight-line bits that aren't a known way.
function U.RouteStyle(guess)
	local s = ns.db and ns.db.settings or {}
	local c = Find(U.ROUTE_COLORS, s.routeColor or "cyan")
	local z = Find(U.ROUTE_SIZES, s.routeSize or "medium")
	local a = s.routeAlpha or 1
	if guess then return 0.85, 0.85, 0.85, a * 0.9, z[1] * 0.85 end
	return c[1], c[2], c[3], a, z[1]
end

-- Milliseconds, for keeping route searches to a small slice of each frame.
local profile = rawget(_G, "debugprofilestop")
function U.Ms()
	if profile then return profile() end
	return os and os.clock and os.clock() * 1000 or 0
end
-- how long a route search may run per update (every 0.08 s), in ms
U.SEARCH_MS = 2

-- The world map is the game's own secure window: opening it (or touching its pins) from addon code in combat
-- gets blocked ("MapPal tried Button:SetPassThroughButtons()"). U.MapSafe(fn, what) runs fn now out of combat,
-- else once combat ends, and says so.
local waiting, waitFrame = {}, nil
function U.InCombat() return InCombatLockdown and InCombatLockdown() and true or false end
function U.AfterCombat(fn)
	if not U.InCombat() then return fn() end
	waiting[#waiting + 1] = fn
	if not waitFrame and CreateFrame then
		waitFrame = CreateFrame("Frame")
		waitFrame:SetScript("OnEvent", function()
			local list = waiting; waiting = {}
			for _, f in ipairs(list) do U.Guard("opening the map after combat", f) end
		end)
		waitFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
end
function U.MapSafe(fn, what)
	if U.InCombat() then
		U.Print((what or "The map") .. " opens when combat ends.")
		return U.AfterCombat(fn)
	end
	return fn()
end
