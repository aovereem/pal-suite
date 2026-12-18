-- For other addons (MapPal): quest givers with a quest this character can pick
-- up right now. Done quests, quests in your log and ones you can't get yet are
-- left out, the same rules as the "What's next" tab.
--   QuestPalAPI.ReadyGivers() -> { { name, title, mapID, x, y (0-100), quests = { { id, name, level } } } }
--   QuestPalAPI.stamp()       -> a number that changes whenever the answer may have changed
--   QuestPalAPI.TurnInRoute() -> { stops = { { name, zone, mapID, x, y (0-100), turnIn = n, pickUp = n, leg = "how to get there",
--                                  turnInIDs = {questID}, turnInNames = {name}, pickUpNames = {name} } }, seconds }
--                                the "Turn-ins" tab's order (ready to hand in, pick-ups on the way)
--   QuestPalAPI.Finisher(questID)  -> { name, zone, mapID, x, y (0-100) } where the quest is handed in, or nil
--   QuestPalAPI.StartedByItem(itemID) -> questID of the quest this item starts, or nil
--   QuestPalAPI.DungeonQuests(name)  -> for a dungeon/raid by name ("Wailing Caverns"), or nil if none left:
--        { inLog = { {id, name} }, ready = { {id, name, giver, zone, mapID, x, y} }, locked = n, later = n }
--   QuestPalAPI.RouteToGiver(questID) -> routes (MapPal) or pins the map at whoever gives the quest
--   QuestPalAPI.ItemQuests(itemID) -> quests that ask you to bring this item, or nil if none:
--        { keep = true if any is in your log or still to do, { id, name, status, text, repeatable } ... }
--        status = Chain.Status (log/done/ready/repeatable/locked/level/skipped/notforme/...), text = what to show
local _, ns = ...
local stamp = 1
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() stamp = stamp + 1 end)
-- settings that change which quests count (grey quests) bump it too, so MapPal redraws
ns.BumpStamp = function() stamp = stamp + 1 end

local byItem
QuestPalAPI = {
	version = 5,
	ItemQuests = function(itemID) return ns.MobTips and ns.MobTips.ItemQuests(tonumber(itemID)) end,
	DungeonQuests = function(name)
		if not (ns.db and ns.Dungeons) then return nil end
		for _, d in ipairs(ns.Dungeons.List()) do
			if d.name == name then
				local out = { inLog = {}, ready = {}, locked = #d.locked, later = #d.level }
				for _, id in ipairs(d.log) do out.inLog[#out.inLog + 1] = { id = id, name = ns.Chain.Get(id).name } end
				for _, id in ipairs(d.ready) do
					local w = ns.Chain.Where(id) or {}
					out.ready[#out.ready + 1] = { id = id, name = ns.Chain.Get(id).name, giver = w.name, zone = w.zone, mapID = w.mapID, x = w.x, y = w.y }
				end
				return out
			end
		end
	end,
	RouteToGiver = function(questID)
		if not (ns.db and ns.Dungeons) then return false end
		return ns.Dungeons.RouteTo(tonumber(questID))
	end,
	Finisher = function(questID)
		local q = ns.Chain and ns.Chain.Get(tonumber(questID) or 0)
		if not q then return nil end
		local e
		if (q.finNpc or 0) > 0 and ns.npcs[q.finNpc] then e = ns.npcs[q.finNpc]
		elseif (q.finObj or 0) > 0 and ns.objects[q.finObj] then e = ns.objects[q.finObj] end
		if not e or not e[3] then return nil end
		local zone, mapID = ns.Chain.ZoneInfo(e[2])
		if not mapID then return nil end
		return { name = e[1], zone = zone, mapID = mapID, x = e[3], y = e[4] }
	end,
	StartedByItem = function(itemID)
		itemID = tonumber(itemID)
		if not (itemID and ns.data) then return nil end
		if not byItem then
			byItem = {}
			for id, r in pairs(ns.data) do
				local it = r[19]
				if it and it > 0 and (not byItem[it] or (ns.Chain and ns.Chain.ForMe and ns.Chain.ForMe(id))) then byItem[it] = id end
			end
		end
		return byItem[itemID]
	end,
	TurnInRoute = function()
		if not (ns.db and ns.Route) then return { stops = {} } end
		local plan = ns.Route.Plan()
		local out = { stops = {}, seconds = plan.seconds }
		for i, st in ipairs(plan.stops or {}) do
			out.stops[i] = { name = st.name, zone = st.zone, mapID = st.mapID, x = st.mx, y = st.my,
				turnIn = #(st.turnIn or {}), pickUp = #(st.pickUp or {}), leg = plan.legs and plan.legs[i] and ns.Route.LegText(plan.legs[i], st) or nil,
				turnInIDs = {}, turnInNames = {}, pickUpNames = {} }
			for _, id in ipairs(st.turnIn or {}) do
				local q = ns.Chain.Get(id)
				out.stops[i].turnInIDs[#out.stops[i].turnInIDs + 1] = id
				out.stops[i].turnInNames[#out.stops[i].turnInNames + 1] = q and q.name or ("quest " .. id)
			end
			for _, id in ipairs(st.pickUp or {}) do
				local q = ns.Chain.Get(id)
				out.stops[i].pickUpNames[#out.stops[i].pickUpNames + 1] = q and q.name or ("quest " .. id)
			end
		end
		return out
	end,
	stamp = function() return stamp end,
	ReadyGivers = function()
		if not ns.db then return {} end
		local scan = ns.Guide.Scan()
		local byGiver, out = {}, {}
		for _, z in pairs(scan.zones) do
			for _, id in ipairs(z.ready) do
				local w = ns.Chain.Where(id)
				if w and w.mapID and w.x then
					local key = (w.kind or "") .. w.name .. w.mapID .. ":" .. w.x .. ":" .. w.y
					local g = byGiver[key]
					if not g then
						g = { name = w.name, title = w.title, mapID = w.mapID, x = w.x, y = w.y, quests = {} }
						byGiver[key] = g
						out[#out + 1] = g
					end
					local q = ns.Chain.Get(id)
					g.quests[#g.quests + 1] = { id = id, name = q.name, level = q.level or q.minLevel }
				end
			end
		end
		return out
	end,
}
