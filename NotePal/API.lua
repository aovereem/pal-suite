-- NotePalAPI: lets any Pal put tasks on your NotePal list and add Tips.
--
--   NotePalAPI.version                       2
--   NotePalAPI.Set(source, key, fields)      add, or update in place (same source+key)
--       fields.text     the task, read like typed text ("Sell 5 Runecloth for 1g each")
--       fields.group    optional: tasks with the same group show together under a heading
--       fields.order    optional: sort order inside the group
--       fields.place    optional: "Orgrimmar", "city", "bank"...: a reminder when you get there
--       fields.questID  optional: track this quest (objectives, ticks when turned in)
--       fields.done     optional: true ticks it, false unticks it
--       fields.note     optional: an extra line for the task's tooltip
--       fields.map      optional: { mapID =, x =, y = (0-1), name = } a spot: Alt+click maps the path (MapPal)
--       Alt+click = do the next step: a task with a map spot or quest routes there; an item task
--       for something vendors sell routes to the nearest seller (MapPal 1.12+); a craft task breaks down into in-between crafts and raw materials (again folds them back up)
--   NotePalAPI.Get(source, key)              { text, done, need, have } or nil
--   NotePalAPI.Remove(source, key)
--   NotePalAPI.Clear(source, group)          remove all of a source's tasks (in that group)
--   NotePalAPI.RegisterTips(source, fn, opts)  fn(level) -> { {text=, add=, head=true?} }
--       opts.class = "WARLOCK": replaces NotePal's own class tips for that class
-- Calls made before NotePal has loaded its saved list are kept and run then.
local _, ns = ...

local A = NotePalAPI or {}
NotePalAPI = A
A.version = 2

local queue = {}
ns.TipProviders = {}

local function Ready() return ns.db and ns.UpdateTracked and ns.Smart end

local function Find(source, key)
	for i, it in ipairs(ns.db.items) do
		if it.source == source and it.key == key then return it, i end
	end
end

local function Fill(item, f)
	local text = strtrim(tostring(f.text or item.text or ""))
	if f.place and f.place ~= "" and not text:lower():find("^when ") then
		local p = tostring(f.place)
		local spot = ({ bank = "at the bank", ah = "at the auction house", mail = "at a mailbox",
			vendor = "at a vendor", trainer = "at a trainer", city = "in a city" })[p:lower()]
		text = "When " .. (spot or ("in " .. p)) .. ", " .. text
	end
	if text ~= item.text then
		item.text = text
		ns.Smart.Apply(item)
	end
	if f.questID then
		item.kind, item.id = "quest", tonumber(f.questID)
		item.owner = UnitName and UnitName("player")
	end
	if f.group ~= nil then item.group = f.group ~= "" and f.group or nil end
	if f.order ~= nil then item.order = tonumber(f.order) end
	if f.note ~= nil then item.note = f.note end
	if f.map ~= nil then item.map = type(f.map) == "table" and f.map.mapID and { mapID = f.map.mapID, x = f.map.x, y = f.map.y, name = f.map.name } or nil end
	if f.done ~= nil then item.done = f.done and true or nil end
end

function A.Set(source, key, fields)
	if type(source) ~= "string" or key == nil or type(fields) ~= "table" then return false end
	if not Ready() then
		queue[#queue + 1] = function() A.Set(source, key, fields) end
		return true
	end
	if not fields.text and not Find(source, key) then return false end
	local item = Find(source, key)
	if not item then
		item = { source = source, key = key }
		table.insert(ns.db.items, item)
	end
	Fill(item, fields)
	ns.UpdateTracked(true)
	return true
end

function A.Get(source, key)
	if not Ready() then return nil end
	local it = Find(source, key)
	if not it then return nil end
	return { text = it.text, done = it.done and true or false, need = it.need,
		have = it.prog and it.prog[1], group = it.group, order = it.order }
end

function A.Remove(source, key)
	if not Ready() then
		queue[#queue + 1] = function() A.Remove(source, key) end
		return
	end
	local _, i = Find(source, key)
	if i then
		table.remove(ns.db.items, i)
		ns.UpdateTracked(true)
	end
end

function A.Clear(source, group)
	if not Ready() then
		queue[#queue + 1] = function() A.Clear(source, group) end
		return
	end
	local n = 0
	for i = #ns.db.items, 1, -1 do
		local it = ns.db.items[i]
		if it.source == source and (group == nil or it.group == group) then
			table.remove(ns.db.items, i)
			n = n + 1
		end
	end
	if n > 0 then ns.UpdateTracked(true) end
end

function A.RegisterTips(source, fn, opts)
	if type(fn) ~= "function" then return end
	for i, p in ipairs(ns.TipProviders) do
		if p.source == source then table.remove(ns.TipProviders, i) break end
	end
	table.insert(ns.TipProviders, { source = source, fn = fn, class = opts and opts.class })
end

-- The tips provider that owns a class, if any.
function ns.ClassProvider(class)
	for _, p in ipairs(ns.TipProviders) do
		if p.class and p.class == class then return p end
	end
end

-- Runs the calls that came in before NotePal was ready.
function ns.FlushAPI()
	local q = queue
	queue = {}
	for _, fn in ipairs(q) do pcall(fn) end
end
