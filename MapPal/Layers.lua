-- World map layers: who stands where (flight masters, inns, vendors, trainers...),
-- mailboxes, rare creatures, and quest givers with quests for you (from QuestPal,
-- so quests you've done don't show). Each layer is switched on or off from
-- the MapPal button on the world map or the settings menu.
local _, ns = ...
local L = {}
ns.Layers = L

-- icons: the game's own minimap tracking / gossip art, by file number (all present in Forever's files)
-- bits match tools/build.py
L.LIST = {
	{ key = "quests", label = "Quests for you", tex = "Interface\\GossipFrame\\AvailableQuestIcon", default = true,
		tip = "Quest givers with a quest you can pick up now. Done quests are left out. Needs QuestPal." },
	{ key = "flight", bit = 1, label = "Flight masters", tex = 136456, default = true },
	{ key = "transport", label = "Zeppelins and boats", tex = 237612, default = true,
		tip = "Zeppelin towers and boat docks, and where each one goes." },
	{ key = "inn", bit = 2, label = "Innkeepers", tex = 136458, default = true },
	{ key = "repair", bit = 4, label = "Repair", tex = 136465, default = false, tip = "Vendors who repair (they sell things too)." },
	{ key = "vendor", bit = 8, label = "Vendors", tex = 132060, default = false, tip = "Food, drink, reagents, trade goods and other merchants." },
	{ key = "ctrain", bit = 16, label = "Class trainer", tex = 136455, default = true, tip = "Trainers for your class only." },
	{ key = "ptrain", bit = 32, label = "Other trainers", tex = 136463, default = false, tip = "Profession, weapon, riding and pet trainers." },
	{ key = "bank", bit = 64, label = "Bankers", tex = 136453, default = false },
	{ key = "auction", bit = 128, label = "Auctioneers", tex = 136452, default = false },
	{ key = "mail", label = "Mailboxes", tex = 136459, default = false },
	{ key = "stable", bit = 256, label = "Stable masters", tex = 136466, default = false },
	{ key = "battle", bit = 1024, label = "Battlemasters", tex = 136454, default = false },
	{ key = "guild", bit = 2048, label = "Guild and tabards", tex = 132056, default = false },
	{ key = "rare", bit = 8192, label = "Rare creatures", tex = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", default = false,
		tip = "Rare and rare elite creatures, at their known spawn points." },
}
L.ZEPPELIN = 237612 -- Interface\Minimap\Vehicle-Air-Horde: a zeppelin seen from above
L.BOAT = 2150419    -- Interface\Cursor\Ferry: a rowing boat (cropped, see U.ICON_COORDS)
L.BY_KEY = {}
for _, l in ipairs(L.LIST) do L.BY_KEY[l.key] = l end

local function S() return ns.db.settings end
function L.On(key)
	local v = ns.db.layers[key]
	if v == nil then v = L.BY_KEY[key] and L.BY_KEY[key].default end
	return v and true or false
end
L.version = 0
function L.Toggle(key)
	ns.db.layers[key] = not L.On(key)
	L.version = L.version + 1
	if ns.Redraw then ns.Redraw() end
end

local myFaction, myClass
local function Me()
	if myFaction == nil then
		local f = UnitFactionGroup and UnitFactionGroup("player")
		myFaction = f == "Alliance" and "A" or f == "Horde" and "H" or false
		local cls = UnitClass and select(2, UnitClass("player"))
		myClass = cls and cls:lower() or ""
	end
	return myFaction, myClass
end

-- Which layer an NPC shows in (the first one that's on), and its picture.
local function LayerFor(cats, title)
	local fac, cls = Me()
	for _, l in ipairs(L.LIST) do
		if l.bit and cats % (l.bit * 2) >= l.bit and L.On(l.key) then
			if l.key ~= "ctrain" or (title and title:lower():find(cls, 1, true)) then return l end
		end
	end
end

-- Quest givers with something for you, from QuestPal. Refreshed when QuestPal says so.
local questCache, questStamp
local function QuestGivers()
	local api = rawget(_G, "QuestPalAPI")
	if type(api) ~= "table" or type(api.ReadyGivers) ~= "function" then return nil end
	local stamp = api.stamp and api.stamp() or 0
	if questCache and questStamp == stamp then return questCache end
	local ok, list = pcall(api.ReadyGivers)
	questCache = ok and type(list) == "table" and list or {}
	questStamp = stamp
	return questCache
end
L.HasQuestPal = function() return QuestGivers() ~= nil end

-- Everything to draw on one map: { x, y (0..1), tex, name, title, lines = {..}, layer }
local cache = {}
function L.ForMap(mapID)
	if not S().layersOn then return {} end
	local qp = L.On("quests") and QuestGivers()
	local key = mapID .. ":" .. L.version .. ":" .. tostring(questStamp)
	local c = cache[mapID]
	if c and c.key == key then return c.list end
	local list = {}
	local fac = Me()
	for id, n in pairs(ns.npcs) do
		local at = n[6]
		for i = 1, #at, 3 do
			if at[i] == mapID then
				local friendly = n[4] == "" or not fac or n[4]:find(fac, 1, true)
				if friendly or n[3] % 16384 >= 8192 then
					local l = LayerFor(n[3], n[2])
					if l then
						local title = n[2] ~= "" and n[2] or nil
						if l.key == "rare" then title = "Rare, level " .. n[5] end
						list[#list + 1] = { x = at[i + 1] / 100, y = at[i + 2] / 100, tex = l.tex, name = n[1], title = title, layer = l.key, npc = id }
					end
				end
			end
		end
	end
	if L.On("mail") then
		local m = ns.mail
		for i = 1, #m, 3 do
			if m[i] == mapID then list[#list + 1] = { x = m[i + 1] / 100, y = m[i + 2] / 100, tex = L.BY_KEY.mail.tex, name = "Mailbox", layer = "mail" } end
		end
	end
	if L.On("transport") and ns.Travel and ns.Travel.LINKS then
		-- one icon per tower or dock, listing where you can go from it
		local ends = {}
		for _, k in ipairs(ns.Travel.LINKS) do
			if not fac or k.side:find(fac, 1, true) then
				for dir = 1, 2 do
					local e, go = dir == 1 and k.a or k.b, dir == 1 and k.name or k.back
					local mx, my = ns.Geo.MapPos(e.inst, e.x, e.y, mapID)
					if mx and mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then
						local zep = go:find("^Zeppelin")
						local id = e.name .. math.floor(e.x / 10) .. ":" .. math.floor(e.y / 10) -- Orgrimmar has two towers
						local hit = ends[id]
						if not hit then
							hit = { x = mx, y = my, tex = zep and L.ZEPPELIN or L.BOAT, name = e.name, title = zep and "Zeppelin tower" or "Boat dock",
								lines = {}, layer = "transport" }
							ends[id] = hit
							list[#list + 1] = hit
						end
						local seen = false
						for _, l in ipairs(hit.lines) do if l == go then seen = true end end
						if not seen then hit.lines[#hit.lines + 1] = go end
					end
				end
			end
		end
	end
	if qp then
		for _, g in ipairs(qp) do
			if g.mapID == mapID and g.x then
				local lines = {}
				for _, q in ipairs(g.quests) do lines[#lines + 1] = ("[%d] %s"):format(q.level or 0, q.name) end
				list[#list + 1] = { x = g.x / 100, y = g.y / 100, tex = L.BY_KEY.quests.tex, name = g.name, title = g.title,
					lines = lines, layer = "quests", quest = true }
			end
		end
	end
	cache[mapID] = { key = key, list = list }
	return list
end

-- The nearest one of a kind (mailbox, flight master...), whether its layer is
-- shown or not, as long as it's for you (your faction, your class's trainer).
-- Returns { mapID, x, y (0..1), name, title, tex }, yards, or nil.
L.NEAREST = { "mail", "flight", "inn", "repair", "vendor", "ctrain", "bank", "auction" }
local spots = {} -- key -> list of { mapID, x, y, name, title } (built once)
local function Spots(key)
	if spots[key] then return spots[key] end
	local l, list = L.BY_KEY[key], {}
	local fac, cls = Me()
	if key == "mail" then
		local m = ns.mail
		for i = 1, #m, 3 do list[#list + 1] = { m[i], m[i + 1] / 100, m[i + 2] / 100, "Mailbox" } end
	else
		for _, n in pairs(ns.npcs) do
			if n[3] % (l.bit * 2) >= l.bit and (n[4] == "" or not fac or n[4]:find(fac, 1, true))
				and (key ~= "ctrain" or n[2]:lower():find(cls, 1, true)) then
				local at = n[6]
				for i = 1, #at, 3 do list[#list + 1] = { at[i], at[i + 1] / 100, at[i + 2] / 100, n[1], n[2] ~= "" and n[2] or nil } end
			end
		end
	end
	spots[key] = list
	return list
end

L.Spots = function(key) return Spots(key) end

function L.Nearest(key)
	local Geo, U = ns.Geo, ns.U
	local inst, px, py = Geo.Player()
	if not inst then return nil end
	local best, bestD
	for _, s in ipairs(Spots(key)) do
		local i, wx, wy = Geo.World(s[1], s[2], s[3])
		if i == inst then
			local d = U.Dist(px, py, wx, wy)
			if not bestD or d < bestD then best, bestD = s, d end
		end
	end
	if not best then return nil end
	return { mapID = best[1], x = best[2], y = best[3], name = best[4], title = best[5], tex = L.BY_KEY[key].tex }, bestD
end

-- Route to the nearest one; says so in chat either way.
function L.GoNearest(key)
	local l = L.BY_KEY[key]
	local e, d = L.Nearest(key)
	if not e then
		ns.U.Print(("No %s known on this continent (or your position is hidden here)."):format(l.label:lower()))
		return
	end
	ns.Pins.SetTarget(e.mapID, e.x, e.y, e.name .. (e.title and (" <" .. e.title .. ">") or ""), e.tex)
	ns.U.Print(("Heading to %s, %s away."):format(e.name, ns.U.Yards(d)))
end
