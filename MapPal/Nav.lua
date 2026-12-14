-- Routes over the walkable map built from Forever's own map files
-- (tools/terrain/build_nav.py -> NavKalimdor.lua / NavEasternKingdoms.lua).
-- The ground is cut into 33-yard map chunks; each walkable piece of a chunk
-- is a node, linked to the pieces it touches next door. A* finds the way,
-- a few thousand steps per frame so the game never stalls. Roads you've
-- ridden make ground a little cheaper, so routes prefer them.
local _, ns = ...
local U = ns.U
local N = {}
ns.Nav = N

local TILE = 1600 / 3
local CHUNK = TILE / 16
local CELL = CHUNK / 8
local ORIGIN = 32 * TILE
local SWIM = 8         -- swim only to cross rivers and lakes: open sea (fatigue) is a last resort
local ROAD = 0.8       -- a learned road is quicker going
local RUN = 7          -- yards a second on foot: turns a lift's wait and ride into yards
local DIRS = { [0] = { 0, -1 }, { 1, -1 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 } }

local DEC = {}
local LinksOf
do
	local A = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/"
	for i = 1, #A do DEC[A:byte(i)] = i - 1 end
end

function N.Has(inst) return ns.nav and ns.nav[inst] ~= nil end

-- Lifts: ns.navLinks[inst] = { {a = nodeId, b = nodeId, secs, name}, ... } both ways.
local links = {}
LinksOf = function(inst)
	local L = links[inst]
	if L then return L end
	L = {}
	for _, k in ipairs(ns.navLinks and ns.navLinks[inst] or {}) do
		L[k.a] = L[k.a] or {}; L[k.a][k.b] = k
		L[k.b] = L[k.b] or {}; L[k.b][k.a] = k
	end
	links[inst] = L
	-- bridges that are buildings, not ground (so the walkable map has a gap there):
	-- join the ground at both ends, both ways, as a walk across
	for _, br in ipairs(N.BRIDGES[inst] or {}) do
		local a, da = N.Nearest(inst, br[1], br[2])
		local b, db = N.Nearest(inst, br[3], br[4])
		if a and b and da < 30 and db < 30 then
			local k = { a = a.id, b = b.id, secs = U.Dist(a.x, a.y, b.x, b.y) / RUN, name = br[5], walk = true }
			L[a.id] = L[a.id] or {}; L[a.id][b.id] = k
			L[b.id] = L[b.id] or {}; L[b.id][a.id] = k
			a.e[#a.e + 1] = b.id; b.e[#b.e + 1] = a.id -- these tiles were read while this list was being made
		end
	end
	return L
end
N.LinksOf = LinksOf
-- From the bridge buildings' own placement in Forever's map files (tools/terrain/bridge.py).
N.BRIDGES = {
	[0] = {
		{ -2468.7, -2425.9, -2275.7, -2430.0, "Thandol Span" }, -- Wetlands <-> Arathi Highlands, the only walk between north and south
	},
}

-- decoded[inst][tileKey] = { [chunkIndex 0..255] = { {x, y, swim, edges = {id...}}, ... } }
local decoded = {}
local tileCount = {}
-- After a search, let go of the ground read for it (tens of MB on a long search):
-- keep at most this many tiles; anything needed again is simply read again.
local KEEP_TILES = 24
local function Trim(inst)
	if (tileCount[inst] or 0) > KEEP_TILES then
		decoded[inst] = nil
		tileCount[inst] = 0
	end
end
N.Trim = Trim
function N.TileCount(inst) return tileCount[inst] or 0 end
local function Decode(inst, tx, ty)
	if not links[inst] then LinksOf(inst) end -- first: lifts and bridges (may read tiles itself)
	local per = decoded[inst]
	if not per then per = {}; decoded[inst] = per end
	local key = ty * 64 + tx
	local t = per[key]
	if t ~= nil then return t end
	local s = ns.nav[inst] and ns.nav[inst][key]
	if not s then per[key] = false; return false end
	t = {}
	local p = 1
	local function nxt() local v = DEC[s:byte(p)]; p = p + 1; return v end
	for ci = 0, 255 do
		local n = nxt()
		if n > 0 then
			local cy, cx = math.floor(ci / 16), ci % 16
			local gx, gy = tx * 16 + cx, ty * 16 + cy
			local list = {}
			for k = 1, n do
				local pos, flags, deg = nxt(), nxt(), nxt()
				local r, c = math.floor(pos / 8), pos % 8
				local node = { x = ORIGIN - (gy * 8 + r + 0.5) * CELL, y = ORIGIN - (gx * 8 + c + 0.5) * CELL,
					swim = flags % 2 == 1, id = (gy * 1024 + gx) * 8 + (k - 1), e = {} }
				for j = 1, deg do
					local e = nxt()
					local d, piece = math.floor(e / 8), e % 8
					local ngx, ngy = gx + DIRS[d][1], gy + DIRS[d][2]
					node.e[j] = (ngy * 1024 + ngx) * 8 + piece
				end
				-- one-way drops: down a slope or ledge you can't climb back up
				if math.floor(flags / 2) % 2 == 1 then
					for _ = 1, nxt() do
						local d, piece = nxt(), nxt()
						local ngx, ngy = gx, gy
						if d < 8 then ngx, ngy = gx + DIRS[d][1], gy + DIRS[d][2] end
						node.e[#node.e + 1] = (ngy * 1024 + ngx) * 8 + piece
					end
				end
				-- lifts
				local L = LinksOf(inst)[node.id]
				if L then for other in pairs(L) do node.e[#node.e + 1] = other end end
				list[k] = node
			end
			t[ci] = list
		end
	end
	per[key] = t
	tileCount[inst] = (tileCount[inst] or 0) + 1
	return t
end

local function Chunk(inst, gx, gy)
	if gx < 0 or gy < 0 or gx > 1023 or gy > 1023 then return nil end
	local t = Decode(inst, math.floor(gx / 16), math.floor(gy / 16))
	return t and t[(gy % 16) * 16 + gx % 16]
end

local function NodeById(inst, id)
	local piece = id % 8
	local c = (id - piece) / 8
	local gx, gy = c % 1024, math.floor(c / 1024)
	local list = Chunk(inst, gx, gy)
	return list and list[piece + 1]
end
N.NodeById = NodeById

-- The node nearest a world point (looking in its chunk and the ones around it).
function N.Nearest(inst, wx, wy)
	local gx, gy = math.floor((ORIGIN - wy) / CHUNK), math.floor((ORIGIN - wx) / CHUNK)
	local best, bd
	for dy = -1, 1 do
		for dx = -1, 1 do
			local list = Chunk(inst, gx + dx, gy + dy)
			if list then
				for _, n in ipairs(list) do
					local d = U.Dist(wx, wy, n.x, n.y)
					if not bd or d < bd then best, bd = n, d end
				end
			end
		end
	end
	return best, bd
end

-- Danger (Danger.lua): per ~67-yard square, top hostile mob level, top elite level, and
-- flags 1 = Alliance NPCs live here, 2 = Horde NPCs. Returns lvl, elite, flags.
local DSQ = TILE / 8
function N.DangerAt(inst, wx, wy)
	local t = ns.danger and ns.danger[inst]
	if not t then return 0, 0, 0 end
	local row, col = math.floor((ORIGIN - wx) / DSQ), math.floor((ORIGIN - wy) / DSQ)
	local s = t[math.floor(row / 8) * 64 + math.floor(col / 8)]
	if not s then return 0, 0, 0 end
	local j = ((row % 8) * 8 + col % 8) * 3 + 1
	return DEC[s:byte(j)] or 0, DEC[s:byte(j + 1)] or 0, DEC[s:byte(j + 2)] or 0
end

-- How much worse than open ground a spot is for you: mobs well above your level,
-- elites, and the other faction's towns (guards).
local danger = { level = 60, enemy = 0, on = false }
function N.DangerFactor(inst, wx, wy)
	if not danger.on then return 1 end
	local lvl, elite, flags = N.DangerAt(inst, wx, wy)
	local f = 1
	local over = lvl - danger.level
	if over >= 3 then f = f * math.min(4, 1 + 0.6 * (over - 2)) end
	if elite > 0 and elite >= danger.level - 2 then f = f * 3 end
	if danger.enemy > 0 and math.floor(flags / danger.enemy) % 2 == 1 then f = f * 8 end
	return f
end

-- How costly it is to cross a node's ground, per yard.
local function Weight(inst, n)
	local w = n.swim and SWIM or 1
	if n.road == nil then
		n.road = ns.Roads and #ns.Roads.Near(inst, n.x, n.y, 18, 1) > 0 or false
		n.risk = N.DangerFactor(inst, n.x, n.y)
	end
	if n.road then w = w * ROAD end
	return w * (n.risk or 1)
end
function N.ForgetRoads()
	for _, per in pairs(decoded) do for _, t in pairs(per) do if t then for _, list in pairs(t) do for _, n in ipairs(list) do n.road = nil end end end end end
end
-- Who you are, for the danger costs. on = steer around danger at all.
function N.SetDanger(on, level, faction)
	danger.on = on and true or false
	danger.level = level or 60
	danger.enemy = faction == "Horde" and 1 or faction == "Alliance" and 2 or 0
end

---------------------------------------------------------------------------
-- A* in slices. N.Start(...) begins a search; N.Step(budget) runs it; when
-- finished, N.result = { line = {x1,y1,...}, len, inst } or false (no way found).
---------------------------------------------------------------------------
local job
local Push, Pop = U.HPush, U.HPop

function N.Start(inst, sx, sy, tx, ty)
	N.ForgetRoads()
	local a = N.Nearest(inst, sx, sy)
	local b = N.Nearest(inst, tx, ty)
	if not a or not b then job = nil; return false end
	job = { inst = inst, sx = sx, sy = sy, tx = tx, ty = ty, goal = b.id, g = { [a.id] = 0 }, prev = {}, done = {}, heap = U.NewHeap(), steps = 0,
		best = a.id, bestH = U.Dist(a.x, a.y, tx, ty) }
	-- long trips: lean harder on "towards the target" so the search reaches it in time
	-- (a slightly longer way, but a real one, instead of giving up half way)
	local far = U.Dist(a.x, a.y, tx, ty)
	job.hw = far > 6000 and 2 or far > 2500 and 1.5 or ROAD
	Push(job.heap, far * job.hw, a.id)
	job.start = a.id
	return true
end

function N.Busy() return job ~= nil end
function N.Cancel() if job then Trim(job.inst) end job = nil end

local MAX_STEPS = 120000

local function PathTo(j, id)
	local ids = {}
	local v = id
	while v do table.insert(ids, 1, v); v = j.prev[v] end
	local line = { j.sx, j.sy }
	local L = LinksOf(j.inst)
	N.via = nil
	for i = 2, #ids do
		local k = L[ids[i - 1]] and L[ids[i - 1]][ids[i]]
		if k then N.via = N.via or {}; N.via[#N.via + 1] = k.name end
	end
	for _, nid in ipairs(ids) do
		local n = NodeById(j.inst, nid)
		line[#line + 1] = n.x; line[#line + 1] = n.y
	end
	line[#line + 1] = j.tx; line[#line + 1] = j.ty
	line = N.Smooth(line)
	local len = 0
	for i = 1, #line - 3, 2 do len = len + U.Dist(line[i], line[i + 1], line[i + 2], line[i + 3]) end
	return line, len
end

-- Runs up to `budget` node expansions. Returns "done", line, len  |  "part", line, len
-- (no walking way: as close as walking gets, then straight, e.g. a lift or a jump down)  |  "fail"  |  "busy".
function N.Step(budget, ms)
	local j = job
	if not j then return "fail" end
	local inst, heap, g, prev, done = j.inst, j.heap, j.g, j.prev, j.done
	local stopAt = U.Ms() + (ms or U.SEARCH_MS)
	for k = 1, budget do
		if k % 50 == 0 and U.Ms() > stopAt then break end
		if heap.n == 0 or j.steps > MAX_STEPS then
			job = nil
			if j.best and j.best ~= j.start then
				-- got close (within 40 yd) = arrived, the last bit is a short straight walk;
				-- otherwise walk as far as the ground goes and guess the rest
				local line, len = PathTo(j, j.best)
				Trim(inst)
				return j.bestH > 40 and "part" or "done", line, len
			end
			Trim(inst)
			return "fail"
		end
		j.steps = j.steps + 1
		local id = Pop(heap)
		if not done[id] then
			done[id] = true
			if id == j.goal then
				job = nil
				local line, len = PathTo(j, id)
				Trim(inst)
				return "done", line, len
			end
			local n = NodeById(inst, id)
			local h = U.Dist(n.x, n.y, j.tx, j.ty)
			if h < j.bestH then j.best, j.bestH, j.bestAt = id, h, j.steps end
			-- close, and nothing closer for a long while: the rest is a short straight walk
			if j.bestH <= 40 and j.steps - (j.bestAt or 0) > 15000 then
				job = nil
				local line, len = PathTo(j, j.best)
				Trim(inst)
				return "done", line, len
			end
			-- standing on the spot (the target's own piece of ground may be a ledge
			-- the map doesn't join up): stop looking
			if h < 12 then
				job = nil
				local line, len = PathTo(j, id)
				Trim(inst)
				return "done", line, len
			end
			local w = Weight(inst, n)
			local gn = g[id]
			for _, m in ipairs(n.e) do
				if not done[m] then
					local o = NodeById(inst, m)
					if o then
						local lk = LinksOf(inst)[id]
						lk = lk and lk[m]
						local step = lk and lk.secs * RUN or U.Dist(n.x, n.y, o.x, o.y) * (w + Weight(inst, o)) / 2
						local ng = gn + step
						if not g[m] or ng < g[m] then
							g[m], prev[m] = ng, id
							Push(heap, ng + U.Dist(o.x, o.y, j.tx, j.ty) * j.hw, m)
						end
					end
				end
			end
		end
	end
	return "busy"
end

-- The longest unbroken swim along a found way, in yards (sampled every 15 yd).
function N.LongestSwim(inst, line)
	local best, cur = 0, 0
	for i = 1, #line - 3, 2 do
		local d = U.Dist(line[i], line[i + 1], line[i + 2], line[i + 3])
		for k = 0, d - 1, 15 do
			local f = d > 0 and k / d or 0
			local n = N.Nearest(inst, line[i] + (line[i + 2] - line[i]) * f, line[i + 1] + (line[i + 3] - line[i + 1]) * f)
			if n and n.swim then cur = cur + 15; if cur > best then best = cur end else cur = 0 end
		end
	end
	return best
end
N.SEA = 300 -- a swim longer than this isn't a way on foot (open sea, fatigue)

-- Straighten the staircase that grid steps make: drop points where the way
-- barely bends, and points so close together they add nothing.
function N.Smooth(line)
	local out = { line[1], line[2] }
	local n = #line / 2
	for i = 2, n - 1 do
		local px, py = out[#out - 1], out[#out]
		local cx, cy = line[i * 2 - 1], line[i * 2]
		local nx, ny = line[i * 2 + 1], line[i * 2 + 2]
		local ax, ay, bx, by = cx - px, cy - py, nx - cx, ny - cy
		local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
		local keep = true
		if la < 1 or lb < 1 then keep = false
		else
			local cos = (ax * bx + ay * by) / (la * lb)
			if cos > 0.96 and la < 120 then keep = false end -- under ~16 degrees: straight on
		end
		if keep then out[#out + 1] = cx; out[#out + 1] = cy end
	end
	out[#out + 1] = line[#line - 1]; out[#out + 1] = line[#line]
	return out
end
