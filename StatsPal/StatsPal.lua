-- StatsPal 0.8.0: your Statistics (the C window's Statistics tab: kills, deaths, gold...) and any player's, side by side.
-- Other players' stats come from the server the classic way: SetAchievementComparisonUnit -> INSPECT_ACHIEVEMENT_READY
-- -> GetComparisonStatistic (verified on Forever 2026-11-29). Opens by itself beside the Inspect window.
local ADDON, ns = ...
local db
local unpack = unpack or table.unpack

local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function Call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

-- display text for a value, never doing math or comparisons on a secret; nil when empty
local function Text(v)
	if v == nil then return nil end
	if Secret(v) then return "|cffff8800hidden|r" end
	v = tostring(v)
	if v == "" or v == "--" or v == "-" or v == "0" then return nil end
	return v
end

---------------------------------------------------------------------------
-- Reading statistics
---------------------------------------------------------------------------

local stats = {}      -- { id, name, lname, cat, catName, index, me, them }
local log = {}
local view = { mode = "me" }   -- mode "me" or "them"; name/level/race/class/unit of who "them" is

local function Log(msg)
	log[#log + 1] = date("%H:%M:%S ") .. msg
	while #log > 6 do table.remove(log, 1) end
end

local function CategoryList()
	local ok, list = Call(GetStatisticsCategoryList)
	if ok and type(list) == "table" then return list end
	return {}
end

-- Forever: GetStatistic(cat, index) -> quantity, skip, statID. Retail: GetStatistic(statID) -> text.
local function ReadStat(cat, i)
	local ok, a, _, c = Call(GetStatistic, cat, i)
	if ok and type(c) == "number" and not Secret(c) then
		local _, name = select(2, Call(GetAchievementInfo, c))
		return c, name, a
	end
	local ok2, id, name = Call(GetAchievementInfo, cat, i)
	if ok2 and type(id) == "number" then
		local ok3, v = Call(GetStatistic, id)
		return id, name, ok3 and v or nil
	end
end

local function ReadMine()
	local old = {}
	for _, s in ipairs(stats) do old[s.id] = s.them end
	wipe(stats)
	for _, cat in ipairs(CategoryList()) do
		local okN, n = Call(GetCategoryNumAchievements, cat, true)
		if not okN or type(n) ~= "number" then okN, n = Call(GetCategoryNumAchievements, cat) end
		local _, catName = Call(GetCategoryInfo, cat)
		if okN and type(n) == "number" and not Secret(n) then
			for i = 1, n do
				local id, name, value = ReadStat(cat, i)
				if id then
					name = (type(name) == "string" and not Secret(name)) and name or ("#" .. id)
					stats[#stats + 1] = { id = id, name = name, lname = name:lower(), cat = cat,
						catName = (type(catName) == "string" and not Secret(catName)) and catName or "",
						index = i, me = value, them = old[id] }
				end
			end
		end
	end
	Log(("Read %d of your statistics."):format(#stats))
end

local function ReadTheirs()
	local got = 0
	for _, s in ipairs(stats) do
		local ok, v = Call(GetComparisonStatistic, s.id)
		if not (ok and Text(v)) then ok, v = Call(GetComparisonStatistic, s.cat, s.index) end
		s.them = ok and v or nil
		if Text(s.them) then got = got + 1 end
	end
	return got
end

-- find a stat by name: exact match first, then "starts with", then "contains"
local function Find(patterns)
	if type(patterns) == "string" then patterns = { patterns } end
	for pass = 1, 3 do
		for _, p in ipairs(patterns) do
			for _, s in ipairs(stats) do
				if (pass == 1 and s.lname == p) or (pass == 2 and s.lname:sub(1, #p) == p)
					or (pass == 3 and s.lname:find(p, 1, true)) then
					return s
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Asking the server about a player
---------------------------------------------------------------------------

local pending
local status = { text = "", color = { 0.8, 0.8, 0.8 } }
local Refresh   -- forward

local function SetStatus(text, r, g, b)
	status.text, status.color = text, { r or 0.8, g or 0.8, b or 0.8 }
end

local function UnitInfo(unit)
	local name = UnitName(unit)
	if Secret(name) then name = nil end
	local level = UnitLevel(unit)
	if Secret(level) then level = nil end
	local race = UnitRace(unit)
	local className, classFile = UnitClass(unit)
	return { name = name or "?", level = level, race = (not Secret(race)) and race or nil,
		class = (not Secret(className)) and className or nil, classFile = (not Secret(classFile)) and classFile or nil }
end

-- Blizzard's Achievement window (once loaded) always listens for INSPECT_ACHIEVEMENT_READY and, when it is not in
-- comparison mode itself, errors in AchievementFrameComparison_UpdateStatusBars (GetCategoryNumAchievements usage,
-- Blizzard_AchievementUI.lua:882, seen 2026-12-05). While our own request is out, that frame stops listening.
-- UnregisterEvent/RegisterEvent are plain C calls on the frame and change no Blizzard Lua variables.
local quieted
local function QuietBlizzard()
	local f = AchievementFrameComparison
	if quieted or not f or f:IsShown() then return end
	if Call(f.UnregisterEvent, f, "INSPECT_ACHIEVEMENT_READY") then quieted = f end
end
local function UnquietBlizzard()
	if not quieted then return end
	Call(quieted.RegisterEvent, quieted, "INSPECT_ACHIEVEMENT_READY")
	quieted = nil
end

local function AskUnit(unit)
	unit = unit or "target"
	if not UnitExists(unit) or not UnitIsPlayer(unit) or UnitIsUnit(unit, "player") then
		SetStatus("Click another player so they're your target, then click Target.", 1, 0.82, 0)
		Refresh(); return
	end
	if type(SetAchievementComparisonUnit) ~= "function" then
		SetStatus("This game version can't ask for other players' stats.", 1, 0.3, 0.3); Refresh(); return
	end
	if #stats == 0 then ReadMine() end
	for _, s in ipairs(stats) do s.them = nil end
	view.mode = "them"
	view.unit = unit
	view.info = UnitInfo(unit)
	QuietBlizzard()
	Call(ClearAchievementComparisonUnit)
	if CanInspect and Call(CanInspect, unit) and not (InspectFrame and InspectFrame:IsShown()) then
		Call(NotifyInspect, unit)
	end
	local ok, err = Call(SetAchievementComparisonUnit, unit)
	if not ok then
		UnquietBlizzard()
		SetStatus("The game refused: " .. tostring(err), 1, 0.3, 0.3); Refresh(); return
	end
	pending = { name = view.info.name, started = GetTime() }
	SetStatus("Asking the server about " .. view.info.name .. "...")
	Log("Asked the server about " .. view.info.name .. ".")
	C_Timer.After(10, function()
		if pending and GetTime() - pending.started >= 9.5 then
			if ReadTheirs() > 0 then
				SetStatus("")
			else
				SetStatus("No answer about " .. pending.name .. ". Stand closer and click Target again.", 1, 0.3, 0.3)
			end
			pending = nil
			Call(ClearAchievementComparisonUnit)
			UnquietBlizzard()
			Refresh()
		end
	end)
	Refresh()
end

local function ShowMe()
	if pending then   -- drop a comparison still on its way, so its answer can't replace your stats
		pending = nil
		Call(ClearAchievementComparisonUnit)
		UnquietBlizzard()
	end
	ReadMine()
	view.mode = "me"
	SetStatus("")
	Refresh()
end

---------------------------------------------------------------------------
-- What the Overview shows (matched by statistic name; rows the game doesn't have are left out)
---------------------------------------------------------------------------

local TILES = {
	{ icon = "Ability_DualWield", label = "Creatures killed", stat = { "creatures killed", "total kills" },
		sub = { "critters killed" }, subLabel = "critters" },
	{ icon = "INV_Misc_Book_08", label = "Quests completed", stat = { "quests completed" },
		sub = { "quests abandoned" }, subLabel = "abandoned" },
	{ icon = "INV_Misc_Bone_HumanSkull_01", label = "Deaths", stat = { "total deaths" },
		sub = { "deaths from falling" }, subLabel = "from falling" },
	{ icon = "INV_Misc_Coin_02", label = "Most gold owned", stat = { "most gold ever owned" },
		sub = { "total gold acquired" }, subLabel = "earned" },
}

-- columns of sections; each row: label, name patterns
local COLUMNS = {
	{
		{ title = "Combat", icon = "Ability_MeleeDamage", rows = {
			{ "Killing blows", { "killing blows", "total killing blows" } },
			{ "Damage done", { "total damage done", "damage done" } },
			{ "Healing done", { "total healing done", "healing done" } },
			{ "Largest hit dealt", { "largest hit dealt" } },
			{ "Largest hit taken", { "largest hit received", "largest hit taken" } },
			{ "Largest heal", { "largest heal cast", "largest heal" } },
			{ "Times camped", { "times camped" } },
		} },
		{ title = "Deaths", icon = "Spell_Shadow_DeathCoil", rows = {
			{ "From falling", { "deaths from falling" } },
			{ "From drowning", { "deaths from drowning" } },
			{ "From fatigue", { "deaths from fatigue" } },
			{ "From Hogger", { "deaths from hogger" } },
			{ "From other players", { "deaths from other players", "killed by horde", "killed by alliance" } },
			{ "In dungeons", { "deaths in 5-player dungeons", "deaths in dungeons" } },
			{ "In raids", { "total deaths in 40-player raids", "deaths in raids" } },
		} },
	},
	{
		{ title = "Adventure", icon = "INV_Misc_Map_01", rows = {
			{ "Dungeons entered", { "dungeons entered", "dungeon runs" } },
			{ "Raids entered", { "raids entered" } },
			{ "Flight paths", { "flight paths taken", "flight paths" } },
			{ "Hearthstone uses", { "number of times hearthed", "hearthstone" } },
			{ "Summons accepted", { "summons accepted", "summon" } },
			{ "Factions exalted", { "factions at exalted", "exalted" } },
			{ "Talent respecs", { "talent tree respecs" } },
		} },
		{ title = "Wealth", icon = "INV_Misc_Coin_01", rows = {
			{ "Gold acquired", { "total gold acquired" } },
			{ "Gold looted", { "gold looted" } },
			{ "Quest rewards", { "gold from quest rewards" } },
			{ "Vendor sales", { "gold from vendors" } },
			{ "Auction sales", { "gold earned from auctions" } },
			{ "Per day", { "average gold earned per day" } },
			{ "Spent on travel", { "gold spent on travel" } },
			{ "Spent at barbers", { "gold spent at barber shops" } },
		} },
	},
	{
		{ title = "Player vs. Player", icon = "INV_BannerPVP_02", rows = {
			{ "Honorable kills", { "honorable kills", "total honorable kills" } },
			{ "Battlegrounds won", { "battlegrounds won" } },
			{ "Battlegrounds played", { "battlegrounds played" } },
			{ "Duels won", { "duels won" } },
			{ "Duels lost", { "duels lost" } },
			{ "Flags captured", { "flags captured" } },
		} },
		{ title = "Consumed & Collected", icon = "INV_Misc_Food_15", rows = {
			{ "Food eaten", { "food eaten" } },
			{ "Drinks", { "beverages consumed", "drinks" } },
			{ "Health potions", { "health potions consumed", "health potions" } },
			{ "Mana potions", { "mana potions consumed", "mana potions" } },
			{ "Bandages used", { "bandages used", "bandages" } },
			{ "Epic items", { "epic items looted", "epic items" } },
			{ "Mounts", { "mounts owned", "mounts" } },
		} },
	},
}

local FUN = { { "hugs", { "number of hugs", "hugs" } }, { "waves", { "total waves", "waves" } },
	{ "cheers", { "total cheers", "cheers" } }, { "facepalms", { "total facepalms", "facepalms" } },
	{ "LOLs", { "total lols", "lols" } }, { "dances", { "total dances", "dances" } } }

---------------------------------------------------------------------------
-- Panel (0.7.0: built from the Pal kit: the game's window, bottom tabs, a
-- sunken panel, gold section headings, label left / number right)
---------------------------------------------------------------------------

local Kit = ns.Kit
local W, H = 720, 580
local panel
local Compare
local tab = "overview"
local DASH = "-"

local function Icon(name) return "Interface\\Icons\\" .. name end

local function Value(s, who) return s and Text(s[who]) end

-- plain numbers only (money strings carry coin icons): 1 = they have more, -1 = less, nil = can't tell
local function Num(v)
	if v == nil then return 0 end
	if Secret(v) then return nil end
	v = tostring(v)
	if v == "" or v == "--" or v == "-" then return 0 end
	if v:find("|", 1, true) then return nil end
	return tonumber((v:gsub(",", "")))
end
Compare = function(s)
	local a, b = Num(s.them), Num(s.me)
	if not a or not b or a == b then return nil end
	return a > b and 1 or -1
end

local function Button(parent, text, w, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 22)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end

local IW = W - 24          -- inside the sunken panel
local function BuildTiles(p)
	p.tiles = {}
	local tw = (IW - 16) / 4
	for i, def in ipairs(TILES) do
		local t = CreateFrame("Frame", nil, p.overview)
		t:SetSize(tw - 8, 48)
		t:SetPoint("TOPLEFT", 8 + (i - 1) * tw, -8)
		local ic = t:CreateTexture(nil, "ARTWORK")
		ic:SetSize(36, 36)
		ic:SetPoint("LEFT", 0, 0)
		ic:SetTexture(Icon(def.icon))
		ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		t.label:SetPoint("TOPLEFT", ic, "TOPRIGHT", 8, 0)
		Kit.Paint(t.label, "label")
		t.label:SetText(def.label)
		t.value = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		t.value:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -2)
		t.sub = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		t.sub:SetPoint("TOPLEFT", t.value, "BOTTOMLEFT", 0, -2)
		Kit.Paint(t.sub, "grey")
		t.def = def
		t:EnableMouse(true)
		t:SetScript("OnEnter", function(self)
			if not self.statName then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:SetText(self.statName, 1, 1, 1)
			GameTooltip:Show()
		end)
		t:SetScript("OnLeave", function() GameTooltip:Hide() end)
		p.tiles[i] = t
	end
end

local ROW = 16
local CW = (IW - 16) / 3   -- column width
local function BuildSections(p)
	p.sections = {}
	for c, col in ipairs(COLUMNS) do
		for _, def in ipairs(col) do
			local sec = { def = def, col = c, rows = {} }
			local f = CreateFrame("Frame", nil, p.overview)
			f:SetSize(CW - 14, 30)
			sec.frame = f
			local head = Kit.Section(f, def.title, CW - 14, Icon(def.icon))
			head:SetPoint("TOPLEFT", 0, 0)
			for r = 1, #def.rows do sec.rows[r] = Kit.Row(f, CW - 14) end
			p.sections[#p.sections + 1] = sec
		end
	end
	p.fun = Kit.Note(p.overview, "", IW - 20)
	p.fun:SetPoint("BOTTOMLEFT", 10, 8)
	p.fun:SetJustifyH("CENTER")
end

local function YoursTip(s)
	return function(tip)
		tip:SetText(s.name, 1, 1, 1)
		tip:AddDoubleLine("You", Value(s, "me") or "0", 0.8, 0.8, 0.8, 1, 1, 1)
	end
end

local function PaintOverview()
	local p = panel
	local them = view.mode == "them"
	local who = them and "them" or "me"
	for _, t in ipairs(p.tiles) do
		local s = Find(t.def.stat)
		t.statName = s and s.name
		t.value:SetText(Value(s, who) or "0")
		if them then
			t.sub:SetText("you: " .. (Value(s, "me") or "0"))
		else
			local sub = Find(t.def.sub)
			t.sub:SetText(sub and ((Value(sub, "me") or "0") .. " " .. t.def.subLabel) or "")
		end
	end
	local y = { 0, 0, 0 }
	for _, sec in ipairs(p.sections) do
		local shown = 0
		for r, def in ipairs(sec.def.rows) do
			local row = sec.rows[r]
			local s = Find(def[2])
			if s then
				shown = shown + 1
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", 0, -22 - (shown - 1) * ROW)
				local kind
				if them then
					local cmp = Compare(s)
					kind = cmp == 1 and "good" or (cmp == -1 and "bad") or nil
				end
				row:Set(def[1], Value(s, who) or DASH, kind, them and YoursTip(s) or { s.name })
				row:Show()
			else
				row:Hide()
			end
		end
		local f = sec.frame
		if shown > 0 then
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", 8 + (sec.col - 1) * CW, -66 - y[sec.col])
			f:Show()
			y[sec.col] = y[sec.col] + 22 + shown * ROW + 12
		else
			f:Hide()
		end
	end
	local parts = {}
	for _, def in ipairs(FUN) do
		local s = Find(def[2])
		local v = Value(s, who)
		if v then parts[#parts + 1] = Kit.Color("white", v) .. " " .. def[1] end
	end
	p.fun:SetText(table.concat(parts, "   "))
end

-- All stats: grouped by the game's own categories
local LIST_ROWS = 27
local listOffset = 0
local listItems = {}

local function BuildList(p)
	local l = p.list
	l.rows = {}
	local w = IW - 16
	l.h1 = l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	l.h1:SetPoint("TOPRIGHT", -118, -6)
	l.h2 = l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	l.h2:SetPoint("TOPRIGHT", -12, -6)
	for r = 1, LIST_ROWS do
		local row = CreateFrame("Frame", nil, l)
		row:SetSize(w, ROW)
		row:SetPoint("TOPLEFT", 8, -22 - (r - 1) * ROW)
		row.head = Kit.Section(row, "", w)
		row.head:SetAllPoints()
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.name:SetPoint("LEFT", 4, 0)
		row.name:SetWidth(w - 240)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		Kit.Paint(row.name, "label")
		row.a = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.a:SetPoint("RIGHT", -110, 0)
		row.b = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.b:SetPoint("RIGHT", -4, 0)
		l.rows[r] = row
	end
	l.pos = Kit.Note(l, "")
	l.pos:SetPoint("BOTTOMLEFT", 12, 8)
end

local function PaintList()
	local l = panel.list
	local them = view.mode == "them"
	wipe(listItems)
	local last
	for _, s in ipairs(stats) do
		if s.catName ~= last then
			listItems[#listItems + 1] = { header = s.catName ~= "" and s.catName or "Other" }
			last = s.catName
		end
		listItems[#listItems + 1] = s
	end
	listOffset = math.max(0, math.min(listOffset, #listItems - LIST_ROWS))
	l.h1:SetText(them and (view.info.name or "Them") or "")
	l.h2:SetText("You")
	for r = 1, LIST_ROWS do
		local row, it = l.rows[r], listItems[listOffset + r]
		if not it then
			row:Hide()
		elseif it.header then
			row.head:SetText(it.header)
			row.head:Show()
			row.name:SetText("")
			row.a:SetText(""); row.b:SetText("")
			row:Show()
		else
			row.head:Hide()
			row.name:SetText(it.name)
			if them then
				row.a:SetText(Text(it.them) or DASH)
				local cmp = Compare(it)
				Kit.Paint(row.a, cmp == 1 and "good" or (cmp == -1 and "bad") or "white")
				row.b:SetText(Kit.Color("grey", Text(it.me) or DASH))
			else
				row.a:SetText("")
				row.b:SetText(Text(it.me) or DASH)
			end
			row:Show()
		end
	end
	l.pos:SetText(#listItems > 0 and ("%d-%d of %d. Scroll with the mouse wheel."):format(listOffset + 1,
		math.min(listOffset + LIST_ROWS, #listItems), #listItems) or "")
end

local function PaintHeader()
	local p = panel
	local them = view.mode == "them"
	local info = them and view.info or UnitInfo("player")
	local unit = them and view.unit or "player"
	if unit and UnitExists(unit) then Kit.Portrait(p, unit) end
	p:SetKitTitle(info.name or "?")
	local color = info.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.classFile]
	local class = info.class or ""
	if color and color.r and class ~= "" then
		class = ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, class)
	end
	p.desc:SetText(("Level %s %s %s"):format(info.level and tostring(info.level) or "?", info.race or "", class))
	-- status (asking, errors) wins; else, when comparing, what the colours mean
	if status.text ~= "" then
		p.status:SetText(status.text)
		p.status:SetTextColor(unpack(status.color))
	elseif them then
		p.status:SetText(Kit.Color("good", "Green") .. Kit.Color("grey", ": more than you.  ")
			.. Kit.Color("bad", "Red") .. Kit.Color("grey", ": less. Hover a row for yours."))
		p.status:SetTextColor(1, 1, 1)
	else
		p.status:SetText("")
	end
	p.inspect:SetText("Open with Inspect: " .. (db.withInspect and "On" or "Off"))
	p:SelectTab(tab)
end

function Refresh()
	if not panel or not panel:IsShown() then return end
	PaintHeader()
	panel.overview:SetShown(tab == "overview")
	panel.list:SetShown(tab == "list")
	if tab == "overview" then PaintOverview() else PaintList() end
end

local function Build()
	local p = Kit.Window({ name = "StatsPalFrame", title = "StatsPal", width = W, height = H, portrait = true,
		tabs = { { "overview", "Overview" }, { "list", "All stats" } },
		onTab = function(name) tab = name; Refresh() end })
	p:ClearAllPoints()
	p:SetPoint("CENTER")

	p.desc = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.desc:SetPoint("TOPLEFT", 70, -34)
	Kit.Paint(p.desc, "label")

	local me = Button(p, "Me", 60, ShowMe)
	local target = Button(p, "Target", 70, function() AskUnit("target") end)
	local refresh = Button(p, "Refresh", 76, function()
		if view.mode == "them" and view.unit and UnitExists(view.unit) then AskUnit(view.unit) else ShowMe() end
	end)
	refresh:SetPoint("TOPRIGHT", -12, -28)
	target:SetPoint("RIGHT", refresh, "LEFT", -4, 0)
	me:SetPoint("RIGHT", target, "LEFT", -4, 0)
	p.status = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.status:SetPoint("TOPLEFT", 70, -56)
	p.status:SetPoint("TOPRIGHT", -12, -56)
	p.status:SetJustifyH("LEFT")

	p.inset = Kit.Inset(p)
	p.inset:SetPoint("TOPLEFT", 12, -74)
	p.inset:SetPoint("BOTTOMRIGHT", -12, 36)

	p.overview = CreateFrame("Frame", nil, p.inset)
	p.overview:SetAllPoints()
	BuildTiles(p)
	BuildSections(p)

	p.list = CreateFrame("Frame", nil, p.inset)
	p.list:SetAllPoints()
	BuildList(p)
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, delta)
		if tab == "list" then listOffset = listOffset - delta * 4; PaintList() end
	end)

	p.inspect = Button(p, "", 170, function()
		if InCombatLockdown and InCombatLockdown() then return end
		db.withInspect = not db.withInspect
		StatsPal_SetInspectMacro()
		Refresh()
	end)
	p.inspect:SetPoint("BOTTOMRIGHT", -12, 8)
	p.inspect:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Open with Inspect", 1, 1, 1)
		GameTooltip:AddLine("When on, this panel opens next to the Inspect window with that player's stats.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	p.inspect:SetScript("OnLeave", function() GameTooltip:Hide() end)

	p:SetScript("OnShow", Refresh)
	p:Hide()
	return p
end

local dockHost   -- the window the panel is docked to (see StatsPal_ShowBeside), nil when it stands alone

local function Open()
	panel = panel or Build()
	if #stats == 0 then ReadMine() end
	panel:Show()
	Refresh()
end

local function Toggle()
	if panel and panel:IsShown() then panel:Hide(); return end
	if view.mode == "them" and not (view.unit and UnitExists(view.unit)) then view.mode = "me" end
	if panel then panel:ClearAllPoints(); panel:SetPoint("CENTER") end
	dockHost = nil
	Open()
end

-- Docked beside another window (WarlockPal's character sheet, Statistics tab): always your own stats, placed
-- against the host's right edge (left edge if there's no room on the right), and closed when the host closes.
-- Called again while docked to the same host with your stats showing, it closes (the tab works as a toggle).
function StatsPal_ShowBeside(host)
	if not host then Toggle(); return end
	if panel and panel:IsShown() and dockHost == host and view.mode == "me" then panel:Hide(); return end
	panel = panel or Build()
	ShowMe()
	dockHost = host
	if not host.statsPalDockHooked then
		host.statsPalDockHooked = true
		host:HookScript("OnHide", function(self)
			if dockHost == self and panel and panel:IsShown() then panel:Hide() end
		end)
	end
	panel:ClearAllPoints()
	local right, screen = host:GetRight(), UIParent:GetRight()
	local w = panel:GetWidth() * panel:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if right and screen and right * host:GetEffectiveScale() / UIParent:GetEffectiveScale() + w > screen
		and (host:GetLeft() or 0) * host:GetEffectiveScale() / UIParent:GetEffectiveScale() >= w then
		panel:SetPoint("TOPRIGHT", host, "TOPLEFT", -4, 0)
	else
		panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, 0)
	end
	Open()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local function HookInspectFrame()
	if not InspectFrame or InspectFrame.statsPalHooked then return end
	InspectFrame.statsPalHooked = true
	InspectFrame:HookScript("OnShow", function(self)
		if not db.withInspect then return end
		local unit = self.unit or "target"
		C_Timer.After(0.2, function()
			Open()
			panel:ClearAllPoints()
			panel:SetPoint("TOPLEFT", InspectFrame, "TOPRIGHT", 4, 0)
			dockHost = nil
			AskUnit(unit)
		end)
	end)
	InspectFrame:HookScript("OnHide", function()
		if db.withInspect and panel and panel:IsShown() and view.mode == "them" then panel:Hide() end
	end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("INSPECT_ACHIEVEMENT_READY")
events:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" then
		if arg == ADDON then
			StatsPalDB = StatsPalDB or {}
			db = StatsPalDB
			if db.withInspect == nil then db.withInspect = true end
			db.angle = db.angle or 320
			StatsPal_InitButton()
			local ok, err = pcall(StatsPal_OptionsPage)
			if not ok and geterrorhandler then geterrorhandler()(err) end
			HookInspectFrame()
		elseif arg == "Blizzard_InspectUI" then
			HookInspectFrame()
		elseif arg == "Blizzard_AchievementUI" and pending then
			QuietBlizzard()
		end
		return
	end
	if not pending then return end
	local got = ReadTheirs()
	if got > 0 then
		SetStatus("")
		Log(("%d stats came through for %s."):format(got, pending.name))
	else
		SetStatus("The server answered, but " .. pending.name .. "'s stats came back empty.", 1, 0.6, 0)
	end
	pending = nil
	Call(ClearAchievementComparisonUnit)
	C_Timer.After(0.5, function() if not pending then UnquietBlizzard() end end)
	Refresh()
end)

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------

local mb

local function Place()
	local a = math.rad(db.angle)
	local r = Minimap:GetWidth() / 2 + 10
	mb:ClearAllPoints()
	mb:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	db.angle = math.deg(math.atan2(y / scale - my, x / scale - mx)) % 360
	Place()
end

-- Left click inspects your target the way /inspect does: the button is a SecureActionButton whose left click runs
-- the macro "/inspect", so Blizzard opens its own Inspect window untainted (0.4.0 called InspectUnit from addon code,
-- which tainted that window: CopyToClipboard() was blocked and blamed on StatsPal, 2026-12-05). The Inspect window's
-- OnShow hook then opens this panel beside it. Our Lua below only runs after the secure part.
local function TargetIsOtherPlayer()
	return UnitExists("target") and UnitIsPlayer("target") and not UnitIsUnit("target", "player")
end

local function LeftClick(secureInspected)
	if TargetIsOtherPlayer() then
		local canInspect = CanInspect and select(2, Call(CanInspect, "target"))
		if secureInspected and canInspect then return end   -- the Inspect window opens; its hook shows the panel
		Open()                                              -- too far to inspect, or Open with Inspect is off
		AskUnit("target")
		return
	end
	Toggle()
end

-- the secure "/inspect" only while "Open with Inspect" is on; attributes can't change in combat
local function SetInspectMacro()
	if not mb or (InCombatLockdown and InCombatLockdown()) then return end
	if db.withInspect then
		mb:SetAttribute("type1", "macro")
		mb:SetAttribute("macrotext1", "/inspect")
	else
		mb:SetAttribute("type1", nil)
		mb:SetAttribute("macrotext1", nil)
	end
end
StatsPal_SetInspectMacro = SetInspectMacro

function StatsPal_InitButton()
	if not Minimap or mb then return end
	local ok, b = pcall(CreateFrame, "Button", "StatsPalMinimapButton", Minimap, "SecureActionButtonTemplate")
	local secure = ok and b and true or false
	if not secure then b = CreateFrame("Button", "StatsPalMinimapButton", Minimap) end
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17); icon:SetPoint("TOPLEFT", 7, -6)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53); border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	-- Forever fires secure buttons on key DOWN (ActionButtonUseKeyDown); "AnyUp" alone does nothing there.
	b:RegisterForClicks("AnyUp", "AnyDown")
	-- HookScript keeps the template's secure OnClick; act once per click, on the half the secure part used
	b:HookScript("OnClick", function(_, button, down)
		local useDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
		if useDown == nil then useDown = true end
		if (down and true or false) ~= useDown then return end
		if button == "RightButton" then Toggle() else LeftClick(secure and db.withInspect and b:GetAttribute("type1") == "macro") end
	end)
	b:SetScript("OnDragStart", function(self)
		if InCombatLockdown and InCombatLockdown() then return end   -- a secure button can't move in combat
		self:SetScript("OnUpdate", DragUpdate)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ns.Kit.ButtonTip(self, "StatsPal", "your stats, or your target's when it's another player.",
			"always your own stats.")
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	mb = b
	Place()
	SetInspectMacro()
end

function StatsPal_OnAddonCompartmentClick(_, button)
	if button == "LeftButton" then LeftClick() else Toggle() end
end

-- the button is secure, so it can only be shown or hidden out of combat
local function ApplyShown()
	if not mb or (InCombatLockdown and InCombatLockdown()) then return end
	mb:SetShown(not db.minimapHide)
end

-- Esc > Options > AddOns > StatsPal: the way back if the button is hidden.
function StatsPal_OptionsPage()
	ns.Kit.OptionsPage({
		name = "StatsPal",
		notes = "Your Statistics (kills, deaths, gold...) and any player's, side by side. Opens beside the Inspect window.",
		isShown = function() return not db.minimapHide end,
		setShown = function(v) db.minimapHide = not v; ApplyShown() end,
		main = { "Open StatsPal", function() Toggle() end },
		howTo = "Minimap button: left-click for your stats (or your target's, when it is another player), right-click for your own.",
	})
	ApplyShown()
end
