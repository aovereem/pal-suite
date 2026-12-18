-- Farming spots: where to kill a kind of mob, or the mobs that drop an item,
-- picked by how soon you'd have what you need (the trip there + the farming,
-- from how many spawn close together and how often they drop it). Alt+click a
-- "Farm 20 Small Egg" or "Kill 10 boars" task in NotePal (or an item in your
-- bags): MapPal loops you round the spawns there and marks every spawn of
-- those mobs on the world map, the chosen spot ringed.
-- Spawns: Mobs.lua (open world). Who drops what and how often: DropPal (if installed).
local _, ns = ...
local U = ns.U
local F = {}
ns.Farm = F

local AREAS = { 120, 250, 450 } -- yards: a farming spot can be this wide (sparse mobs need a wider sweep)
local CELL = 150          -- grid for neighbour lookups
local RESPAWN = 300       -- seconds a mob takes to come back, roughly
local KILL_SECS = 25      -- fighting and looting one
local MAX_CANDS = 1500
local MAX_STOPS = 15
local MAX_DOTS = 1500
local DEFAULT_NEED = 10   -- when nothing says how many
local CONTINENT = { [0] = 1415, [1] = 1414 }
F.ICON_KILL = "Interface\\Icons\\Ability_DualWield"

local function DB() return ns.db end
local function Lower(s) return s and s:lower() or "" end
local function Trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

---------------------------------------------------------------------------
-- Spawn data
---------------------------------------------------------------------------
local decoded = {}   -- npc -> { name, min, max, [inst] = { x, y, x, y ... } }
function F.Mob(npc)
	local d = decoded[npc]
	if d ~= nil then return d or nil end
	d = false
	for inst, list in pairs(ns.mobs or {}) do
		local raw = list[npc]
		if raw then
			local name, mn, mx, pts = raw:match("^([^|]*)|(%d+)|(%d+)|(.*)$")
			if name then
				d = d or { name = name, min = tonumber(mn), max = tonumber(mx) }
				local t = {}
				for v in pts:gmatch("[^,]+") do t[#t + 1] = tonumber(v) end
				d[inst] = t
			end
		end
	end
	decoded[npc] = d
	return d or nil
end

local byName
local function Names()
	if byName then return byName end
	byName = {}
	for _, list in pairs(ns.mobs or {}) do
		for npc, raw in pairs(list) do
			local n = Lower(raw:match("^([^|]*)"))
			byName[n] = byName[n] or {}
			local have = false
			for _, e in ipairs(byName[n]) do if e == npc then have = true end end
			if not have then table.insert(byName[n], npc) end
		end
	end
	return byName
end

-- forget decoded data (tests, data swaps)
function F.Reset() byName = nil; decoded = {} end

-- "boars" -> boar, "wolves" -> wolf, "harpies" -> harpy
local function Forms(q)
	local out = { q }
	local function Add(s) if s and #s > 1 then out[#out + 1] = s end end
	if q:find("ies$") then Add(q:sub(1, -4) .. "y") end
	if q:find("ves$") then Add(q:sub(1, -4) .. "f"); Add(q:sub(1, -4) .. "fe") end
	if q:find("men$") then Add(q:sub(1, -4) .. "man") end
	if q:find("es$") then Add(q:sub(1, -3)) end
	if q:find("s$") then Add(q:sub(1, -2)) end
	return out
end

-- Creatures by what you typed: the exact name first, else every mob whose
-- name ends in it ("boar" -> Mottled Boar, Bristleback Boar...).
function F.MobsNamed(text)
	local q = Lower(Trim(text)):gsub("^the%s+", "")
	if #q < 3 then return {} end
	local names = Names()
	for _, f in ipairs(Forms(q)) do
		if names[f] then return names[f] end
	end
	local out = {}
	for _, f in ipairs(Forms(q)) do
		for n, ids in pairs(names) do
			if n:sub(-#f - 1) == " " .. f then
				for _, id in ipairs(ids) do out[#out + 1] = id end
			end
		end
		if #out > 0 then break end
	end
	table.sort(out)
	return out
end

local function DropPal() return type(DropPalAPI) == "table" and type(DropPalAPI.DroppedBy) == "function" and DropPalAPI end

-- Mobs that drop an item and spawn in the open world: { { npc, w (0-1), name } } best first.
function F.Droppers(itemID)
	local api = DropPal()
	itemID = tonumber(itemID)
	if not (api and itemID) then return {} end
	local ok, list = pcall(api.DroppedBy, itemID)
	local out = {}
	for _, e in ipairs(ok and type(list) == "table" and list or {}) do
		local npc, pct = tonumber(e.npc or e.id), tonumber(e.pct)
		local m = npc and pct and pct > 0 and F.Mob(npc)
		if m then out[#out + 1] = { npc = npc, w = math.min(1, pct / 100), name = m.name } end
	end
	return out
end

function F.CanItem(itemID) return #F.Droppers(itemID) > 0 end

local function ItemName(id)
	local n = U.ItemInfo(id)
	if n then return n end
	local api = DropPal()
	if api and type(api.ItemName) == "function" then
		local ok, s = pcall(api.ItemName, id)
		if ok and s then return s end
	end
	return "item " .. tostring(id)
end

---------------------------------------------------------------------------
-- Picking the spot
---------------------------------------------------------------------------
-- sources = { { npc, w } }. Returns spots { inst, x, y, n, w, kpm, rate, farm, travel, secs, kinds = { npc = count } }
-- best first, or {} when none spawn anywhere.
function F.Plan(sources, need)
	need = math.max(1, tonumber(need) or DEFAULT_NEED)
	local inst, px, py = ns.Geo.Player()
	local lvl = UnitLevel and UnitLevel("player") or 60
	if U.Secret(lvl) then lvl = 60 end
	local per = {}   -- inst -> points { x, y, w, npc }
	local function Collect(skipHard)
		per = { [0] = {}, [1] = {} }
		local any = false
		for _, s in ipairs(sources) do
			local m = F.Mob(s.npc)
			if m and not (skipHard and (m.min or 1) > lvl + 4) then
				for i = 0, 1 do
					local t = m[i]
					for k = 1, t and #t - 1 or 0, 2 do
						local danger = ns.Nav and ns.Nav.DangerFactor and ns.Nav.DangerFactor(i, t[k], t[k + 1]) or 1
						if not (skipHard and danger >= 3) then
							per[i][#per[i] + 1] = { x = t[k], y = t[k + 1], w = s.w, npc = s.npc }
							any = true
						end
					end
				end
			end
		end
		return any
	end
	if not Collect(true) then Collect(false) end
	local speed = ns.Travel and ns.Travel.Speed and ns.Travel.Speed() or 7
	local spots = {}
	for i = 0, 1 do
		local pts = per[i]
		if #pts > 0 then
			-- a grid so each spot only looks at its neighbours
			local grid = {}
			for _, p in ipairs(pts) do
				local k = math.floor(p.x / CELL) .. ":" .. math.floor(p.y / CELL)
				grid[k] = grid[k] or {}
				table.insert(grid[k], p)
			end
			-- spots: every spawn as a middle (the nearest ones when there are lots)
			local cands = pts
			if #pts > MAX_CANDS then
				cands = {}
				for k, p in ipairs(pts) do cands[k] = p end
				if i == inst then
					table.sort(cands, function(a, b) return U.Dist(px, py, a.x, a.y) < U.Dist(px, py, b.x, b.y) end)
				end
				for k = #cands, MAX_CANDS + 1, -1 do cands[k] = nil end
			end
			local reach = math.ceil(AREAS[#AREAS] / CELL)
			for _, c in ipairs(cands) do
				local acc = {}
				for a = 1, #AREAS do acc[a] = { n = 0, w = 0, x = 0, y = 0, kinds = {} } end
				local gx, gy = math.floor(c.x / CELL), math.floor(c.y / CELL)
				for ax = gx - reach, gx + reach do
					for ay = gy - reach, gy + reach do
						for _, p in ipairs(grid[ax .. ":" .. ay] or {}) do
							local d = U.Dist(c.x, c.y, p.x, p.y)
							for a = 1, #AREAS do
								if d <= AREAS[a] then
									local t = acc[a]
									t.n = t.n + 1; t.w = t.w + p.w; t.x = t.x + p.x; t.y = t.y + p.y
									t.kinds[p.npc] = (t.kinds[p.npc] or 0) + 1
								end
							end
						end
					end
				end
				-- the width that gets it soonest: more mobs, but more walking between them
				local best
				for a = 1, #AREAS do
					local t = acc[a]
					if t.n > 0 then
						local r = AREAS[a]
						local gap = math.sqrt(math.pi * r * r / t.n)            -- yards between mobs
						local kpm = math.min(60 / (KILL_SECS + gap / speed), t.n * 60 / RESPAWN)
						local rate = kpm * t.w / t.n                            -- drops a minute
						local s = { inst = i, x = t.x / t.n, y = t.y / t.n, r = r, n = t.n, w = t.w / t.n, kpm = kpm, rate = rate,
							farm = need / rate * 60, kinds = t.kinds }
						if not best or s.farm < best.farm then best = s end
					end
				end
				if best then
					if i == inst then
						best.yards = U.Dist(px, py, best.x, best.y)
						best.travel = best.yards * 1.25 / speed
					end
					best.secs = best.farm + (best.travel or 0)
					spots[#spots + 1] = best
				end
			end
		end
	end
	-- the real trip (flights, zeppelins) for the best few
	table.sort(spots, function(a, b)
		if (a.travel ~= nil) ~= (b.travel ~= nil) then return a.travel ~= nil end
		return a.secs < b.secs
	end)
	if inst and ns.Travel and ns.Travel.Plan then
		local here, away = 0, 0
		for _, s in ipairs(spots) do
			local mine = s.inst == inst
			if (mine and here < 5) or (not mine and away < 3) then
				local ok, plan = pcall(ns.Travel.Plan, { inst = inst, x = px, y = py }, { inst = s.inst, x = s.x, y = s.y })
				if ok and plan and plan.secs then
					s.travel, s.legs = plan.secs, plan.legs
					s.secs = s.farm + s.travel
				end
				if mine then here = here + 1 else away = away + 1 end
			end
		end
	end
	table.sort(spots, function(a, b)
		if (a.travel ~= nil) ~= (b.travel ~= nil) then return a.travel ~= nil end
		return a.secs < b.secs
	end)
	-- drop near-copies of a spot already listed; a few here, a few elsewhere
	local out, here, away = {}, 0, 0
	for _, s in ipairs(spots) do
		local dup = false
		for _, o in ipairs(out) do
			if o.inst == s.inst and U.Dist(o.x, o.y, s.x, s.y) < math.max(o.r, s.r) * 2 then dup = true break end
		end
		local mine = s.travel ~= nil
		if not dup and ((mine and here < 6) or (not mine and away < 3)) then
			out[#out + 1] = s
			if mine then here = here + 1 else away = away + 1 end
		end
	end
	return out
end

-- The map a world spot is on: its zone, else the continent. -> mapID, x, y (0-1), zone name
function F.Where(inst, wx, wy)
	local cont = CONTINENT[inst]
	local cx, cy
	if cont then cx, cy = ns.Geo.MapPos(inst, wx, wy, cont) end
	if cx and C_Map and C_Map.GetMapInfoAtPosition then
		local ok, info = pcall(C_Map.GetMapInfoAtPosition, cont, cx, cy)
		if ok and type(info) == "table" and info.mapID then
			local zx, zy = ns.Geo.MapPos(inst, wx, wy, info.mapID)
			if zx and zx >= 0 and zx <= 1 and zy >= 0 and zy <= 1 then return info.mapID, zx, zy, info.name end
		end
	end
	local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local hx, hy
	if here then hx, hy = ns.Geo.MapPos(inst, wx, wy, here) end
	if hx and hx >= 0 and hx <= 1 and hy >= 0 and hy <= 1 then return here, hx, hy, ns.Geo.MapName(ns.Geo.ZoneOf(here)) end
	if cx then return cont, cx, cy, ns.Geo.MapName(cont) end
end

local function Mins(secs)
	if secs < 90 then return "a minute" end
	if secs < 3600 then return ("%d min"):format(math.floor(secs / 60 + 0.5)) end
	return ("%.1f h"):format(secs / 3600)
end
F.Mins = Mins

-- "Taloned Swoop, Wiry Swoop" for a spot, most common first
local function Kinds(s)
	local list = {}
	for npc, c in pairs(s.kinds) do list[#list + 1] = { npc = npc, c = c } end
	table.sort(list, function(a, b) return a.c > b.c end)
	local names, seen = {}, {}
	for _, e in ipairs(list) do
		local m = F.Mob(e.npc)
		if m and not seen[m.name] then seen[m.name] = true; names[#names + 1] = m.name end
		if #names >= 2 then break end
	end
	return table.concat(names, ", ")
end
F.Kinds = Kinds

-- One line for a spot: "Taloned Swoop in Mulgore (2 min away, about 15 min to farm)"
function F.Say(s)
	if not s then return "" end
	local _, _, _, zone = F.Where(s.inst, s.x, s.y)
	local away = s.travel and (s.travel < 30 and "you're there" or (Mins(s.travel) .. " away")) or "another continent"
	return ("%s in %s (%s, about %s to farm)"):format(Kinds(s), zone or "?", away, Mins(s.farm))
end

---------------------------------------------------------------------------
-- Going there
---------------------------------------------------------------------------
local function Fail(msg)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg, 1, 0.82, 0) end
	U.Print(msg)
	return false
end

-- The loop round the spawns at a spot, nearest first.
local function Stops(spot, sources, icon)
	local want = {}
	for _, s in ipairs(sources) do want[s.npc] = true end
	local list = {}
	for npc in pairs(want) do
		local m = F.Mob(npc)
		local t = m and m[spot.inst]
		for k = 1, t and #t - 1 or 0, 2 do
			local d = U.Dist(spot.x, spot.y, t[k], t[k + 1])
			if d <= spot.r * 1.1 then list[#list + 1] = { x = t[k], y = t[k + 1], d = d, name = m.name } end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	for k = #list, MAX_STOPS + 1, -1 do list[k] = nil end
	local inst, px, py = ns.Geo.Player()
	if inst ~= spot.inst then px, py = spot.x, spot.y end
	local order = ns.GatherRun and ns.GatherRun.Order(list, px, py) or list
	local stops = {}
	for _, e in ipairs(order) do
		local mapID, mx, my = F.Where(spot.inst, e.x, e.y)
		if mapID then stops[#stops + 1] = { name = e.name, mapID = mapID, x = mx * 100, y = my * 100, icon = icon } end
	end
	return stops
end

-- sources = { { npc, w } }, what = "Small Egg"; goal = item count to stop at (optional)
function F.Start(sources, need, what, opts)
	opts = opts or {}
	if #sources == 0 then return Fail(("MapPal doesn't know where %s spawns."):format(what)) end
	local spots = F.Plan(sources, need)
	local best = spots[1]
	if not best then return Fail(("MapPal doesn't know where %s spawns."):format(what)) end
	local stops = Stops(best, sources, opts.icon or F.ICON_KILL)
	if #stops == 0 then return Fail(("Can't place %s on the map from here."):format(what)) end
	local srcs = {}
	for _, s in ipairs(sources) do srcs[#srcs + 1] = { npc = s.npc, w = s.w } end
	DB().farm = { sources = srcs, inst = best.inst, x = best.x, y = best.y, r = best.r, what = what, itemID = opts.itemID, goal = opts.goal }
	ns.Trip.StartStops(stops, "Farm " .. what, true, "farm")
	U.Print(("Best place for %s: %s."):format(what, F.Say(best)))
	-- the best drop rate somewhere else, so you know why it wasn't picked
	local top
	for _, s in ipairs(spots) do if not top or s.w > top.w + 0.05 then top = s end end
	if top and top ~= best and top.w > best.w + 0.05 then
		local _, _, _, zone = F.Where(top.inst, top.x, top.y)
		U.Print(("Drops more often in %s (%d%% vs %d%%), but that's %s."):format(zone or "?", math.floor(top.w * 100 + 0.5),
			math.floor(best.w * 100 + 0.5), top.travel and (Mins(top.secs) .. " all told") or "on another continent"))
	end
	if ns.Redraw then ns.Redraw() end
	return true
end

function F.GoItem(itemID, need, have)
	itemID = tonumber(itemID)
	local name = ItemName(itemID)
	local src = F.Droppers(itemID)
	if #src == 0 then
		return Fail(DropPal() and ("No mob in the open world is known to drop %s."):format(name) or "Finding who drops an item needs DropPal.")
	end
	local count = have or (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID)) or (GetItemCount and GetItemCount(itemID)) or 0
	if U.Secret(count) then count = 0 end
	local left = need and math.max(1, need - count) or DEFAULT_NEED
	local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(itemID)
	return F.Start(src, left, name, { itemID = itemID, goal = need, icon = icon })
end

function F.GoMob(text, need)
	local ids = F.MobsNamed(text)
	local src = {}
	for _, id in ipairs(ids) do src[#src + 1] = { npc = id, w = 1 } end
	local m = ids[1] and F.Mob(ids[1])
	local what = (#ids == 1 or (m and Lower(m.name) == Lower(Trim(text)))) and m and m.name or Trim(text)
	return F.Start(src, need, what, { icon = F.ICON_KILL })
end

-- A name you typed: a mob ("boars"), else an item someone drops ("small egg").
function F.Find(text)
	if #F.MobsNamed(text) > 0 then return "mob" end
	local api = DropPal()
	if api and type(api.FindItem) == "function" then
		local ok, id = pcall(api.FindItem, text)
		if ok and id and F.CanItem(id) then return "item", id end
	end
	return nil
end

function F.GoName(text, need, have)
	local kind, id = F.Find(text)
	if kind == "mob" then return F.GoMob(text, need) end
	if kind == "item" then return F.GoItem(id, need, have) end
	return Fail(("MapPal doesn't know where to find %s."):format(Trim(text)))
end

-- Short hint for tooltips, cached a little: { name, zone, far, mins }
local hintCache = {}
function F.Hint(key, sources, need)
	local inst, px, py = ns.Geo.Player()
	local where = tostring(inst) .. ":" .. (px and math.floor(px / 60) or "") .. ":" .. (py and math.floor(py / 60) or "")
	local c = hintCache[key]
	local now = GetTime and GetTime() or 0
	if c and c.where == where and now - c.t < 30 then return c.hint end
	local s = #sources > 0 and F.Plan(sources, need)[1]
	local hint
	if s then
		local _, _, _, zone = F.Where(s.inst, s.x, s.y)
		hint = { name = Kinds(s), zone = zone, far = s.travel and (s.travel < 30 and "here" or Mins(s.travel)) or "another continent", mins = Mins(s.farm) }
	end
	hintCache[key] = { where = where, t = now, hint = hint }
	return hint
end

-- Stop when the bags hold enough.
function F.CheckDone()
	local f = DB() and DB().farm
	if not f then return end
	if ns.Trip.Kind() ~= "farm" then DB().farm = nil; if ns.Redraw then ns.Redraw() end return end
	if not (f.itemID and f.goal) then return end
	local n = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(f.itemID)) or (GetItemCount and GetItemCount(f.itemID)) or 0
	if U.Secret(n) then return end
	if n >= f.goal then
		ns.Trip.Stop()
		DB().farm = nil
		U.Print(("Done farming: you have %d %s."):format(n, f.what or "of them"))
		if ns.Pins and ns.Pins.Splash then U.Guard("showing the farm splash", ns.Pins.Splash, ("Got |cffffffff%d %s|r"):format(n, f.what or ""), nil) end
		if ns.Redraw then ns.Redraw() end
	end
end

function F.Init()
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("BAG_UPDATE_DELAYED")
	ev:SetScript("OnEvent", function() U.Guard("checking the farm", F.CheckDone) end)
end

---------------------------------------------------------------------------
-- World map: every spawn of those mobs, the chosen spot ringed
---------------------------------------------------------------------------
function F.Draw(shown, Dot, cw, ch, scale)
	local f = DB() and DB().farm
	if not f or ns.Trip.Kind() ~= "farm" then return end
	local inst = ns.Geo.World(shown, 0.5, 0.5)
	if inst == nil then return end
	-- the spot: a soft ring under the dots
	if f.inst == inst then
		local mx, my = ns.Geo.MapPos(inst, f.x, f.y, shown)
		local ex, ey = ns.Geo.MapPos(inst, f.x + (f.r or 120), f.y, shown)
		if mx and ex then
			local r = math.sqrt(((ex - mx) * cw) ^ 2 + ((ey - my) * ch) ^ 2)
			if mx > -0.2 and mx < 1.2 and my > -0.2 and my < 1.2 then
				Dot(mx, my, r * 2.15, 1, 0.82, 0, 0.16, true)
				Dot(mx, my, r * 2, 1, 0.82, 0, 0.14, true)
			end
		end
	end
	local used = 0
	for _, s in ipairs(f.sources or {}) do
		local m = F.Mob(s.npc)
		local t = m and m[inst]
		-- better drop chance: brighter
		local r, g, b = 1, 0.35 + 0.5 * (s.w or 1), 0.15
		for k = 1, t and #t - 1 or 0, 2 do
			if used >= MAX_DOTS then return end
			local x, y = ns.Geo.MapPos(inst, t[k], t[k + 1], shown)
			if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				used = used + 1
				Dot(x, y, 5 / scale, r, g, b, 0.95)
			end
		end
	end
end
