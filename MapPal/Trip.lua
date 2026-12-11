-- Quest run: QuestPal's turn-in order (with pick-ups on the way) as one trip.
-- MapPal heads for the first stop; arriving there moves on to the next.
local _, ns = ...
local U = ns.U
local Q = {}
ns.Trip = Q

local ICON = "Interface\\GossipFrame\\ActiveQuestIcon"
local function DB() return ns.db end

function Q.Available()
	return type(QuestPalAPI) == "table" and type(QuestPalAPI.TurnInRoute) == "function"
end
function Q.Active() return DB().trip ~= nil end
function Q.Stops() return DB().trip and DB().trip.stops or {} end
function Q.Index() return DB().trip and DB().trip.i or 0 end

local function Label(s, i, n)
	local what = {}
	if (s.turnIn or 0) > 0 then what[#what + 1] = ("hand in %d"):format(s.turnIn) end
	if (s.pickUp or 0) > 0 then what[#what + 1] = ("pick up %d"):format(s.pickUp) end
	return ("%d/%d %s%s"):format(i, n, s.name or "?", #what > 0 and (" (" .. table.concat(what, ", ") .. ")") or "")
end
Q.Label = Label

local function Go()
	local t = DB().trip
	if t and t.loop and t.i > #t.stops then t.i = 1 end
	local s = t and t.stops[t.i]
	if not s then
		DB().trip = nil
		ns.Pins.ClearTarget()
		U.Print("Quest run done.")
		return
	end
	ns.Pins.SetTarget(s.mapID, s.x / 100, s.y / 100, Label(s, t.i, #t.stops), s.icon or ICON)
	DB().trip.targetKey = s.mapID .. ":" .. s.x .. ":" .. s.y
end

function Q.Start()
	if not Q.Available() then U.Print("Quest run needs QuestPal.") return end
	local ok, res = pcall(QuestPalAPI.TurnInRoute)
	local stops = {}
	for _, s in ipairs(ok and res and res.stops or {}) do
		if s.mapID and s.x and s.y then
			stops[#stops + 1] = { name = s.name, zone = s.zone, mapID = s.mapID, x = s.x, y = s.y, turnIn = s.turnIn, pickUp = s.pickUp, leg = s.leg }
		end
	end
	if #stops == 0 then U.Print("No quests are ready to hand in.") return end
	Q.StartStops(stops, "Quest run", false, "quest")
end

-- Any list of stops { name, mapID, x, y (0-100), icon }; loop = start over after the last.
function Q.StartStops(stops, title, loop, kind)
	if #stops == 0 then return false end
	DB().trip = { stops = stops, i = 1, loop = loop, title = title, kind = kind }
	U.Print(("%s: %d stops."):format(title or "Trip", #stops))
	Go()
	return true
end
function Q.Kind() return DB().trip and DB().trip.kind end

function Q.Stop()
	if not DB().trip then return end
	DB().trip = nil
	ns.Pins.ClearTarget()
end

function Q.Next()
	local t = DB().trip
	if not t then return end
	t.i = t.i + 1
	Go()
end

-- Called when you reach the target. Returns true if the trip took it.
function Q.Arrived(target)
	local t = DB().trip
	if not (t and target) then return false end
	if t.targetKey ~= (target.mapID .. ":" .. target.x * 100 .. ":" .. target.y * 100) and not (target.name or ""):find("^%d+/%d+ ") then
		return false
	end
	if not t.loop and t.stops[t.i] and t.stops[t.i].name then U.Print(("Stop %d done: %s."):format(t.i, t.stops[t.i].name)) end
	Q.Next()
	return true
end
