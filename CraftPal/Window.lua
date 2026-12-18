-- Main window (minimap button left-click). Tabs:
--   Recipes:   search who can craft an item; pick one to see its materials,
--              what's in your bags, the AH cost, and craft vs buy.
--   Members:   every guildie running CraftPal with their professions.
--   Board:     craft requests; post one from the Recipes tab, claim others'.
--   Cooldowns: guildies' transmutes, Mooncloth and other crafting cooldowns.
--   Missing:   recipes nobody in the guild knows, and recipe items on the AH.
--   Crafting:  your own recipes, cheapest skill point first; open the
--              profession with one click and craft from here.
-- Clicking a crafter's name whispers them (the message waits in your chat box;
-- press Enter to send it).
local _, ns = ...
local U, D = ns.U, ns.Data
local W = {}
ns.Window = W

local win
local ROWS, ROW_H = 18, 20
local LIST_W, PANEL_W = 520, 300
local WIDTH = LIST_W + PANEL_W + 30
local ICON_SIZE = 26
local MAX_LINES, LINE_H, LINE_QTY_W, LINE_PRICE_W = 10, 15, 56, 86
local MAX_SUMS, SUM_H = 7, 14

local function S() return ns.db.settings end

local ICON = "Interface\\Icons\\"
W.ICONS = {
	Alchemy = "Trade_Alchemy", Blacksmithing = "Trade_BlackSmithing", Enchanting = "Trade_Engraving",
	Engineering = "Trade_Engineering", Leatherworking = "INV_Misc_ArmorKit_17", Tailoring = "Trade_Tailoring",
	Jewelcrafting = "INV_Misc_Gem_01", Inscription = "INV_Inscription_Tradeskill01", Cooking = "INV_Misc_Food_15",
	["First Aid"] = "Spell_Holy_SealOfSacrifice", Herbalism = "Spell_Nature_NatureTouchGrow", Mining = "Trade_Mining",
	Skinning = "INV_Misc_Pelt_Wolf_01", Fishing = "Trade_Fishing",
}
local ALL_ICON = "INV_Misc_Book_09"
local TABS = {
	{ "recipes", "Recipes" }, { "members", "Members" }, { "board", "Board" },
	{ "cooldowns", "Cooldowns" }, { "missing", "Missing" }, { "leveling", "Crafting" },
}
local USES_PROF = { recipes = true, members = true, missing = true, leveling = true }

-- ---------------------------------------------------------------- whisper
-- The roster's spelling of a name (realms come back spelled differently).
function W.TellName(who)
	return D.RosterName(who) or (who and who:match("^([^-]+)")) or who
end

function W.Whisper(who, kind, id, text)
	local msg = text
	if kind and not msg then
		local link = U.Link(kind, id) or D.Name(kind, id)
		if link then msg = ("Hi! Could you craft %s for me? I can bring the mats."):format(link) end
	end
	local to = W.TellName(who)
	local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
	if tell then
		tell(to)
		local box = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
			or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
		if box and msg then box:Insert(msg) end
	else
		local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
		if open then open(("/w %s %s"):format(to, msg or "")) end
	end
end

-- ---------------------------------------------------------------- helpers
local function Colored(who, online)
	local name = U.Short(who)
	if not online then return "|cff808080" .. name .. "|r" end
	local c = D.ClassColor(who)
	return c and ("|c%s%s|r"):format(c, name) or ("|cffffffff%s|r"):format(name)
end

local function Query()
	local t = win.search:GetText() or ""
	return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function ItemTip(owner, kind, id)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if kind == "i" and GameTooltip.SetItemByID then GameTooltip:SetItemByID(id)
	elseif kind == "i" then GameTooltip:SetHyperlink("item:" .. id)
	elseif GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(id)
	else GameTooltip:SetText(D.Name(kind, id) or "?", 1, 1, 1) end
end

-- ---------------------------------------------------------------- materials panel
local Panel = {}

local function PanelButton(p, i)
	local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	b:SetSize((PANEL_W - 30) / 2, 22)
	b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * ((PANEL_W - 30) / 2 + 10), 10)
	b:SetScript("OnClick", function(self) if self.action then U.Guard("the button", self.action); Panel.Refresh() end end)
	b:SetScript("OnEnter", function(self)
		if not self.tip then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self:GetText() or "", 1, 1, 1)
		GameTooltip:AddLine(self.tip, 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function SetButton(b, label, action)
	b.tip = nil
	if b.SetEnabled then b:SetEnabled(true) end
	if not label then b:Hide(); return end
	b:SetText(label)
	b.action = action
	b:Show()
end

function Panel.Create(f)
	local p = CreateFrame("Frame", nil, f, "BackdropTemplate")
	p:SetPoint("TOPLEFT", LIST_W + 20, -58)
	p:SetPoint("BOTTOMRIGHT", -10, 34)
	if p.SetBackdrop then
		p:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		p:SetBackdropColor(0.05, 0.05, 0.05, 0.8)
	end
	p.icon = p:CreateTexture(nil, "ARTWORK")
	p.icon:SetSize(32, 32)
	p.icon:SetPoint("TOPLEFT", 10, -10)
	p.title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	p.title:SetPoint("TOPLEFT", 48, -10)
	p.title:SetPoint("RIGHT", -10, 0)
	p.title:SetJustifyH("LEFT")
	p.sub = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.sub:SetPoint("TOPLEFT", 48, -28)
	p.sub:SetPoint("RIGHT", -10, 0)
	p.sub:SetJustifyH("LEFT")
	p.head = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	p.head:SetPoint("TOPLEFT", 10, -56)
	-- Materials table, laid out like CashPal's disenchant list: picture and
	-- name in quality colour, then "have/need" and the price in aligned columns.
	-- In-between items you craft yourself are opened up underneath, indented.
	p.colQty = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	p.colQty:SetPoint("TOPRIGHT", -(LINE_PRICE_W + 8), -56)
	p.colQty:SetText("bags/need")
	p.colPrice = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	p.colPrice:SetPoint("TOPRIGHT", -10, -56)
	p.colPrice:SetText("AH cost")
	p.lines = {}
	for i = 1, MAX_LINES do
		local l = CreateFrame("Button", nil, p)
		l:SetSize(PANEL_W - 20, LINE_H)
		l:SetPoint("TOPLEFT", 10, -72 - (i - 1) * LINE_H)
		l.name = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.name:SetPoint("LEFT", 0, 0)
		l.name:SetPoint("RIGHT", -(LINE_PRICE_W + LINE_QTY_W + 4), 0)
		l.name:SetJustifyH("LEFT")
		l.name:SetWordWrap(false)
		l.count = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.count:SetPoint("RIGHT", -(LINE_PRICE_W + 2), 0)
		l.count:SetWidth(LINE_QTY_W)
		l.count:SetJustifyH("RIGHT")
		l.price = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		l.price:SetPoint("RIGHT", -2, 0)
		l.price:SetWidth(LINE_PRICE_W)
		l.price:SetJustifyH("RIGHT")
		l:SetScript("OnEnter", function(self)
			if not self.id then return end
			ItemTip(self, "i", self.id)
			if self.unit then GameTooltip:AddLine(("AH: %s each"):format(U.Money(self.unit)), 0.8, 0.8, 0.8) end
			if self.crafted then GameTooltip:AddLine("You craft this: its own materials are listed under it.", 0.3, 1, 0.3, true) end
			GameTooltip:Show()
		end)
		l:SetScript("OnLeave", function() GameTooltip:Hide() end)
		p.lines[i] = l
	end
	-- Totals: label on the left, coins lined up on the right.
	p.sums = {}
	for i = 1, MAX_SUMS do
		local s = {}
		s.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		s.label:SetJustifyH("LEFT")
		s.value = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		s.value:SetJustifyH("RIGHT")
		p.sums[i] = s
	end
	p.summary = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.summary:SetPoint("TOPLEFT", 10, -72)
	p.summary:SetPoint("RIGHT", -10, 0)
	p.summary:SetJustifyH("LEFT")
	if p.summary.SetSpacing then p.summary:SetSpacing(3) end
	-- Leveling: how many crafts, and the NotePal buttons.
	p.qty = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
	p.qty:SetSize(40, 20)
	p.qty:SetPoint("BOTTOMLEFT", 62, 38)
	p.qty:SetAutoFocus(false)
	p.qty:SetNumeric(true)
	p.qty:SetMaxLetters(3)
	p.qty:SetText("1")
	p.qty:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	p.qty:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	p.qty:SetScript("OnTextChanged", function(self, user) if user then U.After(0.2, function() Panel.Refresh() end) end end)
	p.qtyLabel = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.qtyLabel:SetPoint("RIGHT", p.qty, "LEFT", -8, 0)
	p.qtyLabel:SetText("Crafts:")
	p.note = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
	p.note:SetSize(PANEL_W - 34, 20)
	p.note:SetPoint("BOTTOMLEFT", 16, 38)
	p.note:SetAutoFocus(false)
	p.note:SetMaxLetters(80)
	p.note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	p.note:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	local hint = p.note:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 4, 0)
	hint:SetText("Note for the request (optional)")
	p.note:HookScript("OnEditFocusGained", function() hint:Hide() end)
	p.note:HookScript("OnEditFocusLost", function(self) hint:SetShown((self:GetText() or "") == "") end)
	p.b1 = PanelButton(p, 1)
	p.b2 = PanelButton(p, 2)
	-- Crafting: "Open Tailoring" must be a secure button (only your click may
	-- open a profession); Craft / Craft all are plain buttons.
	local ok, open = pcall(CreateFrame, "Button", "CraftPalOpenProfession", p, "SecureActionButtonTemplate, UIPanelButtonTemplate")
	if not ok then open = CreateFrame("Button", "CraftPalOpenProfession", p, "UIPanelButtonTemplate") end
	open:SetSize(PANEL_W - 130, 22)
	open:SetPoint("BOTTOMLEFT", 110, 37)
	open:RegisterForClicks("AnyUp", "AnyDown")
	open:SetAttribute("type", "macro")
	open:SetScript("PreClick", function() ns.Craft.WillOpen() end)
	open:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self:GetText() or "", 1, 1, 1)
		GameTooltip:AddLine("Opens the profession so you can craft from here (the game needs your click for this). Also refreshes recipe colours.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	open:HookScript("OnLeave", function() GameTooltip:Hide() end)
	open:Hide()
	p.open = open
	-- A window holding a secure button can't be closed in combat, so the
	-- button leaves the window just before combat starts (still allowed then).
	local guard = CreateFrame("Frame")
	pcall(guard.RegisterEvent, guard, "PLAYER_REGEN_DISABLED")
	pcall(guard.RegisterEvent, guard, "PLAYER_REGEN_ENABLED")
	guard:SetScript("OnEvent", function(_, e)
		if e == "PLAYER_REGEN_DISABLED" then
			open:Hide()
			open:ClearAllPoints()
			open:SetParent(UIParent)
		elseif win and win:IsShown() then
			U.Guard("the Open button", Panel.OpenButton)
		end
	end)
	local function Small(label, x, w, tip, fn)
		local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
		b:SetSize(w, 22)
		b:SetPoint("BOTTOMLEFT", x, 37)
		b:SetText(label)
		b.tip = tip
		b:SetScript("OnClick", function() U.Guard("crafting", fn) end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self:GetText() or "", 1, 1, 1)
			GameTooltip:AddLine(self.tip, 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:Hide()
		return b
	end
	p.craft = Small("Craft", 110, 76, "Craft the number in the Crafts box.", function() Panel.Craft(false) end)
	p.craftAll = Small("Craft all", 190, PANEL_W - 210, "Craft as many as your bags allow.", function() Panel.Craft(true) end)
	return p
end

-- The secure "Open <profession>" button: shown on the Crafting tab while the
-- chosen profession isn't open. Secure buttons can't change in combat.
function Panel.OpenButton()
	local p = win.panel
	if InCombatLockdown and InCombatLockdown() then return end
	local spell = win.mode == "leveling" and ns.Craft.SpellFor(win.prof)
	if spell and not ns.Craft.IsOpen(win.prof) and win:IsShown() then
		p.open:SetParent(p)
		p.open:ClearAllPoints()
		p.open:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 110, 37)
		p.open:SetAttribute("macrotext", "/cast " .. spell)
		p.open:SetText("Open " .. win.prof)
		p.open:Show()
	else
		p.open:Hide()
	end
end

function Panel.Craft(all)
	local sel = win.sel
	if not (sel and sel.type == "level") then return end
	local p = win.panel
	local n = math.max(1, tonumber(p.qty:GetText() or "") or 1)
	if all then n = ns.Craft.Max(sel.key, sel.row.canMake) or 0 end
	if n < 1 then U.Print("not enough materials in your bags for that.") return end
	local ok, msg = ns.Craft.Craft(sel.key, n)
	if not ok then U.Print(msg) end
	U.After(1, function() D.MarkDirty(); W.Refresh() end)
end

-- One totals row: label left, value right. Returns false when the panel is full.
local function AddSum(p, label, value)
	p.nsum = (p.nsum or 0) + 1
	local s = p.sums[p.nsum]
	if not s then return false end
	local y = p.sumTop - (p.nsum - 1) * SUM_H
	s.label:ClearAllPoints()
	s.label:SetPoint("TOPLEFT", 10, y)
	s.value:ClearAllPoints()
	s.value:SetPoint("TOPRIGHT", -12, y)
	s.label:SetText(label)
	s.value:SetText(value or "")
	s.label:Show(); s.value:Show()
	return true
end

local function ClearMaterials(p)
	for _, l in ipairs(p.lines) do l:Hide(); l.id = nil end
	for _, s in ipairs(p.sums) do s.label:Hide(); s.value:Hide() end
	p.nsum = 0
	p.sumTop = -72
	p.colQty:Hide(); p.colPrice:Hide()
	p.summary:ClearAllPoints()
	p.summary:SetPoint("TOPLEFT", 10, -72)
	p.summary:SetPoint("RIGHT", -10, 0)
end

-- Free text under the totals (notes, "not known yet").
local function Note(p, text)
	local y = p.sumTop - (p.nsum or 0) * SUM_H - 4
	p.summary:ClearAllPoints()
	p.summary:SetPoint("TOPLEFT", 10, y)
	p.summary:SetPoint("RIGHT", -10, 0)
	p.summary:SetText(text)
end

-- The materials of `crafts` crafts of `key` into the table and the totals.
local function ShowMaterials(p, key, crafts)
	crafts = math.max(1, crafts or 1)
	local cost = ns.Mats.Cost(key)
	ClearMaterials(p)
	if not cost then
		ns.Mats.Ask(key)
		p.head:SetText("Materials")
		Note(p, "|cff999999Not known yet. Asked the guild; it shows up here when someone answers.|r")
		return
	end
	local made = cost.made * crafts
	p.head:SetText(made > 1 and ("Materials (makes %d)"):format(made) or "Materials")
	p.colQty:Show(); p.colPrice:Show()
	local rows = ns.Mats.Tree(key, crafts)
	local shown = 0
	for _, r in ipairs(rows) do
		shown = shown + 1
		local l = p.lines[shown]
		if not l then break end
		l.id, l.unit, l.crafted = r.id, r.price, r.crafts ~= nil
		local text = ns.Kit.ItemText(r.id)
		if r.crafts and r.crafts > 0 then text = text .. (" |cff999999craft %d|r"):format(r.crafts) end
		l.name:SetPoint("LEFT", r.depth * 12, 0)
		l.name:SetText(text)
		local color = r.have >= r.need and "|cff55ff55" or "|cffff7777"
		l.count:SetText(("%s%d|r/%d"):format(color, math.min(r.have, 999), r.need))
		if r.depth > 0 then
			l.price:SetText(r.price and ("|cff999999" .. U.Money(r.price * r.need) .. "|r") or "")
		else
			l.price:SetText(r.price and U.Money(r.price * r.need) or "|cff999999no price|r")
		end
		l:Show()
	end
	local more = #rows - MAX_LINES
	p.sumTop = -72 - math.min(#rows, MAX_LINES) * LINE_H - 8
	if more > 0 then
		AddSum(p, ("|cff999999+%d more lines|r"):format(more), "")
	end
	if not ns.Mats.HavePrices() then
		Note(p, "|cff999999No prices: CashPal isn't loaded.|r")
		return
	end
	local partial = cost.missingPrices > 0 and (" |cff999999(%d no price)|r"):format(cost.missingPrices) or ""
	AddSum(p, "Materials at AH prices" .. partial, U.Money(cost.total * crafts))
	local toBuy = 0
	for _, r in ipairs(rows) do
		if r.depth == 0 and r.price then toBuy = toBuy + r.price * math.max(0, r.need - r.have) end
	end
	AddSum(p, "Still to buy after your bags", U.Money(toBuy))
	if cost.buyTotal then
		AddSum(p, ("Buying %d on the AH"):format(made), U.Money(cost.buyTotal * crafts))
		if cost.saving then
			if cost.saving >= 0 then
				AddSum(p, "|cff55ff55Crafting is cheaper by|r", "|cff55ff55" .. U.Money(cost.saving * crafts) .. "|r")
			else
				AddSum(p, "|cffff7777Buying is cheaper by|r", "|cffff7777" .. U.Money(-cost.saving * crafts) .. "|r")
			end
		end
	elseif key:sub(1, 1) == "i" then
		Note(p, "|cff999999Not seen on the AH, so no craft vs buy.|r")
	end
end
W.AddSum = AddSum

function Panel.Refresh()
	if not win then return end
	local p, sel = win.panel, win.sel
	p.note:Hide()
	p.qty:Hide(); p.qtyLabel:Hide()
	p.craft:Hide(); p.craftAll:Hide()
	Panel.OpenButton()
	ClearMaterials(p)
	SetButton(p.b1, nil)
	SetButton(p.b2, nil)
	for _, l in ipairs(p.lines) do l:Hide() end
	p.head:SetText("")
	p.summary:SetText("")
	if not sel then
		p.icon:SetTexture(ICON .. ALL_ICON)
		p.title:SetText("Pick something on the left")
		p.sub:SetText("")
		local tips = {
			recipes = "Click a recipe for its materials and craft vs buy. Click a crafter to whisper them.",
			members = "Click a guildie to whisper them.",
			board = "Craft requests from the guild. Post one from the Recipes tab. Click a request to claim it or close yours.",
			cooldowns = "Who has a transmute, Mooncloth or other cooldown ready, and when. Click to whisper.",
			missing = "Recipes nobody in the guild knows yet, with an AH price where CashPal has seen one.",
			leveling = "Press Open once, then pick a recipe and Craft. Cheapest skill point first. Orange always gives a point, yellow usually, green rarely.",
		}
		Note(p, "|cffccccccTip:|r " .. (tips[win.mode] or ""))
		return
	end
	local kind, id = sel.kind, sel.id
	p.icon:SetTexture(D.Icon(kind, id))
	p.title:SetText(D.Name(kind, id) or "loading...")
	local key = kind .. id

	if sel.type == "recipe" then
		p.sub:SetText(("Crafter: %s  |cff999999%s %d|r"):format(Colored(sel.who, D.Online(sel.who)), sel.prof or "", sel.rank or 0))
		ShowMaterials(p, key)
		p.note:Show()
		SetButton(p.b1, "Whisper " .. U.Short(sel.who), function() W.Whisper(sel.who, kind, id) end)
		SetButton(p.b2, "Post request", function()
			if ns.Board.Post(key, 1, p.note:GetText()) then
				p.note:SetText("")
				U.Print("posted on the guild's craft board.")
			else
				U.Print("you need to be in a guild to post a request.")
			end
		end)
	elseif sel.type == "request" then
		local r = sel.req
		local claim = r.claim and (" · claimed by %s"):format(Colored(r.claim, D.Online(r.claim))) or " · |cffffd200open|r"
		p.sub:SetText(("%s wants %d%s%s"):format(Colored(r.owner, D.Online(r.owner)), r.qty or 1, claim,
			(r.note and r.note ~= "") and ("\n|cffcccccc\"" .. r.note .. "\"|r") or ""))
		ShowMaterials(p, key)
		if ns.Board.Mine(r) then
			SetButton(p.b1, "Close request", function() ns.Board.Close(r); win.sel = nil end)
			if r.claim then SetButton(p.b2, "Whisper " .. U.Short(r.claim), function() W.Whisper(r.claim) end) end
		else
			if ns.Board.ClaimedByMe(r) then
				SetButton(p.b1, "Unclaim", function() ns.Board.Unclaim(r) end)
			else
				SetButton(p.b1, r.claim and "Claim anyway" or "Claim", function() ns.Board.Claim(r) end)
			end
			SetButton(p.b2, "Whisper " .. U.Short(r.owner), function()
				local link = U.Link(kind, id) or D.Name(kind, id) or "that"
				W.Whisper(r.owner, nil, nil, ("Hi! I can make %s for you."):format(link))
			end)
		end
	elseif sel.type == "level" then
		local r = sel.row
		local crafts = math.max(1, tonumber(p.qty:GetText() or "") or 1)
		if r.chance > 0 then
			p.sub:SetText(("|cff%s%s|r · about %d%% chance of a point per craft"):format(ns.Level.COLOR[r.diff], ns.Level.WORD[r.diff], r.chance * 100))
		else
			p.sub:SetText("|cff808080grey|r · no skill points any more")
		end
		ShowMaterials(p, key, crafts)
		if r.priced then
			AddSum(p, "|cffffd200Cost per skill point|r", "|cffffd200" .. U.Money(r.perPoint) .. "|r")
			if r.resale then
				local net = r.netPerPoint
				if net >= 0 then AddSum(p, "Per point after selling them", U.Money(net))
				else AddSum(p, "|cff55ff55Profit per point after selling|r", "|cff55ff55" .. U.Money(-net) .. "|r") end
			end
			AddSum(p, ("Points from %d crafts (about)"):format(crafts), ("%.1f"):format(crafts * r.chance))
		elseif ns.Mats.HavePrices() then
			Note(p, "|cff999999Some materials have no AH price, so no cost per point.|r")
		end
		p.qty:Show(); p.qtyLabel:Show()
		if ns.Craft.IsOpen(win.prof) then
			local can = ns.Craft.Max(key, r.canMake) or 0
			p.craft:Show(); p.craftAll:Show()
			p.craftAll:SetText(("Craft all (%d)"):format(can))
			p.craft:SetEnabled(can > 0); p.craftAll:SetEnabled(can > 0)
		end
		local np = ns.ToNotePal.Available()
		SetButton(p.b1, "Track recipe", function()
			if ns.ToNotePal.TrackRecipe(key, crafts) then U.Print("added to your NotePal list.") end
		end)
		SetButton(p.b2, "Track materials", function()
			if ns.ToNotePal.TrackMaterials(key, crafts) then U.Print("materials added to your NotePal list.") end
		end)
		p.b1:SetEnabled(np); p.b2:SetEnabled(np)
		p.b1.tip = np and "Add Craft tasks to NotePal: in-between crafts first (bolts, bars), then this one." or "Needs NotePal."
		p.b2.tip = np and "Add the raw materials for all of it to NotePal." or "Needs NotePal."
	elseif sel.type == "missing" then
		p.sub:SetText(sel.prof or "")
		if sel.onAH then
			Note(p, ("Nobody in the guild knows this recipe.\nThe recipe item was last seen on the AH for %s.")
				:format(sel.price and U.Money(sel.price) or "?"))
		else
			Note(p, "Nobody in the guild knows this yet, and it hasn't been seen on the AH. Try a trainer or drops.")
		end
	end
end

-- ---------------------------------------------------------------- list
local Redraw

local function Build()
	local q = Query()
	local mode = win.mode
	if mode == "members" then
		local rows = D.MemberRows(q, win.prof, S().showOffline)
		win.count:SetText(("%d guildies with CraftPal"):format(#rows))
		return rows
	elseif mode == "board" then
		local rows = ns.Board.Rows(q, S().showOffline)
		win.count:SetText(("%d requests"):format(#rows))
		return rows
	elseif mode == "cooldowns" then
		local rows = ns.Cooldowns.Rows(q, S().showOffline)
		win.count:SetText(("%d cooldowns"):format(#rows))
		return rows
	elseif mode == "leveling" then
		local rows, e = ns.Level.Rows(win.prof, q, S().levelResale, true)
		win.count:SetText(ns.Level.Header(win.prof, e, #rows))
		return rows
	elseif mode == "missing" then
		local rows, waiting = ns.Missing.Rows(q, win.prof)
		local text = ("%d recipes nobody has"):format(#rows)
		if waiting > 0 then text = text .. (" (%d still loading)"):format(waiting) end
		if not ns.Mats.HavePrices() then text = text .. " · no CashPal prices" end
		win.count:SetText(text)
		return rows
	end
	local rows, recipes, waiting = D.RecipeRows(q, win.prof, S().showOffline)
	local text = ("%d recipes, %d crafter rows"):format(recipes, #rows)
	if waiting > 0 then text = text .. (" (%d names still loading)"):format(waiting) end
	win.count:SetText(text)
	return rows
end

local function Draw()
	local rows = win.rows
	local mode = win.mode
	local maxOff = math.max(0, #rows - ROWS)
	win.offset = math.max(0, math.min(win.offset or 0, maxOff))
	local sel = win.sel
	for i = 1, ROWS do
		local b = win.buttons[i]
		local r = rows[win.offset + i]
		b.row = r
		b.whoBtn:Hide()
		b.sel:Hide()
		if not r then
			b:Hide()
		else
			b.icon:Hide()
			if mode == "members" then
				b.left:SetText(Colored(r.who, r.online))
				b.right:SetText(r.profs ~= "" and r.profs or "|cff808080no professions yet|r")
			elseif mode == "board" then
				b.icon:SetTexture(D.Icon(r.kind, r.id)); b.icon:Show()
				b.left:SetText(r.name .. ((r.req.qty or 1) > 1 and (" x" .. r.req.qty) or ""))
				local status = r.req.claim and ("claimed by " .. Colored(r.req.claim, D.Online(r.req.claim))) or "|cffffd200open|r"
				local tag = r.mine and "|cff33ddaayours|r · " or (r.canCraft and "|cff55ff55you can craft|r · " or "")
				b.right:SetText(("%s%s · %s"):format(tag, Colored(r.who, r.online), status))
				b.sel:SetShown(sel ~= nil and sel.req == r.req)
			elseif mode == "cooldowns" then
				b.icon:SetTexture(D.Icon("s", r.spell)); b.icon:Show()
				b.left:SetText(r.name)
				b.right:SetText(("%s  %s"):format(Colored(r.who, r.online),
					r.left > 0 and ("|cffff7777ready in %s|r"):format(U.Duration(r.left)) or "|cff55ff55ready|r"))
			elseif mode == "leveling" then
				b.icon:SetTexture(D.Icon(r.kind, r.id)); b.icon:Show()
				b.left:SetText(("|cff%s%s|r"):format(ns.Level.COLOR[r.diff], r.name))
				local value
				if r.chance == 0 then
					value = "|cff808080no skill points|r"
				elseif r.priced then
					local v = S().levelResale and r.netPerPoint or r.perPoint
					value = v >= 0 and (U.Money(v) .. " per point") or ("|cff55ff55" .. U.Money(-v) .. " profit per point|r")
				else
					value = "|cff999999no price for some materials|r"
				end
				local bags = (r.canMake or 0) > 0 and ("  |cff999999bags: %d|r"):format(r.canMake) or ""
				b.right:SetText(value .. bags)
				b.sel:SetShown(sel ~= nil and sel.type == "level" and sel.key == r.key)
			elseif mode == "missing" then
				b.icon:SetTexture(D.Icon(r.kind, r.id)); b.icon:Show()
				b.left:SetText(r.name)
				b.right:SetText(("|cff999999%s|r  %s"):format(r.prof,
					r.onAH and ("recipe on AH: " .. (r.price and U.Money(r.price) or "?")) or "|cff808080not on the AH|r"))
				b.sel:SetShown(sel ~= nil and sel.type == "missing" and sel.id == r.id)
			else
				if r.first then
					b.icon:SetTexture(D.Icon(r.kind, r.id)); b.icon:Show()
					b.left:SetText(r.name)
				else
					b.left:SetText("")
				end
				b.right:SetText(("%s  |cff999999%s %d|r"):format(Colored(r.who, r.online), r.prof, r.rank or 0))
				b.whoBtn:Show()
				b.sel:SetShown(sel ~= nil and sel.type == "recipe" and sel.kind == r.kind and sel.id == r.id and sel.who == r.who)
			end
			b:Show()
		end
	end
	if #rows > ROWS then
		win.scroll:SetText(("%d-%d of %d (mouse wheel)"):format(win.offset + 1, math.min(#rows, win.offset + ROWS), #rows))
	else
		win.scroll:SetText("")
	end
	win.empty:SetShown(#rows == 0)
end

local function OnRowClick(b)
	local r = b.row
	if not r then return end
	local mode = win.mode
	if mode == "members" or mode == "cooldowns" then
		W.Whisper(r.who)
		return
	elseif mode == "board" then
		win.sel = { type = "request", req = r.req, kind = r.kind, id = r.id }
	elseif mode == "leveling" then
		win.sel = { type = "level", kind = r.kind, id = r.id, key = r.key, row = r }
	elseif mode == "missing" then
		win.sel = { type = "missing", kind = r.kind, id = r.id, prof = r.prof, price = r.price, onAH = r.onAH }
	else
		win.sel = { type = "recipe", kind = r.kind, id = r.id, who = r.who, prof = r.prof, rank = r.rank }
	end
	Draw()
	Panel.Refresh()
end

local function RowTooltip(b)
	local r = b.row
	if not r then return end
	local mode = win.mode
	if mode == "members" then
		GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
		GameTooltip:SetText(U.Short(r.who), 1, 1, 1)
		GameTooltip:AddLine(r.profs, 0.8, 0.8, 0.8, true)
		GameTooltip:AddLine(("Updated %s"):format(U.Ago(r.t and (time() - r.t))), 0.6, 0.6, 0.6)
		GameTooltip:AddLine(("Click: whisper %s."):format(U.Short(r.who)), 0.3, 1, 0.3)
	elseif mode == "cooldowns" then
		ItemTip(b, "s", r.spell)
		GameTooltip:AddLine(("Click: whisper %s."):format(U.Short(r.who)), 0.3, 1, 0.3)
	else
		ItemTip(b, r.kind, r.id)
		GameTooltip:AddLine(" ")
		if mode == "recipes" then GameTooltip:AddLine("Click the name: materials and craft vs buy. Click the crafter: whisper them.", 0.3, 1, 0.3, true)
		elseif mode == "board" then GameTooltip:AddLine("Click: materials, claim or close.", 0.3, 1, 0.3)
		elseif mode == "leveling" then GameTooltip:AddLine("Click: materials, what a skill point costs, and Craft.", 0.3, 1, 0.3) end
	end
	GameTooltip:Show()
end

local function ProfButton(i)
	local b = win.profIcons[i]
	if b then return b end
	b = CreateFrame("Button", nil, win)
	b:SetSize(ICON_SIZE, ICON_SIZE)
	b:SetPoint("TOPLEFT", 10 + (i - 1) * (ICON_SIZE + 4), -58)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.sel = b:CreateTexture(nil, "OVERLAY")
	b.sel:SetPoint("TOPLEFT", -3, 3)
	b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
	b.sel:SetTexture("Interface\\Buttons\\CheckButtonHilight")
	b.sel:SetBlendMode("ADD")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
	hl:SetBlendMode("ADD")
	b:SetScript("OnClick", function(self)
		win.prof = self.prof
		win.offset = 0
		U.Guard("the profession filter", Redraw)
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(self.prof or "All professions", 1, 1, 1)
		if self.count then GameTooltip:AddLine(("%d guildies"):format(self.count), 0.8, 0.8, 0.8) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.profIcons[i] = b
	return b
end

-- Icon row: "All" then every profession someone in the directory has.
local function LayoutProfessions()
	local show = USES_PROF[win.mode] or false
	local leveling = win.mode == "leveling"
	local all
	if leveling then
		-- every profession of yours that has a window, seen or not
		local seen = {}
		all = {}
		for _, p in ipairs(ns.Level.MyProfessions()) do seen[p] = true; all[#all + 1] = p end
		for p in pairs(ns.Scan.Professions()) do
			if not seen[p] and ns.Craft.SpellFor(p) then all[#all + 1] = p end
		end
		table.sort(all)
	else
		all = D.AllProfessions()
	end
	local counts = leveling and {} or D.ProfessionCounts()
	local present = false
	for _, p in ipairs(all) do if p == win.prof then present = true end end
	if not present then win.prof = leveling and all[1] or nil end
	local list = leveling and {} or { false }
	for _, p in ipairs(all) do list[#list + 1] = p end
	if #list == 0 then
		for _, b in ipairs(win.profIcons) do b:Hide() end
		win.profLabel:SetShown(false)
		return
	end
	for i, p in ipairs(list) do
		local b = ProfButton(i)
		b.prof = p or nil
		b.count = p and counts[p] or nil
		b.icon:SetTexture(ICON .. ((p and W.ICONS[p]) or (not p and ALL_ICON) or "INV_Misc_QuestionMark"))
		local selected = b.prof == win.prof
		b.sel:SetShown(selected)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(not selected) end
		b:SetShown(show)
	end
	for i = #list + 1, #win.profIcons do win.profIcons[i]:Hide() end
	win.profLabel:ClearAllPoints()
	win.profLabel:SetPoint("LEFT", win.profIcons[#list], "RIGHT", 10, 0)
	win.profLabel:SetText(win.prof or "All professions")
	win.profLabel:SetShown(show)
end

Redraw = function()
	if not (win and win:IsShown()) then return end
	LayoutProfessions()
	win.rows = Build()
	win:SelectTab(win.mode)
	-- crafting tab: "count sales" instead of "show offline" (it lists only your own recipes)
	if win.offline and win.resale then
		local lv = win.mode == "leveling"
		win.offline:SetShown(not lv)
		win.resale:SetShown(lv)
		win.resale:SetChecked(S().levelResale and true or false)
	end
	win:SetTabText("board", ("Board (%d)"):format(ns.Board.Count()))
	local mine = D.Mine()
	local scanned = false
	for _ in pairs(mine.rec) do scanned = true end
	local empty = {
		board = "No open requests. Pick a recipe on the Recipes tab and press \"Post request\".",
		cooldowns = "No cooldowns yet. They show up once a crafter opens their profession window.",
		leveling = "You have no crafting profession yet. Learn one from a trainer.",
		missing = ns.Mats.HavePrices() and "Nothing missing that we know of. This fills in as recipes show up on the AH and in the guild."
			or "Turn on CashPal so CraftPal can see recipe items on the auction house.",
	}
	if win.mode == "leveling" and Query() == "" then
		local seen = win.prof and (D.Mine().level or {})[win.prof]
		win.empty:SetText(not win.prof and empty.leveling
			or not seen and ("CraftPal hasn't seen your %s recipes yet.\nPress \"Open %s\" on the right."):format(win.prof, win.prof)
			or "You don't know any recipes here yet. Learn some from your trainer.")
	elseif not IsInGuild() then
		win.empty:SetText("You're not in a guild, so there's nobody to share recipes with.")
	elseif empty[win.mode] and Query() == "" then
		win.empty:SetText(empty[win.mode])
	elseif not scanned and win.mode == "recipes" and Query() == "" then
		win.empty:SetText("Nothing yet. Open each profession window once so CraftPal learns your recipes.")
	else
		win.empty:SetText("Nobody matches. Try fewer letters, another profession, or tick \"Show offline\".")
	end
	Draw()
	Panel.Refresh()
end

local pending = false
function W.Refresh()
	if not (win and win:IsShown()) or pending then return end
	pending = true
	U.After(0.3, function()
		pending = false
		U.Guard("drawing the window", Redraw)
	end)
end

local function Create()
	local tabs = {}
	for i, t in ipairs(TABS) do tabs[i] = { t[1], t[2] } end
	local f = ns.Kit.Window({
		name = "CraftPalWindow", title = "CraftPal: who in the guild can craft it",
		width = WIDTH, height = 128 + ROWS * ROW_H,
		pos = function() return ns.db and ns.db.settings end,
		tabs = tabs,
		onTab = function(mode) win.mode = mode; win.offset = 0; win.sel = nil; Redraw() end,
	})
	win = f
	local gear = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	gear:SetSize(80, 22)
	gear:SetPoint("TOPRIGHT", -10, -29)
	gear:SetText("Settings")
	gear:SetScript("OnClick", function(self) ns.Minimap.ToggleMenu(self) end)

	f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.search:SetSize(200, 20)
	f.search:SetPoint("TOPLEFT", 16, -31)
	f.search:SetAutoFocus(false)
	f.search:SetScript("OnTextChanged", function() win.offset = 0; U.Guard("searching", Redraw) end)
	f.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
	f.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	local hint = f.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 4, 0)
	hint:SetText("Search")
	f.search:HookScript("OnEditFocusGained", function() hint:Hide() end)
	f.search:HookScript("OnEditFocusLost", function(self) hint:SetShown((self:GetText() or "") == "") end)

	f.profIcons = {}
	f.profLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")

	f.buttons = {}
	for i = 1, ROWS do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(LIST_W - 10, ROW_H)
		b:SetPoint("TOPLEFT", 10, -90 - (i - 1) * ROW_H)
		b:RegisterForClicks("LeftButtonUp")
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 0.82, 0, 0.15)
		b.sel = b:CreateTexture(nil, "BACKGROUND")
		b.sel:SetAllPoints()
		b.sel:SetColorTexture(1, 0.82, 0, 0.22)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(ROW_H - 2, ROW_H - 2)
		b.icon:SetPoint("LEFT", 2, 0)
		b.left = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.left:SetPoint("LEFT", ROW_H + 4, 0)
		b.left:SetWidth(220)
		b.left:SetJustifyH("LEFT")
		b.left:SetWordWrap(false)
		b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		b.right:SetPoint("LEFT", ROW_H + 230, 0)
		b.right:SetPoint("RIGHT", -4, 0)
		b.right:SetJustifyH("LEFT")
		b.right:SetWordWrap(false)
		b:SetScript("OnClick", function(self) U.Guard("the list", OnRowClick, self) end)
		b:SetScript("OnEnter", function(self) U.Guard("the tooltip", RowTooltip, self) end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		-- Recipes tab: the crafter's name is its own button that whispers them.
		local who = CreateFrame("Button", nil, b)
		who:SetPoint("TOPLEFT", ROW_H + 226, 0)
		who:SetPoint("BOTTOMRIGHT")
		who:RegisterForClicks("LeftButtonUp")
		local whl = who:CreateTexture(nil, "HIGHLIGHT")
		whl:SetAllPoints()
		whl:SetColorTexture(1, 0.82, 0, 0.18)
		who:SetScript("OnClick", function()
			local r = b.row
			if r then U.Guard("whispering", W.Whisper, r.who, r.kind, r.id) end
		end)
		who:SetScript("OnEnter", function(self)
			local r = b.row
			if not r then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(("Whisper %s"):format(U.Short(r.who)), 1, 1, 1)
			GameTooltip:AddLine("Your chat box opens with the item linked. Press Enter to send.", 0.8, 0.8, 0.8, true)
			GameTooltip:Show()
		end)
		who:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b.whoBtn = who
		f.buttons[i] = b
	end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		win.offset = (win.offset or 0) - delta * 3
		Draw()
	end)

	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	f.empty:SetPoint("TOPLEFT", 30, -122)
	f.empty:SetWidth(LIST_W - 50)
	f.empty:SetJustifyH("CENTER")

	f.panel = Panel.Create(f)

	local offline = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	offline:SetSize(22, 22)
	offline:SetPoint("BOTTOMLEFT", 8, 6)
	local ol = offline:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ol:SetPoint("LEFT", offline, "RIGHT", 2, 0)
	ol:SetText("Show offline")
	offline:SetScript("OnClick", function(self) S().showOffline = self:GetChecked() and true or false; win.offset = 0; Redraw() end)
	f.offline = offline

	local resale = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	resale:SetSize(22, 22)
	resale:SetPoint("BOTTOMLEFT", 8, 6)
	local rl = resale:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	rl:SetPoint("LEFT", resale, "RIGHT", 2, 0)
	rl:SetText("Count sales")
	resale:SetScript("OnClick", function(self) S().levelResale = self:GetChecked() and true or false; win.offset = 0; Redraw() end)
	resale:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Count sales", 1, 1, 1)
		GameTooltip:AddLine("Count what the crafted items sell for on the AH (after its cut) in the cost per point. Off: materials only. Needs CashPal prices.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	resale:SetScript("OnLeave", function() GameTooltip:Hide() end)
	resale:Hide()
	f.resale = resale

	f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.count:SetPoint("BOTTOMLEFT", 120, 12)
	f.scroll = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.scroll:SetPoint("BOTTOMLEFT", LIST_W - 160, 12)

	f:HookScript("OnHide", function() U.Guard("closing the profession", ns.Craft.CloseOurs) end)
	f:SetScript("OnShow", function()
		f.offline:SetChecked(S().showOffline)
		if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
		U.Guard("drawing the window", Redraw)
	end)
	f.mode = "recipes"
	f.offset = 0
	f.rows = {}
	f:Hide()
	return f
end

-- for SideTab.lua: the window itself, and opening a tab on one profession
function W.Frame() win = win or Create(); return win end
function W.ShowFor(mode, prof)
	win = win or Create()
	win.mode, win.offset, win.sel = mode, 0, nil
	if prof then win.prof = prof end
	if win.SelectTab then win:SelectTab(mode) end
	if win:IsShown() then Redraw() else win:Show() end
end

function W.Toggle(mode)
	win = win or Create()
	if mode then
		win.mode = mode
		win.sel = nil
		if win:IsShown() then Redraw() else win:Show() end
		return
	end
	if win:IsShown() then win:Hide() else win:Show() end
end

function W.Init()
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "GET_ITEM_INFO_RECEIVED")
	pcall(f.RegisterEvent, f, "BAG_UPDATE_DELAYED")
	f:SetScript("OnEvent", function(_, e, _, ok)
		if e == "GET_ITEM_INFO_RECEIVED" and PalTip.Failed(ok) then return end -- nothing new to show
		D.MarkDirty()
	end)
end
