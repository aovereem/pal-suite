-- The price chart: click a row in the ResellPal window to see how that item's price
-- moved over three weeks, and where today's listings sit against it.
--   gold line   what it actually sold for each day (the middle sale)
--   grey line   what it was listed at each day (the middle listing)
--   bars        how many sold each day
--   flat lines  your deal: relist price (green) and break-even (orange); lowest listing now (white)
local _, ns = ...
local U, F, S = ns.U, ns.F, ns.Scan
local C = {}
ns.Chart = C

-- The panel docks under the ResellPal window, as wide as it: the facts on the left,
-- the chart on the right, so the list and the chart are both in view.
local FACTS = 320
local W, H = 440, 130 -- the plot; W follows the window's width
local panel, current

local GOLD = { 1, 0.82, 0 }
local GREY = { 0.62, 0.62, 0.62 }
local GREEN = { 0.25, 1, 0.25 }
local ORANGE = { 1, 0.63, 0.25 }
local WHITE = { 1, 1, 1 }

---------------------------------------------------------------------------
-- Drawing with plain lines and textures, recycled between items
---------------------------------------------------------------------------

local pool = { lines = {}, bars = {}, used = { lines = 0, bars = 0 } }

local function Line(x1, y1, x2, y2, color, thick, alpha)
	local plot = panel.plot
	pool.used.lines = pool.used.lines + 1
	local l = pool.lines[pool.used.lines]
	if not l then
		if plot.CreateLine then
			l = plot:CreateLine(nil, "ARTWORK")
		else -- no line objects on this client: a thin box for flat lines, dots otherwise
			l = plot:CreateTexture(nil, "ARTWORK")
			l.fallback = true
		end
		pool.lines[pool.used.lines] = l
	end
	l:SetColorTexture(color[1], color[2], color[3], alpha or 1)
	if l.fallback then
		l:ClearAllPoints()
		l:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", math.min(x1, x2), math.min(y1, y2))
		l:SetSize(math.max(2, math.abs(x2 - x1)), math.max(thick or 2, math.abs(y2 - y1) < 3 and (thick or 2) or 2))
	else
		l:SetThickness(thick or 2)
		l:SetStartPoint("BOTTOMLEFT", plot, x1, y1)
		l:SetEndPoint("BOTTOMLEFT", plot, x2, y2)
	end
	l:Show()
	return l
end

local function Bar(x, w, h, color, alpha)
	local plot = panel.plot
	pool.used.bars = pool.used.bars + 1
	local b = pool.bars[pool.used.bars]
	if not b then b = plot:CreateTexture(nil, "BORDER"); pool.bars[pool.used.bars] = b end
	b:SetColorTexture(color[1], color[2], color[3], alpha or 0.35)
	b:ClearAllPoints()
	b:SetPoint("BOTTOMLEFT", plot, "BOTTOMLEFT", x, 0)
	b:SetSize(math.max(1, w), math.max(1, h))
	b:Show()
end

local function Clear()
	for i = 1, #pool.lines do pool.lines[i]:Hide() end
	for i = 1, #pool.bars do pool.bars[i]:Hide() end
	pool.used.lines, pool.used.bars = 0, 0
end

-- Connects the days that have a value; a gap stays a gap.
local function Series(values, n, top, color, thick, alpha)
	local px, py
	for i = 1, n do
		local v = values[i]
		if v then
			local x = (i - 0.5) * W / n
			local y = math.min(H, v / top * H)
			if px then Line(px, py, x, y, color, thick, alpha) else Line(x - 1, y, x + 1, y, color, thick, alpha) end
			px, py = x, y
		else
			px = nil
		end
	end
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------

local function Build(width)
	width = math.max(640, width or 820)
	W = width - FACTS - 90
	local ok, f = pcall(CreateFrame, "Frame", "ResellPalChart", UIParent, "ButtonFrameTemplate")
	if not ok or not f then
		f = CreateFrame("Frame", "ResellPalChart", UIParent, "BackdropTemplate")
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
		end
		local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -4, -4)
	else
		if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
		if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
	end
	f:SetSize(width, H + 120)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	if f.SetTitle then f:SetTitle("Price history") elseif f.TitleText then f.TitleText:SetText("Price history") end

	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(28, 28)
	f.icon:SetPoint("TOPLEFT", 18, -30)
	f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.name:SetPoint("LEFT", f.icon, "RIGHT", 8, 0)
	f.name:SetWidth(FACTS - 36)
	f.name:SetJustifyH("LEFT")
	f.name:SetWordWrap(false)

	f.facts = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.facts:SetPoint("TOPLEFT", 18, -66)
	f.facts:SetWidth(FACTS)
	f.facts:SetJustifyH("LEFT")
	f.facts:SetSpacing(3)

	-- the plot, with its scale on the left and days along the bottom
	f.plot = CreateFrame("Frame", nil, f)
	f.plot:SetSize(W, H)
	f.plot:SetPoint("TOPRIGHT", -20, -34)
	local bg = f.plot:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.35)
	for i = 0, 2 do -- faint guide lines at 0, half and the top
		local g = f.plot:CreateTexture(nil, "BACKGROUND", nil, 1)
		g:SetColorTexture(1, 1, 1, 0.08)
		g:SetHeight(1)
		g:SetPoint("LEFT", f.plot, "BOTTOMLEFT", 0, i * H / 2)
		g:SetPoint("RIGHT", f.plot, "BOTTOMRIGHT", 0, i * H / 2)
	end
	f.yTop = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.yTop:SetPoint("RIGHT", f.plot, "TOPLEFT", -4, 0)
	f.yMid = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.yMid:SetPoint("RIGHT", f.plot, "LEFT", -4, 0)
	f.yLow = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.yLow:SetPoint("RIGHT", f.plot, "BOTTOMLEFT", -4, 0)
	f.yLow:SetText("0")
	f.xLeft = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.xLeft:SetPoint("TOPLEFT", f.plot, "BOTTOMLEFT", 0, -4)
	f.xMid = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.xMid:SetPoint("TOP", f.plot, "BOTTOM", 0, -4)
	f.xMid:SetText("1 week ago")
	f.xRight = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.xRight:SetPoint("TOPRIGHT", f.plot, "BOTTOMRIGHT", 0, -4)
	f.xRight:SetText("today")

	-- legend
	f.legend = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.legend:SetPoint("TOPLEFT", f.plot, "BOTTOMLEFT", -34, -20)
	f.legend:SetPoint("RIGHT", f.plot, "RIGHT", 0, 0)
	f.legend:SetJustifyH("LEFT")

	f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	f.note:SetPoint("CENTER", f.plot, "CENTER")
	f.note:SetWidth(W - 40)

	local search = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	search:SetSize(170, 22)
	search:SetText("Search Auction House")
	search:SetPoint("BOTTOMLEFT", 14, 10)
	search:SetScript("OnClick", function() if current then U.Guard("searching", ns.Window.SearchAH, current.id) end end)
	search:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Search Auction House", 1, 1, 1)
		GameTooltip:AddLine("Search the open auction house for this item.", nil, nil, nil, true); GameTooltip:Show()
	end)
	search:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.search = search

	-- Put "Sell N <item> for <relist> each" on your NotePal list.
	local note = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	note:SetSize(120, 22)
	note:SetText("Add to NotePal")
	note:SetPoint("LEFT", search, "RIGHT", 6, 0)
	note:SetScript("OnClick", function()
		if not current then return end
		U.Guard("adding to NotePal", function()
			local text = ns.ToNotePal.Add(current)
			if text then U.Print("added to NotePal: " .. text) end
		end)
	end)
	note:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Add to NotePal", 1, 1, 1)
		GameTooltip:AddLine("Adds a task to sell what you have of this item (or the amount to buy) at your relist price. It counts down as they leave your bags.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	note:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.note2 = note

	f:SetScript("OnHide", function() current = nil; if ns.Window then ns.Window.Refresh() end end)
	tinsert(UISpecialFrames, "ResellPalChart")
	f:Hide()
	return f
end

local function Hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end
-- a small colored square (the game font has no box character)
local function Box(c, w, h)
	return ("|TInterface\\Buttons\\WHITE8X8:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(h or 8, w or 8, math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end
local function Swatch(c, text) return Box(c, 12, 3) .. " " .. text end

local function Times(now, before)
	if not (now and before and before > 0) then return nil end
	local r = now / before
	if r >= 2 then return ("%.1f times"):format(r) end
	local p = math.floor((r - 1) * 100 + 0.5)
	return p >= 0 and ("%d%% more"):format(p) or ("%d%% less"):format(-p)
end

-- How fresh the cheapest listing is: a search you just made, a live scan, or the hourly fetch.
function C.ListedWhen(r)
	local c = S.checked[r.key or r.id]
	if c and (not S.live or c.t >= S.live.t) then return "(your search, " .. U.Ago(U.Now() - c.t) .. ")" end
	if S.live then return "(your scan, " .. U.Ago(U.Now() - S.live.t) .. ")" end
	local d = ResellPalData
	return "(hourly update, " .. U.Ago(U.Now() - (d and d.t or 0)) .. ", may be gone)"
end

local function Paint(r)
	local f = panel
	Clear()
	local name, quality, icon = U.Item(r.id)
	if r.key then
		local n2, _, q2 = U.GetItemInfo(r.link or F.VariantString(r.key) or r.id)
		if n2 then name, quality = n2, q2 end
	end
	local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
	f.icon:SetTexture(icon)
	f.name:SetText((qc and qc.hex or "|cffffffff") .. name .. "|r")

	local h = not r.key and F.History(r.id)
	local st = r.st or F.Stats(r.id)
	local ladder = r.key and S.VariantLadder(r.key, r.v) or S.Ladder(r.id, st)
	local low = ladder and ladder[1] and ladder[1][1]
	local facts = {}

	if h and h.cur then
		local n = h.days
		facts[#facts + 1] = ("Sold for %s on its latest day of sales."):format(U.Money(h.cur))
		local wk = h.d7 and Times(h.cur, h.cur / (1 + h.d7))
		if wk then facts[#facts + 1] = ("That's %s than a week before."):format(wk) end
		if h.dOld then facts[#facts + 1] = ("%d days ago it sold for %s."):format(h.oldAge, U.Money(h.cur / (1 + h.dOld))) end
		if st then facts[#facts + 1] = ("Sells about %.0f a day."):format(st.perDay7) end
		if low then
			local vs = low / h.cur
			local where = vs < 0.9 and Hex(GREEN) .. "under|r" or (vs > 1.1 and Hex(ORANGE) .. "over|r" or "about at")
			facts[#facts + 1] = ("Cheapest listing %s: %s, %s what it sells for."):format(C.ListedWhen(r), U.Money(low), where)
		end

		-- the scale: what sold, the lowest listing and the deal lines; listings far above get clipped
		local top = 0
		for i = 1, n do if h.sold[i] and h.sold[i] > top then top = h.sold[i] end end
		for _, v in ipairs({ low, r.plan and r.plan.relist }) do if v and v > top then top = v end end
		local clip = top * 1.6
		for i = 1, n do if h.listed[i] then top = math.max(top, math.min(h.listed[i], clip)) end end
		top = top * 1.1
		f.yTop:SetText(U.Money(top, true))
		f.yMid:SetText(U.Money(top / 2, true))
		f.xLeft:SetText(("%d days ago"):format(n - 1))

		-- sales per day as faint bars along the bottom quarter
		local umax = 0
		for i = 1, n do if h.units[i] and h.units[i] > umax then umax = h.units[i] end end
		if umax > 0 then
			for i = 1, n do
				if h.units[i] and h.units[i] > 0 then Bar((i - 1) * W / n + 2, W / n - 4, h.units[i] / umax * H * 0.25, GOLD, 0.18) end
			end
		end
		Series(h.listed, n, top, GREY, 1.5, 0.9)
		Series(h.sold, n, top, GOLD, 2.5, 1)
		local function Flat(v, color)
			if v and v > 0 and v <= top then Line(0, v / top * H, W, v / top * H, color, 1, 0.8) end
		end
		Flat(low, WHITE)
		if r.plan then
			Flat(r.plan.relist, GREEN)
			Flat(r.why and r.why.breakeven, ORANGE)
		end
		f.note:SetText("")
		local legend = { Swatch(GOLD, "Sold at"), Swatch(GREY, "Listed at (middle)"), Box({ 0.5, 0.41, 0 }, 6, 10) .. " Sold per day", Swatch(WHITE, "Lowest listing now") }
		if r.plan then
			legend[#legend + 1] = Swatch(GREEN, "Your relist price")
			legend[#legend + 1] = Swatch(ORANGE, "Your break-even")
		end
		f.legend:SetText(table.concat(legend, "    "))
	else
		f.yTop:SetText(""); f.yMid:SetText(""); f.xLeft:SetText("")
		if r.key and r.v then
			facts[#facts + 1] = ("This exact suffix sold %d times this week (as seen while WoW ran)."):format(r.v.sold)
			facts[#facts + 1] = ("Middle sale %s; half of its sales were between %s and %s.")
				:format(U.Money(r.v.usual), U.Money(r.v.q25 or r.v.usual), U.Money(r.v.q75 or r.v.usual))
			if low then facts[#facts + 1] = ("Cheapest listing %s: %s."):format(C.ListedWhen(r), U.Money(low))
			else facts[#facts + 1] = "None listed under its usual price any more." end
			f.note:SetText("No day-by-day history for single suffixes yet: the numbers above are this week's.")
		else
			f.note:SetText("No price history for this item yet. The price updater on your PC builds it while WoW runs.")
		end
		f.legend:SetText("")
	end
	if r.plan then
		local p = r.plan
		facts[#facts + 1] = ("%sYour deal:|r buy %s at or under %s, relist at %s, break-even %s.")
			:format(Hex(GOLD), p.limit and (p.units .. " of " .. (p.avail or p.units)) or ("all " .. p.units), U.Money(p.maxPrice), U.Money(p.relist), U.Money(r.why.breakeven))
	end
	f.facts:SetText(table.concat(facts, "\n"))
end

-- Opens the chart for a row, beside the ResellPal window; the same row again closes it.
function C.Toggle(r, anchor)
	panel = panel or Build(anchor and anchor.GetWidth and anchor:GetWidth())
	if current and panel:IsShown() and current.id == r.id and current.key == r.key then panel:Hide(); return end
	current = r
	panel:ClearAllPoints()
	if anchor then
		panel:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -30) -- under the tabs
		panel:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -30)
		if not anchor.resellPalChartHook and anchor.HookScript then
			anchor.resellPalChartHook = true
			anchor:HookScript("OnHide", function() if panel then panel:Hide() end end)
		end
	else
		panel:SetPoint("CENTER")
	end
	U.Guard("drawing the chart", Paint, r)
	if panel.note2 then panel.note2:SetShown(r.plan ~= nil and ns.ToNotePal.Available()) end
	panel:Show()
	if ns.Window then ns.Window.Refresh() end
end

function C.Current() if panel and panel:IsShown() then return current end end
