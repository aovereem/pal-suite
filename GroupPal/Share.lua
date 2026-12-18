-- Party sharing for the run coach: every party member with GroupPal tells the others, for one dungeon,
-- which of their quests have something to do there and which of its drops are upgrades for them.
-- Party/instance chat only (never guild), and only while you're in a group. Members without GroupPal
-- still get "it fits" from their class.
-- Messages (prefix "GroupPalC"):
--   H1:<map>                      "send me yours for this dungeon" (map = instance map id)
--   Q1:<map>:<+|&>:<qid[!],...>    your quests there (! = ready to hand in); + starts the list, & adds to it
--   U1:<map>:<+|&>:<id[*],...>     drops that are upgrades for you (* = on your best-in-slot list)
local _, ns = ...
local SH = {}
ns.Share = SH

local PREFIX = "GroupPalC"
local MAXLEN = 240
SH.members = {} -- name -> { map, t, quests = { [qid] = complete }, ups = { [itemID] = "up" | "bis" }, partial = {} }

local function S() return ns.db.settings end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if not ok or Secret(a) then return nil end
	return a, b
end

function SH.On() return S().coach ~= false end

-- sent through PalKit's Kit.Comm, the one way every Pal shares (group channel, queued, waits in combat)
local net = ns.Kit.Comm.New({ prefix = PREFIX, channel = "GROUP", canSend = function() return SH.On() end,
	onMessage = function(who, msg, channel, short) ns.U.Guard("party sharing", SH.OnMessage, short, msg) end })
SH.net = net
local function Channel() return ns.Kit.Comm.GroupChannel() end

local function Send(msg) return net:Send(msg) end
SH.Send = Send

-- "Q1:229:" + ids, split so no message is longer than MAXLEN
function SH.Chunks(head, list)
	local out, cur, mark = {}, {}, "+"
	local len = #head + 2
	for _, v in ipairs(list) do
		if len + #v + 1 > MAXLEN and #cur > 0 then
			out[#out + 1] = head .. mark .. ":" .. table.concat(cur, ",")
			cur, mark, len = {}, "&", #head + 2
		end
		cur[#cur + 1] = v
		len = len + #v + 1
	end
	out[#out + 1] = head .. mark .. ":" .. table.concat(cur, ",")
	return out
end

-- what this character has to say about a dungeon (map id)
function SH.Mine(map)
	local quests, ups = ns.Coach.MyQuests(map), ns.Coach.MyUpgrades(map)
	local q, u = {}, {}
	for id, done in pairs(quests) do q[#q + 1] = id .. (done and "!" or "") end
	for id, kind in pairs(ups) do u[#u + 1] = id .. (kind == "bis" and "*" or "") end
	table.sort(q); table.sort(u)
	return q, u
end

local lastSent = {}
function SH.Announce(map, force)
	if not (map and SH.On() and Channel()) then return false end
	local q, u = SH.Mine(map)
	local key = map .. "|" .. table.concat(q, ",") .. "|" .. table.concat(u, ",")
	local now = GetTime and GetTime() or 0
	if not force and lastSent.key == key and now - (lastSent.t or 0) < 120 then return false end
	lastSent.key, lastSent.t = key, now
	for _, m in ipairs(SH.Chunks("Q1:" .. map .. ":", q)) do Send(m) end
	for _, m in ipairs(SH.Chunks("U1:" .. map .. ":", u)) do Send(m) end
	return true
end

local lastAsk = {}
function SH.Ask(map)
	if not (map and SH.On() and Channel()) then return false end
	local now = GetTime and GetTime() or 0
	if lastAsk[map] and now - lastAsk[map] < 30 then return false end
	lastAsk[map] = now
	Send("H1:" .. map)
	SH.Announce(map, true)
	return true
end

local function Short(name)
	if type(name) ~= "string" or Secret(name) then return nil end
	if Ambiguate then local ok, n = pcall(Ambiguate, name, "short"); if ok and n then return n end end
	return (name:gsub("%-.*$", ""))
end

local replyAt = {}
-- who = the sender's name without the realm (Kit.Comm already dropped your own echo)
function SH.OnMessage(who, msg)
	if type(msg) ~= "string" or not SH.On() or not who then return end
	local kind, map, rest = msg:match("^(%u)1:(%d+):?(.*)$")
	map = tonumber(map)
	if not (kind and map) then return end
	if kind == "H" then
		local now = GetTime and GetTime() or 0
		if replyAt[map] and now - replyAt[map] < 10 then return end
		replyAt[map] = now
		SH.Announce(map, true)
		return
	end
	local mark, list = rest:match("^([+&]):(.*)$")
	if not mark then return end
	local m = SH.members[who]
	if not m or m.map ~= map then m = { map = map, quests = {}, ups = {} }; SH.members[who] = m end
	m.t = time()
	if kind == "Q" then
		if mark == "+" then m.quests = {} end
		for id, bang in list:gmatch("(%d+)(!?)") do m.quests[tonumber(id)] = bang == "!" end
	elseif kind == "U" then
		if mark == "+" then m.ups = {} end
		for id, star in list:gmatch("(%d+)(%*?)") do m.ups[tonumber(id)] = star == "*" and "bis" or "up" end
	else
		return
	end
	if ns.Coach and ns.Coach.Changed then ns.Coach.Changed() end
end

-- members still in the group who told us about this dungeon
function SH.For(map)
	local here = {}
	for _, unit in ipairs(ns.Party.Units()) do
		local n = Short(Safe(UnitName, unit))
		if n then here[n] = unit end
	end
	local out = {}
	for name, m in pairs(SH.members) do
		if m.map == map and here[name] then out[name] = m end
	end
	return out
end

function SH.Init() net:Init() end
