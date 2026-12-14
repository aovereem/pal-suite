-- Alt+click a best-in-slot pick (Best in slot list, or the small pick icon on
-- the character sheet) = do the next step: put "go get it" on your NotePal
-- list, with the dungeon door as the map spot so Alt+clicking the task there
-- maps the way. Alt+click the same pick again takes the task off.
-- When you put the item on, the task ticks itself.
-- Works without NotePal: then it only says NotePal isn't installed.
local _, ns = ...
local N = {}
ns.BisNote = N

local SOURCE, GROUP = "WarlockPal", "Best in slot"

-- Dungeon doors { uiMapID, x, y } in map percent (same as GroupPal's).
N.DOORS = {
	["Blackfathom Deeps"] = { 1440, 14.50, 14.20 },
	["Blackrock Depths"] = { 1428, 29.40, 38.30 },
	["Blackrock Spire"] = { 1428, 29.40, 38.30 },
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
	["Uldaman"] = { 1418, 44.60, 12.10 },
	["Wailing Caverns"] = { 1413, 46.00, 36.50 },
	["Zul'Farrak"] = { 1446, 38.70, 20.10 },
}

local QUALITY_HEX = { [0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000" }

local function API()
	local np = rawget(_G, "NotePalAPI")
	if type(np) == "table" and type(np.Set) == "function" then return np end
end

local function Link(it)
	return ("|cff%s|Hitem:%d::::::::|h[%s]|h|r"):format(QUALITY_HEX[it.quality] or "ffffff", it.id, it.name)
end

-- The task for an item, from its "where" text:
--   "Zevrim Thornhoof, Dire Maul"           Get [x] from Zevrim Thornhoof in Dire Maul  (+ door)
--   "Vendor: Lady Palanseer"                Buy [x] from Lady Palanseer
--   "Vendor: Meilosh (Felwood)"             Buy [x] from Meilosh in Felwood
--   "Vendor (Eastern Plaguelands)"          Buy [x] from a vendor in Eastern Plaguelands
--   "Quest: In Dreams"                      Get [x] from the quest In Dreams
--   "Crafted" / "World drop" / "PvP"        Get [x] (crafted)...
--   "Dire Maul"                             Get [x] in Dire Maul  (+ door)
-- Returns text, map spot or nil.
function N.Task(it)
	local link, src = Link(it), tostring(it.source or ""):gsub("%s+%(level %d+ quest line%)$", "")
	local function door(place)
		local d = N.DOORS[place]
		if d then return { mapID = d[1], x = d[2] / 100, y = d[3] / 100, name = place .. " entrance" } end
	end
	local npc = src:match("^Vendor:%s*(.+)$")
	if npc then
		local who, zone = npc:match("^(.-)%s*%((.-)%)$")
		if who then return ("Buy %s from %s in %s"):format(link, who, zone) end
		return ("Buy %s from %s"):format(link, npc)
	end
	local vzone = src:match("^Vendor%s*%((.-)%)$")
	if vzone then return ("Buy %s from a vendor in %s"):format(link, vzone) end
	if src == "Vendor" then return ("Buy %s from a vendor"):format(link) end
	local quest = src:match("^Quest:%s*(.+)$")
	if quest then return ("Get %s from the quest %s"):format(link, quest) end
	local qzone = src:match("^Quest%s*%((.-)%)$")
	if qzone then return ("Get %s from a quest in %s"):format(link, qzone) end
	local lower = src:lower()
	if lower == "quest" or lower == "crafted" or lower == "world drop" or lower == "pvp" then
		return ("Get %s (%s)"):format(link, lower)
	end
	local boss, place = src:match("^(.-),%s*(.+)$")
	if boss and boss ~= "" then
		return ("Get %s from %s in %s"):format(link, boss, place), door(place)
	end
	if src ~= "" then return ("Get %s in %s"):format(link, src), door(src) end
	return "Get " .. link
end

local function Say(msg, r, g, b)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then
		UIErrorsFrame:AddMessage(msg, r or 1, g or 0.82, b or 0)
	elseif DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	end
end

function N.Key(it) return "bis:" .. it.id end

function N.Has(it)
	local np = API()
	return np and type(np.Get) == "function" and np.Get(SOURCE, N.Key(it)) ~= nil or false
end

-- Adds the pick to NotePal, or takes it off if it's already there.
-- Returns "added", "removed" or nil (no NotePal).
function N.Toggle(pick)
	local it = pick and pick.item
	if not (it and it.id) then return end
	local np = API()
	if not np then
		Say("WarlockPal: install NotePal to keep a list of what to go get.", 1, 0.3, 0.3)
		return
	end
	if N.Has(it) then
		np.Remove(SOURCE, N.Key(it))
		Say("Taken off your NotePal list: " .. it.name)
		return "removed"
	end
	local text, map = N.Task(it)
	local note = pick.set and ("Part of " .. pick.set.name .. " (best with " .. (pick.setN or 2) .. " pieces)") or nil
	np.Set(SOURCE, N.Key(it), { text = text, group = GROUP, map = map, note = note })
	Say("Added to NotePal: " .. it.name .. (map and " (Alt+click the task to map the way)" or ""))
	return "added"
end

-- True when the click was an Alt+click we handled.
function N.Click(pick)
	if not (IsAltKeyDown and IsAltKeyDown()) then return false end
	if not (pick and pick.item) then return false end
	N.Toggle(pick)
	return true
end

N.HINT = "Alt+click: add to your NotePal list (again to take it off)"

-- Tick our tasks once you wear the item.
local function TickWorn()
	local np = API()
	if not (np and type(np.Get) == "function" and GetInventoryItemID) then return end
	for slot = 1, 19 do
		local ok, id = pcall(GetInventoryItemID, "player", slot)
		if ok and type(id) == "number" then
			local t = np.Get(SOURCE, "bis:" .. id)
			if t and not t.done then np.Set(SOURCE, "bis:" .. id, { done = true }) end
		end
	end
end
N.TickWorn = TickWorn

if ns.On then
	ns:On("PLAYER_EQUIPMENT_CHANGED", function() TickWorn() end)
	ns:On("PLAYER_ENTERING_WORLD", function() TickWorn() end)
end
