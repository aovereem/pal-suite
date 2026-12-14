-- Routes inside cities that are one big building (Undercity), from the walkable
-- floors in NavUndercity.lua (built from the game's own building files by
-- tools/terrain/build_indoor.py). Knows floors, stairs, lifts and the ways out,
-- and says where the way goes up or down.
local _, ns = ...
local U = ns.U
local I = {}
ns.Indoor = I

local CH = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+/"
local V = {}
for i = 1, #CH do V[CH:byte(i)] = i - 1 end
local DIRS = { { 0, -1 }, { 1, -1 }, { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 } }
local RUN = 7        -- yards a second on foot; a lift ride costs its seconds in yards walked
local CLIMB = 0.5    -- extra cost per yard up or down
local LOW = 20       -- below this height you're down in the city, above it up top (ruins, courtyard)
local MAX_STEPS = 150000

function I.Areas() return ns.indoor or {} end
function I.Has(map) return ns.indoor and ns.indoor[map] ~= nil end

---------------------------------------------------------------------------
-- Decoding (once, the first time a route needs it)
---------------------------------------------------------------------------
local function Load(a)
	if a.z then return a end
	local z, m, ci, cj, col0, coln = {}, {}, {}, {}, {}, {}
	local id, ny = 0, a.ny
	for i = 0, a.nx - 1 do
		local r, p = a.rows[i + 1], 1
		for j = 0, ny - 1 do
			local n = V[r:byte(p)]; p = p + 1
			if n > 0 then
				local c = i * ny + j
				col0[c], coln[c] = id + 1, n
				for _ = 1, n do
					id = id + 1
					local b1, b2, b3, b4 = r:byte(p, p + 3); p = p + 4
					z[id] = a.zmin + (V[b1] * 64 + V[b2]) * 0.25
					m[id] = V[b3] * 64 + V[b4]
					ci[id], cj[id] = i, j
				end
			end
		end
	end
	a.z, a.m, a.ci, a.cj, a.col0, a.coln, a.count = z, m, ci, cj, col0, coln, id
	a.x1, a.y1 = a.x0 + a.nx * a.cell, a.y0 + a.ny * a.cell
	-- lifts: both ends joined both ways
	a.links = {}
	for _, l in ipairs(a.lifts or {}) do
		local top, bot = I.Snap(a, l[1], l[2], l[3], 6), I.Snap(a, l[4], l[5], l[6], 6)
		if top and bot then
			a.links[top] = a.links[top] or {}; a.links[bot] = a.links[bot] or {}
			a.links[top][bot] = { secs = l[7], name = l[8], down = true }
			a.links[bot][top] = { secs = l[7], name = l[8], down = false }
		end
	end
	return a
end
I.Load = Load

function I.XY(a, id) return a.x0 + (a.ci[id] + 0.5) * a.cell, a.y0 + (a.cj[id] + 0.5) * a.cell, a.z[id] end

function I.InBox(a, x, y) return x >= a.x0 and y >= a.y0 and x <= a.x0 + a.nx * a.cell and y <= a.y0 + a.ny * a.cell end

-- Nearest floor to (x, y). want: a height, or "low" (down in the city) / "high" (up top).
function I.Snap(a, x, y, want, reach)
	Load(a)
	reach = reach or 30
	local i0, j0 = math.floor((x - a.x0) / a.cell), math.floor((y - a.y0) / a.cell)
	local r = math.ceil(reach / a.cell)
	local best, bestD
	for di = -r, r do
		for dj = -r, r do
			local c = (i0 + di) * a.ny + (j0 + dj)
			local first = (i0 + di) >= 0 and (j0 + dj) >= 0 and (j0 + dj) < a.ny and a.col0[c]
			if first then
				local h = math.sqrt(di * di + dj * dj) * a.cell
				if h <= reach then
					for id = first, first + a.coln[c] - 1 do
						local z, d = a.z[id], h
						if want == "low" then if z > LOW then d = nil end
						elseif want == "high" then if z <= LOW then d = nil end
						elseif type(want) == "number" then d = d + math.abs(z - want) * 2 end
						if d and (not bestD or d < bestD) then best, bestD = id, d end
					end
				end
			end
		end
	end
	return best, bestD
end


---------------------------------------------------------------------------
-- A* in slices, like Nav: I.Start(...) then I.Step(budget) until it's done.
---------------------------------------------------------------------------
local job
local Push, Pop = U.HPush, U.HPop

function I.Start(a, from, to)
	Load(a)
	local gx, gy = I.XY(a, to)
	job = { a = a, start = from, goal = to, gx = gx, gy = gy, g = { [from] = 0 }, prev = {}, via = {}, done = {}, heap = U.NewHeap(), steps = 0 }
	local x, y = I.XY(a, from)
	Push(job.heap, U.Dist(x, y, gx, gy), from)
end
function I.Busy() return job ~= nil end
function I.Cancel() job = nil end

-- The way found, as world points with heights, and where it goes up or down.
local function Finish(j)
	local a, ids, v = j.a, {}, j.goal
	while v do table.insert(ids, 1, v); v = j.prev[v] end
	local pts, marks = {}, {}
	for k, id in ipairs(ids) do
		local x, y, z = I.XY(a, id)
		pts[k] = { x = x, y = y, z = z, lift = j.via[id] }
	end
	-- runs of climbing: a mark where each run of stairs/ramps 3+ yd high starts.
	-- Looked at over ~6 yd of path, so gentle ramps (tiny steps between points) count too.
	local function ahead(k, W)
		local d, e = 0, k
		while e < #pts and not pts[e + 1].lift and d < W do
			d = d + U.Dist(pts[e].x, pts[e].y, pts[e + 1].x, pts[e + 1].y); e = e + 1
		end
		return e, d
	end
	local k = 1
	while k < #pts do
		local p = pts[k + 1]
		if p.lift then
			marks[#marks + 1] = { x = pts[k].x, y = pts[k].y, at = k, kind = "lift", up = not p.lift.down, name = p.lift.name,
				dz = p.z - pts[k].z }
			k = k + 1
		else
			local e = ahead(k, 6)
			local dz = pts[e].z - pts[k].z
			if math.abs(dz) >= 1 then
				local sign, s0, k2 = dz > 0 and 1 or -1, k, k
				-- keep going while the next ~6 yd still climb (or drop) at least half a yard
				while k2 < #pts and not pts[k2 + 1].lift do
					local e2 = ahead(k2, 6)
					if (pts[e2].z - pts[k2].z) * sign < 0.5 then break end
					k2 = k2 + 1
				end
				-- the run ends at its highest (or lowest) point
				local last, best = k2, pts[k2].z * sign
				local e2 = ahead(k2, 6)
				for i = k2, e2 do if pts[i].z * sign > best then best, last = pts[i].z * sign, i end end
				local total = pts[last].z - pts[s0].z
				if math.abs(total) >= 3 then
					local len = 0
					for i = s0, last - 1 do len = len + U.Dist(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y) end
					marks[#marks + 1] = { x = pts[s0].x, y = pts[s0].y, at = s0, kind = sign > 0 and "up" or "down", dz = total,
						ramp = len > 0 and math.abs(total) / len < 0.35 }
				end
				k = math.max(last, k + 1)
			else
				k = k + 1
			end
		end
	end
	return pts, marks
end

-- "done", pts, marks | "fail" | "busy"
function I.Step(budget, ms)
	local j = job
	if not j then return "fail" end
	local a, heap, g, prev, done = j.a, j.heap, j.g, j.prev, j.done
	local stopAt = U.Ms() + (ms or U.SEARCH_MS)
	for k = 1, budget do
		if k % 50 == 0 and U.Ms() > stopAt then break end
		if heap.n == 0 or j.steps > MAX_STEPS then job = nil return "fail" end
		j.steps = j.steps + 1
		local id = Pop(heap)
		if not done[id] then
			done[id] = true
			if id == j.goal then
				job = nil
				return "done", Finish(j)
			end
			local gn = g[id]
			-- the 8 neighbours on the nearest floor, then any lift (no closures: this runs ~100k times)
			local mk, i0, j0, z0 = a.m[id], a.ci[id], a.cj[id], a.z[id]
			for d = 1, 8 do
				if math.floor(mk / 2 ^ (d - 1)) % 2 == 1 then
					local ii, jj = i0 + DIRS[d][1], j0 + DIRS[d][2]
					local first = a.col0[ii * a.ny + jj]
					if first then
						local o, bd = first, math.abs(a.z[first] - z0)
						for q = first + 1, first + a.coln[ii * a.ny + jj] - 1 do
							local dd = math.abs(a.z[q] - z0)
							if dd < bd then o, bd = q, dd end
						end
						if not done[o] then
							local ng = gn + ((d % 2 == 0) and a.cell * 1.414 or a.cell) + bd * CLIMB
							if not g[o] or ng < g[o] then
								g[o], prev[o], j.via[o] = ng, id, nil
								local x, y = a.x0 + (ii + 0.5) * a.cell, a.y0 + (jj + 0.5) * a.cell
								Push(heap, ng + U.Dist(x, y, j.gx, j.gy), o)
							end
						end
					end
				end
			end
			local L = a.links[id]
			if L then
				for o, k in pairs(L) do
					if not done[o] then
						local ng = gn + k.secs * RUN
						if not g[o] or ng < g[o] then
							g[o], prev[o], j.via[o] = ng, id, k
							local x, y = I.XY(a, o)
							Push(heap, ng + U.Dist(x, y, j.gx, j.gy), o)
						end
					end
				end
			end
		end
	end
	return "busy"
end

-- Line for the map: drop grid zig-zags but keep every point where the way goes up or down.
function I.Line(pts, marks)
	local cut = {}
	for _, mk in ipairs(marks) do cut[mk.at] = true; cut[mk.at + 1] = true end
	local line, piece = {}, {}
	local function add(seg)
		for n = (#line > 0 and 3 or 1), #seg do line[#line + 1] = seg[n] end
	end
	for k, p in ipairs(pts) do
		piece[#piece + 1] = p.x; piece[#piece + 1] = p.y
		if (cut[k] and k > 1) or k == #pts then
			add(#piece >= 6 and ns.Nav and ns.Nav.Smooth and ns.Nav.Smooth(piece) or piece)
			piece = { p.x, p.y }
		end
	end
	if #line < 4 and #pts > 0 then line = { pts[1].x, pts[1].y, pts[#pts].x, pts[#pts].y } end
	return line
end

-- Words for a mark ("Stairs up 6 yd", "Take the Undervator down").
function I.Say(mk)
	if mk.kind == "lift" then return ("Take the %s %s"):format(mk.name or "lift", mk.up and "up" or "down") end
	return ("%s %s (%d yd)"):format(mk.ramp and "Ramp" or "Stairs", mk.kind, math.floor(math.abs(mk.dz) + 0.5))
end

---------------------------------------------------------------------------
-- Which building a route touches. Returns the area and what to do:
-- plan.kind = "inside" (route on the floors from s to g),
--             "toDoor" (walk outside to door d first),
-- plus .door for "inside" routes that end at a way out.
---------------------------------------------------------------------------
function I.Plan(inst, px, py, here, tx, ty, tmap)
	for map, a in pairs(I.Areas()) do
		if a.inst == inst then
			local pIn = here == map
			-- a spot with no map (a dock, a learned place) counts as down in the city only if you're down there too
			local tIn = I.InBox(a, tx, ty) and (tmap == map or (tmap == nil and pIn))
			if pIn or tIn then
				Load(a)
				local s
				if pIn then s = I.Snap(a, px, py, "low", 40)
				elseif I.InBox(a, px, py) then s = I.Snap(a, px, py, "high", 25) end
				-- the best way in or out for this trip
				local door, dd
				for _, d in ipairs(a.doors or {}) do
					local c = pIn and U.Dist(d[1], d[2], tx, ty) or (U.Dist(px, py, d[1], d[2]) + U.Dist(d[1], d[2], tx, ty))
					if not dd or c < dd then door, dd = d, c end
				end
				if not s then
					if door then return a, { kind = "toDoor", x = door[1], y = door[2], name = a.name } end
					return nil
				end
				local g
				if tIn then g = I.Snap(a, tx, ty, "low", 40) end
				local out
				if not g and door then g = I.Snap(a, door[1], door[2], door[3], 6); out = door end
				if not g then return nil end
				return a, { kind = "inside", s = s, g = g, out = out, name = a.name }
			end
		end
	end
	return nil
end
