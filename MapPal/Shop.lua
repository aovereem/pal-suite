-- Where to buy things: which vendors sell an item (Vendors.lua, from Questie's
-- database) and the one you can reach soonest, counting flights you know,
-- zeppelins and boats like a route does. Only your faction's vendors.
--   * "Something to buy..." in the "Take me to the nearest" menus opens a small
--     search window: type an item, click it to head to the nearest seller.
--   * Alt+click an item (bags, chat links) that vendors sell: same thing.
--     (Quest items keep going to their quest; see QuestItems.lua.)
--   * Item tooltips say who sells it nearby (setting "Where to buy on tooltips").
--   * MapPalAPI.NearestVendor / RouteToVendor / VendorItem / VendorSearch for
--     other Pals (NotePal's "Buy 20 Leaded Vial" tasks).
local _, ns = ...
local U = ns.U
local V = {}
ns.Shop = V

V.ICON = 132060 -- the game's merchant gossip icon (also the map's vendor layer)
local MAX_PLAN = 8 -- vendors (nearest in a straight line) we work out the real trip for

local function S() return ns.db.settings end

local myFaction
local function Fac()
	if myFaction == nil then
		local f = UnitFactionGroup and UnitFactionGroup("player")
		myFaction = f == "Alliance" and "A" or f == "Horde" and "H" or false
	end
	return myFaction
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------
-- Sellers of an item who are friendly to you: { {npc, name, title, mapID, x, y (0-1)}, ... } (one per spot)
local sellerCache = {}
function V.Sellers(itemID)
	itemID = tonumber(itemID)
	local e = itemID and ns.sold and ns.sold[itemID]
	if not e then return {} end
	if sellerCache[itemID] then return sellerCache[itemID] end
	local fac, list = Fac(), {}
	for id in e[2]:gmatch("%d+") do
		local npc = tonumber(id)
		local v = ns.vendors[npc]
		if v and (not fac or v[3]:find(fac, 1, true)) then
			local at = v[4]
			for i = 1, #at, 3 do
				list[#list + 1] = { npc = npc, name = v[1], title = v[2] ~= "" and v[2] or nil, mapID = at[i], x = at[i + 1] / 100, y = at[i + 2] / 100 }
			end
		end
	end
	sellerCache[itemID] = list
	return list
end

function V.Sold(itemID)
	return #V.Sellers(itemID) > 0
end

function V.ItemName(itemID)
	local e = ns.sold and ns.sold[tonumber(itemID)]
	return e and e[1]
end

-- every item vendors sell, by lowercase name (built once)
local index
local function Index()
	if index then return index end
	index = { list = {}, byName = {} }
	for id, e in pairs(ns.sold or {}) do
		local l = e[1]:lower()
		index.list[#index.list + 1] = { id = id, name = e[1], l = l }
		local had = index.byName[l]
		-- two items with one name: keep the one more vendors sell
		if not had or #e[2] > #ns.sold[had][2] then index.byName[l] = id end
	end
	table.sort(index.list, function(a, b) return a.l < b.l end)
	return index
end

-- an item vendors sell, by its name (any case): id, proper name
function V.FindItem(name)
	if type(name) ~= "string" then return nil end
	local l = name:gsub("^%s+", ""):gsub("%s+$", ""):lower()
	local id = Index().byName[l]
	if not id then id = Index().byName[(l:gsub("s$", ""))] end -- "leaded vials"
	if id then return id, ns.sold[id][1] end
end

-- Items vendors sell (to you) whose name has every word of q: names that start with q first.
function V.Search(q, max)
	q = (q or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local out = {}
	if #q < 2 then return out end
	local words = {}
	for w in q:gmatch("%S+") do words[#words + 1] = w end
	for _, e in ipairs(Index().list) do
		local hit = true
		for _, w in ipairs(words) do
			if not e.l:find(w, 1, true) then hit = false break end
		end
		if hit and V.Sold(e.id) then out[#out + 1] = { id = e.id, name = e.name, first = e.l:sub(1, #q) == q } end
	end
	table.sort(out, function(a, b)
		if a.first ~= b.first then return a.first end
		if #a.name ~= #b.name then return #a.name < #b.name end
		return a.name < b.name
	end)
	if max and #out > max then
		local cut = {}
		for i = 1, max do cut[i] = out[i] end
		cut.more = #out - max
		return cut
	end
	return out
end

---------------------------------------------------------------------------
-- Nearest: soonest to reach, the way a route would go
---------------------------------------------------------------------------
local function Zone(mapID) return ns.Geo.MapName(ns.Geo.ZoneOf(mapID)) end

-- Sellers ranked by how soon you'd get there: each gets inst, wx, wy, yards
-- (straight, same continent only), secs (nil when your position is hidden), zone.
local rankCache = {}
function V.Ranked(itemID)
	local Geo = ns.Geo
	local inst, px, py = Geo.Player()
	local key = itemID .. ":" .. tostring(inst) .. ":" .. (px and math.floor(px / 40) or "") .. ":" .. (py and math.floor(py / 40) or "")
	local c = rankCache[itemID]
	local now = GetTime and GetTime() or 0
	if c and c.key == key and now - c.t < 20 then return c.list end
	local here, away = {}, {}
	for _, s in ipairs(V.Sellers(itemID)) do
		local i, wx, wy = Geo.World(s.mapID, s.x, s.y)
		if i then
			local r = { npc = s.npc, name = s.name, title = s.title, mapID = s.mapID, x = s.x, y = s.y, inst = i, wx = wx, wy = wy }
			if inst and i == inst then
				r.yards = U.Dist(px, py, wx, wy)
				here[#here + 1] = r
			else
				away[#away + 1] = r
			end
		end
	end
	table.sort(here, function(a, b) return a.yards < b.yards end)
	-- the same vendor stands in up to 3 spots: keep the closest one
	local list, seen = {}, {}
	local function Add(r)
		if seen[r.npc] then return end
		seen[r.npc] = true
		list[#list + 1] = r
	end
	for _, r in ipairs(here) do Add(r) end
	for _, r in ipairs(away) do Add(r) end
	-- the real trip (flights, zeppelins) for the first few here, or for everyone
	-- elsewhere when nobody here sells it
	if inst and ns.Travel and ns.Travel.Plan then
		local from = { inst = inst, x = px, y = py }
		local n = 0
		for _, r in ipairs(list) do
			if r.inst == inst or #here == 0 then
				local ok, plan = pcall(ns.Travel.Plan, from, { inst = r.inst, x = r.wx, y = r.wy })
				if ok and plan then r.secs = plan.secs; r.legs = plan.legs end
				n = n + 1
				if n >= MAX_PLAN and #here > 0 then break end
			end
		end
		table.sort(list, function(a, b)
			if a.secs and b.secs then return a.secs < b.secs end
			if a.secs or b.secs then return a.secs ~= nil end
			if a.yards and b.yards then return a.yards < b.yards end
			return (a.yards ~= nil) and not b.yards
		end)
	end
	for _, r in ipairs(list) do r.zone = Zone(r.mapID) end
	rankCache[itemID] = { key = key, t = now, list = list }
	return list
end

function V.Nearest(itemID)
	return V.Ranked(itemID)[1]
end

-- "320 yd", "about 4 min, fly to Crossroads", "other continent"
function V.HowFar(r)
	if not r then return "" end
	local first
	for _, l in ipairs(r.legs or {}) do
		if l.kind ~= "walk" then first = l break end
	end
	if r.yards and not first then return U.Yards(r.yards) end
	if r.secs then
		local mins = math.max(1, math.floor(r.secs / 60 + 0.5))
		local say = first and ns.Travel.Say(first)
		return ("about %d min%s"):format(mins, say and (", " .. say) or "")
	end
	return r.yards and U.Yards(r.yards) or "another continent"
end

function V.Label(r)
	return r.name .. (r.title and (" <" .. r.title .. ">") or "")
end

-- Head to the nearest seller. Returns the seller (or nil) and says so in chat.
function V.Go(itemID, quiet)
	itemID = tonumber(itemID)
	local name = V.ItemName(itemID) or ("item " .. tostring(itemID))
	local r = itemID and V.Nearest(itemID)
	if not r then
		if not quiet then
			local msg = V.Sold(itemID) and ("Can't place a vendor for %s from here (your position is hidden).")
				or ("No vendor of your faction is known to sell %s.")
			if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg:format(name), 1, 0.82, 0) else U.Print(msg:format(name)) end
		end
		return nil
	end
	ns.Pins.SetTarget(r.mapID, r.x, r.y, V.Label(r), V.ICON)
	if not quiet then
		U.Print(("Heading to %s, %s, for %s (%s)."):format(V.Label(r), r.zone or "?", name, V.HowFar(r)))
	end
	V.Remember(itemID)
	return r
end

-- recently searched items, newest first (shared by all your characters)
function V.Remember(itemID)
	local db = ns.db
	if not (db and itemID) then return end
	db.shopRecent = db.shopRecent or {}
	local r = db.shopRecent
	for i = #r, 1, -1 do if r[i] == itemID then table.remove(r, i) end end
	table.insert(r, 1, itemID)
	while #r > 10 do table.remove(r) end
	if V.frame and V.frame:IsShown() then V.Fill() end
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
function V.TipLines(tip, itemID)
	if not (ns.db and S().shopTips ~= false and V.Sold(itemID)) then return end
	local r = V.Nearest(itemID)
	if not r then return end
	tip:AddLine(("Sold by %s, %s (%s)"):format(V.Label(r), r.zone or "?", V.HowFar(r)), 0.5, 0.8, 1, true)
	tip:AddLine("Alt+click: route to the nearest seller (MapPal)", 0.5, 0.8, 1)
end

---------------------------------------------------------------------------
-- The search window
---------------------------------------------------------------------------
local ROWS = 9
local function NotePal()
	local api = rawget(_G, "NotePalAPI")
	return type(api) == "table" and type(api.Set) == "function" and api or nil
end
V.NotePal = NotePal

-- "Buy 20 Leaded Vial" on your NotePal list (as an item link when the game knows it)
function V.AddToNotePal(itemID, count)
	local api = NotePal()
	if not api then return false end
	local name = V.ItemName(itemID)
	local link = select(2, U.ItemInfo(itemID))
	local ok = pcall(api.Set, "MapPal", "buy:" .. itemID, { text = ("Buy %d %s"):format(count or 20, type(link) == "string" and link or name) })
	if ok then U.Print(("Added \"Buy %d %s\" to NotePal. Alt+click it there to head to a seller."):format(count or 20, name)) end
	return ok
end

local function Icon(id)
	if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
	return GetItemIcon and GetItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function RowTip(row)
	if not row.id then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(row.id) else GameTooltip:SetText(V.ItemName(row.id) or "?") end
	local list = V.Ranked(row.id)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(("Sold by %d vendor%s of your faction:"):format(#list, #list == 1 and "" or "s"), 1, 0.82, 0)
	for i = 1, math.min(5, #list) do
		local r = list[i]
		GameTooltip:AddDoubleLine(V.Label(r) .. ", " .. (r.zone or "?"), V.HowFar(r), 1, 1, 1, 0.7, 0.7, 0.7)
	end
	if #list > 5 then GameTooltip:AddLine(("and %d more"):format(#list - 5), 0.6, 0.6, 0.6) end
	GameTooltip:AddLine("Click: route to the nearest seller", 0.5, 0.8, 1)
	if NotePal() then GameTooltip:AddLine("Right-click: add \"Buy 20\" to your NotePal list", 0.5, 0.8, 1) end
	GameTooltip:Show()
end

local function Build()
	local f = ns.Kit.Window({ name = "MapPalShop", title = "Where to buy", width = 340, height = 96 + ROWS * 30,
		pos = function() ns.db.shopWin = ns.db.shopWin or {}; return ns.db.shopWin end })
	local box = CreateFrame("EditBox", "MapPalShopSearch", f, "InputBoxTemplate")
	box:SetSize(290, 20)
	box:SetPoint("TOPLEFT", 26, -32)
	box:SetAutoFocus(false)
	box:SetScript("OnTextChanged", function() V.Fill() end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		local first = f.rows[1]
		if first and first.id then V.Go(first.id) end
	end)
	f.box = box
	local hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	hint:SetPoint("LEFT", 2, 0)
	hint:SetText("Type an item: Leaded Vial, Ankh, Arcane Powder...")
	f.hint = hint
	f.head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.head:SetPoint("TOPLEFT", 22, -58)
	f.head:SetJustifyH("LEFT")
	f.rows = {}
	for i = 1, ROWS do
		local r = CreateFrame("Button", nil, f)
		r:SetSize(304, 28)
		r:SetPoint("TOPLEFT", 18, -72 - (i - 1) * 30)
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(24, 24)
		r.icon:SetPoint("LEFT", 2, 0)
		r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 0)
		r.name:SetWidth(270)
		r.name:SetJustifyH("LEFT")
		r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, 0)
		r.sub:SetWidth(270)
		r.sub:SetJustifyH("LEFT")
		r:SetScript("OnClick", function(self, which)
			if not self.id then return end
			if which == "RightButton" then
				if NotePal() then V.AddToNotePal(self.id, 20) end
			else
				U.Guard("heading to a vendor", V.Go, self.id)
			end
		end)
		r:SetScript("OnEnter", function(self) U.Guard("showing sellers", RowTip, self) end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.rows[i] = r
	end
	f:SetScript("OnShow", function() V.Fill() end)
	return f
end

-- Shows what matches the search box (or your recent searches).
function V.Fill()
	local f = V.frame
	if not f then return end
	local q = f.box:GetText() or ""
	f.hint:SetShown(q == "")
	local items
	if #q >= 2 then
		items = V.Search(q, ROWS)
		f.head:SetText(#items == 0 and "No vendor of your faction sells anything by that name."
			or items.more and ("Nearest seller of each (%d more: type more of the name)"):format(items.more)
			or "Nearest seller of each:")
	else
		items = {}
		for _, id in ipairs(ns.db.shopRecent or {}) do
			if V.Sold(id) and #items < ROWS then items[#items + 1] = { id = id, name = V.ItemName(id) } end
		end
		f.head:SetText(#items > 0 and "Recent:" or "")
	end
	for i, r in ipairs(f.rows) do
		local it = items[i]
		r.id = it and it.id
		r:SetShown(it ~= nil)
		if it then
			r.icon:SetTexture(Icon(it.id))
			local q2 = select(3, U.ItemInfo(it.id))
			r.name:SetText("|c" .. ns.Kit.QualityHex(q2) .. it.name .. "|r")
			local n = V.Nearest(it.id)
			r.sub:SetText(n and ("%s, %s - %s"):format(V.Label(n), n.zone or "?", V.HowFar(n)) or "can't tell from here")
		end
	end
end

function V.Toggle()
	if not ns.db then return end
	if not V.frame then V.frame = Build() end
	if V.frame:IsShown() then V.frame:Hide() else V.frame:Show(); V.Fill() end
end
