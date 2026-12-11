-- Soul Shards: a counter, shards gathered into one bag (your soul bag, or a
-- bag you pick), and a one-click button that deletes the shards that don't
-- fit or go over your limit, one per click. Moving happens out of combat only.
local _, ns = ...
local C = ns.C
local M = ns:NewModule("Shards", "shards")

local SHARD = 6265
local ICON = "Interface\\Icons\\INV_Misc_Gem_Amethyst_02"
local SOUL_FAMILY = 4

local function db() return ns.db.shards end

M.where = {}   -- { bag, slot } of every shard
M.count = 0

-- The bag shards are kept in: the one picked, else the first soul bag, else nil.
function M:HomeBag()
	local pick = db().bag
	if pick and pick >= 0 and pick <= 4 and C.BagSlots(pick) > 0 then return pick end
	for bag = 1, 4 do
		if C.BagSlots(bag) > 0 and bit.band(C.BagFamily(bag), SOUL_FAMILY) ~= 0 then return bag end
	end
end

function M:Limit()
	local home = self:HomeBag()
	local limit = db().max
	if not limit or limit <= 0 then limit = home and C.BagSlots(home) or 32 end
	return limit
end

function M:Scan()
	local where = {}
	for bag = 0, 4 do
		for slot = 1, C.BagSlots(bag) do
			if C.BagItem(bag, slot) == SHARD then where[#where + 1] = { bag = bag, slot = slot } end
		end
	end
	self.where = where
	self.count = #where
	return where
end

-- Shards to delete: those outside the home bag once it's full, and any over
-- the limit. Kept shards are the ones in the home bag first.
function M:Extras()
	local home = self:HomeBag()
	local limit = self:Limit()
	local inside, outside = {}, {}
	for _, w in ipairs(self.where) do
		if w.bag == home then inside[#inside + 1] = w else outside[#outside + 1] = w end
	end
	local extras = {}
	if home then
		-- the home bag can't take more: everything outside it is extra
		local free = 0
		for slot = 1, C.BagSlots(home) do
			if not C.BagItem(home, slot) then free = free + 1 end
		end
		if free == 0 then
			for _, w in ipairs(outside) do extras[#extras + 1] = w end
			outside = {}
		end
	end
	local keep = #inside + #outside
	if keep > limit then
		-- drop the extras from outside the home bag first, then from it
		local over = keep - limit
		for i = #outside, 1, -1 do
			if over == 0 then break end
			extras[#extras + 1] = outside[i]
			over = over - 1
		end
		for i = #inside, 1, -1 do
			if over == 0 then break end
			extras[#extras + 1] = inside[i]
			over = over - 1
		end
	end
	return extras
end

-- Moves one stray shard into the home bag. One at a time: the next bag
-- update moves the next.
function M:Tidy()
	if not db().gather or InCombatLockdown() then return end
	if CursorHasItem and CursorHasItem() then return end
	local home = self:HomeBag()
	if not home then return end
	local free
	for slot = 1, C.BagSlots(home) do
		if not C.BagItem(home, slot) then free = slot break end
	end
	if not free then return end
	for _, w in ipairs(self.where) do
		if w.bag ~= home then
			local _, _, locked = C.BagItem(w.bag, w.slot)
			if not locked then
				C.Pickup(w.bag, w.slot)
				C.Pickup(home, free)
				if CursorHasItem and CursorHasItem() and ClearCursor then ClearCursor() end
				return
			end
		end
	end
end

-- The game's item pick-up / put-down sounds (sound file IDs), muted for a
-- moment while a shard is deleted so auto-delete doesn't click at you.
-- MuteSoundFile only lasts the session, so a reload can't leave them off.
local PICK_SOUNDS = { 567568, 567574 }
local mutedUntil
local function Hush()
	if not (MuteSoundFile and UnmuteSoundFile) then return end
	if not mutedUntil then for _, id in ipairs(PICK_SOUNDS) do pcall(MuteSoundFile, id) end end
	mutedUntil = GetTime() + 0.3
	C_Timer.After(0.4, function()
		if mutedUntil and GetTime() >= mutedUntil then
			mutedUntil = nil
			for _, id in ipairs(PICK_SOUNDS) do pcall(UnmuteSoundFile, id) end
		end
	end)
end

-- Deletes ONE extra shard. Forever allows one DeleteCursorItem per hardware
-- click or key press; a second in the same press is blocked ("Interface
-- action failed because of an AddOn"), so this only ever takes one.
-- Returns "deleted", "refused" (the game said no; the shard went back),
-- "holding" or "none".
function M:DeleteOne(quiet)
	if CursorHasItem and CursorHasItem() then
		if not quiet then ns:Print("put down what's on your cursor first") end
		return "holding"
	end
	self:Scan()
	local extras = self:Extras()
	for _, w in ipairs(extras) do
		local id, _, locked = C.BagItem(w.bag, w.slot)
		if id == SHARD and not locked then
			if quiet then Hush() end
			C.Pickup(w.bag, w.slot)
			if not (CursorHasItem and CursorHasItem()) then return "none" end
			pcall(DeleteCursorItem)
			if CursorHasItem() then
				-- the game refused: put the shard back where it was
				if ClearCursor then ClearCursor() end
				if not quiet then ns:Print("the game didn't let WarlockPal delete a shard just now") end
				return "refused"
			end
			self.busyUntil = GetTime() + 1.5 -- until the bags report the new count
			local left = #extras - 1
			if not quiet then
				ns:Print(left > 0 and ("deleted 1 extra Soul Shard, %d more to go (click again)"):format(left)
					or "deleted 1 extra Soul Shard, no extras left")
			elseif left == 0 then
				ns:Print(("auto-deleted extra Soul Shards, keeping %d"):format(self:Limit()))
			end
			return "deleted"
		end
	end
	if not quiet then ns:Print("no extra Soul Shards to delete") end
	return "none"
end

-- The counter / options button.
function M:DeleteExtras() return self:DeleteOne(false) end

---------------------------------------------------------------------------
-- Auto-delete. An addon may only delete an item inside a real key press or
-- click, so with "auto-delete" on and shards over the cap we wait (armed)
-- and borrow your next press: any key (a listener that lets every key
-- through), casting or using something however you pressed it, jumping,
-- or a left click in the world. One shard per press. A kind of press the
-- game refuses is skipped for the rest of the session (in combat and out
-- are judged separately), so "Interface action failed" shows once at most.
---------------------------------------------------------------------------

M.armed = false
M.refused = {}
local hooked, keys

function M:TryAuto(kind)
	if not self.armed then return end
	if not db().auto then self.armed = false return end
	local key = kind .. (InCombatLockdown() and " (combat)" or "")
	if self.refused[key] then return end
	if self.busyUntil and GetTime() < self.busyUntil then return end
	if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end -- typing
	if SpellIsTargeting and SpellIsTargeting() then return end -- a spell wants a target
	if CursorHasItem and CursorHasItem() then return end
	local r = self:DeleteOne(true)
	if r == "refused" then self.refused[key] = true
	elseif r == "none" then self.armed = false end
end

-- Built out of combat only: a keyboard frame made in a fight can't be told
-- to pass keys on, and would eat them.
local function BuildKeys()
	if keys or InCombatLockdown() then return end
	local ok, f = pcall(function()
		local k = CreateFrame("Frame", "WarlockPalShardKeys", UIParent)
		k:SetPropagateKeyboardInput(true) -- set first: every key still reaches the game
		k:EnableKeyboard(true)
		return k
	end)
	if not ok or not f then return end
	keys = f
	f:SetScript("OnKeyDown", function() if M.armed then M:TryAuto("key") end end)
end

local HOOKS = { "UseAction", "CastSpellByName", "CastSpellByID", "UseItemByName", "UseInventoryItem",
	"JumpOrAscendStart", "InteractUnit" }

local function Hook()
	if hooked or not hooksecurefunc then return end
	hooked = true
	for _, name in ipairs(HOOKS) do
		if type(_G[name]) == "function" then
			pcall(hooksecurefunc, name, function() if M.armed then M:TryAuto(name) end end)
		end
	end
	if C_Container and type(C_Container.UseContainerItem) == "function" then
		pcall(hooksecurefunc, C_Container, "UseContainerItem", function() if M.armed then M:TryAuto("UseContainerItem") end end)
	end
	if WorldFrame and WorldFrame.HookScript then
		WorldFrame:HookScript("OnMouseDown", function(_, button)
			if button == "LeftButton" and M.armed then M:TryAuto("click") end
		end)
	end
end

-- Called after every bag scan: arm when auto is on and there are extras.
function M:Arm()
	self.busyUntil = nil
	if not db().auto or #self:Extras() == 0 then self.armed = false return end
	BuildKeys()
	Hook()
	self.armed = true
end

---------------------------------------------------------------------------
-- Counter
---------------------------------------------------------------------------

local frame

local function Tooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Soul Shards: " .. M.count)
	local home = M:HomeBag()
	GameTooltip:AddLine(home and ("Kept in bag " .. home .. ", limit " .. M:Limit()) or "No soul bag found: pick a bag in the options.", 0.8, 0.8, 0.8, true)
	local extra = #M:Extras()
	if extra > 0 then
		GameTooltip:AddLine(("Click: delete 1 extra shard (%d extra)"):format(extra), 1, 0.5, 0.2)
		if db().auto then GameTooltip:AddLine("Auto-delete is on: your next key presses or clicks delete them, one each.", 0.6, 0.6, 0.6, true)
		else GameTooltip:AddLine("The game allows one delete per click.", 0.6, 0.6, 0.6) end
	end
	GameTooltip:AddLine("Drag to move (when unlocked)", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function Build()
	local f = CreateFrame("Button", "WarlockPalShards", UIParent)
	f:SetSize(34, 34)
	ns:Movable(f, "shards", { "CENTER", "CENTER", -260, -120 })
	f:RegisterForClicks("LeftButtonUp")
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetAllPoints()
	f.icon:SetTexture(ICON)
	ns:Roundify(f)
	f.count = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
	f.count:SetPoint("BOTTOMRIGHT", -1, 2)
	if ns.Dock and ns.Dock:Holds("shards") and (ns.db.dock.style or "ring") == "ring" then
		-- in the orb: the count sits centred low on the round icon
		f.count:ClearAllPoints()
		f.count:SetPoint("BOTTOM", f, "BOTTOM", 0, 1)
	end
	f.extra = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.extra:SetPoint("TOP", f, "BOTTOM", 0, -2)
	f:SetScript("OnClick", function() M:DeleteExtras() end)
	f:SetScript("OnEnter", Tooltip)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame = f
end

function M:Redraw()
	if not frame then return end
	frame:SetShown(db().counter)
	frame.count:SetText(self.count)
	local low = self.count < (db().low or 0)
	frame.count:SetTextColor(low and 1 or 1, low and 0.25 or 1, low and 0.25 or 1)
	local extra = #self:Extras()
	frame.extra:SetText(extra > 0 and ("+" .. extra .. (db().auto and " (auto)" or " extra")) or "")
	frame.icon:SetDesaturated(self.count == 0)
	if ns.Dock and ns.Dock.Gauge then ns.Dock:Gauge() end
end

local pending

function M:OnBags()
	if pending then return end
	pending = true
	C_Timer.After(0.3, function()
		pending = false
		M:Scan()
		M:Tidy()
		M:Arm()
		M:Redraw()
	end)
end

function M:Init()
	Build()
	ns:On("BAG_UPDATE_DELAYED", function() M:OnBags() end)
	ns:On("BAG_UPDATE", function() M:OnBags() end)
	ns:On("PLAYER_REGEN_ENABLED", function() M:OnBags() end)
	ns:On("PLAYER_ENTERING_WORLD", function() M:OnBags() end)
	BuildKeys() -- while loading, out of combat
	self:Scan()
	self:Arm()
	self:Redraw()
end

ns.Shell:AddPage({
	key = "shards", label = "Soul Shards", tool = true, order = 40,
	short = "shard counter, keep them in one bag, delete extras",
	desc = "Counts your Soul Shards, moves them into one bag, and deletes the ones you don't want with one click.",
	build = function(f, ui)
		local x, y = 8, -60
		ui.Check(f, "Show the shard counter", x, y, function() return db().counter end,
			function(v) db().counter = v; M:Redraw() end, "An icon with your shard count. Each click deletes one extra shard.")
		y = y - 26
		ui.Check(f, "Gather shards into one bag", x, y, function() return db().gather end,
			function(v) db().gather = v; M:OnBags() end, "Moves new shards into the shard bag, out of combat.")
		y = y - 26
		ui.Check(f, "Auto-delete shards over the limit", x, y, function() return db().auto end,
			function(v) db().auto = v; M.refused = {}; M:Scan(); M:Arm(); M:Redraw() end,
			"When you have more than \"Keep at most\", your next key press or click deletes one extra shard (the game allows one per press). Keys and clicks still work as normal.")
		y = y - 34

		ui.Label(f, "Shard bag", "GameFontNormal"):SetPoint("TOPLEFT", x + 4, y)
		local bagButtons = {}
		local choices = { { nil, "Auto" }, { 0, "Backpack" }, { 1, "Bag 1" }, { 2, "Bag 2" }, { 3, "Bag 3" }, { 4, "Bag 4" } }
		for i, c in ipairs(choices) do
			local b = ui.Button(f, c[2], 70, function()
				db().bag = c[1]
				M:Scan(); M:Redraw(); M:OnBags()
			end)
			b:SetPoint("TOPLEFT", x + (i - 1) * 74, y - 18)
			bagButtons[i] = { b = b, v = c[1] }
		end
		ui.OnRefresh(function()
			for _, bb in ipairs(bagButtons) do
				if bb.b.LockHighlight then
					if db().bag == bb.v then bb.b:LockHighlight() else bb.b:UnlockHighlight() end
				end
			end
		end)
		y = y - 50
		local bagNote = ui.Note(f, "", x + 4, y, 440)
		ui.OnRefresh(function()
			local home = M:HomeBag()
			bagNote:SetText(home and ("Using bag " .. home .. (home == 0 and " (backpack)" or "") .. ", " .. C.BagSlots(home) .. " slots.")
				or "Auto found no soul bag. Pick a bag, or shards stay where they land.")
		end)
		y = y - 28

		ui.Label(f, "Keep at most", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local maxBox = ui.NumberBox(f, 40, function() return db().max or 0 end, function(v)
			db().max = math.max(0, math.floor(v))
			M:Redraw()
		end)
		maxBox:SetPoint("TOPLEFT", x + 100, y)
		ui.Note(f, "shards (0 = as many as the shard bag holds)", x + 150, y - 4, 280)
		y = y - 28
		ui.Label(f, "Warn below", "GameFontHighlight"):SetPoint("TOPLEFT", x + 4, y - 3)
		local lowBox = ui.NumberBox(f, 40, function() return db().low or 0 end, function(v)
			db().low = math.max(0, math.floor(v))
			M:Redraw()
		end)
		lowBox:SetPoint("TOPLEFT", x + 100, y)
		ui.Note(f, "shards (the count turns red; Reminders also tells you)", x + 150, y - 4, 280)
		y = y - 36

		local del = ui.Button(f, "Delete 1 extra shard", 180, function() M:DeleteExtras() end)
		del:SetPoint("TOPLEFT", x, y)
		local delNote = ui.Note(f, "", x + 190, y - 4, 250)
		ui.OnRefresh(function()
			M:Scan()
			local n = #M:Extras()
			delNote:SetText(("%d shards, %d extra"):format(M.count, n))
		end)
		y = y - 34
		ui.Note(f, "Extra = shards outside the shard bag once it's full, plus any over your limit. Each click (the counter icon "
			.. "or this button) deletes one: the game allows only one item delete per click or key press. Auto-delete "
			.. "uses your next key presses instead.", x, y, 450)
	end,
})
