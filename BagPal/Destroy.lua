-- Ctrl+Right-click an item in your bags (or the whole-bank view) to start
-- destroying it: BagPal picks the item up, and you click anywhere outside your
-- bags to drop it. The game's own "Delete this item?" box then asks to confirm
-- and does the deleting.
-- Why not delete it straight away: Forever blocks addons from deleting items
-- (DeleteCursorItem gave ADDON_ACTION_BLOCKED for a player, 2026-12-15).
-- BagPal never replaces the game's clicks: it only adds a listener after the
-- game's own click (HookScript), and does nothing in combat. Locked items
-- can't be picked up this way.
local _, ns = ...
local U = ns.U
local X = {}
ns.Destroy = X

local function S() return ns.db.settings end
local function InCombat() return InCombatLockdown and InCombatLockdown() and true or false end

-- button -> { bag, slot }, kept outside the game's buttons so nothing of ours is written on them
local where = setmetatable({}, { __mode = "k" })
local hooked = setmetatable({}, { __mode = "k" })

local function Say(msg, r, g, b)
	if UIErrorsFrame then UIErrorsFrame:AddMessage(msg, r or 1, g or 0.82, b or 0) else U.Print(msg) end
end

function X.Ask(bag, slot)
	if InCombat() or not S().ctrlDestroy then return end
	local it = U.SlotInfo(bag, slot)
	if not it then return end
	if ns.Decor.IsLocked(it.id) then
		Say("That item is locked by BagPal.", 1, 0.3, 0.3)
		return
	end
	if CursorHasItem and CursorHasItem() and ClearCursor then ClearCursor() end
	local pick = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
	if not pick then return end
	pick(bag, slot)
	Say("Click anywhere outside your bags to destroy it (the game asks first). Click a bag slot to put it back.")
end

-- Called after the game's own click on a bag button, and from the bank view.
function X.Click(bag, slot, btn)
	if btn ~= "RightButton" or not (IsControlKeyDown and IsControlKeyDown()) then return false end
	if (IsShiftKeyDown and IsShiftKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) then return false end
	if InCombat() or not S().ctrlDestroy then return false end
	X.Ask(bag, slot)
	return true
end

-- Decor tells us about every bag button it paints.
function X.Track(b, bag, slot)
	where[b] = { bag, slot }
	if hooked[b] or not b.HookScript then return end
	hooked[b] = true
	b:HookScript("OnClick", function(self, btn)
		local w = where[self]
		if w then X.Click(w[1], w[2], btn) end
	end)
end

function X.Init() end
