-- Roads MapPal learns as you travel. While you walk or ride, your trail is
-- saved as points about 25 yards apart; coming near an old trail joins it, so
-- trails grow into a network. Routes then follow that network: a short
-- straight walk onto the nearest trail, along trails, and a short walk off.
-- Saved per continent and shared by all your characters.
local _, ns = ...
local U = ns.U
local R = {}
ns.Roads = R

local STEP = 25      -- yards between saved points
local MERGE = 14     -- this close to an old point = the same spot
local JUMP = 150     -- a bigger jump between checks = teleport/hearth, not a trail
local CELL = 50
local REACH = 300    -- how far off a trail a route may start or end

local store       -- MapPalDB.roads
local grids = {}  -- [inst] = { [cellKey] = { ids } }
R.version = 0

local function Net(inst, make)
	local n = store[inst]
	if not n and make then
		n = { x = {}, y = {}, e = {} }
		store[inst] = n
	end
	return n
end

local function Key(cx, cy) return cx * 100000 + cy end

local function AddToGrid(inst, id, x, y)
	local g = grids[inst]
	if not g then g = {}; grids[inst] = g end
	local k = Key(math.floor(x / CELL), math.floor(y / CELL))
	local cell = g[k]
	if not cell then cell = {}; g[k] = cell end
	cell[#cell + 1] = id
end

function R.Init(db)
	db.roads = db.roads or {}
	store = db.roads
	grids = {}
	for inst, n in pairs(store) do
		for i = 1, #n.x do AddToGrid(inst, i, n.x[i], n.y[i]) end
	end
end

-- Points within r yards of (x, y), nearest first: { {id, dist}, ... }
function R.Near(inst, x, y, r, limit)
	local n, g = Net(inst), grids[inst]
	if not n or not g then return {} end
	local out = {}
	local span = math.ceil(r / CELL)
	local cx, cy = math.floor(x / CELL), math.floor(y / CELL)
	for i = cx - span, cx + span do
		for j = cy - span, cy + span do
			local cell = g[Key(i, j)]
			if cell then
				for _, id in ipairs(cell) do
					local d = U.Dist(x, y, n.x[id], n.y[id])
					if d <= r then out[#out + 1] = { id, d } end
				end
			end
		end
	end
	table.sort(out, function(a, b) return a[2] < b[2] end)
	if limit then for i = #out, limit + 1, -1 do out[i] = nil end end
	return out
end

local function Nearest(inst, x, y, r, except)
	for _, p in ipairs(R.Near(inst, x, y, r)) do
		if p[1] ~= except then return p[1] end
	end
end

local function AddPoint(inst, x, y)
	local n = Net(inst, true)
	local id = #n.x + 1
	n.x[id], n.y[id], n.e[id] = math.floor(x * 10 + 0.5) / 10, math.floor(y * 10 + 0.5) / 10, {}
	AddToGrid(inst, id, n.x[id], n.y[id])
	return id
end

local importing = false
local function Link(inst, a, b)
	if a == b then return end
	local n = Net(inst)
	for _, v in ipairs(n.e[a]) do if v == b then return end end
	table.insert(n.e[a], b)
	table.insert(n.e[b], a)
	R.version = R.version + 1
	if not importing and R.OnNewLink then R.OnNewLink(inst, n.x[a], n.y[a], n.x[b], n.y[b]) end
end

-- A stretch of road someone else walked (guild sharing). Joins your own points when close.
function R.AddSegment(inst, ax, ay, bx, by)
	if not store then return end
	if U.Dist(ax, ay, bx, by) > JUMP then return end
	local a = Nearest(inst, ax, ay, MERGE) or AddPoint(inst, ax, ay)
	local b = Nearest(inst, bx, by, MERGE, a) or AddPoint(inst, bx, by)
	importing = true
	Link(inst, a, b)
	importing = false
end

-- Every stretch you know, for sharing: calls f(inst, ax, ay, bx, by) once per link.
function R.EachLink(f)
	for inst, n in pairs(store or {}) do
		for a = 1, #n.x do
			for _, b in ipairs(n.e[a]) do if b > a then f(inst, n.x[a], n.y[a], n.x[b], n.y[b]) end end
		end
	end
end

-- The trail being walked right now.
local cur = { inst = nil, id = nil, lx = nil, ly = nil }

function R.Break() cur.inst, cur.id, cur.lx, cur.ly = nil, nil, nil, nil end

-- Called a couple of times a second with where the player is.
function R.Record(inst, x, y)
	if not store then return end
	if cur.inst ~= inst or not cur.lx then
		cur.inst, cur.lx, cur.ly = inst, x, y
		cur.id = Nearest(inst, x, y, MERGE)
		return
	end
	local moved = U.Dist(x, y, cur.lx, cur.ly)
	if moved > JUMP then
		R.Break(); return R.Record(inst, x, y)
	end
	cur.lx, cur.ly = x, y
	local n = Net(inst)
	if cur.id and n and U.Dist(x, y, n.x[cur.id], n.y[cur.id]) < STEP then return end
	local snap = Nearest(inst, x, y, MERGE, cur.id)
	if not cur.id then
		-- first point of a new trail: where we started, then here
		cur.id = snap or AddPoint(inst, x, y)
		return
	end
	local id = snap or AddPoint(inst, x, y)
	Link(inst, cur.id, id)
	cur.id = id
end

function R.Count(inst)
	local n = inst and store and store[inst]
	if inst then return n and #n.x or 0 end
	local t = 0
	for _, v in pairs(store or {}) do t = t + #v.x end
	return t
end

function R.Clear()
	for k in pairs(store) do store[k] = nil end
	grids = {}
	R.Break()
	R.version = R.version + 1
end

function R.Points(inst) return Net(inst) end

---------------------------------------------------------------------------
-- Route: shortest way from start to target, using trails where they help.
-- Returns length, { x1, y1, x2, y2, ... } (world), usedTrails
---------------------------------------------------------------------------
local function Push(h, item)
	h[#h + 1] = item
	local i = #h
	while i > 1 do
		local p = math.floor(i / 2)
		if h[p][1] <= h[i][1] then break end
		h[p], h[i] = h[i], h[p]; i = p
	end
end
local function Pop(h)
	local top = h[1]
	local last = table.remove(h)
	if #h > 0 then
		h[1] = last
		local i = 1
		while true do
			local l, r, s = i * 2, i * 2 + 1, i
			if h[l] and h[l][1] < h[s][1] then s = l end
			if h[r] and h[r][1] < h[s][1] then s = r end
			if s == i then break end
			h[s], h[i] = h[i], h[s]; i = s
		end
	end
	return top
end

function R.Route(inst, sx, sy, tx, ty)
	local direct = U.Dist(sx, sy, tx, ty)
	local n = Net(inst)
	if not n or #n.x < 2 then return nil end
	local entries = R.Near(inst, sx, sy, REACH, 12)
	local exits = R.Near(inst, tx, ty, REACH, 12)
	if #entries == 0 or #exits == 0 then return nil end
	local exitD = {}
	for _, p in ipairs(exits) do exitD[p[1]] = p[2] end
	local dist, prev, done = {}, {}, {}
	local heap = {}
	for _, p in ipairs(entries) do
		dist[p[1]] = p[2]
		Push(heap, { p[2] + U.Dist(n.x[p[1]], n.y[p[1]], tx, ty), p[1] })
	end
	local best, bestEnd = math.huge, nil
	local steps = 0
	while #heap > 0 and steps < 40000 do
		steps = steps + 1
		local top = Pop(heap)
		local f, v = top[1], top[2]
		if f >= best then break end
		if not done[v] then
			done[v] = true
			local dv = dist[v]
			if exitD[v] and dv + exitD[v] < best then best, bestEnd = dv + exitD[v], v end
			local vx, vy = n.x[v], n.y[v]
			for _, w in ipairs(n.e[v]) do
				if not done[w] then
					local nd = dv + U.Dist(vx, vy, n.x[w], n.y[w])
					if not dist[w] or nd < dist[w] then
						dist[w], prev[w] = nd, v
						Push(heap, { nd + U.Dist(n.x[w], n.y[w], tx, ty), w })
					end
				end
			end
		end
	end
	if not bestEnd then return nil end
	local ids = {}
	local v = bestEnd
	while v do table.insert(ids, 1, v); v = prev[v] end
	if #ids < 2 then return nil end -- touching one point isn't following a trail
	local line = { sx, sy }
	for _, id in ipairs(ids) do line[#line + 1] = n.x[id]; line[#line + 1] = n.y[id] end
	line[#line + 1] = tx; line[#line + 1] = ty
	return best, line, direct
end
