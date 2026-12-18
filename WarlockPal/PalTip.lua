-- PalTip: the parts of an item tooltip every Pal shares. This file is copied
-- unchanged into each Pal that adds to item tooltips (CashPal, CraftPal,
-- DropPal, ResellPal, WarlockPal). Whichever loads first sets it up; a newer
-- copy upgrades it. It works the same with one Pal installed or all of them.
--   PalTip.More(tip, what)  this Pal has details behind Shift ("price details").
--                           One line at the very bottom of the tooltip then says
--                           "Hold Shift: price details, more drops", once.
--   PalTip.Shift()          is Shift held (show the details in your own section)
--   PalTip.Money(copper)    coins with silver and copper in fixed-width columns,
--                           so prices on the right line up under each other
--   PalTip.Pad(text, px)    right-align text in a column px wide
--   PalTip.PadRight(text, px)  left-align text in a column px wide
--   PalTip.Num(text)        a plain number on the right, its digits lined up
--                           with the copper digits of the prices above it
--   PalTip.Width(text)      how wide text is in the tooltip font (nil if unknown)
--   PalTip.Ask(id)          ask the game to load an item, at most once a minute per
--                           item (asking again and again for an item that never
--                           loads keeps the game busy and makes tooltips flicker)
--   PalTip.Failed(ok)       true for a GET_ITEM_INFO_RECEIVED that loaded nothing:
--                           don't redraw on those, or the redraw asks again
local addonName = ...
local VERSION = 4

local P = rawget(_G, "PalTip")
if type(P) == "table" and (P.version or 0) >= VERSION then return end
P = type(P) == "table" and P or {}
_G.PalTip = P
P.version = VERSION
P.has = P.has or setmetatable({}, { __mode = "k" })    -- tip -> { "price details", ... }
P.hinted = P.hinted or setmetatable({}, { __mode = "k" })
P.keys = P.keys or {}                                    -- each Pal's "filled for this item" field
P.BLANK = "Interface\\AddOns\\" .. tostring(addonName) .. "\\PalTip"

function P.Shift() return IsShiftKeyDown and IsShiftKeyDown() and true or false end

-- A Pal's field that stops it filling the same tooltip twice; cleared before a redraw.
function P.Track(key) P.keys[key] = true end

function P.More(tip, what)
	if not tip then return end
	local list = P.has[tip]
	if not list then list = {}; P.has[tip] = list end
	for _, w in ipairs(list) do if w == what then return end end
	list[#list + 1] = what
end

---------------------------------------------------------------------------
-- Columns: measure text in the tooltip font, pad with an empty picture
---------------------------------------------------------------------------
local measure
function P.Width(text)
	if not measure then
		if type(CreateFrame) ~= "function" or not UIParent then return nil end
		local ok, f = pcall(CreateFrame, "Frame", nil, UIParent)
		if not ok or type(f) ~= "table" or type(f.CreateFontString) ~= "function" then return nil end
		if f.Hide then f:Hide() end
		measure = f:CreateFontString(nil, "OVERLAY")
		if type(measure) ~= "table" then measure = nil; return nil end
		local font = rawget(_G, "GameTooltipText")
		if font and measure.SetFontObject then pcall(measure.SetFontObject, measure, font) end
	end
	if type(measure.GetStringWidth) ~= "function" then return nil end
	measure:SetText(text or "")
	local w = measure:GetStringWidth()
	return type(w) == "number" and w > 0 and w or nil
end

local function Space(px)
	px = math.floor((px or 0) + 0.5)
	if px < 1 then return "" end
	return ("|T%s:1:%d|t"):format(P.BLANK, px)
end
P.Space = Space

function P.Pad(text, px)
	local w = px and P.Width(text)
	return w and (Space(px - w) .. text) or text
end

function P.PadRight(text, px)
	local w = px and P.Width(text)
	return w and (text .. Space(px - w)) or text
end

-- The widest of several texts (for a column), or nil.
function P.MaxWidth(list)
	local best
	for _, t in ipairs(list) do
		local w = P.Width(t)
		if w and (not best or w > best) then best = w end
	end
	return best
end

local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local GOLD, SILVER, COPPER = COIN:format("Gold"), COIN:format("Silver"), COIN:format("Copper")
local function Thousands(n)
	local s = tostring(n)
	while true do
		local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		s = r
		if k == 0 then return s end
	end
end

-- 10082 -> "1(g)  0(s) 82(c)": once a bigger coin shows, the smaller ones always
-- show too (0 included), each in a column as wide as "99", so the coin pictures
-- of every price in a tooltip sit under each other.
function P.Money(copper)
	copper = tonumber(copper)
	if not copper then return "-" end
	copper = math.floor(copper + 0.5)
	local neg = copper < 0
	if neg then copper = -copper end
	local g, s, c = math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100
	local cw, sw = P.Width("99" .. COPPER), P.Width("99" .. SILVER)
	local out
	if g > 0 then
		out = Thousands(g) .. GOLD .. " " .. P.Pad(s .. SILVER, sw) .. " " .. P.Pad(c .. COPPER, cw)
	elseif s > 0 then
		out = P.Pad(s .. SILVER, sw) .. " " .. P.Pad(c .. COPPER, cw)
	else
		out = P.Pad(c .. COPPER, cw)
	end
	return (neg and "-" or "") .. out
end

-- "21" ends where a price's copper number ends: the coin picture's room is left empty.
function P.Num(text)
	text = tostring(text or "")
	local w = P.Width(COPPER)
	return w and (text .. Space(w)) or text
end

---------------------------------------------------------------------------
-- The one Shift line, after every Pal has added its part
---------------------------------------------------------------------------
function P.Finish(tip)
	local list = tip and P.has[tip]
	if not list or #list == 0 or P.hinted[tip] or P.Shift() then return end
	P.hinted[tip] = true
	tip:AddLine("Hold Shift: " .. table.concat(list, ", "), 0.5, 0.5, 0.5)
	tip:Show()
end

---------------------------------------------------------------------------
-- Item loads: ask once a minute at most; failed loads are not news
---------------------------------------------------------------------------
P.asked = P.asked or {}
function P.Ask(id)
	if id == nil then return end
	local now = GetTime and GetTime() or 0
	local last = P.asked[id]
	if last and now - last < 60 then return end
	P.asked[id] = now
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
function P.Failed(ok) return ok == false end

---------------------------------------------------------------------------
-- Flicker watch: an item tooltip that keeps going back to "Retrieving item
-- information" is reported once a session (to the error list), with which items
-- were loading and which addon asked for them, so the cause can be found.
---------------------------------------------------------------------------
local function W() return P.watch end
local function Report(flips, secs)
	local w = W()
	if w.reported then return end
	w.reported = true
	local loads, n = {}, 0
	for id, c in pairs(w.gii) do loads[#loads + 1] = { id = id, c = c }; n = n + c.all end
	table.sort(loads, function(a, b) return a.c.all > b.c.all end)
	local parts = {}
	for i = 1, math.min(6, #loads) do
		local c = loads[i].c
		parts[#parts + 1] = ("%s x%d%s%s"):format(tostring(loads[i].id), c.all, c.fail > 0 and (" (" .. c.fail .. " failed)") or "",
			w.who[loads[i].id] and (" asked by " .. w.who[loads[i].id]) or "")
	end
	local msg = ("PalTip: an item tooltip flickered to \"Retrieving item information\" %d times in %.0fs. Item loads in the last 10s: %d%s. Tooltip data updates: %d."):format(
		flips, secs, n, #parts > 0 and (" (" .. table.concat(parts, "; ") .. ")") or "", w.tdu)
	if geterrorhandler then pcall(geterrorhandler(), msg) end
end
P.Report = Report

function P.Watch(tip, data)
	local w = W()
	if not w or w.reported or not tip then return end
	-- only flips of the SAME item count: sweeping the mouse over items the game
	-- hasn't loaded yet shows "Retrieving..." once per item, which is normal
	local id = type(data) == "table" and data.id or nil
	if id == nil and tip.GetItem then
		local ok, _, link = pcall(tip.GetItem, tip)
		id = ok and type(link) == "string" and link:match("item:(%d+)") or nil
	end
	id = id and tonumber(id) or id
	if id ~= w.id then w.id, w.was, w.flips, w.t0 = id, nil, 0, nil end
	local name = tip.GetName and tip:GetName()
	local line = name and rawget(_G, name .. "TextLeft1")
	local text = line and line.GetText and line:GetText()
	local secret = rawget(_G, "issecretvalue")
	if text == nil or (secret and secret(text)) then return end
	local retrieving = text == (rawget(_G, "RETRIEVING_ITEM_INFO") or "Retrieving item information")
	local now = GetTime and GetTime() or 0
	if w.was ~= nil and w.was ~= retrieving then
		if now - (w.t0 or 0) > 3 then w.t0, w.flips = now, 0 end
		w.flips = w.flips + 1
		if w.flips >= 6 then Report(w.flips, now - w.t0) end
	end
	w.was = retrieving
end

local function Cleared(tip)
	P.has[tip] = nil
	P.hinted[tip] = nil
end

-- Shift pressed or let go over an item that has details: draw it again.
function P.Redraw(tip)
	if not (tip and tip.IsShown and tip:IsShown() and P.has[tip]) then return end
	local owner = tip.GetOwner and tip:GetOwner()
	local protected = owner and owner.IsProtected and owner:IsProtected()
	if protected and InCombatLockdown and InCombatLockdown() then return end
	for key in pairs(P.keys) do tip[key] = nil end
	if tip.RefreshData then
		pcall(tip.RefreshData, tip)
	elseif owner and not protected and owner.GetScript then
		local onEnter = owner:GetScript("OnEnter")
		if onEnter then pcall(onEnter, owner) end
	end
end

if not P.started then
	P.started = true
	local tips = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }
	for _, name in ipairs(tips) do
		local tip = rawget(_G, name)
		if type(tip) == "table" and type(tip.HookScript) == "function" then
			pcall(tip.HookScript, tip, "OnTooltipCleared", function(self) Cleared(self) end)
		end
	end
	-- Added after every Pal's own part: Pals hook in up to PLAYER_LOGIN, this
	-- goes in on the frame after, so the line always comes last.
	local function AddLast()
		if P.added then return end
		P.added = true
		local TDP = rawget(_G, "TooltipDataProcessor")
		if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
			TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) pcall(P.Finish, tip); pcall(P.Watch, tip, data) end)
		else
			for _, name in ipairs(tips) do
				local tip = rawget(_G, name)
				if type(tip) == "table" and type(tip.HookScript) == "function" then
					tip:HookScript("OnTooltipSetItem", function(self) pcall(P.Finish, self); pcall(P.Watch, self) end)
				end
			end
		end
	end
	P.AddLast = AddLast
	if type(CreateFrame) == "function" then
		local f = CreateFrame("Frame")
		if type(f) == "table" and f.RegisterEvent then
			f:RegisterEvent("PLAYER_LOGIN")
			f:RegisterEvent("MODIFIER_STATE_CHANGED")
			f:SetScript("OnEvent", function(_, event, key)
				if event == "PLAYER_LOGIN" then
					if C_Timer and C_Timer.After then C_Timer.After(0, AddLast) else AddLast() end
				elseif key == "LSHIFT" or key == "RSHIFT" then
					P.Redraw(rawget(_G, "GameTooltip"))
					P.Redraw(rawget(_G, "ItemRefTooltip"))
				end
			end)
		end
	end
	if IsLoggedIn and IsLoggedIn() and C_Timer and C_Timer.After then C_Timer.After(0, AddLast) end
end

-- The flicker watch's counts (set up once, also when a newer copy upgrades an older one)
if not P.watch then
	P.watch = { gii = {}, who = {}, tdu = 0, flips = 0 }
	if type(CreateFrame) == "function" then
		local f = CreateFrame("Frame")
		if type(f) == "table" and f.RegisterEvent then
			pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED")
			pcall(f.RegisterEvent, f, "TOOLTIP_DATA_UPDATE")
			f:SetScript("OnEvent", function(_, event, id, ok)
				local w = P.watch
				if w.reported then return end
				local now = GetTime and GetTime() or 0
				if now - (w.since or 0) > 10 then w.since, w.gii, w.tdu = now, {}, 0 end -- counts cover the last 10s or so
				if event == "TOOLTIP_DATA_UPDATE" then w.tdu = w.tdu + 1; return end
				if id == nil then return end
				local c = w.gii[id]
				if not c then c = { all = 0, fail = 0 }; w.gii[id] = c end
				c.all = c.all + 1
				if ok == false then c.fail = c.fail + 1 end
			end)
		end
	end
	-- who asks for item loads: the addon folder of the caller (first few asks per item only)
	if hooksecurefunc and C_Item and C_Item.RequestLoadItemDataByID then
		pcall(hooksecurefunc, C_Item, "RequestLoadItemDataByID", function(id)
			local w = P.watch
			if w.reported or id == nil or w.who[id] or not debugstack then return end
			local ok, st = pcall(debugstack, 2, 4, 0)
			local who = ok and type(st) == "string" and st:match("AddOns[/\\]([^/\\]+)[/\\]")
			if who and who ~= "PalTip" then w.who[id] = who end
		end)
	end
end
