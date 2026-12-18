-- ResellPal's gold autopilot tabs, drawn inside the ResellPal window:
--   Farm  the best gold per hour for you right now: enemies, herbs, ore, fishing
--   Run   what you're really making on this run, your past runs, and the sell plan
-- (the Sell tab next to them prices each bag item for the auction house).
local _, ns = ...
local U = ns.Gold.U
local F = ns.Gold.Farms
local P = ns.Gold.Prices
local Kit = ns.Kit
local W = {}
ns.Gold.Page = W

local ROWS, ROW_H, TOP = 16, 20, -34
local WIDTH = 760
local win     -- our panel inside the ResellPal window's list area
local host    -- the ResellPal window
local tab = "farm"

local function Tip(self)
	local t = rawget(self, "tip")
	if not t then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if type(t) == "function" then t(GameTooltip) else
		GameTooltip:SetText(t[1] or "", 1, 1, 1)
		for i = 2, #t do GameTooltip:AddLine(t[i], 0.8, 0.8, 0.8, true) end
	end
	GameTooltip:Show()
end

local function Row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win)
	r:SetSize(WIDTH - 40, ROW_H)
	r:SetPoint("TOPLEFT", 6, TOP - (i - 1) * ROW_H)
	r:RegisterForClicks("LeftButtonUp")
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 0.82, 0, 0.12)
	r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.left:SetPoint("LEFT", 4, 0)
	r.left:SetJustifyH("LEFT")
	r.left:SetWidth(WIDTH - 260)
	r.left:SetWordWrap(false)
	r.money = Kit.Money(r)
	r.money:SetPoint("RIGHT", -4, 0)
	r.mid = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.mid:SetPoint("RIGHT", r.money, "LEFT", -8, 0)
	r.mid:SetJustifyH("RIGHT")
	r:SetScript("OnClick", function(self) if self.onClick then U.Guard("the window", self.onClick); W.Refresh() end end)
	r:SetScript("OnEnter", Tip)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.rows[i] = r
	return r
end

-- lines: { left=, mid=, money=, kind=, onClick=, tip=, head=true }
local function Show(lines)
	for i = 1, ROWS do
		local l, r = lines[i], Row(i)
		if l then
			r.left:SetText(l.head and Kit.Color("gold", l.left) or (l.left or ""))
			r.mid:SetText(l.mid or "")
			if l.money then r.money:Show(); r.money:Set(l.money, l.kind) else r.money:Hide() end
			r.onClick, r.tip = l.onClick, l.tip
			r:Show()
		else
			r:Hide()
		end
	end
	win.empty:SetShown(#lines == 0)
end

---------------------------------------------------------------------------
-- Farm
local function SkillText(ctx)
	local t = { "level " .. ctx.level }
	local names = { herb = "Herbalism", ore = "Mining", fish = "Fishing", skin = "Skinning" }
	for _, k in ipairs({ "herb", "ore", "skin", "fish" }) do
		if ctx.skills[k] then t[#t + 1] = names[k] .. " " .. ctx.skills[k] end
	end
	return table.concat(t, ", ")
end

local function FarmTip(e, ctx)
	return function(tip)
		local f = e.farm
		local _, _, d = F.Estimate(f, ctx, true)
		tip:SetText(F.Title(f), 1, 1, 1)
		tip:AddLine(F.Where(f) .. (f.minLvl and ("  ·  level " .. f.minLvl .. (f.maxLvl ~= f.minLvl and ("-" .. f.maxLvl) or "")) or ""), 0.62, 0.62, 0.62)
		tip:AddDoubleLine("Gold per hour", U.Money(e.gph), 1, 0.82, 0, 1, 1, 1)
		if d then
			if d.mine then tip:AddDoubleLine("  you made here", U.Money(d.mine) .. " (" .. U.Mins(d.mineSecs) .. ")", 0.8, 0.8, 0.8, 0.12, 1, 0) end
			if d.kph then tip:AddDoubleLine("  kills an hour (guess)", tostring(math.floor(d.kph + 0.5)), 0.8, 0.8, 0.8, 1, 1, 1) end
			if d.nph then tip:AddDoubleLine("  nodes an hour (guess)", tostring(math.floor(d.nph + 0.5)), 0.8, 0.8, 0.8, 1, 1, 1) end
			if d.cph then tip:AddDoubleLine("  catches an hour (guess)", tostring(math.floor(d.cph + 0.5)), 0.8, 0.8, 0.8, 1, 1, 1) end
			if d.coin and d.coin > 0 and d.kph then tip:AddDoubleLine("  coin", U.Money(d.coin * d.kph), 0.8, 0.8, 0.8, 1, 1, 1) end
			for i, it in ipairs(d.items) do
				if i > 6 or it.value < 1 then break end
				local c = P.Get(it.id)
				local where = it.where == "ah" and "AH" or "vendor"
				tip:AddDoubleLine(("  %s x%s, %s"):format(Kit.ItemText(it.id, P.Name(it.id), P.Quality(it.id), U.Icon(it.id)),
					it.units >= 10 and math.floor(it.units + 0.5) or ("%.1f"):format(it.units), where), U.Money(it.value), 1, 1, 1, 1, 1, 1)
				if it.rare then
					tip:AddLine("      a rare drop: counted at a third, since most hours bring none", 0.62, 0.62, 0.62, true)
				end
				if it.room then
					tip:AddLine(("      the market buys about %d a day: %d an hour counted at the AH, the rest at vendor price"):format(math.floor((c.perDay or 0) + 0.5), math.floor(it.room + 0.5)), 0.62, 0.62, 0.62, true)
				end
			end
			for _, n in ipairs(d.notes) do tip:AddLine(n, 0.62, 0.62, 0.62, true) end
		end
		if e.guess then tip:AddLine("A guess from drop rates, spawns and prices. It turns into your own number once you farm here for 10 minutes.", 0.62, 0.62, 0.62, true) end
		tip:AddLine("Click: go there" .. (rawget(_G, "MapPalAPI") and " (MapPal walks you round it)" or "") .. ".  Alt+click: add it to NotePal.", 0.5, 0.8, 1, true)
	end
end

function W.FarmLines()
	local kinds = ns.gold.settings.kinds
	local list, ctx = F.Rank({ kinds = kinds })
	local lines = {}
	for i, e in ipairs(list) do
		if i > ROWS then break end
		local f = e.farm
		local item = F.MainItem(f, ctx)
		local icon = item and U.Icon(item) or F.KIND_ICON[f.kind]
		local ee = e
		lines[#lines + 1] = {
			left = Kit.Tex(icon, 16) .. " " .. F.Title(f) .. "  " .. Kit.Color("grey", f.zone or ""),
			mid = e.guess and Kit.Color("grey", "guess") or Kit.Color("good", "yours"),
			money = e.gph, kind = i == 1 and "good" or "white",
			tip = FarmTip(e, ctx),
			onClick = function()
				if IsAltKeyDown and IsAltKeyDown() then
					if ns.Gold.Go.ToNotePal(ee.farm, ee.gph) then U.Print(F.Title(ee.farm) .. " added to NotePal.") else U.Print("NotePal isn't loaded.") end
				else
					ns.Gold.Go.Farm(ee.farm)
				end
			end,
		}
	end
	local summary = "Best gold per hour for you (" .. SkillText(ctx) .. ")"
	local emptyTitle, emptyText
	if #lines == 0 then
		emptyTitle = "Nothing to rank"
		emptyText = next(kinds) and "Tick Mobs to see enemies you can farm, or learn Herbalism, Mining or Fishing to add those."
			or "Tick at least one kind above."
	end
	return lines, summary, emptyTitle, emptyText
end

---------------------------------------------------------------------------
-- Run
function W.RunLines()
	local r = ns.Gold.Run.Current()
	local lines = {}
	if r then
		local gph = r.secs >= 60 and r.value / r.secs * 3600 or nil
		lines[#lines + 1] = { left = "Farming now: " .. r.name, head = true }
		lines[#lines + 1] = { left = Kit.Color("label", "Time"), mid = U.Mins(r.secs) }
		lines[#lines + 1] = { left = Kit.Color("label", "Made (coin + loot at today's prices)"), money = r.value }
		lines[#lines + 1] = { left = Kit.Color("label", "Gold per hour"), money = gph, kind = "good",
			mid = gph and "" or Kit.Color("grey", "after a minute") }
		if r.farm then
			local g = F.Estimate(r.farm, F.Context())
			if g then lines[#lines + 1] = { left = Kit.Color("label", "GoldPal's number for this spot"), money = g, kind = "grey" } end
		end
		local free = ns.Gold.Run.Free()
		lines[#lines + 1] = { left = Kit.Color("label", "Free bag slots"), mid = free and tostring(free) or "?" }
		lines[#lines + 1] = { left = "" }
	end
	local plan = ns.Gold.Vendor.Plan()
	if plan.ahTotal + plan.vendorTotal > 0 then
		local ah = ns.Gold.Vendor.NearestAH()
		lines[#lines + 1] = { left = "Your bags", head = true }
		lines[#lines + 1] = { left = Kit.Color("label", "To the auction house") .. Kit.Color("grey", ("  %d kinds%s"):format(plan.ahCount, ah and (", nearest: " .. ah.zone) or "")),
			money = plan.ahTotal, onClick = function() ns.Window.Show("sell") end,
			tip = { "Auction house", "Click for the Sell tab: the price to post each one at.", "Each item is counted only up to about a day's sales; the rest at vendor price." } }
		lines[#lines + 1] = { left = Kit.Color("label", "To a vendor") .. Kit.Color("grey", ("  %d kinds"):format(plan.vendorCount)), money = plan.vendorTotal,
			tip = { "Vendor", "Junk, and loot a vendor pays more for than the auction house." } }
		lines[#lines + 1] = { left = "" }
	end
	if #ns.gold.history > 0 then
		lines[#lines + 1] = { left = "Your past runs", head = true }
		for _, h in ipairs(ns.gold.history) do
			if #lines >= ROWS then break end
			local gph = h.secs > 0 and h.value / h.secs * 3600 or 0
			lines[#lines + 1] = { left = h.name .. "  " .. Kit.Color("grey", U.Ago(U.Now() - (h.t or U.Now()))),
				mid = Kit.Color("grey", U.Mins(h.secs)), money = gph,
				tip = { h.name, ("%s in %s, %d loots."):format(U.Money(h.value), U.Mins(h.secs), h.loots or 0) } }
		end
	end
	local summary = r and "Counting every loot on this run." or "Not farming right now."
	local et, ex
	if #lines == 0 then
		et = "No runs yet"
		ex = "Pick a farm on the Farm tab and start looting. GoldPal counts coin and loot as you go and learns what you really make."
	end
	return lines, summary, et, ex
end

---------------------------------------------------------------------------
-- Sell

---------------------------------------------------------------------------
local PAINT = { farm = W.FarmLines, run = W.RunLines }
local HINT = { farm = "Click a farm to go there. Alt+click adds it to NotePal. Rates marked guess become yours after 10 minutes there.",
	run = "A run ends after 5 minutes without loot. Bags full? ResellPal says so in chat; route to the auction house from here." }

local function Buttons()
	local b1, b2 = win.b1, win.b2
	b1:Hide(); b2:Hide()
	if tab == "run" then
		local ah = ns.Gold.Vendor.NearestAH()
		if ah then
			b1:SetText("Route to " .. ah.zone .. " AH")
			b1.onClick = ns.Gold.Go.ToAH
			b1:Show()
		end
		if ns.Gold.Run.Current() then
			b2:SetText("End run")
			b2.onClick = function() ns.Gold.Run.Finish() end
			b2:Show()
		end
	end
end

local KIND_LABEL = { { "mob", "Enemies" }, { "herb", "Herbs" }, { "ore", "Ore" }, { "fish", "Fishing" } }

local function Build(frame)
	host = frame
	win = CreateFrame("Frame", nil, frame.inset)
	win:SetPoint("TOPLEFT", 6, -4)
	win:SetPoint("BOTTOMRIGHT", -6, 4)
	win.rows = {}
	WIDTH = math.max(400, (frame.inset:GetWidth() or 760) - 12)
	win.empty = Kit.Empty(win, "", "")
	win.empty:ClearAllPoints()
	win.empty:SetPoint("TOPLEFT", 20, TOP - 30)
	win.empty:SetPoint("TOPRIGHT", -20, TOP - 30)
	win.checks = {}
	for i, k in ipairs(KIND_LABEL) do
		local ok, c = pcall(CreateFrame, "CheckButton", "ResellPalFarmKind" .. i, win, "UICheckButtonTemplate")
		if not ok then c = CreateFrame("CheckButton", nil, win) end
		c:SetSize(22, 22)
		c:SetPoint("TOPLEFT", 4 + (i - 1) * 100, -4)
		c.key = k[1]
		c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
		c.label:SetText(k[2])
		c:SetScript("OnClick", function(self)
			ns.gold.settings.kinds[self.key] = not ns.gold.settings.kinds[self.key] or nil
			W.Refresh(true)
		end)
		win.checks[i] = c
	end
	local function Btn(name, anchor)
		local b = CreateFrame("Button", name, frame, "UIPanelButtonTemplate")
		b:SetSize(170, 22)
		if anchor then b:SetPoint("RIGHT", anchor, "LEFT", -6, 0) else b:SetPoint("BOTTOMRIGHT", -10, 8) end
		b:SetScript("OnClick", function(self) if self.onClick then U.Guard("the window", self.onClick); W.Refresh(true) end end)
		b:Hide()
		return b
	end
	win.b1 = Btn("ResellPalGoldButton1")
	win.b2 = Btn("ResellPalGoldButton2", win.b1)
	win:Hide()
end

local lastT, lastTab = 0, nil
-- Called by the ResellPal window each time it paints (about once a second):
-- the ranking is worked out again every 10 seconds, or at once after a change.
function W.Paint(frame, key, force)
	if not win then Build(frame) end
	tab = key
	win:Show()
	local now = GetTime and GetTime() or 0
	if not force and lastTab == key and now - lastT < 10 then
		host.blurb:SetText(W.summaryText or "") -- the window resets it each paint
		return
	end
	lastT, lastTab = now, key
	ns.Gold.Prices.Flush()
	local lines, summary, et, ex = PAINT[tab]()
	W.summaryText = summary
	host.blurb:SetText(summary or "")
	win.empty:Set(et, ex)
	Show(lines)
	for _, c in ipairs(win.checks) do c:SetShown(tab == "farm"); c:SetChecked(ns.gold.settings.kinds[c.key] and true or false) end
	for i = 1, ROWS do
		local r = win.rows[i]
		if r then r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, (tab == "farm" and TOP or -6) - (i - 1) * ROW_H) end
	end
	host.summary:SetText(Kit.Color("grey", HINT[tab]))
	Buttons()
end

function W.Hide()
	if win then win:Hide(); win.b1:Hide(); win.b2:Hide() end
end

function W.Refresh(force)
	if not (win and win:IsShown() and host and host:IsShown()) then return end
	W.Paint(host, tab, force ~= false)
end

function W.Open(which) ns.Window.Show(which or "farm") end

local queued
function W.RefreshSoon()
	if queued or not (win and win:IsShown()) then return end
	queued = true
	C_Timer.After(0.5, function() queued = nil; W.Refresh(true) end)
end
