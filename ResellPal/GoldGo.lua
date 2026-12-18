-- Doing something with a farm: go there, or put it on your NotePal list.
-- MapPal (when loaded) walks you round the spot (mobs) or a herb/ore loop;
-- without it the game's own map pin and arrow point the way.
local _, ns = ...
local U = ns.Gold.U
local F = ns.Gold.Farms
local G = {}
ns.Gold.Go = G

local function MapPal() local a = rawget(_G, "MapPalAPI"); return type(a) == "table" and a or nil end
local function NotePal() local a = rawget(_G, "NotePalAPI"); return type(a) == "table" and type(a.Set) == "function" and a or nil end

-- The game's own waypoint: a pin on the map and the arrow on screen.
function G.Pin(mapID, x, y)
	if not (mapID and x and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return false end
	local ok = pcall(function()
		C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100))
		if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
	end)
	return ok
end

function G.RouteTo(mapID, x, y, name, tex)
	local api = MapPal()
	if api and type(api.RouteTo) == "function" then
		local ok, r = pcall(api.RouteTo, mapID, x, y, name, tex)
		if ok and r then return true end
	end
	return G.Pin(mapID, x, y)
end

-- Go farm it. Returns true when something started.
function G.Farm(f)
	local api = MapPal()
	local title = F.Title(f)
	ns.gold.going = { key = f.key, t = U.Now() }
	if f.kind == "mob" and api and type(api.FarmName) == "function" then
		local ok, r = pcall(api.FarmName, f.name)
		if ok and r then return true end
	end
	if (f.kind == "herb" or f.kind == "ore") and api and type(api.GatherLoop) == "function" then
		-- MapPal's loop works round the spots near you, so start it on arrival
		local m = C_Map and C_Map.GetBestMapForUnit and U.Clean(C_Map.GetBestMapForUnit("player"))
		if m == f.mapID then
			local ok, r = pcall(api.GatherLoop, f.kind)
			if ok and r then return true end
		else
			G.waitLoop = f
		end
	end
	if f.x and G.RouteTo(f.mapID, f.x, f.y, title, F.KIND_ICON[f.kind]) then
		U.Print(("Heading to %s: %s."):format(title, F.Where(f)))
		return true
	end
	U.Print(("%s: %s."):format(title, F.Where(f)))
	return false
end

function G.ToAH()
	local ah = ns.Gold.Vendor.NearestAH()
	if not ah then U.Print("No auction house known for your faction.") return false end
	G.RouteTo(ah.mapID, ah.x, ah.y, "Auction house", "Interface\\Icons\\INV_Misc_Coin_02")
	U.Print(("Auction house: %s (%d, %d)."):format(ah.zone, math.floor(ah.x + 0.5), math.floor(ah.y + 0.5)))
	return true
end

function G.ToNotePal(f, gph)
	local api = NotePal()
	if not api then return false end
	local text = ("%s (about %s an hour)"):format(F.Title(f), U.Short(gph or 0))
	local fields = { text = text, group = "Gold", note = "ResellPal farm: " .. F.Where(f) }
	if f.x then fields.map = { mapID = f.mapID, x = f.x / 100, y = f.y / 100, name = F.Title(f) } end
	return pcall(api.Set, "ResellPal", "farm:" .. f.key, fields)
end

-- Start MapPal's herb/ore loop once you reach the zone you were sent to.
function G.Init()
	local ev = CreateFrame("Frame")
	pcall(ev.RegisterEvent, ev, "ZONE_CHANGED_NEW_AREA")
	ev:SetScript("OnEvent", function()
		local f = G.waitLoop
		if not f then return end
		local m = C_Map and C_Map.GetBestMapForUnit and U.Clean(C_Map.GetBestMapForUnit("player"))
		local api = MapPal()
		if m == f.mapID and api and type(api.GatherLoop) == "function" then
			G.waitLoop = nil
			pcall(api.GatherLoop, f.kind)
		end
	end)
end
