-- For other Pals (PlanPal): the Flips tab's list, most profit first.
--   ResellPalAPI.version   1
--   ResellPalAPI.Flips(max) -> { { id, profit (copper, after the 5% cut), cost, conf (0-1, how sure it sells), perDay, units } }
-- Same list and settings as the Flips tab; empty until ResellPal has prices.
local _, ns = ...
ResellPalAPI = ResellPalAPI or {}
ResellPalAPI.version = 1
ResellPalAPI.Flips = function(max)
	if not (ns.db and ns.Window and type(ns.Window.BuildFlips) == "function") then return {} end
	local ok, list = pcall(ns.Window.BuildFlips)
	if not ok or type(list) ~= "table" then return {} end
	local out = {}
	for _, r in ipairs(list) do
		out[#out + 1] = { id = r.id, profit = r.profit, cost = r.plan and r.plan.cost, conf = r.conf, perDay = r.perDay, units = r.plan and r.plan.units }
	end
	table.sort(out, function(a, b) return (a.profit or 0) > (b.profit or 0) end)
	for i = #out, (tonumber(max) or 10) + 1, -1 do out[i] = nil end
	return out
end
