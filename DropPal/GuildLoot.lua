-- Loot counts shared with your guild. Every player's DropPal keeps what they looted from each creature
-- (Enemy.lua, db.looted). For Forever's own dungeons, where nobody knows the drop chances yet, those counts go
-- to guildies who run DropPal (PalKit's guild share, one snapshot per player, resent only when it changes).
-- Adding everyone's kills up gives a real chance where DropPal only knew "seen dropping".
-- Only creature and item IDs and counts travel; names always come from the game.
local _, ns = ...
local GL = {}
ns.GuildLoot = GL
GL.MIN_KILLS = 10      -- a guild chance shows once this many kills are pooled
local MAX_CREATURES = 120

local share
local pool             -- [npc] = { k = kills, i = { [item] = count }, n = players } from guildies (not you)

local function S() return ns.db and ns.db.settings or {} end
local function GS() return ns.Kit and ns.Kit.GuildShare end

-- creatures worth sharing: Forever's own dungeons (no known chances), most-killed first
local function Shareable()
	local looted = ns.db and ns.db.looted or {}
	local fz = {}
	for _, z in pairs(ns.foreverZones or {}) do fz[tostring(z)] = true end
	local pat = "^" .. ("[^|]*|"):rep(11) .. "([^|]*)"
	local list = {}
	for id, rec in pairs(looted) do
		local raw = ns.enemies and ns.enemies[id]
		local z = raw and raw:match(pat)
		if (rec.k or 0) > 0 and z and fz[z] then list[#list + 1] = id end
	end
	table.sort(list, function(a, b) return (looted[a].k or 0) > (looted[b].k or 0) end)
	return list, looted
end

-- "npc:kills:item=count,item=count;..." in base 36
function GL.Serialize()
	local enc = GS().Enc
	local list, looted = Shareable()
	local out = {}
	for n, id in ipairs(list) do
		if n > MAX_CREATURES then break end
		local rec = looted[id]
		local items, ids = {}, {}
		for it in pairs(rec.i or {}) do ids[#ids + 1] = it end
		table.sort(ids)
		for _, it in ipairs(ids) do items[#items + 1] = enc(it) .. "=" .. enc(rec.i[it]) end
		out[#out + 1] = enc(id) .. ":" .. enc(rec.k) .. ":" .. table.concat(items, ",")
	end
	return table.concat(out, ";")
end

function GL.Parse(s)
	local dec = GS().Dec
	local p = {}
	for part in (s or ""):gmatch("[^;]+") do
		local id, k, items = part:match("^(%w+):(%w+):(.*)$")
		id, k = dec(id), dec(k)
		if id and k and k > 0 then
			local rec = { k = k, i = {} }
			for it, c in items:gmatch("(%w+)=(%w+)") do
				it, c = dec(it), dec(c)
				if it and c then rec.i[it] = c end
			end
			p[id] = rec
		end
	end
	return p
end

local function Rebuild()
	pool = {}
	if not share then return end
	for _, m in ipairs(share:Members()) do
		if not m.me and type(m.p) == "table" then
			for id, rec in pairs(m.p) do
				if type(id) == "number" and type(rec) == "table" then
					local t = pool[id] or { k = 0, i = {}, n = 0 }
					pool[id] = t
					t.k, t.n = t.k + (rec.k or 0), t.n + 1
					for it, c in pairs(rec.i or {}) do t.i[it] = (t.i[it] or 0) + c end
				end
			end
		end
	end
end

-- everyone's kills of this creature, yours included: kills, { [item] = count }, how many guildies added to it
function GL.Pooled(id)
	if not pool then Rebuild() end
	local g = pool[id]
	local myK, myI = 0, {}
	if ns.Enemy and ns.Enemy.Looted then myK, myI = ns.Enemy.Looted(id) end
	if not g then return myK, myI, 0 end
	local items = {}
	for it, c in pairs(g.i) do items[it] = c end
	for it, c in pairs(myI) do items[it] = (items[it] or 0) + c end
	return g.k + myK, items, g.n
end

-- the chance of an item from the pooled kills, or nil when there aren't enough kills yet
function GL.Chance(id, item)
	local k, items, n = GL.Pooled(id)
	if n == 0 or k < GL.MIN_KILLS then return nil end
	return (items[item] or 0) / k * 100, k
end

function GL.Changed()
	pool = nil
	if ns.Enemy and ns.Enemy.ClearCache then ns.Enemy.ClearCache() end
	if ns.Tooltip and ns.Tooltip.ClearCache then ns.Tooltip.ClearCache() end
end

local pending
function GL.Publish()
	if not share or not share.ready or pending then return end
	pending = true
	local function go() pending = false; ns.U.Guard("sharing your loot counts", function() share:Publish() end) end
	if C_Timer and C_Timer.After then C_Timer.After(10, go) else go() end
end

function GL.Members() return share and share:Members() or {} end
function GL.Forget() if share then share:Forget(); GL.Changed() end end

function GL.Init()
	if not GS() or not GS().New then return end -- an old PalKit
	local db = ns.db
	db.guild = db.guild or {}
	share = GS().New({
		prefix = "DropPalG", version = ns.VERSION or "2.7.0",
		root = function() return ns.db.guild end,
		enabled = function() return S().guildShare ~= false end,
		build = GL.Serialize,
		parse = GL.Parse,
		changed = GL.Changed,
	})
	GL.share = share
	share:Init()
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_LOGIN")
	f:SetScript("OnEvent", function()
		if C_Timer and C_Timer.After then
			C_Timer.After(12, function() ns.U.Guard("saying hello to the guild", function() share:Hello() end) end)
		end
	end)
end
