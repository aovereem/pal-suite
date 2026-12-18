-- Gold autopilot start-up: its saved data lives in ResellPalDB.gold.
local _, ns = ...
local G = ns.Gold
local U = G.U

local DEFAULTS = { kinds = { mob = true, herb = true, ore = true, fish = true }, bagsPrompt = true, bagsAt = 2 }

function G.Init()
	local db = ns.db
	db.gold = db.gold or {}
	local g = db.gold
	g.settings = g.settings or {}
	for k, v in pairs(DEFAULTS) do
		if g.settings[k] == nil then
			if type(v) == "table" then local t = {}; for a, b in pairs(v) do t[a] = b end; v = t end
			g.settings[k] = v
		end
	end
	g.learned = g.learned or {}   -- farm key -> { secs, value, n, t }
	g.pace = g.pace or { model = 0, real = 0 }
	g.history = g.history or {}   -- past runs, newest first
	g.looted = g.looted or {}     -- item id -> last time you looted it on a run (the vendor button trusts these)
	ns.gold = g
	U.Guard("run tracking", G.Run.Init)
	U.Guard("the vendor button", G.Vendor.Init)
	U.Guard("the travel helper", G.Go.Init)
end
