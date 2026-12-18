-- The prep check without opening anything:
--  * at a vendor: a note on top of the merchant window when your gear or bags are low, with Repair and
--    Sell grays buttons
--  * when you join a party: a small note listing only what's low
--  * at a dungeon entrance or meeting stone: a last-chance note naming the nearest repair vendor
-- Nothing shows when you're ready. Each one has a switch in the settings.
local _, ns = ...
local A = {}
ns.Auto = A
local D = ns.Data

local function S() return ns.db.settings end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Ret(ok, ...)
	if not ok or Secret((...)) then return nil end
	return ...
end
local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	return Ret(pcall(fn, ...))
end
local GREY = "|cff9d9d9d"

-- The prep warnings that matter before a dungeon, by key (repair, bags, food, reagents...).
function A.Warnings()
	local out = {}
	for _, c in ipairs(ns.Prep.Checks()) do
		if c.state == "warn" then out[#out + 1] = c end
	end
	return out
end

---------------------------------------------------------------------------
-- Where you are, and how far things are (yards when the game tells us the map's size)
---------------------------------------------------------------------------
local sizes = {}
function A.MapSize(map)
	if sizes[map] ~= nil then return sizes[map] or nil end
	sizes[map] = false
	if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
		local _, a = Safe(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
		local _, b = Safe(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
		if type(a) == "table" and type(b) == "table" and a.x and b.x then
			local w, h = math.abs(a.y - b.y), math.abs(a.x - b.x) -- world x runs north, y runs west
			if w > 0 and h > 0 then sizes[map] = { w, h } end
		end
	end
	return sizes[map] or nil
end

-- yards between two points on one map (percent coordinates); nil if the map's size is unknown
function A.Yards(map, x1, y1, x2, y2)
	local sz = A.MapSize(map)
	if not sz then return nil end
	local dx, dy = (x2 - x1) / 100 * sz[1], (y2 - y1) / 100 * sz[2]
	return math.sqrt(dx * dx + dy * dy)
end

function A.Where()
	if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
	local map = Safe(C_Map.GetBestMapForUnit, "player")
	if not map then return nil end
	local pos = Safe(C_Map.GetPlayerMapPosition, map, "player")
	if type(pos) ~= "table" then return nil end
	local x, y
	if pos.GetXY then x, y = Ret(pcall(pos.GetXY, pos)) else x, y = pos.x, pos.y end
	if not x or Secret(x) or (x == 0 and y == 0) then return nil end
	return map, x * 100, y * 100
end

local DIRS = { "east", "north-east", "north", "north-west", "west", "south-west", "south", "south-east" }
function A.Direction(x1, y1, x2, y2)
	local a = math.deg(math.atan2(y1 - y2, x2 - x1)) % 360 -- map y grows southward
	return DIRS[math.floor((a + 22.5) / 45) % 8 + 1]
end

-- Close to something: within 70 yards, or 1.5% of the map when the size is unknown.
local NEAR_YARDS, NEAR_PCT = 70, 1.5
local function Near(map, x, y, px, py)
	local yd = A.Yards(map, x, y, px, py)
	if yd then return yd <= NEAR_YARDS, yd end
	local d = math.sqrt((px - x) ^ 2 + (py - y) ^ 2)
	return d <= NEAR_PCT, nil
end

-- The dungeon entrance or meeting stone you're standing at: name, key; nil if none.
function A.AtDungeon(map, px, py)
	local P = ns.Places
	if not (P and map) then return nil end
	local function NearestEntrance()
		local best, bd
		for _, e in ipairs(P.entrances) do
			if e[2] == map then
				local d = (e[3] - px) ^ 2 + (e[4] - py) ^ 2
				if not bd or d < bd then best, bd = e, d end
			end
		end
		return best
	end
	for _, e in ipairs(P.entrances) do
		if e[2] == map and Near(map, e[3], e[4], px, py) then return e[1], ("e%d:%.1f:%.1f"):format(map, e[3], e[4]) end
	end
	for _, s in ipairs(P.stones) do
		if s[1] == map and Near(map, s[2], s[3], px, py) then
			local e = NearestEntrance()
			return e and ("the meeting stone for " .. e[1]) or "a meeting stone", ("s%d:%.1f:%.1f"):format(map, s[2], s[3])
		end
	end
	return nil
end

-- Nearest repair vendor friendly to you on this map: { name, title, x, y, yards, dir }
function A.NearestRepair(map, px, py)
	local P = ns.Places
	if not (P and map) then return nil end
	local faction = Safe(UnitFactionGroup, "player")
	local letter = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
	local best, bd
	for _, r in ipairs(P.repair) do
		if r[4] == map and (not letter or r[3]:find(letter, 1, true)) then
			local d = (r[5] - px) ^ 2 + (r[6] - py) ^ 2
			if not bd or d < bd then best, bd = r, d end
		end
	end
	if not best then return nil end
	return { name = best[1], title = best[2], x = best[5], y = best[6], map = map,
		yards = A.Yards(map, px, py, best[5], best[6]), dir = A.Direction(px, py, best[5], best[6]) }
end

function A.RepairText(v)
	if not v then return nil end
	local how = v.yards and (" about %d yd %s"):format(math.floor(v.yards / 10 + 0.5) * 10, v.dir) or (" to the " .. v.dir)
	return ("Nearest repair: |cffffffff%s|r%s,%s"):format(v.name, v.title ~= "" and (" " .. GREY .. "<" .. v.title .. ">|r") or "", how)
end

---------------------------------------------------------------------------
-- The note (a small panel at the top of the screen; never blocks anything)
---------------------------------------------------------------------------
local note
local function BuildNote()
	local f = CreateFrame("Button", "GroupPalNote", UIParent, "BackdropTemplate")
	f:SetSize(340, 60)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:RegisterForClicks("LeftButtonUp")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		ns.db.notePos = { p, rp, x, y }
	end)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0, 0, 0, 0.85)
	end
	local pos = ns.db.notePos
	if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	else f:SetPoint("TOP", UIParent, "TOP", 0, -90) end
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 10, -9)
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
	f.text:SetWidth(320)
	f.text:SetJustifyH("LEFT")
	f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.hint:SetPoint("BOTTOMLEFT", 10, 8)
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	close:SetScript("OnClick", function() f:Hide() end)
	if UISpecialFrames then table.insert(UISpecialFrames, "GroupPalNote") end -- Esc closes it
	f.map = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.map:SetSize(110, 20)
	f.map:SetPoint("BOTTOMRIGHT", -8, 6)
	f.map:SetText("Show on map")
	f:SetScript("OnClick", function() f:Hide(); ns.Window.Open(f.tab or "prep") end)
	f:Hide()
	return f
end

-- title, lines, vendor (optional { map, x, y } for the map button)
-- opts (optional): { hint = text, tab = window tab a click opens }
function A.ShowNote(title, lines, vendor, opts)
	note = note or BuildNote()
	note.title:SetText(ns.Kit.Tex(ns.Kit.ICON, 0) .. " " .. title)
	note.text:SetText(table.concat(lines, "\n"))
	note.hint:SetText(opts and opts.hint or "Click for the full prep check.")
	note.tab = opts and opts.tab or "prep"
	local canMark = vendor and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
	note.map:SetShown(canMark and true or false)
	note.map:SetScript("OnClick", function()
		ns.U.Guard("marking the vendor", function()
			C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(vendor.map, vendor.x / 100, vendor.y / 100))
			if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
		end)
	end)
	local textH = note.text.GetStringHeight and note.text:GetStringHeight() or 0
	note:SetHeight(math.max(48 + 13 * #lines, 44 + (tonumber(textH) or 0)))
	note:Show()
	local shownAt = time()
	note.shownAt = shownAt
	C_Timer.After(20, function() if note.shownAt == shownAt then note:Hide() end end)
end

local function WarnLines(warns)
	local lines = {}
	for _, w in ipairs(warns) do lines[#lines + 1] = ns.Kit.Tex("Interface\\RaidFrame\\ReadyCheck-NotReady", 12) .. " " .. w.text end
	return lines
end
local function NeedsVendor(warns)
	for _, w in ipairs(warns) do if w.key == "repair" or w.key == "bags" or w.key == "food" then return true end end
end

---------------------------------------------------------------------------
-- 1. At a vendor
---------------------------------------------------------------------------
local shop
local function ShopRow(parent, y)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(300, 22)
	r:SetPoint("TOPLEFT", 10, y)
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", 0, 0)
	r.text:SetJustifyH("LEFT")
	r.button = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	r.button:SetSize(90, 20)
	r.button:SetPoint("RIGHT", 0, 0)
	return r
end

local function BuildShop()
	local f = CreateFrame("Frame", "GroupPalMerchantNote", MerchantFrame or UIParent, "BackdropTemplate")
	f:SetSize(320, 56)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0, 0, 0, 0.85)
	end
	if MerchantFrame then f:SetPoint("BOTTOMLEFT", MerchantFrame, "TOPLEFT", 0, 2) else f:SetPoint("CENTER") end
	f.rows = { ShopRow(f, -8), ShopRow(f, -30) }
	f:Hide()
	return f
end

function A.SellGrays()
	if C_MerchantFrame and C_MerchantFrame.SellAllJunkItems then
		C_MerchantFrame.SellAllJunkItems()
		return
	end
	local use = (C_Container and C_Container.UseContainerItem) or UseContainerItem
	local n = 0
	for _, s in ipairs(ns.Prep.Bags().graySlots) do
		if n >= 12 then break end -- the vendor's buyback holds 12
		use(s[1], s[2])
		n = n + 1
	end
end

-- What the merchant note shows: list of { text, buttonText, buttonFn }
function A.ShopLines()
	local lines = {}
	local low, where = ns.Prep.LowestDurability()
	local warnAt = S().repairAt or 50
	if low and low < warnAt then
		local cost, can = Safe(GetRepairAllCost)
		local canRepair = Safe(CanMerchantRepair)
		if canRepair and can and cost and cost > 0 then
			lines[#lines + 1] = { ("|cffff7070%s at %d%%|r  repair all: %s"):format(where or "Gear", low, ns.U.Money(cost)), "Repair", function() RepairAllItems() end }
		else
			lines[#lines + 1] = { ("|cffff7070%s at %d%%|r  " .. GREY .. "this vendor can't repair|r"):format(where or "Gear", low) }
		end
	end
	local bags = ns.Prep.Bags()
	local want = S().bagsAt or 8
	if bags.free < want then
		local t = ("|cffff7070%d bag slots free|r"):format(bags.free)
		if bags.grays > 0 then
			lines[#lines + 1] = { t .. ("  %d gray items: %s"):format(bags.grays, ns.U.Money(bags.grayValue)), "Sell grays", A.SellGrays }
		else
			lines[#lines + 1] = { t .. "  " .. GREY .. "no gray items to sell|r" }
		end
	end
	return lines
end

function A.PaintShop()
	if not (shop and MerchantFrame and MerchantFrame:IsShown()) then if shop then shop:Hide() end return end
	if S().atVendor == false then shop:Hide() return end
	local lines = A.ShopLines()
	for i, r in ipairs(shop.rows) do
		local l = lines[i]
		if l then
			r.text:SetText(l[1])
			r.button:SetShown(l[2] ~= nil)
			if l[2] then
				r.button:SetText(l[2])
				r.button:SetScript("OnClick", function() ns.U.Guard("the vendor note", l[3]); C_Timer.After(0.5, A.PaintShop) end)
			end
			r:Show()
		else
			r:Hide()
		end
	end
	shop:SetHeight(16 + 22 * #lines)
	shop:SetShown(#lines > 0)
end

---------------------------------------------------------------------------
-- 2. Joining a party   3. At a dungeon entrance
---------------------------------------------------------------------------
local wasGrouped
local function InParty() return Safe(IsInGroup) and not Safe(IsInRaid) end

function A.OnGroupChange()
	local now = InParty() and true or false
	local joined = now and wasGrouped == false
	wasGrouped = now
	if not joined or S().onJoin == false or ns.Prep.CurrentDungeon() then return end
	local warns = A.Warnings()
	if #warns == 0 then return end
	local lines = WarnLines(warns)
	local vendor
	if NeedsVendor(warns) then
		local map, px, py = A.Where()
		vendor = A.NearestRepair(map, px, py)
		if vendor then lines[#lines + 1] = A.RepairText(vendor) end
	end
	A.ShowNote("You joined a group. Before the dungeon:", lines, vendor)
end

local reminded = {}
function A.CheckEntrance()
	if S().atEntrance == false then return end
	if Safe(InCombatLockdown) or ns.Prep.CurrentDungeon() then return end
	local map, px, py = A.Where()
	if not map then return end
	local name, key = A.AtDungeon(map, px, py)
	if not name then return end
	if reminded[key] and time() - reminded[key] < 1800 then return end
	reminded[key] = time()
	local warns = A.Warnings()
	if #warns == 0 then return end
	local lines = WarnLines(warns)
	local vendor
	if NeedsVendor(warns) then
		vendor = A.NearestRepair(map, px, py)
		if vendor then lines[#lines + 1] = A.RepairText(vendor) end
	end
	A.ShowNote("Last chance before " .. name:gsub("^the meeting stone for ", "") .. ":", lines, vendor)
	return true
end

function A.Init()
	wasGrouped = InParty() and true or false
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_UPDATE", "UPDATE_INVENTORY_DURABILITY", "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	ev:SetScript("OnEvent", function(_, event)
		if event == "GROUP_ROSTER_UPDATE" then
			C_Timer.After(1, function() ns.U.Guard("the party note", A.OnGroupChange) end)
		elseif event == "MERCHANT_SHOW" then
			shop = shop or BuildShop()
			ns.U.Guard("the vendor note", A.PaintShop)
		elseif event == "MERCHANT_CLOSED" then
			if shop then shop:Hide() end
		elseif shop then
			ns.U.Guard("the vendor note", A.PaintShop)
		end
	end)
	if C_Timer.NewTicker then
		C_Timer.NewTicker(4, function() ns.U.Guard("the dungeon entrance note", A.CheckEntrance) end)
	end
end
