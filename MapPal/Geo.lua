-- Map and world positions. Pins are kept as (map, x, y) like the map shows them;
-- distances and routes work in world yards, where every zone of a continent
-- shares one grid. In dungeons the game hides positions, so everything here
-- returns nil there and MapPal simply shows nothing.
local _, ns = ...
local G = {}
ns.Geo = G

local function Vec(x, y)
	if CreateVector2D then return CreateVector2D(x, y) end
	return { x = x, y = y, GetXY = function(v) return v.x, v.y end }
end
local function XY(v)
	if type(v) ~= "table" then return nil end
	if type(v.GetXY) == "function" then return v:GetXY() end
	return v.x, v.y
end

-- (map, 0..1, 0..1) -> instance, world x, world y
local worldCache = {}
-- nocache: for points that keep changing (the player), so the cache can't grow.
function G.World(mapID, x, y, nocache)
	if not (mapID and x and y and C_Map and C_Map.GetWorldPosFromMapPos) then return nil end
	local key = mapID * 1e8 + math.floor(x * 1e4) * 1e4 + math.floor(y * 1e4)
	local c = not nocache and worldCache[key]
	if c then return c[1], c[2], c[3] end
	local ok, inst, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, Vec(x, y))
	if not ok or not inst or not pos then return nil end
	local wx, wy = XY(pos)
	if not wx then return nil end
	if not nocache then worldCache[key] = { inst, wx, wy } end
	return inst, wx, wy
end

-- world -> (0..1, 0..1) on the given map. Worked out from the map's own
-- corners (GetWorldPosFromMapPos), because the reverse call
-- (GetMapPosFromWorldPos with a chosen map) gave nothing on Forever.
local frames = {}
-- Three points near the middle of the map, not its corners: on a continent map
-- the corners are open sea, where the game's answer isn't on the same grid.
local function Frame(mapID)
	local f = frames[mapID]
	if f ~= nil then return f end
	local i0, x0, y0 = G.World(mapID, 0.45, 0.45)
	local i1, x1, y1 = G.World(mapID, 0.55, 0.45)
	local i2, x2, y2 = G.World(mapID, 0.45, 0.55)
	f = false
	if i0 and i0 == i1 and i0 == i2 then
		-- per whole map width/height
		local ax, ay, bx, by = (x1 - x0) * 10, (y1 - y0) * 10, (x2 - x0) * 10, (y2 - y0) * 10
		local det = ax * by - ay * bx
		if det ~= 0 then
			-- world position of the map's (0, 0)
			f = { inst = i0, x0 = x0 - 0.45 * ax - 0.45 * bx, y0 = y0 - 0.45 * ay - 0.45 * by, ax = ax, ay = ay, bx = bx, by = by, det = det }
			-- check against a fourth point; if the map isn't one flat grid, draw nothing rather than nonsense
			local i3, x3, y3 = G.World(mapID, 0.35, 0.6)
			local px, py = f.x0 + 0.35 * ax + 0.6 * bx, f.y0 + 0.35 * ay + 0.6 * by
			local size = math.sqrt(ax * ax + ay * ay)
			if i3 ~= i0 or math.sqrt((x3 - px) ^ 2 + (y3 - py) ^ 2) > size * 0.02 then f = false end
		end
	end
	frames[mapID] = f
	return f
end
function G.MapPos(inst, wx, wy, mapID)
	if not (inst and wx and mapID) then return nil end
	local f = Frame(mapID)
	if not f or f.inst ~= inst then return nil end
	local dx, dy = wx - f.x0, wy - f.y0
	return (dx * f.by - dy * f.bx) / f.det, (f.ax * dy - f.ay * dx) / f.det
end

-- Where the player stands: instance, world x, y, plus map and map x, y.
function G.Player()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
	local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	if not ok or not mapID then return nil end
	local ok2, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
	if not ok2 or not pos then return nil end
	local mx, my = XY(pos)
	if not mx or (issecretvalue and (issecretvalue(mx) or issecretvalue(my))) then return nil end
	if mx == 0 and my == 0 then return nil end
	local inst, wx, wy = G.World(mapID, mx, my, true)
	if not inst then return nil end
	return inst, wx, wy, mapID, mx, my
end

-- Which way is east and north in world numbers (worked out from a map, not assumed).
local basis = {}
function G.Basis(mapID)
	local b = basis[mapID]
	if b then return b end
	local i0, x0, y0 = G.World(mapID, 0.45, 0.45)
	local i1, x1, y1 = G.World(mapID, 0.55, 0.45)
	local i2, x2, y2 = G.World(mapID, 0.45, 0.55)
	if not (i0 and i1 and i2) then return nil end
	local ex, ey = x1 - x0, y1 - y0
	local sx, sy = x2 - x0, y2 - y0
	local el, sl = math.sqrt(ex * ex + ey * ey), math.sqrt(sx * sx + sy * sy)
	if el == 0 or sl == 0 then return nil end
	b = { ex = ex / el, ey = ey / el, nx = -sx / sl, ny = -sy / sl, w = el * 10, h = sl * 10 }
	basis[mapID] = b
	return b
end

-- A world step (dx, dy) as yards east and north.
function G.EastNorth(b, dx, dy)
	return dx * b.ex + dy * b.ey, dx * b.nx + dy * b.ny
end

-- The zone (or city) map a map belongs to: caves and districts are children.
function G.ZoneOf(mapID)
	if not (C_Map and C_Map.GetMapInfo) then return mapID end
	local info = C_Map.GetMapInfo(mapID)
	local guard = 0
	while info and info.mapType and info.mapType > 3 and info.parentMapID and info.parentMapID > 0 and guard < 5 do
		info = C_Map.GetMapInfo(info.parentMapID); guard = guard + 1
	end
	return info and info.mapID or mapID
end

function G.MapName(mapID)
	local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
	return info and info.name or ("map " .. tostring(mapID))
end
