-- Guild sharing over hidden addon messages (only players running CraftPal see them).
--   V:<hash>:<version>   "my data is <hash>"       GUILD, at login, on change, in answer to W
--   W                    "who's out there?"        GUILD, at login and from the menu
--   R:<who>:<hash>       "<who>, send your data"   GUILD (1.0.2; was a whisper, which printed
--                        "No player named X is currently playing" when they had just logged off)
--   D:<hash>:<n>:<total>:<chunk>  the data         GUILD, so every stale copy updates at once
local _, ns = ...
local U, D = ns.U, ns.Data
local C = {}
ns.Comm = C

C.PREFIX = "CraftPal"
local CHUNK = 200

local function Settings() return ns.db.settings end

-- Sent and heard through PalKit's Kit.Comm, the one way every Pal shares:
-- guild only, queued, a few at once then about one a second, waits in combat.
local net = ns.Kit.Comm.New({ prefix = C.PREFIX, channel = "GUILD",
	onMessage = function(who, text, channel) U.Guard("reading guild messages", C.OnMessage, text, channel, who) end })
C.net = net
local status = net.status
status.peers = 0
C.status = status

local function Send(text) net:Send(text) end

-- For the other modules: a message to the guild, a handler per first letter,
-- and things to (re)send when we say hello or answer someone else's hello.
local handlers, helloHooks = {}, {}
function C.Send(text) Send(text) end
function C.On(kind, fn) handlers[kind] = fn end
function C.OnHello(fn) helloHooks[#helloHooks + 1] = fn end
local function RunHelloHooks()
	for _, fn in ipairs(helloHooks) do U.Guard("sharing with the guild", fn) end
end

-- ---------------------------------------------------------------- protocol
local lastAnnounce, announcePending = 0, false
local ANNOUNCE_GAP = 120 -- skill-ups change our hash; tell the guild at most every 2 min

local function SendVersion()
	local mine = D.Mine()
	if not mine.hash then D.Publish() end
	if not Settings().share or not IsInGuild() then return end
	lastAnnounce = GetTime()
	Send(("V:%s:%s"):format(mine.hash or "0", ns.VERSION))
end

-- Our data changed: tell the guild (debounced).
function C.Announce()
	if announcePending or not ns.ready then return end
	announcePending = true
	local wait = math.max(5, ANNOUNCE_GAP - (GetTime() - lastAnnounce))
	U.After(wait, function()
		announcePending = false
		U.Guard("sharing with the guild", SendVersion)
	end)
end

-- Login / menu: say who we are and ask everyone to say who they are.
function C.Hello()
	if not IsInGuild() then return end
	SendVersion()
	Send("W")
	RunHelloHooks()
	status.lastHello = time()
end

local lastDump = {}
local function SendDump()
	if not Settings().share then return end
	local payload, hash = D.Publish()
	local now = GetTime()
	if lastDump.hash == hash and now - (lastDump.t or 0) < 30 then return end -- just sent it
	lastDump.hash, lastDump.t = hash, now
	local total = math.max(1, math.ceil(#payload / CHUNK))
	for n = 1, total do
		Send(("D:%s:%d:%d:%s"):format(hash, n, total, payload:sub((n - 1) * CHUNK + 1, n * CHUNK)))
	end
end

local asked = {}   -- who -> hash we already asked them for
local incoming = {} -- who -> { hash, total, parts, got }

local function Wanted(who, hash)
	local g = D.Guild()
	local m = g and g.members[who]
	return not (m and m.hash == hash)
end

local function OnVersion(who, hash)
	status.peers = status.peers + 1
	if not Wanted(who, hash) or asked[who] == hash then return end
	asked[who] = hash
	-- wait a little: someone else may ask first, and the answer comes to the whole guild
	U.After(1 + math.random() * 4, function()
		if Wanted(who, hash) and not (incoming[who] and incoming[who].hash == hash) then
			Send(("R:%s:%s"):format(who, hash))
		end
	end)
end

local answered = {}
local function OnWho(who)
	if not Settings().share then return end
	local now = GetTime()
	if answered.t and now - answered.t < 20 then return end
	answered.t = now
	U.After(1 + math.random() * 6, function()
		U.Guard("answering the guild", SendVersion)
		RunHelloHooks()
	end)
end

local function OnData(who, hash, n, total, chunk)
	n, total = tonumber(n), tonumber(total)
	if not (n and total and total >= 1 and total <= 200 and n >= 1 and n <= total) then return end
	if not Wanted(who, hash) then return end
	local inc = incoming[who]
	if not inc or inc.hash ~= hash or inc.total ~= total then
		inc = { hash = hash, total = total, parts = {}, got = 0 }
		incoming[who] = inc
	end
	if not inc.parts[n] then
		inc.parts[n] = chunk
		inc.got = inc.got + 1
	end
	if inc.got < total then return end
	incoming[who] = nil
	local payload = table.concat(inc.parts, "", 1, total)
	if U.Hash(payload) ~= hash then
		asked[who] = nil -- garbled; ask again next time they announce
		return
	end
	D.Store(who, payload, hash, nil)
	status.received = status.received + 1
	status.lastReceived = time()
end

function C.OnMessage(text, channel, sender)
	text, channel = U.Clean(text), U.Clean(channel)
	local who = U.Full(sender)
	if not (text and who) or U.IsMe(who) then return end
	if channel ~= "GUILD" and channel ~= "WHISPER" then return end
	local kind = text:sub(1, 1)
	if kind == "V" then
		local hash, ver = text:match("^V:([%w]+):?(.*)$")
		if hash then
			OnVersion(who, hash)
			if ver and ver ~= "" and ns.db then
				local g = D.Guild()
				if g and g.members[who] then g.members[who].ver = ver end
			end
		end
	elseif text == "W" then
		OnWho(who)
	elseif kind == "R" then
		local target, hash = text:match("^R:([^:]+):([%w]+)$")
		if not target then hash = text:match("^R:([%w]+)$") end -- 1.0.0/1.0.1 whispered it to us
		if target and not U.IsMe(target) then hash = nil end
		if hash then
			lastDump.t = (lastDump.hash == hash) and lastDump.t or nil
			U.Guard("sending your recipes", SendDump)
		end
	elseif kind == "D" then
		local hash, n, total, chunk = text:match("^D:([%w]+):(%d+):(%d+):(.*)$")
		if hash then OnData(who, hash, n, total, chunk) end
	elseif handlers[kind] then
		handlers[kind](who, text, channel)
	end
end

function C.Init()
	net:Init()
	if ns.db then ns.db.diag.prefix = "Kit.Comm" end
end

function C.QueueLength() return net:Queued() end
