-- Alt+click a quest item (bags, or an item link) to route to where its quest is handed in.
--   * an item your log's quests ask for -> that quest's turn-in (QuestPal knows the NPC;
--     without QuestPal, the quest's spot as the game's own map shows it)
--   * an item that starts a quest        -> where that quest is handed in (needs QuestPal)
--   * anything else vendors sell                -> the nearest vendor who sells it (Shop.lua)
-- Works alone: QuestPal only adds the hand-in NPCs.
local _, ns = ...
local U = ns.U
local Q = {}
ns.QuestItems = Q

local function ItemID(link)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match("item:(%d+)"))
end

local function QuestPal()
	local api = rawget(_G, "QuestPalAPI")
	return type(api) == "table" and api or nil
end

-- the bag slot under the mouse, if the click came from a bag button
local function BagSlot()
	local f
	if type(GetMouseFoci) == "function" then local t = GetMouseFoci(); f = type(t) == "table" and t[1] or nil
	elseif type(GetMouseFocus) == "function" then f = GetMouseFocus() end
	if type(f) ~= "table" then return nil end
	local bag = type(f.GetBagID) == "function" and f:GetBagID() or (f.GetParent and f:GetParent() and type(f:GetParent().GetID) == "function" and f:GetParent():GetID())
	local slot = type(f.GetID) == "function" and f:GetID()
	if type(bag) == "number" and type(slot) == "number" then return bag, slot end
end

-- quests in your log that ask for this item (by the objective's wording)
function Q.LogQuestsFor(itemID, itemName)
	local out = {}
	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then return out end
	itemName = itemName or U.ItemInfo(itemID)
	if not itemName or itemName == "" then return out end
	local n = C_QuestLog.GetNumQuestLogEntries() or 0
	for i = 1, n do
		local info = C_QuestLog.GetInfo(i)
		if info and not info.isHeader and info.questID then
			local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(info.questID)
			for _, o in ipairs(type(objs) == "table" and objs or {}) do
				if type(o.text) == "string" and o.text:find(itemName, 1, true) then
					out[#out + 1] = { id = info.questID, title = info.title, done = o.finished }
					break
				end
			end
		end
	end
	return out
end

local function Say(msg) U.Print(msg) end
local function Fail(msg)
	if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg, 1, 0.82, 0) else U.Print(msg) end
end

local function ToFinisher(questID, title, why)
	local qp = QuestPal()
	local f = qp and type(qp.Finisher) == "function" and qp.Finisher(questID)
	if f and f.mapID and f.x then
		MapPalAPI.RouteTo(f.mapID, f.x, f.y, f.name, 132048)
		Say(("Heading to %s%s to hand in %s."):format(f.name, f.zone and (", " .. f.zone) or "", title or "the quest"))
		return true
	end
	return false
end

-- what an item leads to; returns true when a route was started
function Q.Route(itemID, bag, slot)
	if not itemID or not ns.db then return false end
	local name = U.ItemInfo(itemID)
	-- 1. a quest you have that asks for it
	local list = Q.LogQuestsFor(itemID, name)
	if #list > 0 then
		local q = list[1]
		if ToFinisher(q.id, q.title) then return true end
		if MapPalAPI.RouteToQuest(q.id, q.title) then
			Say(("Heading to %s on the map."):format(q.title or "the quest"))
			return true
		end
		Fail(("Can't place %s on the map yet."):format(q.title or "that quest"))
		return true
	end
	-- 2. an item that starts a quest
	local starts
	if bag and slot and C_Container and C_Container.GetContainerItemQuestInfo then
		local ok, info = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
		if ok and type(info) == "table" and info.questID then starts = info.questID end
	end
	local qp = QuestPal()
	if not starts and qp and type(qp.StartedByItem) == "function" then starts = qp.StartedByItem(itemID) end
	if starts then
		local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(starts)
		if ToFinisher(starts, title or name) then return true end
		Fail(qp and "MapPal doesn't know where that quest is handed in." or "Use the item to start its quest, or add QuestPal to see where it's handed in.")
		return true
	end
	-- 3. something vendors sell: the nearest one who sells it
	if ns.Shop and ns.Shop.Sold(itemID) then
		ns.Shop.Go(itemID)
		return true
	end
	-- 4. something mobs drop (DropPal knows who): the best spot to farm it
	if ns.Farm and ns.Farm.CanItem(itemID) then
		ns.Farm.GoItem(itemID)
		return true
	end
	return false
end

-- Alt+click on any item: bags, bank, chat links
function Q.Init()
	if Q.hooked or type(HandleModifiedItemClick) ~= "function" then return end
	Q.hooked = true
	hooksecurefunc("HandleModifiedItemClick", function(link)
		if not (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) then return end
		local id = ItemID(link)
		if not id then return end
		local bag, slot = BagSlot()
		U.Guard("routing from an item", Q.Route, id, bag, slot)
	end)
	-- say so on quest items' tooltips
	local TDP = rawget(_G, "TooltipDataProcessor")
	if type(TDP) == "table" and type(TDP.AddTooltipPostCall) == "function" and Enum and Enum.TooltipDataType then
		TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
			if tip ~= GameTooltip or type(data) ~= "table" or not data.id then return end
			local classID = U.ItemClass(data.id)
			if classID == 12 then tip:AddLine("Alt+click: route to where it's handed in (MapPal)", 0.5, 0.8, 1)
			elseif ns.Shop and ns.Shop.Sold(data.id) then U.Guard("adding where to buy to a tooltip", ns.Shop.TipLines, tip, data.id)
			elseif ns.Farm and ns.Farm.CanItem(data.id) then tip:AddLine("Alt+click: the best spot to farm it (MapPal)", 0.5, 0.8, 1) end
		end)
	end
end
