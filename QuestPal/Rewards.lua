-- Quest rewards: browse what the quests in a zone (and the chains they start)
-- can give you, star the ones you want, and get told when a quest leads to one.
local _, ns = ...
local U, C = ns.U, ns.Chain
local R = {}
ns.Rewards = R

local function S() return ns.db.settings end
local function Wanted() ns.db.wanted = ns.db.wanted or {}; return ns.db.wanted end

function R.IsWanted(item) return Wanted()[item] == true end
function R.Toggle(item)
	local w = Wanted()
	w[item] = (not w[item]) or nil
	ns.Window.RefreshIfShown()
end

local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
-- ask for an item once a minute at most (the window redraws when items load)
local asked = {}
local function Ask(item)
	local now = GetTime and GetTime() or 0
	if asked[item] and now - asked[item] < 60 then return end
	asked[item] = now
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, item) end
end
-- name, link, quality, classID, subclassID (nil while the client is still loading it)
function R.Info(item)
	if not GetInfo then return nil end
	local ok, name, link, quality, _, _, _, _, _, _, _, _, classID, subclassID = pcall(GetInfo, item)
	if not ok or not name then
		Ask(item)
		return nil
	end
	return name, link, quality, classID, subclassID
end

-- Armor a class can wear (classID 4 = armor; subclass 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield).
-- Rings, necks, cloaks (subclass 0 / misc) are fine for everyone.
local WEAR = {
	WARRIOR = { [1] = true, [2] = true, [3] = true, [4] = true, [6] = true },
	PALADIN = { [1] = true, [2] = true, [3] = true, [4] = true, [6] = true },
	HUNTER = { [1] = true, [2] = true, [3] = true },
	SHAMAN = { [1] = true, [2] = true, [3] = true, [6] = true },
	ROGUE = { [1] = true, [2] = true },
	DRUID = { [1] = true, [2] = true },
	PRIEST = { [1] = true }, MAGE = { [1] = true }, WARLOCK = { [1] = true },
}
function R.CanWear(item)
	local _, _, _, classID, sub = R.Info(item)
	if classID ~= 4 or not sub or sub == 0 or sub == 5 or sub > 6 then return true end
	local _, cls = UnitClass("player")
	local t = WEAR[cls]
	return not t or t[sub] == true
end

-- Rewards on offer from one zone's quests: { {item=, quest=, steps=, from=first quest in zone} }
function R.ForZone(z)
	local best = {}
	for _, id in ipairs(z.all) do
		local st = C.Status(id)
		if st == "ready" or st == "level" or st == "locked" or st == "log" then
			for _, r in ipairs(C.ChainRewards(id)) do
				local cur = best[r.item]
				if not cur or r.steps < cur.steps then
					best[r.item] = { item = r.item, quest = r.quest, steps = r.steps, from = id }
				end
			end
		end
	end
	local out = {}
	for _, r in pairs(best) do
		if not S().wearableOnly or R.CanWear(r.item) then out[#out + 1] = r end
	end
	table.sort(out, function(a, b)
		local qa, qb = C.Get(a.quest), C.Get(b.quest)
		local la, lb = qa.level or 0, qb.level or 0
		if la ~= lb then return la < lb end
		return a.item < b.item
	end)
	return out
end

-- Your picks that some quest still leads to: { {item=, quest= (the one giving it)} }
function R.Picks()
	local out = {}
	for item in pairs(Wanted()) do out[#out + 1] = { item = item } end
	table.sort(out, function(a, b) return a.item < b.item end)
	-- find the quest that gives each one
	local giver = {}
	for id, r in pairs(ns.data) do
		for _, it in ipairs(r[8]) do
			if Wanted()[it] and C.ForMe(id) and (not giver[it] or C.Status(giver[it]) == "done") then giver[it] = id end
		end
	end
	for _, p in ipairs(out) do p.quest = giver[p.item] end
	return out
end

-- Does this quest, or anything after it, give one of your picks?
-- Returns { item=, quest=, steps= } for the nearest one, or nil.
function R.LeadsToPick(id)
	if not next(Wanted()) or not C.Get(id) then return nil end
	for _, r in ipairs(C.ChainRewards(id)) do
		if Wanted()[r.item] then return r end
	end
end

function R.ItemText(item)
	local name, link = R.Info(item)
	return link or name or ("item " .. item)
end

function R.PickLine(id)
	local p = R.LeadsToPick(id)
	if not p then return nil end
	if p.steps == 0 then
		return ("|cffffd200This quest rewards %s (starred).|r"):format(R.ItemText(p.item))
	end
	return ("|cffffd200This chain leads to %s (starred): %d quest%s later, from %s.|r"):format(
		R.ItemText(p.item), p.steps, p.steps == 1 and "" or "s", C.Get(p.quest).name)
end

-- Alert when a quest giver offers a quest that leads to a pick.
function R.OnOffer(id)
	if not S().wantAlert then return end
	local p = R.LeadsToPick(id)
	if not p then return end
	local name = R.Info(p.item) or ("item " .. p.item)
	UIErrorsFrame:AddMessage(("QuestPal: this quest leads to %s (starred)."):format(name), 1, 0.82, 0)
	U.Print(R.PickLine(id))
end

-- Redraw when item names arrive from the server.
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, _, _, ok)
	if ok == false then return end -- an item that didn't load: nothing new
	if ns.Window and ns.db then ns.Window.RefreshIfShown() end
end)
