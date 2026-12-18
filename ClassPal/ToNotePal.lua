-- Alt+click a pick in the best-in-slot list = do the next step: "go get it" goes on
-- your NotePal list, with the dungeon door as the map spot (Alt+click the task there
-- maps the way). Alt+click it again takes it off. Wearing the item ticks the task.
-- Works without NotePal: it then says NotePal isn't installed.
local _, ns = ...
local N = {}
ns.ToNotePal = N

local SOURCE, GROUP = "ClassPal", "Best in slot"
N.SOURCE = SOURCE

-- Dungeon doors { uiMapID, x, y } in map percent (QuestieDB, same as GroupPal's and WarlockPal's).
N.DOORS = {
	["Blackfathom Deeps"] = { 1440, 14.50, 14.20 },
	["Blackrock Depths"] = { 1428, 29.40, 38.30 },
	["Blackrock Spire"] = { 1428, 29.40, 38.30 },
	["Lower Blackrock Spire"] = { 1428, 29.40, 38.30 },
	["Upper Blackrock Spire"] = { 1428, 29.40, 38.30 },
	["Dire Maul"] = { 1444, 59.20, 45.10 },
	["Gnomeregan"] = { 1426, 24.30, 39.80 },
	["Maraudon"] = { 1443, 29.10, 62.50 },
	["Ragefire Chasm"] = { 1454, 52.60, 49.00 },
	["Razorfen Downs"] = { 1413, 49.00, 93.90 },
	["Razorfen Kraul"] = { 1413, 42.90, 90.20 },
	["Scarlet Monastery"] = { 1420, 82.60, 33.80 },
	["Scholomance"] = { 1422, 69.70, 73.20 },
	["Shadowfang Keep"] = { 1421, 44.80, 67.80 },
	["Stratholme"] = { 1423, 26.52, 10.36 },
	["The Deadmines"] = { 1436, 42.50, 71.70 },
	["The Stockade"] = { 1453, 52.41, 70.01 },
	["The Temple of Atal'Hakkar"] = { 1435, 69.90, 53.50 },
	["Sunken Temple"] = { 1435, 69.90, 53.50 },
	["Uldaman"] = { 1418, 44.60, 12.10 },
	["Wailing Caverns"] = { 1413, 46.00, 36.50 },
	["Zul'Farrak"] = { 1446, 38.70, 20.10 },
}

local QUALITY_HEX = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }

local function API()
	local np = rawget(_G, "NotePalAPI")
	if type(np) == "table" and type(np.Set) == "function" then return np end
end
function N.Available() return API() ~= nil end

function N.Link(e)
	local name = ns.Plan.Label(e.id)
	return ("|cff%s|Hitem:%d::::::::|h[%s]|h|r"):format(QUALITY_HEX[e.quality or 1] or "ffffff", e.id, name)
end

local function Door(place)
	local d = place and N.DOORS[place]
	if d then return { mapID = d[1], x = d[2] / 100, y = d[3] / 100, name = place .. " entrance" } end
end

-- The task text and map spot for a plan entry.
function N.Task(e)
	local link, s = N.Link(e), e.item and e.item.src or {}
	local zone = e.zone
	if s.kind == "drop" then
		if s.npc and zone then return ("Get %s from %s in %s"):format(link, s.npc, zone), Door(zone) end
		if s.npc then return ("Get %s from %s"):format(link, s.npc) end
		if zone then return ("Get %s in %s"):format(link, zone), Door(zone) end
		return ("Get %s (world drop)"):format(link)
	elseif s.kind == "quest" then
		if zone then return ("Get %s from a quest in %s"):format(link, zone), Door(zone) end
		return ("Get %s from a quest"):format(link)
	elseif s.kind == "vendor" then
		if zone then return ("Buy %s from a vendor in %s"):format(link, zone) end
		return ("Buy %s from a vendor"):format(link)
	elseif s.kind == "crafted" then return ("Get %s (crafted)"):format(link)
	elseif s.kind == "pvp" then return ("Get %s (PvP)"):format(link) end
	return "Get " .. link
end

local function Say(msg, r, g, b)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then
		UIErrorsFrame:AddMessage(msg, r or 1, g or 0.82, b or 0)
	elseif DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	end
end

function N.Key(id) return "bis:" .. id end
function N.Has(id)
	local np = API()
	return np and type(np.Get) == "function" and np.Get(SOURCE, N.Key(id)) ~= nil or false
end

-- Adds the pick to NotePal, or takes it off. Returns "added", "removed" or nil (no NotePal).
function N.Toggle(e)
	if not (e and e.id) then return end
	local np = API()
	if not np then
		Say("ClassPal: install NotePal to keep a list of what to go get.", 1, 0.3, 0.3)
		return
	end
	local name = ns.Plan.Label(e.id)
	if N.Has(e.id) then
		np.Remove(SOURCE, N.Key(e.id))
		Say("Taken off your NotePal list: " .. name)
		return "removed"
	end
	local text, map = N.Task(e)
	np.Set(SOURCE, N.Key(e.id), { text = text, group = GROUP, map = map,
		note = ("Best in slot #%d for %s (ClassPal)"):format(e.rank or 1, e.slot or "?") })
	Say("Added to NotePal: " .. name .. (map and " (Alt+click the task to map the way)" or ""))
	return "added"
end

N.HINT = "Alt+click: add to your NotePal list (again to take it off)"

-- Tick our tasks once you wear the item.
function N.TickWorn()
	local np = API()
	if not (np and type(np.Get) == "function" and GetInventoryItemID) then return end
	for slot = 1, 19 do
		local ok, id = pcall(GetInventoryItemID, "player", slot)
		if ok and type(id) == "number" then
			local t = np.Get(SOURCE, N.Key(id))
			if t and not t.done then np.Set(SOURCE, N.Key(id), { done = true }) end
		end
	end
end
ns.On("PLAYER_EQUIPMENT_CHANGED", N.TickWorn)
ns.On("PLAYER_ENTERING_WORLD", N.TickWorn)
