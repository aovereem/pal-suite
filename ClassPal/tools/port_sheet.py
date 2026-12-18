# One-off: port WarlockPal/Sheet.lua to ClassPal/Sheet.lua (every class). Kept for the record.
# usage: python3 port_sheet.py <WarlockPal/Sheet.lua> <ClassPal/Sheet.lua>
import sys
src = open(sys.argv[1]).read()
src = src[:src.index('---------------------------------------------------------------------------\n-- Settings page')]
head_old = src[:src.index('local Kit = ns.Kit\n')]
head_new = '''-- Character sheet for every class (moved from WarlockPal, a player 2026-12-16): your gear down
-- both sides of your model, weapons underneath, a stats column for your role on the right, and
-- beside every slot the best-in-slot pick for it (Plan.lua) with how much it beats what you wear.
-- Tabs: Character, Best in slot (opens the ClassPal list), Reputation, Skills, PvP, Currency
-- (SheetTabs.lua) and Statistics. With "Open with C" on (default), the C key and the character
-- button open this window instead of the game's Character tab.
local _, ns = ...
local U = ns.U
local M = {}
ns.Sheet = M

-- Looks like the game's own windows (the Pal kit in PalKit.lua): the game's framed window with
-- the round portrait, tabs along the bottom, gold headings, grey sunken panels.
'''
src = head_new + src[len(head_old):]
rep = [
('{ 16, "Main hand", "MainHandSlot" }, { 17, "Off hand", "SecondaryHandSlot" }, { 18, "Wand", "RangedSlot" },',
 '{ 16, "Main hand", "MainHandSlot" }, { 17, "Off hand", "SecondaryHandSlot" }, { 18, "Ranged", "RangedSlot" },'),
('''local frame, cells, statRows = nil, {}, {}
local BuildToggle
local passthrough = false
''', '''local frame, cells, statRows = nil, {}, {}
local BuildToggle
local passthrough = false

local function DB()
	ns.db.sheet = ns.db.sheet or {}
	local s = ns.db.sheet
	if s.replace == nil then s.replace = true end
	if s.bis == nil then s.bis = true end
	s.tab = s.tab or "char"
	return s
end
M.DB = DB

local function Report(what, err)
	if geterrorhandler then geterrorhandler()("ClassPal (" .. what .. "): " .. tostring(err)) end
end
M.Report = Report

local function Say(msg)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage("ClassPal: " .. msg, 1, 0.82, 0) end
end

local function Tip(owner, title, text)
	owner:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title, 1, 1, 1)
		if text then GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true) end
		GameTooltip:Show()
	end)
	owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
M.Tip = Tip
'''),
('if C.IsSecret((select(i, ...))) then return end', 'if U.Secret((select(i, ...))) then return end'),
('	if d and d.pick and ns.db.sheet.bis then', '	if d and d.pick and DB().bis then'),
('''			GameTooltip:AddLine("Best in slot: " .. it.name, q[1], q[2], q[3])
			GameTooltip:AddLine("Where: " .. it.source, 0.8, 0.8, 0.8, true)''', '''			GameTooltip:AddLine("Best in slot: " .. (ns.Plan.Label(it.id)), q[1], q[2], q[3])
			GameTooltip:AddLine("Where: " .. (d.pick.source or "?"), 0.8, 0.8, 0.8, true)'''),
('''local function BadgeClick(self)
	local d = self.data
	if d and d.pick and not d.isWorn and ns.BisNote and ns.BisNote.Click(d.pick) then
		if self:IsMouseOver() then ns.Bis.ShowTip(self) end
		return
	end
	if d and d.pick and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
		local _, link = Safe((C_Item and C_Item.GetItemInfo) or GetItemInfo, d.pick.item.id)
		if link then ChatEdit_InsertLink(link) end
	end
end''', '''-- the badge's tooltip: the pick, where it comes from, how much it beats yours
local function BadgeTip(self)
	local d = self.data
	if not (d and d.pick) then return end
	local e = d.pick
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local okL = pcall(GameTooltip.SetItemByID, GameTooltip, e.id)
	if not okL then GameTooltip:SetText(ns.Plan.Label(e.id), 1, 1, 1) end
	GameTooltip:AddLine(" ")
	local spec = ns.Weights.For(U.Class(), ns.Profile())
	GameTooltip:AddLine(("Best in slot for %s"):format(spec and spec.label or "you"), 1, 0.82, 0)
	if d.isWorn then GameTooltip:AddLine("You're wearing it.", 0.2, 1, 0.2)
	elseif (d.gain or 0) > 0 then GameTooltip:AddLine(("%d%% better than yours"):format(math.floor((d.pct or 0) + 0.5)), 0.2, 1, 0.2) end
	if e.set then GameTooltip:AddLine(("Part of %s (picked with %d pieces)"):format(e.set.name or "a set", e.setN or 2), 0.2, 1, 0.6, true) end
	GameTooltip:AddLine("Where: " .. (e.source or "?"), 0.8, 0.8, 0.8, true)
	if not d.isWorn then
		GameTooltip:AddLine(ns.ToNotePal.Has(e.id) and "Alt+click: take it off your NotePal list" or "Alt+click: put it on your NotePal list", 0.6, 0.6, 0.6, true)
	end
	GameTooltip:Show()
end

local function BadgeClick(self)
	local d = self.data
	if not (d and d.pick) then return end
	if IsAltKeyDown and IsAltKeyDown() and not d.isWorn then
		ns.ToNotePal.Toggle(d.pick)
		if self:IsMouseOver() then BadgeTip(self) end
		return
	end
	if IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
		local _, link = Safe((C_Item and C_Item.GetItemInfo) or GetItemInfo, d.pick.id)
		if link then ChatEdit_InsertLink(link) end
	end
end
M.BadgeClick, M.BadgeTip = BadgeClick, BadgeTip'''),
('	b:SetScript("OnEnter", function(self) if self.data and self.data.pick then ns.Bis.ShowTip(self) end end)', '	b:SetScript("OnEnter", BadgeTip)'),
('''	if not (ns.db.sheet.bis and d and d.pick) then
		b:Hide()
		return
	end
	local it = d.pick.item
	local q = QUALITY[it.quality] or QUALITY[1]
	b.icon:SetTexture(ns.Bis.Icon(it.id))
	b:SetBorder(q[1], q[2], q[3], 1)
	local gain = d.pick.score - (d.worn and d.worn.score or 0)
	if d.isWorn then
		b.gain:SetText(Kit.Badge("best"))
		b.icon:SetAlpha(1)
	elseif gain > 0.05 then
		b.gain:SetText(Kit.Badge("up", ns.Bis.Fmt(gain)))''', '''	if not (DB().bis and d and d.pick) then
		b:Hide()
		return
	end
	local e = d.pick
	local q = QUALITY[e.quality or 1] or QUALITY[1]
	b.icon:SetTexture(M.Icon(e.id))
	b:SetBorder(q[1], q[2], q[3], 1)
	local gain = d.gain or 0
	if d.isWorn then
		b.gain:SetText(Kit.Badge("best"))
		b.icon:SetAlpha(1)
	elseif gain > 0.05 then
		b.gain:SetText(Kit.Badge("up", ("%d%%"):format(math.floor((d.pct or 0) + 0.5))))'''),
('	local cr = (ns.CR and ns.CR.hit) or CR_HIT_SPELL\n', '	local cr = CR_HIT_SPELL or 8\n'),
('	local cr = (ns.CR and ns.CR.haste) or CR_HASTE_SPELL\n', '	local cr = CR_HASTE_SPELL or 20\n'),
('{ "Mana", function() return Num(Safe(UnitPowerMax, "player", C.MANA)) end },', '{ "Mana", function() return Num(Safe(UnitPowerMax, "player", 0)) end },'),
('	local name = C.Name("player") or ""\n	local level = C.Number(UnitLevel, "player") or ""\n	local race = Safe(UnitRace, "player") or ""\n	local class = Safe(UnitClass, "player") or "Warlock"',
 '	local name = Safe(UnitName, "player") or ""\n	local level = U.Number(UnitLevel, "player") or ""\n	local race = Safe(UnitRace, "player") or ""\n	local class = Safe(UnitClass, "player") or ""'),
('			if not ok then ns:Report("Character sheet " .. p.label, err) end\n		end\n	end\n	if not frame.char:IsShown() then return end',
 '			if not ok then Report("Character sheet " .. p.label, err) end\n		end\n	end\n	if not frame.char:IsShown() then return end\n	frame.legend:SetShown(DB().bis)'),
('''	if ns.db.sheet.bis then
		local ok, a, b = pcall(ns.Bis.SlotInfo, ns.Bis)
		if ok then info, picks = a, b else ns:Report("Character sheet", a) end
	end''', '''	if DB().bis then
		local ok, a = pcall(M.SlotInfo)
		if ok then info = a else Report("Character sheet", a) end
	end
	M.LastInfo = info'''),
('if not ok then ns:Report("Character sheet slot", err) end', 'if not ok then Report("Character sheet slot", err) end'),
('''		local have, best, up = 0, 0, 0
		for _, d in pairs(info) do
			if d.pick then
				local w = d.worn and d.worn.score or 0
				best = best + d.pick.score
				have = have + math.min(w, d.pick.score)
				if not d.isWorn and d.pick.score - w > 0.05 then up = up + 1 end
			end
		end''', '''		local have, best, up = 0, 0, 0
		for _, d in pairs(info) do
			if d.pick then
				local w = d.worn or 0
				best = best + d.pick.score
				have = have + math.min(w, d.pick.score)
				if not d.isWorn and (d.gain or 0) > 0.05 then up = up + 1 end
			end
		end'''),
('		key = frame.char:IsShown() and "char" or ns.db.sheet.tab', '		key = frame.char:IsShown() and "char" or DB().tab'),
('''		frame.bis:SetShown(key == "bis")
''', ''),
('	ns.db.sheet.tab = key\n', '	DB().tab = key\n'),
('		if not ok then ns:Report("Character sheet tab", err) end\n		return\n	end\n	if sub == "StatisticsFrame" and type(rawget(_G, "StatsPal_OnAddonCompartmentClick"))',
 '		if not ok then Report("Character sheet tab", err) end\n		return\n	end\n	if sub == "StatisticsFrame" and type(rawget(_G, "StatsPal_OnAddonCompartmentClick"))'),
('		if not ok then ns:Report("Character sheet tab", err) end\n		return\n	end\n	if InCombatLockdown() then\n		ns:Print("the game doesn\'t let addons open its character window in combat")',
 '		if not ok then Report("Character sheet tab", err) end\n		return\n	end\n	if InCombatLockdown() then\n		Say("the game doesn\'t let addons open its character window in combat")'),
('	passthrough = false\n	if not ok then ns:Report("Character sheet tab", err) end', '	passthrough = false\n	if not ok then Report("Character sheet tab", err) end'),
('''	Kit.AddTabs(frame, "WarlockPalSheet", list, function(key)
		local k = key:match("^game(%d+)$")
		if k then OpenGameTab(GAME_TABS[tonumber(k)][2]) else SelectTab(key) end
	end)''', '''	Kit.AddTabs(frame, "ClassPalSheet", list, function(key)
		local k = key:match("^game(%d+)$")
		if k then OpenGameTab(GAME_TABS[tonumber(k)][2])
		elseif key == "bis" then
			-- the full list lives in the ClassPal window (Gear tab)
			if ns.Window then ns.Window.tab = "gear"; ns.Window.Open() end
			if frame.SelectTab then frame:SelectTab(DB().tab) end
		else SelectTab(key) end
	end)'''),
('			ui.Tip(b, GAME_TABS[tonumber(k)][1], sub == "StatisticsFrame"', '			Tip(b, GAME_TABS[tonumber(k)][1], sub == "StatisticsFrame"'),
('		end\n	end\nend\n\n---------------------------------------------------------------------------\n-- Opening in combat.', '		elseif b.key == "bis" then\n			Tip(b, "Best in slot", "Your whole best-in-slot list, in the ClassPal window.")\n		end\n	end\nend\n\n---------------------------------------------------------------------------\n-- Opening in combat.'),
('-- override-bound to WarlockPalSheetToggle', '-- override-bound to ClassPalSheetToggle'),
('CreateFrame("Button", "WarlockPalSheetToggle", UIParent', 'CreateFrame("Button", "ClassPalSheetToggle", UIParent'),
('owner:SetBindingClick(true, "ESCAPE", "WarlockPalSheetClose")', 'owner:SetBindingClick(true, "ESCAPE", "ClassPalSheetClose")'),
('pcall(SetOverrideBindingClick, toggle, true, "ESCAPE", "WarlockPalSheetClose", "LeftButton")', 'pcall(SetOverrideBindingClick, toggle, true, "ESCAPE", "ClassPalSheetClose", "LeftButton")'),
('table.insert(UISpecialFrames, "WarlockPalSheet")', 'table.insert(UISpecialFrames, "ClassPalSheet")'),
('	if ns.db.sheet.replace and GetBindingKey then', '	if DB().replace and GetBindingKey then'),
('SetOverrideBindingClick(keyOwner, false, key, "WarlockPalSheetToggle", "LeftButton")', 'SetOverrideBindingClick(keyOwner, false, key, "ClassPalSheetToggle", "LeftButton")'),
('pcall(CreateFrame, "Frame", "WarlockPalSheet", UIParent, "ButtonFrameTemplate")', 'pcall(CreateFrame, "Frame", "ClassPalSheet", UIParent, "ButtonFrameTemplate")'),
('f = CreateFrame("Frame", "WarlockPalSheet", UIParent, "BackdropTemplate")', 'f = CreateFrame("Frame", "ClassPalSheet", UIParent, "BackdropTemplate")'),
('rawget(f, "CloseButton") or _G.WarlockPalSheetCloseButton', 'rawget(f, "CloseButton") or rawget(_G, "ClassPalSheetCloseButton")'),
('''	f:SetScript("OnDragStart", ns.Kit.BeginMove)
	f:SetScript("OnDragStop", function(self)
		ns.Kit.EndMove(self, function(fr) ns:SavePosition(fr, "sheet") end)
	end)''', '''	f:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local p, _, rp, x, y = self:GetPoint()
		if p then DB().pos = { p, rp, x, y } end
	end)'''),
('CreateFrame("Button", "WarlockPalSheetClose", f, "SecureHandlerClickTemplate")', 'CreateFrame("Button", "ClassPalSheetClose", f, "SecureHandlerClickTemplate")'),
('''	gear:SetScript("OnClick", function() Shell:Open("sheet") end)
	ui.Tip(gear, "Settings", "Character sheet settings in the WarlockPal window.")''', '''	gear:SetScript("OnClick", function(self) if ns.Minimap then ns.Minimap.ToggleMenu(self) end end)
	Tip(gear, "Settings", "ClassPal settings, character sheet ones included.")'''),
('''	BuildStats(f.char)
	local legend = Kit.Note(f.char, "Small icon beside a slot: the best pick for it. " .. Kit.Badge("up", "N") .. Kit.Color("grey", " = better by N, ")
		.. Kit.Badge("best") .. Kit.Color("grey", " = you wear it. Hover for where it drops, Alt+click to add it to NotePal."), 610)
	legend:SetPoint("TOPLEFT", 14, TOP - 426)
	ui.OnRefresh(function() legend:SetShown(ns.db.sheet.bis) end)

	-- Best in slot tab
	f.bis = CreateFrame("Frame", nil, f)
	f.bis:SetPoint("TOPLEFT", 180, TOP + 6)
	f.bis:SetSize(480, 460)
	f.bis:Hide()
	ns.Bis:BuildList(f.bis, -4)
''', '''	BuildStats(f.char)
	local legend = Kit.Note(f.char, "Small icon beside a slot: the best pick for it. " .. Kit.Badge("up", "N%") .. Kit.Color("grey", " = N% better, ")
		.. Kit.Badge("best") .. Kit.Color("grey", " = you wear it. Hover for where it drops, Alt+click to add it to NotePal."), 610)
	legend:SetPoint("TOPLEFT", 14, TOP - 426)
	f.legend = legend
'''),
('		if not ok then ns:Report("Character sheet " .. pdef.label, err) end', '		if not ok then Report("Character sheet " .. pdef.label, err) end'),
('''	ns:RestorePosition(f, "sheet", { "CENTER", "CENTER", 0, 40 }, true)''', '''	local pos = DB().pos
	if pos then f:ClearAllPoints(); f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) end'''),
('''		local t = ns.db.sheet.tab
		local known = t == "char" or t == "bis"''', '''		local t = DB().tab
		local known = t == "char"'''),
('	ns:Print("in combat the character sheet opens with C only")', '	Say("in combat the character sheet opens with C only")'),
('function M:Toggle()', 'function M.Toggle()'),
('''function M:Open(tab)
	if not frame or CombatRefuse() then return end
	if tab then ns.db.sheet.tab = tab end
	if frame:IsShown() then SelectTab(ns.db.sheet.tab) else frame:Show() end''', '''function M.Open(tab)
	if not frame or CombatRefuse() then return end
	if tab then DB().tab = tab end
	if frame:IsShown() then SelectTab(DB().tab) else frame:Show() end'''),
('	if passthrough or not ns.db.sheet.replace or InCombatLockdown() then return end', '	if passthrough or not DB().replace or InCombatLockdown() then return end'),
('	if passthrough or checking or not ns.db.sheet.replace then return end', '	if passthrough or checking or not DB().replace then return end'),
('		if not ok then ns:Report("Character sheet", err) end\n	end\n	if C_Timer', '		if not ok then Report("Character sheet", err) end\n	end\n	if C_Timer'),
]
for a, b in rep:
    if a not in src:
        raise SystemExit("MISS: " + a[:80])
    src = src.replace(a, b)
open(sys.argv[2], 'w').write(src)
