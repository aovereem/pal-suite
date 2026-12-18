-- Out-of-combat reminders: a row of buttons that appears only when something
-- is missing (Demon Armor, a Healthstone, a Soulstone, Soul Shards, your
-- weapon stone), or about to run out (db.before seconds ahead, with the
-- time left on the button). Click a button to fix it. Hidden in combat.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Reminders", "reminders")

local SIZE = 36
local function Sz() return (ns.Dock and ns.Dock:Btn("reminders")) or SIZE end
local function Step() return Sz() + 30 end -- room per button, so the labels don't run together
local SOULSTONE_TIME = 30 * 60

local function db() return ns.db.reminders end

-- Seconds of warning before something runs out (0 = only once it's gone).
local function Before() return db().before or 0 end

local function Left(sec) return ns:FormatTime(math.max(0, sec)) .. " left" end

-- Is the temporary enchant on the main hand one of ours? Wizard Oil,
-- sharpening stones etc. are also temporary enchants, so look for the
-- stone's name in the weapon's tooltip. "stone", "other", or nil (can't read).
local function StoneWord(id, fallback)
	local n = C.SpellName(id) or fallback
	return (n:gsub("^Create ", ""))
end
function M.EnchantKind()
	local lines = C.InventoryLines and C.InventoryLines(16)
	if not lines then return nil end
	local words = { StoneWord(2362, "Create Spellstone"), StoneWord(6366, "Create Firestone"), "Spellstone", "Firestone" }
	for _, text in ipairs(lines) do
		for _, w in ipairs(words) do
			if text:find(w, 1, true) then return "stone" end
		end
	end
	return "other"
end

-- The temporary enchant on your main-hand weapon (Firestone / Spellstone on
-- Forever): has, seconds left. Forever's old global GetWeaponEnchantInfo
-- answers false (per Warlock Kit's notes), so C_Item's is tried first.
local function RawWeaponEnchant()
	if C_Item and C_Item.GetWeaponEnchantInfo then
		local slot = Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand or 0
		local ok, list = pcall(C_Item.GetWeaponEnchantInfo, slot)
		if ok and type(list) == "table" and not C.IsSecret(list) then
			for _, e in ipairs(list) do
				if type(e) == "table" and e.hasEnchant and not C.IsSecret(e.hasEnchant, e.timeLeft) then
					return true, type(e.timeLeft) == "number" and e.timeLeft > 0 and e.timeLeft / 1000 or nil
				end
			end
			return false
		end
	end
	if GetWeaponEnchantInfo then
		local ok, has, ms = pcall(GetWeaponEnchantInfo)
		if ok and has and not C.IsSecret(has, ms) then return true, type(ms) == "number" and ms / 1000 or nil end
		if ok then return false end
	end
	return nil -- can't tell
end

-- has, seconds left, kind ("stone" / "other" / nil = couldn't read the name)
function M.WeaponEnchant()
	local has, left = RawWeaponEnchant()
	if not has then return has end
	return true, left, M.EnchantKind()
end

local holder, buttons = nil, {}

-- Each check returns nil (fine) or { spell = to cast, text = why }.
local CHECKS = {
	{
		key = "armor", label = "Demon Armor / Demon Skin missing",
		check = function()
			local spell = C.KnownByName(C.SpellName(706) or "Demon Armor") and (C.SpellName(706) or "Demon Armor")
				or (C.KnownByName(C.SpellName(687) or "Demon Skin") and (C.SpellName(687) or "Demon Skin"))
			if not spell then return end
			local has, hidden, expires = false, false, nil
			C.ForEachAura("player", "HELPFUL", function(a)
				if a.hidden then hidden = true return true end
				if a.name == spell then has = true; expires = a.expires return true end
			end)
			if hidden then return end
			if has then
				if type(expires) ~= "number" or expires <= 0 then return end
				local left = expires - GetTime()
				if left > Before() then return end
				return { spell = spell, text = spell .. ": " .. Left(left), soon = true }
			end
			return { spell = spell, text = spell .. " is off" }
		end,
	},
	{
		key = "healthstone", label = "No Healthstone in your bags",
		check = function(bags)
			local spell = ns:BookSpell(C.SpellName(6201) or "Create Healthstone")
			if not spell or bags.healthstone then return end
			return { spell = spell, text = "No Healthstone" }
		end,
	},
	{
		key = "soulstone", label = "Soulstone ran out (the one you put on someone)",
		check = function(bags)
			local at = db().soulstoneAt
			if not at then return end
			local left = SOULSTONE_TIME - (time() - at)
			local soon = left > 0
			if soon and left > Before() then return end
			if bags.soulstone then
				return { item = bags.soulstone, soon = soon,
					text = soon and ("Soulstone: " .. Left(left)) or "Soulstone ran out - use one" }
			end
			local spell = ns:BookSpell(C.SpellName(693) or "Create Soulstone")
			if spell then return { spell = spell, soon = soon, text = soon and ("Soulstone: " .. Left(left)) or "Soulstone ran out" } end
		end,
	},
	{
		key = "soulstoneBag", label = "No Soulstone in your bags", off = true,
		check = function(bags)
			if bags.soulstone then return end
			local spell = ns:BookSpell(C.SpellName(693) or "Create Soulstone")
			if spell then return { spell = spell, text = "No Soulstone" } end
		end,
	},
	{
		key = "weapon", label = "Weapon stone (Firestone / Spellstone) missing or running out",
		check = function(bags)
			local has, left, kind = M.WeaponEnchant()
			if has == nil then return end
			-- an oil or sharpening stone is on: not ours, and a stone would replace it
			if has and kind == "other" then return end
			if has and (not left or left > Before()) then return end
			-- your pick (Spellstone unless you chose Firestone) first, the other one second
			local fire = db().firestone
			local stone = fire and (bags.firestone or bags.spellstone) or (bags.spellstone or bags.firestone)
			local makeFire = ns:BookSpell(C.SpellName(6366) or "Create Firestone")
			local makeSpell = ns:BookSpell(C.SpellName(2362) or "Create Spellstone")
			local spell = not stone and (fire and (makeFire or makeSpell) or (makeSpell or makeFire))
			-- missing and nothing to put on: only remind if you use stones at all
			if not has and not stone and not db().weaponSeen then return end
			if not (stone or spell) then return end
			local text = has and ("Weapon stone: " .. Left(left)) or "No weapon stone"
			if stone then return { item = stone, text = text, soon = has, icon = "Interface\\Icons\\INV_Misc_Gem_Bloodstone_02" } end
			return { spell = spell, text = text, soon = has }
		end,
	},
	{
		key = "shards", label = "Low on Soul Shards (Soul Shards tool sets the number)",
		check = function()
			local S = ns.Shards
			if not (S and S.loaded) then return end
			local low = ns.db.shards.low or 0
			if S.count >= low then return end
			local drain = C.SpellName(1120) or "Drain Soul"
			return { spell = C.KnownByName(drain) and drain or nil, icon = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02",
				text = ("Only %d Soul Shard%s"):format(S.count, S.count == 1 and "" or "s") }
		end,
	},
}
M.CHECKS = CHECKS

-- What's in the bags that matters here.
local function ScanBags()
	local found = {}
	for bag = 0, 4 do
		for slot = 1, C.BagSlots(bag) do
			local _, link = C.BagItem(bag, slot)
			local name = C.LinkName(link)
			if name then
				if name:find("Healthstone") then found.healthstone = name end
				if name:find("Soulstone") then found.soulstone = name end
				if name:find("Firestone") then found.firestone = name end
				if name:find("Spellstone") then found.spellstone = name end
			end
		end
	end
	return found
end

local function Button(i)
	local b = buttons[i]
	if b then return b end
	b = ns:SpellButton("WarlockPalRemind" .. i, holder, Sz())
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(self.why or "")
		if self.spell then GameTooltip:AddLine("Click: " .. self.spell, 0.8, 0.8, 0.8) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.text:SetPoint("TOP", b, "BOTTOM", 0, -2)
	b.text:SetFontObject(GameFontNormalSmall)
	b.text:SetJustifyH("CENTER")
	if b.text.SetWordWrap then b.text:SetWordWrap(true) end
	if b.text.SetMaxLines then b.text:SetMaxLines(2) end
	buttons[i] = b
	return b
end

-- Out of combat only: shows a button for each thing that needs doing.
function M:Refresh()
	if not holder or InCombatLockdown() then return end
	local bags = ScanBags()
	local todo = {}
	-- remember that you use weapon stones, so "missing" only nags those who do
	do
		local has, _, kind = M.WeaponEnchant()
		if has and kind ~= "other" then db().weaponSeen = true end
	end
	if db().on then
		for _, c in ipairs(CHECKS) do
			local want = db().checks[c.key]
			if want == nil then want = not c.off end
			if want then
				local ok, r = pcall(c.check, bags)
				if not ok then ns:Report("reminder " .. c.key, r) elseif r then todo[#todo + 1] = r end
			end
		end
	end
	self.todo = todo
	for i, r in ipairs(todo) do
		local b = Button(i)
		if r.item then
			b:SetSpell(nil, "/use " .. r.item)
			b.icon:SetTexture(C.SpellIcon(C.SpellName(20707) or "Soulstone Resurrection") or "Interface\\Icons\\INV_Misc_Orb_04")
			b.spell = r.item
		elseif r.spell then
			b:SetSpell(r.spell)
		else
			b:SetSpell(nil, "")
		end
		if r.icon then b.icon:SetTexture(r.icon) end
		b.why = r.text
		b.text:SetText(r.text)
		b:SetBright(true)
		if b.glow then
			-- gold rim: running out soon; purple: missing
			if r.soon then b.glow:SetVertexColor(1, 0.82, 0.25) else b.glow:SetVertexColor(0.75, 0.5, 1) end
		end
		b:Show()
	end
	for i = #todo + 1, #buttons do buttons[i]:Hide() end
	local sz, step = Sz(), Step()
	for i = 1, #todo do
		local b = buttons[i]
		b:SetSize(sz, sz)
		b:ClearAllPoints()
		b:SetPoint("LEFT", (i - 1) * step + (step - sz) / 2, 0)
		b.text:SetWidth(step - 2)
	end
	holder:SetSize(math.max(1, #todo) * step, sz)
	self:UpdateStones(bags)
end

---------------------------------------------------------------------------
-- Stones popout on the dock ring: one button that opens a small dial with
-- Spellstone, Firestone, Soulstone and Healthstone (like the summon dial).
-- Left-click one: make it (best rank you know). Right-click one: use the
-- one in your bags (weapon stones go on your main hand). Right-click the
-- Stones button itself: make the stone you made last (like the summon
-- dial's last demon).
---------------------------------------------------------------------------
local STONES = {
	{ key = "spellstone", create = 2362, createName = "Create Spellstone", weapon = true },
	{ key = "firestone", create = 6366, createName = "Create Firestone", weapon = true },
	{ key = "soulstone", create = 693, createName = "Create Soulstone" },
	{ key = "healthstone", create = 6201, createName = "Create Healthstone" },
}
M.STONES = STONES
M.stoneButtons = {}
local stoneMain, stoneDial

local function UseMacro(s, item)
	if not item then return "" end
	if s.weapon then return "/use " .. item .. "\n/use 16" end -- the stone asks which weapon: main hand
	return "/use " .. item
end

local function BuildStones()
	if stoneMain then return end
	stoneMain = ns:SpellButton("WarlockPalStones", UIParent, (ns.Dock and ns.Dock:Btn("stones")) or 30)
	stoneMain:SetAttribute("type", nil)   -- left-click only opens the dial (snippet below)
	stoneMain:SetAttribute("type2", "macro")
	stoneMain.icon:SetTexture(C.SpellIcon(6201) or "Interface\\Icons\\INV_Stone_04")
	stoneMain.arrow = stoneMain:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	stoneMain.arrow:SetPoint("BOTTOMRIGHT", -1, 1)
	stoneMain.arrow:SetText("+")
	stoneMain:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Stones")
		GameTooltip:AddLine("Left-click: open / close", 1, 1, 1)
		if self.lastMake then GameTooltip:AddLine("Right-click: " .. self.lastMake, 1, 1, 1) end
		GameTooltip:Show()
	end)
	stoneMain:SetScript("OnLeave", function() GameTooltip:Hide() end)
	stoneMain:Hide()

	stoneDial = CreateFrame("Frame", "WarlockPalStonesDial", stoneMain, "SecureHandlerBaseTemplate")
	stoneDial:SetPoint("CENTER")
	stoneDial:SetSize(1, 1)
	stoneDial:Hide()
	stoneDial:HookScript("OnShow", function() if ns.Dock then ns.Dock:Dim(true, "stones") end end)
	stoneDial:HookScript("OnHide", function() if ns.Dock then ns.Dock:Dim(false, "stones") end end)
	if stoneDial.WrapScript then
		stoneDial:WrapScript(stoneMain, "OnClick", [[
			if button == "LeftButton" then
				if not down then
					if owner:IsShown() then owner:Hide() else
						local other = owner:GetFrameRef("other")
						if other then other:Hide() end
						owner:Show()
					end
				end
				return false
			end
		]])
	end
	for _, s in ipairs(STONES) do
		local b = ns:SpellButton("WarlockPalStone_" .. s.key, stoneDial, 30)
		b:SetFrameLevel(stoneMain:GetFrameLevel() + 2)
		b:SetAttribute("type2", "macro")
		b.stone = s
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:AddLine(self.make or s.createName)
			GameTooltip:AddLine("Left-click: make one", 1, 1, 1)
			if self.item then
				GameTooltip:AddLine("Right-click: use " .. self.item .. (s.weapon and " on your weapon" or ""), 1, 1, 1)
			else
				GameTooltip:AddLine("None in your bags", 0.7, 0.7, 0.7)
			end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		if stoneDial.WrapScript then
			stoneDial:WrapScript(b, "OnClick", [[ if not down then owner:Hide() end ]])
		end
		M.stoneButtons[s.key] = b
	end
	ns:RestorePosition(stoneMain, "stones", { "CENTER", "CENTER", 0, -240 })
end

-- Out of combat only.
function M:UpdateStones(bags)
	if InCombatLockdown() or not stoneMain then return end
	bags = bags or ScanBags()
	local list = {}
	for _, s in ipairs(STONES) do
		local b = self.stoneButtons[s.key]
		local make = ns:BookSpell(C.SpellName(s.create) or s.createName)
		local item = bags[s.key]
		if make or item then
			list[#list + 1] = b
			b.make, b.item = make, item
			b:SetSpell(make, make and ("/cast " .. make) or "")
			b:SetAttribute("macrotext2", UseMacro(s, item))
			b.icon:SetTexture(C.SpellIcon(make or s.createName) or C.SpellIcon(s.create) or "Interface\\Icons\\INV_Stone_04")
			b:SetBright(true)
			-- lit: you have one in your bags (right-click uses it)
			if b.glow then b.glow:SetShown(item and true or false) end
		else
			b:Hide()
		end
	end
	local size = (ns.Dock and ns.Dock:Btn("stones")) or 30
	local n = #list
	local radius = math.max(size * 1.3, n * (size + 6) / (2 * math.pi))
	for i, b in ipairs(list) do
		b:SetSize(size, size)
		local a = math.pi / 2 - (i - 1) * 2 * math.pi / n
		b:ClearAllPoints()
		b:SetPoint("CENTER", stoneDial, "CENTER", radius * math.cos(a), radius * math.sin(a))
		b:Show()
	end
	-- right-click the Stones button: make the stone you made last (else the
	-- first one you know)
	local last
	for _, b in ipairs(list) do
		if b.make and (not last or b.stone.key == db().lastStone) then last = b end
	end
	stoneMain.lastMake = last and last.make
	stoneMain:SetAttribute("macrotext2", last and ("/cast " .. last.make) or "")
	self:StoneLooks()
	stoneMain:SetShown(n > 0 and ns.Dock and ns.Dock:Holds("stones") and true or false)
end

-- The Stones button shows the stone you'd make with a right-click (icon
-- only: allowed in combat).
function M:StoneLooks()
	if not stoneMain then return end
	local key = db().lastStone
	local b = key and self.stoneButtons[key]
	local tex = b and b.make and C.SpellIcon(b.make)
	stoneMain.icon:SetTexture(tex or C.SpellIcon(6201) or "Interface\\Icons\\INV_Stone_04")
end

function M:OnCast(unit, _, spellId)
	if unit ~= "player" or C.IsSecret(spellId) then return end
	local name = C.SpellName(spellId)
	-- remember which stone you made last (from the popout, a bar, anywhere)
	if name then
		for _, s in ipairs(STONES) do
			local base = C.SpellName(s.create) or s.createName
			if name:sub(1, #base) == base or name:sub(1, #s.createName) == s.createName then
				if db().lastStone ~= s.key then
					db().lastStone = s.key
					self:StoneLooks()
					self:Queue() -- right-click updates once out of combat
				end
			end
		end
	end
	if name and (name == (C.SpellName(20707) or "Soulstone Resurrection") or name:find("^Soulstone Resurrection")) then
		db().soulstoneAt = time()
	end
end

local pending
function M:Queue()
	if pending then return end
	pending = true
	C_Timer.After(1, function()
		pending = false
		M:Refresh()
	end)
end

function M:Init()
	BuildStones()
	holder = CreateFrame("Frame", "WarlockPalReminders", UIParent)
	holder:SetSize(SIZE, SIZE)
	holder:EnableMouse(true)
	ns:Movable(holder, "reminders", { "TOP", "TOP", 0, -120 })
	if RegisterStateDriver then RegisterStateDriver(holder, "visibility", "[combat] hide; show") end
	for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED" }) do
		ns:On(e, function() M:Queue() end)
	end
	ns:On("UNIT_AURA", function(_, unit) if unit == "player" then M:Queue() end end)
	ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, ...) M:OnCast(...) end)
	-- timers run out without any event; every 5s keeps the "time left" fresh
	if C_Timer.NewTicker then C_Timer.NewTicker(5, function() M:Refresh() end) end
	self:Refresh()
end

ns.Shell:AddPage({
	key = "reminders", label = "Reminders", tool = true, order = 80,
	short = "missing or running-out Armor, stones, shards",
	desc = "Out of combat, a row of buttons shows up for anything missing. Click one to fix it (it casts the spell). Hidden in combat.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show reminders", x, y, function() return db().on end, function(v) db().on = v; M:Refresh() end, nil, true)
		y = y - 30
		local adv
		adv, y = ui.Advanced(f, x, y)
		f = adv -- the rest is under the fold
		ui.Label(f, "Remind me about", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y)
		y = y - 20
		for _, c in ipairs(CHECKS) do
			ui.Check(f, c.label, x + 8, y, function()
				local v = db().checks[c.key]
				if v == nil then return not c.off end
				return v
			end, function(v) db().checks[c.key] = v; M:Refresh() end, nil, true)
			y = y - 26
			if c.key == "weapon" then
				ui.Check(f, "Use Firestone instead of Spellstone", x + 32, y, function() return db().firestone end,
					function(v) db().firestone = v or nil; M:Refresh() end, nil, true)
				y = y - 26
			end
		end
		y = y - 6
		ui.Label(f, "Remind me", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local beforeBox = ui.NumberBox(f, 40, function() return db().before or 0 end, function(v)
			db().before = math.max(0, math.floor(v)); M:Refresh()
		end)
		beforeBox:SetPoint("TOPLEFT", x + 84, y)
		ui.Note(f, "seconds before Armor, the Soulstone or the weapon stone run out (0 = only once gone)", x + 132, y - 4, 320)
		y = y - 34
		ui.Note(f, "Drag the row (when frames are unlocked) to move it. The Soulstone timer starts when you use a Soulstone on "
			.. "someone and runs 30 minutes.", x, y, 440)
	end,
})
