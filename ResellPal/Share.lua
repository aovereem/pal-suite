-- Guild sharing of the sales numbers. The flip maths needs to know how many of
-- each item sell a day and at what price; only the price updater on a PC can
-- count that (Data.lua). A guildie who has those numbers sends them to the
-- guild, so everyone running ResellPal gets flips without the updater:
--   Logging in says hello with the time of the numbers you have. If a guildie
--   has numbers at least SKIP newer, one of them sends them, on the guild
--   channel, so everyone online who is behind catches up from the same messages.
--   Only the per-item numbers go out (no listings: your own scan at the auction
--   house supplies those, and no gear suffixes, trends or history: too big).
--   Messages go about one a second and wait while you are in combat, so a whole
--   set takes a while (about half an hour) and runs in the background.
-- Received numbers are kept in ResellPalDB.shared, per realm and faction.
local _, ns = ...
local U = ns.U
local Sh = {}
ns.Share = Sh

local PREFIX = "ResellPal"
local MAX_LEN = 240 -- the game's limit is 255 bytes a message
local GAP = 1.0 -- seconds between messages
local SKIP = 3 * 3600 -- numbers less than this much newer are not worth sending
local MAX_AGE = 3 * 86400 -- numbers older than this are never sent
local MIN_SOLD = 3 -- items selling fewer a day than this are left out
local COMPLETE = 0.9 -- a set counts when at least this share of it arrived

local function On() return ns.db and ns.db.settings.share ~= false end
local function InGuild() return IsInGuild and IsInGuild() end
local function Key() return (GetRealmName() or "?") .. "-" .. (UnitFactionGroup("player") or "?") end

local function B36(n)
	n = math.floor(n)
	if n <= 0 then return "0" end
	local digits, out = "0123456789abcdefghijklmnopqrstuvwxyz", ""
	while n > 0 do
		local d = n % 36
		out = digits:sub(d + 1, d + 1) .. out
		n = (n - d) / 36
	end
	return out
end
local function N36(s) return s and s ~= "" and tonumber(s, 36) or nil end
Sh.B36, Sh.N36 = B36, N36

---------------------------------------------------------------------------
-- Which numbers are in use: your own updater's or the guild's, newest wins
---------------------------------------------------------------------------

Sh.fetch = nil -- the updater's numbers on this PC, as loaded (nil without the updater)

function Sh.Saved()
	local s = ns.db and ns.db.shared
	return s and s[Key()]
end

-- Points ResellPalData at the newer of the updater's file and the guild's copy.
function Sh.Apply()
	local own, got = Sh.fetch, Sh.Saved()
	if got and got.items and (not own or (got.t or 0) > (own.t or 0)) then
		ResellPalData = { t = got.t, hours = got.hours, hoursRecent = got.hoursRecent, items = got.items, shared = true, from = got.from }
	else
		ResellPalData = own
	end
end

-- The time of the numbers in use (0: none).
function Sh.Mine() return (ResellPalData and ResellPalData.t) or 0 end

-- Called once our saved variables are loaded.
function Sh.Load()
	if not Sh.loaded then
		Sh.loaded = true
		Sh.fetch = (ResellPalData and not ResellPalData.shared) and ResellPalData or nil
	end
	ns.db.shared = ns.db.shared or {}
	-- drop sets for this realm that are far too old to be any use
	local s = Sh.Saved()
	if s and (s.t or 0) < U.Now() - 14 * 86400 then ns.db.shared[Key()] = nil end
	Sh.Apply()
end

---------------------------------------------------------------------------
-- Packing one item: "id=perDay7,usual7,perDay1,usual1,middle|d1.d2..." in base 36
-- (perDays stay decimal). Stored back as the updater writes it, without listings.
---------------------------------------------------------------------------

function Sh.Pack(id, s)
	local a, b, c, e, m, rest = s:match("^([%d.]+),(%d+),([%d.]+),(%d+),(%d+)|(.*)$")
	if not a or tonumber(a) < MIN_SOLD then return nil end
	local dec = rest:match("|(.*)$") or ""
	local d = {}
	for v in dec:gmatch("%d+") do d[#d + 1] = B36(tonumber(v)) end
	return ("%s=%s,%s,%s,%s,%s|%s"):format(B36(id), a, B36(tonumber(b)), c, B36(tonumber(e)), B36(tonumber(m)), table.concat(d, "."))
end

function Sh.Unpack(rec)
	local id, a, b, c, e, m, dec = rec:match("^(%w+)=([%d.]+),(%w+),([%d.]+),(%w+),(%w+)|([%w.]*)$")
	id = N36(id)
	if not id then return nil end
	local d = {}
	for v in dec:gmatch("%w+") do d[#d + 1] = tostring(N36(v)) end
	return id, ("%s,%d,%s,%d,%d||%s"):format(a, N36(b), c, N36(e), N36(m), table.concat(d, "."))
end

---------------------------------------------------------------------------
-- Sending: one queue, drained by a ticker, paused in combat
---------------------------------------------------------------------------

local queue, head = {}, 1
local ticker, waitUntil = nil, 0
Sh.streaming = nil -- the time of the set we are sending
local again = false -- someone behind said hello while we were sending: send once more after

local function Raw(msg)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return true end
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD")
	if not ok then return true end -- a broken message must not jam the queue
	if res == nil or res == true or res == 0 then return true end
	return false
end

local Stream

local function Tick()
	if head > #queue then
		queue, head = {}, 1
		if ticker then ticker:Cancel(); ticker = nil end
		Sh.streaming = nil
		if again then again = false; U.Guard("sharing sales numbers", Stream) end
		return
	end
	if not On() or not InGuild() then queue, head, Sh.streaming, again = {}, 1, nil, false; return end
	if (InCombatLockdown and InCombatLockdown()) or GetTime() < waitUntil then return end
	if Raw(queue[head]) then
		head = head + 1
	else
		waitUntil = GetTime() + 3 -- throttled: try the same message again shortly
	end
end

local function Send(msg)
	queue[#queue + 1] = msg
	if not ticker and C_Timer and C_Timer.NewTicker then
		ticker = C_Timer.NewTicker(GAP, function() U.Guard("sharing sales numbers", Tick) end)
	end
end
Sh.Tick = Tick -- for tests

-- The messages for the set in use: S:<t>:<hours>:<hoursRecent>:<count>, D:<t>:<rec>;..., E:<t>:<count>
function Sh.Messages()
	local d = ResellPalData
	if not (d and d.items and d.t) then return {}, 0 end
	local ids = {}
	for id in pairs(d.items) do ids[#ids + 1] = id end
	table.sort(ids)
	local t36 = B36(d.t)
	local msgs, cur, n = {}, nil, 0
	for _, id in ipairs(ids) do
		local rec = Sh.Pack(id, d.items[id])
		if rec then
			n = n + 1
			if cur and #cur + 1 + #rec <= MAX_LEN then
				cur = cur .. ";" .. rec
			else
				if cur then msgs[#msgs + 1] = cur end
				cur = "D:" .. t36 .. ":" .. rec
			end
		end
	end
	if cur then msgs[#msgs + 1] = cur end
	table.insert(msgs, 1, ("S:%s:%s:%s:%s"):format(t36, B36(d.hours or 0), B36(d.hoursRecent or 0), B36(n)))
	msgs[#msgs + 1] = ("E:%s:%s"):format(t36, B36(n))
	return msgs, n
end

Stream = function()
	if not On() or not InGuild() then return end
	if Sh.streaming then again = true; return end
	local d = ResellPalData
	if not (d and d.t) or d.t < U.Now() - MAX_AGE then return end
	local msgs, n = Sh.Messages()
	if n == 0 then return end
	Sh.streaming = d.t
	for _, m in ipairs(msgs) do Send(m) end
end
Sh.Stream = Stream

local lastHello = 0
function Sh.Hello(force)
	if not On() or not InGuild() then return false end
	if not force and GetTime() - lastHello < 600 then return true end
	lastHello = GetTime()
	Send("H:" .. B36(Sh.Mine()))
	return true
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------

local incoming = {} -- [sender] = { t, hours, hoursRecent, n, got, items, at }
local heard = {} -- [t] = GetTime() a set with that time was last seen starting
local offered = false

-- Someone is already sending a set at least as new as ours.
local function Covered(t)
	local now = GetTime()
	for st, at in pairs(heard) do
		if now - at > 2400 then heard[st] = nil
		elseif st >= t then return true end
	end
	return false
end

local function OnHello(who, w)
	local mine = Sh.Mine()
	if not w then return end
	if w > mine + SKIP then
		Sh.Hello() -- they have newer numbers: say what we have, so they send
		return
	end
	if mine < w + SKIP or offered or mine < U.Now() - MAX_AGE then return end
	if Sh.streaming then again = true; return end
	offered = true
	-- wait a random moment, so that of everyone who could answer, one does
	C_Timer.After(2 + math.random() * 4, function()
		offered = false
		if not Covered(Sh.Mine()) then U.Guard("answering a guildie", Stream) end
	end)
end

local function Commit(who, st)
	ns.db.shared = ns.db.shared or {}
	ns.db.shared[Key()] = { t = st.t, hours = st.hours, hoursRecent = st.hoursRecent, items = st.items, from = who, at = U.Now() }
	Sh.Apply()
	if ns.Window and ns.Window.Rebuild then ns.Window.Rebuild() end
	if ns.Menu and ns.Menu.Refresh then ns.Menu.Refresh() end
end

function Sh.OnMessage(prefix, msg, channel, sender)
	if issecretvalue and (issecretvalue(msg) or issecretvalue(sender)) then return end
	if prefix ~= PREFIX or channel ~= "GUILD" or not On() or type(msg) ~= "string" then return end
	local who = Ambiguate and Ambiguate(sender or "?", "none") or (sender or "?")
	if who == UnitName("player") then return end
	who = who:gsub("[,;:|=]", "")
	local kind, a, rest = msg:match("^(%a):([^:]*):?(.*)$")
	local t = N36(a)
	if kind == "H" then
		OnHello(who, t)
	elseif kind == "S" and t then
		heard[t] = GetTime()
		local hours, recent, n = rest:match("^(%w+):(%w+):(%w+)$")
		if t > Sh.Mine() and t <= U.Now() + 300 then
			incoming[who] = { t = t, hours = N36(hours), hoursRecent = N36(recent), n = N36(n) or 0, got = 0, items = {}, at = GetTime() }
		end
	elseif kind == "D" and t then
		local st = incoming[who]
		if not (st and st.t == t) then return end
		st.at = GetTime()
		for rec in rest:gmatch("[^;]+") do
			local id, s = Sh.Unpack(rec)
			if id and not st.items[id] then st.items[id] = s; st.got = st.got + 1 end
		end
	elseif kind == "E" and t then
		local st = incoming[who]
		incoming[who] = nil
		if st and st.t == t and st.n > 0 and st.got >= st.n * COMPLETE and t > Sh.Mine() then
			U.Guard("saving a guildie's sales numbers", Commit, who, st)
		end
	end
end

-- How far along a set from a guildie is: "got of n from who", or nil.
function Sh.Receiving()
	for who, st in pairs(incoming) do
		if GetTime() - st.at < 120 then return st.got, st.n, who end
	end
end

function Sh.Init()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
	f:SetScript("OnEvent", function(_, _, ...) U.Guard("reading a guildie's sales numbers", Sh.OnMessage, ...) end)
	-- say hello once the guild is known; it can take a while after logging in
	local tries = 0
	local function Try()
		tries = tries + 1
		if not Sh.Hello(true) and tries < 4 then C_Timer.After(20, Try) end
	end
	C_Timer.After(15, Try)
end

-- The menu's line about the guild.
function Sh.Status()
	if not On() then return "off" end
	if not InGuild() then return "not in a guild" end
	local got, n, who = Sh.Receiving()
	if got then return ("getting %d%% from %s"):format(math.floor(got * 100 / math.max(1, n)), who) end
	if Sh.streaming then return "sending" end
	return "on"
end
