-- Craft request board: post "I need X" to the guild; crafters claim it; the
-- person who asked closes it when it's done.
--   Q:<id>:<key>:<qty>:<note>   a request (re-sent by its owner at every hello)  GUILD
--   K:<owner>#<id>              "I'll make it" (re-sent by the claimer at hello)  GUILD
--   U:<owner>#<id>              claim dropped                                     GUILD
--   X:<id>                      the owner closed it                               GUILD
-- Requests are keyed "<owner name, lower case>#<id>" because the realm part of a
-- name comes back spelled differently from what our client says it is.
local _, ns = ...
local U = ns.U
local B = {}
ns.Board = B

local KEEP = 14 * 86400

local function Board()
	local g = ns.Data.Guild()
	if not g then return nil end
	g.board = g.board or {}
	return g.board
end

local function Changed() ns.Data.MarkDirty() end

local function Expire(board)
	local now = U.Now()
	for k, r in pairs(board) do
		if now - (r.t or 0) > KEEP then board[k] = nil end
	end
end

function B.Mine(r) return r and U.IsMe(r.owner) end
function B.ClaimedByMe(r) return r and r.claim and U.IsMe(r.claim) end

local function SendRequest(id, r)
	ns.Comm.Send(("Q:%s:%s:%d:%s"):format(id, r.key, r.qty or 1, r.note or ""))
end

function B.Post(key, qty, note)
	local board = Board()
	if not board then return nil end
	local id = U.Enc(U.Now()) .. U.Enc(math.random(0, 1295))
	local r = { owner = U.Me(), id = id, key = key, qty = math.max(1, math.min(qty or 1, 999)), note = U.Safe(note, 80), t = U.Now() }
	board[U.NamePart(r.owner) .. "#" .. id] = r
	SendRequest(id, r)
	Changed()
	return r
end

function B.Close(r)
	local board = Board()
	if not (board and B.Mine(r)) then return end
	board[U.NamePart(r.owner) .. "#" .. r.id] = nil
	ns.Comm.Send("X:" .. r.id)
	Changed()
end

local function Ref(r) return U.NamePart(r.owner) .. "#" .. r.id end

function B.Claim(r)
	r.claim = U.Me()
	ns.Comm.Send("K:" .. Ref(r))
	Changed()
end

function B.Unclaim(r)
	r.claim = nil
	ns.Comm.Send("U:" .. Ref(r))
	Changed()
end

-- Can I (this character) craft it?
function B.ICanCraft(key)
	local mine = ns.Data.Mine()
	local kind, id = key:sub(1, 1), tonumber(key:sub(2))
	for _, rec in pairs(mine.rec or {}) do
		if rec[kind] and rec[kind][id] then return true end
	end
	return false
end

-- ---------------------------------------------------------------- receiving
local told = {}
local function OnRequest(who, text)
	local id, key, qty, note = text:match("^Q:([%w]+):([is]%d+):(%d+):(.*)$")
	local board = Board()
	if not (id and board) then return end
	local ref = U.NamePart(who) .. "#" .. id
	local r = board[ref]
	if not r then
		r = { owner = who, id = id, t = U.Now() }
		board[ref] = r
	end
	r.key, r.qty, r.note = key, tonumber(qty), U.Safe(note, 80)
	Changed()
	if ns.db.settings.boardNotice and not told[ref] and B.ICanCraft(key) and not r.claim then
		told[ref] = true
		local kind, n = key:sub(1, 1), tonumber(key:sub(2))
		U.Print(("%s needs %s%s, and you can craft it. Claim it on the Board tab of the CraftPal window.")
			:format(U.Short(who), U.Link(kind, n) or ns.Data.Name(kind, n) or "an item", (r.qty or 1) > 1 and (" x" .. r.qty) or ""))
	end
end

local function Find(ref)
	local board = Board()
	local owner, id = (ref or ""):match("^(.-)#([%w]+)$")
	if not (board and owner) then return nil end
	return board[owner:lower() .. "#" .. id]
end

local function OnClaim(who, text)
	local r = Find(text:match("^K:(.+)$"))
	if r then r.claim = who; Changed() end
end

local function OnUnclaim(who, text)
	local r = Find(text:match("^U:(.+)$"))
	if r and r.claim and U.NamePart(r.claim) == U.NamePart(who) then r.claim = nil; Changed() end
end

local function OnClose(who, text)
	local id = text:match("^X:([%w]+)$")
	local board = Board()
	if id and board then
		board[U.NamePart(who) .. "#" .. id] = nil
		Changed()
	end
end

-- At every hello: our own open requests, and the claims we hold.
local function Resend()
	local board = Board()
	if not board then return end
	Expire(board)
	for _, r in pairs(board) do
		if B.Mine(r) then SendRequest(r.id, r)
		elseif B.ClaimedByMe(r) then ns.Comm.Send("K:" .. Ref(r)) end
	end
end

-- ---------------------------------------------------------------- rows
function B.Rows(query, showOffline)
	query = (query or ""):lower()
	local board = Board()
	local rows = {}
	if not board then return rows end
	for _, r in pairs(board) do
		local online = ns.Data.Online(r.owner)
		local kind, id = r.key:sub(1, 1), tonumber(r.key:sub(2))
		local name = ns.Data.Name(kind, id) or ("item " .. id)
		if (showOffline or online or B.Mine(r)) and ns.Data.InGuild(r.owner)
			and (query == "" or name:lower():find(query, 1, true) or r.owner:lower():find(query, 1, true)) then
			rows[#rows + 1] = { req = r, kind = kind, id = id, name = name, who = r.owner, online = online,
				mine = B.Mine(r), canCraft = B.ICanCraft(r.key) }
		end
	end
	table.sort(rows, function(a, b)
		if a.mine ~= b.mine then return a.mine end
		if a.canCraft ~= b.canCraft then return a.canCraft end
		return (a.req.t or 0) > (b.req.t or 0)
	end)
	return rows
end

function B.Count()
	local n = 0
	for _ in pairs(Board() or {}) do n = n + 1 end
	return n
end

function B.Init()
	ns.Comm.On("Q", OnRequest)
	ns.Comm.On("K", OnClaim)
	ns.Comm.On("U", OnUnclaim)
	ns.Comm.On("X", OnClose)
	ns.Comm.OnHello(Resend)
end
