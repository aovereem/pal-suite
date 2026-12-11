-- ErrorPal 2.0.0: catches every Lua error (and "blocked action" warnings) and saves them to ErrorPalDB,
-- which the game writes to WTF\Account\<account>\SavedVariables\!ErrorPal.lua on logout or reload.
-- The folder name starts with "!" so it loads before other addons and also catches their load-time errors.
-- Nothing here may ever throw: every step is wrapped, and the game's own error display keeps working.
-- Clicking the minimap bug opens a report with the errors already selected: press Ctrl+C and send it
-- to the Pals' author (addons can't write to the clipboard themselves).
local ADDON = ...
local MAX_ERRORS = 150      -- distinct errors kept (oldest dropped first)
local MAX_TEXT = 1500       -- characters kept per message / stack

ErrorPalDB = ErrorPalDB or {}           -- replaced by the saved copy when ADDON_LOADED fires
local early = {}                        -- errors caught before our saved variables were loaded
local db                                -- the saved table once loaded
local sessionId = 0
local busy = false
local newCount = 0
local Notify                            -- forward

local function Clip(s)
	s = tostring(s)
	if #s > MAX_TEXT then s = s:sub(1, MAX_TEXT) .. " ...(cut)" end
	return s
end

local function Now()
	local ok, t = pcall(date, "%Y-%m-%d %H:%M:%S")
	return ok and t or "?"
end

-- which of our addon folders the message points at, e.g. "StatsPal"
-- (our own handler sits on the stack, so lines from ErrorPal itself are skipped; Blizzard_* errors say so)
local function Source(msg, stack)
	local function Pick(text)
		for name in tostring(text or ""):gmatch("[Aa]dd[Oo]ns[\\/]([^\\/\n]+)[\\/]") do
			if name ~= ADDON then return name end
		end
	end
	local m = tostring(msg)
	local name = Pick(m) or m:match("(Blizzard_[%w_]+)")
	if name then return name end
	if m:find("ErrorPal", 1, true) then return ADDON end
	for line in tostring(stack or ""):gmatch("[^\n]+") do
		if not line:find("ErrorPal", 1, true) then
			name = Pick(line) or line:match("(Blizzard_[%w_]+)")
			if name then return name end
		end
	end
	return "?"
end

local function Store(kind, msg, stack, addon)
	local list = db and db.errors or early
	msg = Clip(msg)
	for _, e in ipairs(list) do
		if e.msg == msg and e.kind == kind then
			e.count = (e.count or 1) + 1
			e.last = Now()
			e.session = sessionId
			return e, false
		end
	end
	local e = { kind = kind, msg = msg, stack = stack and Clip(stack) or nil, count = 1, first = Now(), last = Now(),
		session = sessionId, addon = addon or Source(msg, stack) }
	table.insert(list, e)
	while #list > MAX_ERRORS do table.remove(list, 1) end
	return e, true
end

local function Record(kind, msg, stack, addon)
	if busy then return end
	busy = true
	pcall(function()
		local e, fresh = Store(kind, msg, stack, addon)
		if fresh then newCount = newCount + 1; if Notify then Notify(e) end end
	end)
	busy = false
end

---------------------------------------------------------------------------
-- The error handler: record, then hand the error to whatever handler was there before
---------------------------------------------------------------------------

local previous
local function Handler(msg, ...)
	local stack
	if debugstack then
		local ok, s = pcall(debugstack, 2, 20, 0)
		if ok then stack = s end
	end
	Record("error", msg, stack)
	if previous and previous ~= Handler then return previous(msg, ...) end
end

local function Install()
	if type(seterrorhandler) ~= "function" or type(geterrorhandler) ~= "function" then return false end
	local ok, current = pcall(geterrorhandler)
	if ok and current == Handler then return true end
	previous = ok and current or previous
	return (pcall(seterrorhandler, Handler))
end
local installed = Install()

---------------------------------------------------------------------------
-- Events: blocked actions, Lua warnings, saved variables, addons that failed to load
---------------------------------------------------------------------------

local function AddonsThatFailed()
	local out = {}
	local num = (C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns)
	local info = (C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo)
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded)
	local enabled = (C_AddOns and C_AddOns.GetAddOnEnableState)
	if not (num and info and loaded) then return out end
	for i = 1, num() do
		local ok, name, _, _, loadable, reason = pcall(info, i)
		if ok and name and not loaded(name) then
			local on = true
			if enabled then
				local ok2, st = pcall(enabled, name, UnitName("player"))
				if ok2 and st == 0 then on = false end
			end
			if on and reason ~= nil and reason ~= "" and reason ~= "DISABLED" and reason ~= "DEMAND_LOADED" then out[#out + 1] = name .. " (" .. tostring(reason or (loadable and "load on demand" or "not loaded")) .. ")" end
		end
	end
	return out
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("ADDON_ACTION_BLOCKED")
f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
pcall(f.RegisterEvent, f, "MACRO_ACTION_BLOCKED")
pcall(f.RegisterEvent, f, "MACRO_ACTION_FORBIDDEN")
pcall(f.RegisterEvent, f, "LUA_WARNING")
f:SetScript("OnEvent", function(_, event, a1, a2)
	if event == "ADDON_LOADED" then
		if a1 ~= ADDON then return end
		db = ErrorPalDB
		db.errors = db.errors or {}
		db.sessions = db.sessions or {}
		db.angle = db.angle or 330
		sessionId = (db.lastSession or 0) + 1
		db.lastSession = sessionId
		for _, e in ipairs(early) do e.session = sessionId end
		for _, e in ipairs(early) do
			local merged = false
			for _, old in ipairs(db.errors) do
				if old.msg == e.msg and old.kind == e.kind then
					old.count, old.last, old.session = (old.count or 1) + e.count, e.last, sessionId
					merged = true; break
				end
			end
			if not merged then table.insert(db.errors, e) end
		end
		while #db.errors > MAX_ERRORS do table.remove(db.errors, 1) end
		wipe(early)
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then
		if ErrorPal_AfterCombat then pcall(ErrorPal_AfterCombat) end
		return
	end
	if event == "PLAYER_LOGIN" then
		if not installed or (geterrorhandler and geterrorhandler() ~= Handler) then installed = Install() end
		pcall(function()
			local version, build, _, iface = GetBuildInfo()
			local s = { id = sessionId, start = Now(), char = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?"),
				build = tostring(version) .. " (" .. tostring(build) .. ") interface " .. tostring(iface),
				handler = installed and "installed" or "FAILED", failedAddons = AddonsThatFailed() }
			table.insert(db.sessions, s)
			while #db.sessions > 20 do table.remove(db.sessions, 1) end
		end)
		if ErrorPal_InitButton then pcall(ErrorPal_InitButton) end
		return
	end
	if event == "LUA_WARNING" then
		Record("warning", tostring(a2 or a1))
	else
		Record("blocked", event .. ": " .. tostring(a1) .. " tried " .. tostring(a2), nil, tostring(a1))
	end
end)

---------------------------------------------------------------------------
-- Telling the player, the report window and the minimap button
---------------------------------------------------------------------------

-- Where players send a report. Shown in the report window so it can be copied too.
local REPORT_TO = "https://github.com/aovereem/pal-suite/issues"
local MAX_IN_REPORT = 12      -- distinct errors in one report, newest first
local STACK_LINES = 8         -- stack lines kept per error in the report

local mb
local function Paint()
	if not mb then return end
	if newCount > 0 then mb.icon:SetVertexColor(1, 0.35, 0.35) else mb.icon:SetVertexColor(1, 1, 1) end
	mb.count:SetText(newCount > 0 and tostring(newCount) or "")
end

local function Say(text)
	if DEFAULT_CHAT_FRAME then pcall(DEFAULT_CHAT_FRAME.AddMessage, DEFAULT_CHAT_FRAME, "|cffff5555ErrorPal|r " .. text) end
end

local told = {}
Notify = function(e)
	Paint()
	local key = e.addon
	if told[key] then return end
	told[key] = true
	if C_Timer then
		C_Timer.After(0, function()
			Say("caught an error from |cffffffff" .. tostring(key) .. "|r. Click the red bug on the minimap to copy a report.")
		end)
	end
end

local function Meta(name, field)
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if not get then return nil end
	local ok, v = pcall(get, name, field)
	return ok and v or nil
end

-- "BagPal 2.2.2, CashPal 1.5.1, ..." for every loaded addon whose name ends in Pal.
local function PalVersions()
	local out = {}
	local num = (C_AddOns and C_AddOns.GetNumAddOns) or GetNumAddOns
	local info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
	local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	if not (num and info and loaded) then return "?" end
	for i = 1, num() do
		local ok, name = pcall(info, i)
		if ok and type(name) == "string" and name:match("Pal$") and loaded(name) then
			out[#out + 1] = name .. " " .. tostring(Meta(name, "Version") or "?")
		end
	end
	table.sort(out)
	return #out > 0 and table.concat(out, ", ") or "none loaded"
end

local function ShortStack(stack)
	if not stack then return nil end
	local lines = {}
	for line in stack:gmatch("[^\n]+") do
		if not line:find("ErrorPal", 1, true) then
			lines[#lines + 1] = "    " .. line:gsub("Interface[\\/]AddOns[\\/]", "")
			if #lines >= STACK_LINES then break end
		end
	end
	return #lines > 0 and table.concat(lines, "\n") or nil
end

-- The text the player copies: client, Pal versions, then the newest errors.
local function Report()
	local version, build = "?", "?"
	pcall(function() version, build = GetBuildInfo() end)
	local t = {
		"ErrorPal report " .. Now(),
		"Game " .. tostring(version) .. " (" .. tostring(build) .. ")",
		"Pals: " .. PalVersions(),
		"",
	}
	local errors = db and db.errors or early
	if #errors == 0 then
		t[#t + 1] = "No errors caught. Nothing to send."
		return table.concat(t, "\n")
	end
	local shown = 0
	for i = #errors, 1, -1 do
		local e = errors[i]
		shown = shown + 1
		if shown > MAX_IN_REPORT then break end
		t[#t + 1] = ("#%d %s [%s] x%d, last %s%s"):format(shown, tostring(e.addon), e.kind or "error", e.count or 1,
			tostring(e.last or "?"), e.session == sessionId and " (this session)" or "")
		t[#t + 1] = "  " .. tostring(e.msg)
		local st = ShortStack(e.stack)
		if st then t[#t + 1] = st end
		t[#t + 1] = ""
	end
	if #errors > MAX_IN_REPORT then t[#t + 1] = ("(%d older errors left out)"):format(#errors - MAX_IN_REPORT) end
	return table.concat(t, "\n")
end
ErrorPal_Report = Report -- for tests

-- Our own windows only. Never use StaticPopup/StaticPopupDialogs: an addon's popup taints Blizzard's
-- Escape/cast-cancel path, and the game then blames us for SpellStopCasting()/SpellStopTargeting().
local function Box(w, h)
	local c = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	c:SetSize(w, h)
	c:SetPoint("CENTER", 0, 120)
	c:SetFrameStrata("DIALOG")
	c:EnableMouse(true)
	if c.SetBackdrop then
		c:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
			insets = { left = 11, right = 11, top = 11, bottom = 11 } })
	end
	return c
end

local function Button(parent, text, w)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 110, 22)
	b:SetText(text)
	return b
end

local confirm
local function Confirm(text, onYes)
	if not confirm then
		local c = Box(340, 96)
		c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		c.text:SetPoint("TOP", 0, -20)
		c.text:SetWidth(300)
		local yes = Button(c, "Yes")
		yes:SetPoint("BOTTOMRIGHT", c, "BOTTOM", -6, 16)
		yes:SetScript("OnClick", function() c:Hide(); if c.onYes then c.onYes() end end)
		local no = Button(c, "No")
		no:SetPoint("BOTTOMLEFT", c, "BOTTOM", 6, 16)
		no:SetScript("OnClick", function() c:Hide() end)
		confirm = c
	end
	confirm.text:SetText(text)
	confirm.onYes = onYes
	confirm:Show()
end

local function AskClear()
	Confirm("Clear all saved errors?", function()
		if db then wipe(db.errors) end
		wipe(early); wipe(told)
		newCount = 0
		Paint()
		if ErrorPal_Refresh then ErrorPal_Refresh() end
	end)
end

-- A read-only text box: typing puts the text back, so the player can only select and copy.
local function CopyBox(parent, multi)
	local e = CreateFrame("EditBox", nil, parent)
	e:SetMultiLine(multi and true or false)
	e:SetAutoFocus(false)
	e:SetFontObject(multi and "GameFontHighlightSmall" or "GameFontHighlight")
	e:SetScript("OnEscapePressed", function() parent:GetParent():Hide() end)
	e:SetScript("OnTextChanged", function(self, user) if user and self.keep then self:SetText(self.keep); self:HighlightText() end end)
	e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
	e:SetScript("OnMouseUp", function(self) self:HighlightText() end)
	function e:Fill(text) self.keep = text; self:SetText(text); self:SetCursorPosition(0); self:HighlightText() end
	return e
end

local win
local function Window()
	if win then return win end
	local w = Box(560, 420)
	w:SetMovable(true)
	w:RegisterForDrag("LeftButton")
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", w.StopMovingOrSizing)
	w:SetClampedToScreen(true)
	if UISpecialFrames then table.insert(UISpecialFrames, "ErrorPalReportFrame") end
	_G.ErrorPalReportFrame = w

	local title = w:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -18)
	title:SetText("ErrorPal")
	local close = CreateFrame("Button", nil, w, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	local how = w:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	how:SetPoint("TOPLEFT", 22, -44)
	how:SetPoint("TOPRIGHT", -22, -44)
	how:SetJustifyH("LEFT")
	how:SetText("The report below is selected. Press |cffffd100Ctrl+C|r to copy it, then paste it into a new issue at:")

	local linkHolder = CreateFrame("Frame", nil, w)
	linkHolder:SetPoint("TOPLEFT", how, "BOTTOMLEFT", 0, -6)
	linkHolder:SetPoint("TOPRIGHT", how, "BOTTOMRIGHT", 0, -6)
	linkHolder:SetHeight(18)
	local link = CopyBox(linkHolder, false)
	link:SetAllPoints()
	link:SetScript("OnEscapePressed", function() w:Hide() end)
	link:Fill(REPORT_TO)

	local sf = CreateFrame("ScrollFrame", "ErrorPalReportScroll", w, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", linkHolder, "BOTTOMLEFT", 0, -10)
	sf:SetPoint("BOTTOMRIGHT", -40, 48)
	local bg = w:CreateTexture(nil, "BACKGROUND", nil, 1)
	bg:SetPoint("TOPLEFT", sf, -4, 4)
	bg:SetPoint("BOTTOMRIGHT", sf, 4, -4)
	bg:SetColorTexture(0, 0, 0, 0.5)
	local text = CopyBox(sf, true)
	text:SetWidth(490)
	text:SetScript("OnEscapePressed", function() w:Hide() end)
	sf:SetScrollChild(text)
	sf:SetScript("OnMouseDown", function() text:SetFocus() end)

	local clear = Button(w, "Clear errors")
	clear:SetPoint("BOTTOMLEFT", 18, 16)
	clear:SetScript("OnClick", AskClear)
	local done = Button(w, "Close")
	done:SetPoint("BOTTOMRIGHT", -18, 16)
	done:SetScript("OnClick", function() w:Hide() end)

	function w:Refresh()
		text:Fill(Report())
		text:SetFocus()
		text:HighlightText()
	end
	w:SetScript("OnShow", function(self) self:Refresh() end)
	w:SetScript("OnHide", function() text:ClearFocus(); link:ClearFocus() end)
	w:Hide()
	win = w
	return w
end

ErrorPal_Refresh = function() if win and win:IsShown() then win:Refresh() end end

local function ToggleReport()
	local w = Window()
	if w:IsShown() then w:Hide() else w:Show() end
	newCount = 0
	Paint()
end
ErrorPal_ToggleReport = ToggleReport

local function Place()
	local a = math.rad(db.angle or 330)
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

-- Kept for the PLAYER_REGEN_ENABLED handler above; this version has nothing to do after combat.
ErrorPal_AfterCombat = function() end

function ErrorPal_InitButton()
	if mb or not Minimap or not db then return end
	local b = CreateFrame("Button", "ErrorPalMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForDrag("LeftButton")
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(17, 17); b.icon:SetPoint("TOPLEFT", 7, -6)
	b.icon:SetTexture("Interface\\Icons\\INV_Misc_Bug_01")
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53); border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.count:SetPoint("BOTTOMRIGHT", -4, 4)
	b:SetScript("OnClick", function(_, button)
		if button == "RightButton" then AskClear() else ToggleReport() end
	end)
	b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", DragUpdate) end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("ErrorPal", 1, 1, 1)
		GameTooltip:AddLine(newCount .. " new error(s) this session, " .. #db.errors .. " saved in total.", 1, 0.82, 0)
		local shown = 0
		for i = #db.errors, 1, -1 do
			local e = db.errors[i]
			if e.session == sessionId and shown < 3 then
				shown = shown + 1
				GameTooltip:AddLine(e.addon .. ": " .. e.msg:sub(1, 120), 1, 0.4, 0.4, true)
			end
		end
		GameTooltip:AddLine("Left-click: copy a report to send.\nRight-click: clear saved errors.\nDrag: move.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	mb = b
	Place()
	Paint()
end
