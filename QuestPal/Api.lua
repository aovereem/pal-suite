-- For other addons (MapPal): quest givers with a quest this character can pick
-- up right now. Done quests, quests in your log and ones you can't get yet are
-- left out, the same rules as the "What's next" tab.
--   QuestPalAPI.ReadyGivers() -> { { name, title, mapID, x, y (0-100), quests = { { id, name, level } } } }
--   QuestPalAPI.stamp()       -> a number that changes whenever the answer may have changed
--   QuestPalAPI.TurnInRoute() -> { stops = { { name, zone, mapID, x, y (0-100), turnIn = n, pickUp = n, leg = "how to get there" } }, seconds }
--                                the "Turn-ins" tab's order (ready to hand in, pick-ups on the way)
local _, ns = ...
local stamp = 1
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() stamp = stamp + 1 end)

QuestPalAPI = {
	version = 2,
	TurnInRoute = function()
		if not (ns.db and ns.Route) then return { stops = {} } end
		local plan = ns.Route.Plan()
		local out = { stops = {}, seconds = plan.seconds }
		for i, st in ipairs(plan.stops or {}) do
			out.stops[i] = { name = st.name, zone = st.zone, mapID = st.mapID, x = st.mx, y = st.my,
				turnIn = #(st.turnIn or {}), pickUp = #(st.pickUp or {}), leg = plan.legs and plan.legs[i] and ns.Route.LegText(plan.legs[i], st) or nil }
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
