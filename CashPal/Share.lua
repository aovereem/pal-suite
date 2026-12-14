-- Guild price sharing. Guildies running CashPal swap the auction house prices
-- they have seen, so everyone's prices stay fresh without scanning.
--   Each price carries when it was seen; the newest wins (Prices.lua, P.Ingest).
--   Only prices that moved are sent: each price also carries when it last changed,
--   and you only ever get what changed after the newest change you already have.
--   Logging in says hello with that time. One guildie who has newer changes
--   answers, on the guild channel, so everyone online who is behind catches up
--   from the same messages. Your own scans are sent to the guild as they finish.
--   Messages go out about one a second and wait while you are in combat (the
--   game blocks addon messages in boss fights).
local _, ns = ...
local U, P = ns.U, ns.P
local S = {}
ns.Share = S

local PREFIX = "CashPal"
local MAX_LEN = 240 -- the game's limit is 255 bytes a message
local GAP = 1.0 -- seconds between messages
local WINDOW = 14 * 86400 -- changes older than this are never sent
local SLACK = 60 -- clocks differ a little; a minute is "the same time"

local function On() return ns.db and ns.db.settings.shareGuild end
local function InGuild() return IsInGuild and IsInGuild() end

local function B36(n)
	n = math.floor(n)
	if n == 0 then return "0" end
	local digits, out = "0123456789abcdefghijklmnopqrstuvwxyz", ""
	while n > 0 do
		local d = n % 36
		out = digits:sub(d + 1, d + 1) .. out
		n = (n - d) / 36
	end
	return out
end
local function N36(s) return s and tonumber(s, 36) end
S.B36, S.N36 = B36, N36

-- Up to when we have every change: what we ask guildies to send after. It moves
-- with a full scan or fetch (the whole house at that time) and with a guildie's
-- stream we heard from its start, when that start was not after it.
function S.Watermark() return P.Realm().synced or 0 end

---------------------------------------------------------------------------
-- Sending: one queue, drained by a ticker, paused in combat
---------------------------------------------------------------------------

local queue, head = {}, 1
local ticker, waitUntil = nil, 0
S.streaming = nil -- { from, to } while our own stream is in the queue
local pendingFrom -- a guildie asked for older changes while we were streaming

local function Raw(msg)
	if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return true end
	local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD")
	if not ok then return true end -- a broken message must not jam the queue
	-- older clients return nothing or true; newer ones an Enum.SendAddonMessageResult (0 is success)
	if res == nil or res == true or res == 0 then return true end
	return false
end

local StartStream

local function Tick()
	if head > #queue then
		queue, head = {}, 1
		if ticker then ticker:Cancel(); ticker = nil end
		if S.streaming then
			S.streaming = nil
			if pendingFrom then
				local f = pendingFrom
				pendingFrom = nil
				StartStream(f)
			end
		end
		return
	end
	if not On() or not InGuild() then queue, head, S.streaming, pendingFrom = {}, 1, nil, nil; return end
	if (InCombatLockdown and InCombatLockdown()) or GetTime() < waitUntil then return end
	if Raw(queue[head]) then
		head = head + 1
	else
		waitUntil = GetTime() + 3 -- throttled: try the same message again shortly
	end
end

local function Send(msg)
	queue[#queue + 1] = msg
	if not ticker then ticker = C_Timer.NewTicker(GAP, function() U.Guard("sharing prices", Tick) end) end
end

-- Every change after `from`, oldest first, packed into "D:<changed>:<id>.<min>.<qty>;..." messages.
local function Records(from)
	local r = P.Realm()
	local list = {}
	for id, s in pairs(r.prices) do
		local p = P.Parse(s)
		if p and p.c > from then list[#list + 1] = { id, p.c, p.min, p.qty } end
	end
	table.sort(list, function(a, b)
		if a[2] ~= b[2] then return a[2] < b[2] end
		return a[1] < b[1]
	end)
	local msgs, cur, curC = {}, nil, nil
	for _, e in ipairs(list) do
		local rec = B36(e[1]) .. "." .. B36(e[3]) .. "." .. B36(e[4])
		if cur and curC == e[2] and #cur + 1 + #rec <= MAX_LEN then
			cur = cur .. ";" .. rec
		else
			if cur then msgs[#msgs + 1] = cur end
			cur, curC = "D:" .. B36(e[2]) .. ":" .. rec, e[2]
		end
	end
	if cur then msgs[#msgs + 1] = cur end
	return msgs, #list
end

StartStream = function(from)
	if not On() or not InGuild() then return end
	if S.streaming then
		if from < S.streaming.from then pendingFrom = math.min(pendingFrom or from, from) end
		return
	end
	from = math.max(from, P.Now() - WINDOW)
	local to = S.Watermark()
	local msgs, n = Records(from)
	if n == 0 then return end
	S.streaming = { from = from, to = to }
	Send("S:" .. B36(from) .. ":" .. B36(to))
	for _, m in ipairs(msgs) do Send(m) end
	Send("E:" .. B36(from) .. ":" .. B36(to))
end

-- After your own scan: send the guild what moved since `from`.
function S.Push(from) U.Guard("sharing your scan", StartStream, from) end

function S.Hello()
	if not On() or not InGuild() then return false end
	Send("H:" .. B36(S.Watermark()))
	return true
end

---------------------------------------------------------------------------
-- Receiving
---------------------------------------------------------------------------

local streams = {} -- [sender] = { from, to, at, n } for guildies' streams we are hearing
local offers = {} -- [from] = true while we wait to answer a hello

local function Covered(from, to)
	local now = GetTime()
	for who, st in pairs(streams) do
		if now - st.at > 600 then streams[who] = nil
		elseif st.from <= from + SLACK and st.to + SLACK >= to then return true end
	end
	return S.streaming and S.streaming.from <= from + SLACK and S.streaming.to + SLACK >= to
end

local function OnHello(who, w)
	local mine = S.Watermark()
	if not w or mine <= w + SLACK or offers[w] then return end
	offers[w] = true
	-- wait a random moment, so that of everyone who could answer, one does
	C_Timer.After(1 + math.random() * 3, function()
		offers[w] = nil
		if not Covered(w, S.Watermark()) then U.Guard("answering a guildie", StartStream, w) end
	end)
end

local function OnData(who, c, body)
	if not c or not body then return end
	local r, now = P.Realm(), P.Now()
	if c > now + 300 then c = now end -- a guildie's clock running ahead must not win forever
	local n = 0
	for rec in body:gmatch("[^;]+") do
		local id, min, qty = rec:match("^(%w+)%.(%w+)%.(%w+)$")
		id, min, qty = N36(id), N36(min), N36(qty)
		if id and min and qty and min > 0 then
			if P.Ingest(r, id, min, min, qty, c, who) then n = n + 1 end
		end
	end
	local st = streams[who]
	if st then st.at, st.n, st.c = GetTime(), st.n + n, c end
	if n > 0 then
		r.guildLast = { who = who, t = now, n = ((r.guildLast and r.guildLast.who == who and now - r.guildLast.t < 900) and r.guildLast.n or 0) + n }
		if ns.Bags then ns.Bags.Schedule() end
	end
end

function S.OnMessage(prefix, msg, channel, sender)
	if issecretvalue and (issecretvalue(msg) or issecretvalue(sender)) then return end
	if prefix ~= PREFIX or channel ~= "GUILD" or not On() or type(msg) ~= "string" then return end
	local who = Ambiguate and Ambiguate(sender or "?", "none") or (sender or "?")
	if who == UnitName("player") then return end
	who = who:gsub("[,;:]", "")
	local kind, a, b = msg:match("^(%a):([^:]*):?(.*)$")
	if kind == "H" then
		OnHello(who, N36(a))
	elseif kind == "S" then
		local from, to = N36(a), N36(b)
		if from and to then streams[who] = { from = from, to = to, at = GetTime(), n = 0, mine = S.Watermark() } end
	elseif kind == "D" then
		OnData(who, N36(a), b)
	elseif kind == "E" then
		local to, st = N36(b), streams[who]
		streams[who] = nil
		-- we heard the whole stream and it began before what we had, so we are caught up to `to`
		-- (changes older than the sharing window are never sent, so that start counts too)
		if st and to and st.from <= math.max(st.mine, P.Now() - WINDOW) + SLACK then
			local r = P.Realm()
			r.synced = math.max(r.synced or 0, math.min(to, P.Now()))
		end
	end
end

function S.Init()
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
	f:SetScript("OnEvent", function(_, _, ...) U.Guard("reading a guildie's prices", S.OnMessage, ...) end)
	-- say hello once the guild is known; it can take a while after logging in
	local tries = 0
	local function Try()
		tries = tries + 1
		if not S.Hello() and tries < 4 then C_Timer.After(20, Try) end
	end
	C_Timer.After(10, Try)
end

-- A guildie's price stream we are hearing now: who, and how far along (0..1), or nil.
function S.Incoming()
	if not GetTime then return nil end
	local now = GetTime()
	for who, st in pairs(streams) do
		if now - st.at < 60 and st.to > st.from then
			return who, math.max(0, math.min(1, ((st.c or st.from) - st.from) / (st.to - st.from)))
		end
	end
end

-- The menu's line about the guild.
function S.Status()
	if not On() then return "guild sharing off" end
	if not InGuild() then return "not in a guild" end
	local g = P.Realm().guildLast
	local txt = g and ("guild: %d from %s %s"):format(g.n, g.who, U.Ago(P.Now() - g.t)) or "guild: nothing yet"
	if S.streaming then txt = txt .. ", sending" end
	return txt
end
