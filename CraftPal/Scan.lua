-- Learns your own professions (always) and recipes (each time you open a
-- profession window). Works with both the modern C_TradeSkillUI API and the
-- classic GetTradeSkillInfo / GetCraftInfo one, whichever the client has.
local _, ns = ...
local U = ns.U
local S = {}
ns.Scan = S

-- English names, used when the client has no GetProfessions.
S.KNOWN = {
	Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true,
	Leatherworking = true, Tailoring = true, Jewelcrafting = true, Inscription = true,
	Cooking = true, ["First Aid"] = true, Herbalism = true, Mining = true,
	Skinning = true, Fishing = true,
}

-- { [name] = { rank, max } } for every profession the character has.
function S.Professions()
	local out = {}
	if GetProfessions and GetProfessionInfo then
		local list = { GetProfessions() }
		for i = 1, 6 do
			local idx = list[i]
			if idx then
				local ok, name, _, rank, max = pcall(GetProfessionInfo, idx)
				name = ok and U.Clean(name)
				if type(name) == "string" and name ~= "" then
					out[name] = { U.Clean(rank) or 0, U.Clean(max) or 0 }
				end
			end
		end
	end
	if next(out) == nil and GetNumSkillLines and GetSkillLineInfo then
		for i = 1, GetNumSkillLines() do
			local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
			name = U.Clean(name)
			if name and not isHeader and S.KNOWN[name] then
				out[name] = { U.Clean(rank) or 0, U.Clean(max) or 0 }
			end
		end
	end
	return out
end

local function IdFromLink(link)
	link = U.Clean(link)
	if type(link) ~= "string" then return nil end
	local id = link:match("item:(%d+)")
	if id then return "i", tonumber(id) end
	id = link:match("enchant:(%d+)") or link:match("spell:(%d+)")
	if id then return "s", tonumber(id) end
end

-- Which of our professions `name` is (the window may show a sub-line such as
-- "Classic Alchemy"; match it back to the base name).
local function MatchProf(profs, ...)
	for i = 1, select("#", ...) do
		local n = U.Clean((select(i, ...)))
		if type(n) == "string" then
			if profs[n] then return n end
			for p in pairs(profs) do
				if n:find(p, 1, true) then return p end
			end
		end
	end
end

-- Modern API: every learned recipe, independent of the window's filters.
local function ScanModern(profs)
	local T = C_TradeSkillUI
	if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
		or (T.IsNPCCrafting and T.IsNPCCrafting()) then
		return nil -- somebody else's recipes
	end
	local prof
	if T.GetBaseProfessionInfo then
		local info = T.GetBaseProfessionInfo()
		if type(info) == "table" then prof = MatchProf(profs, info.professionName, info.parentProfessionName) end
	end
	if not prof and T.GetTradeSkillLine then
		local a, b, _, _, _, _, c = T.GetTradeSkillLine()
		if type(a) == "table" then prof = MatchProf(profs, a.professionName, a.parentProfessionName)
		else prof = MatchProf(profs, b, c) end
	end
	if not prof then return nil end
	local ids = T.GetAllRecipeIDs and T.GetAllRecipeIDs()
	if type(ids) ~= "table" or #ids == 0 then return nil end
	local found = { i = {}, s = {} }
	local all, colors = {}, {}
	local mine = ns.Data.Mine()
	mine.rid = mine.rid or {}
	local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
	for _, rid in ipairs(ids) do
		local info = T.GetRecipeInfo(rid)
		if info then
			local item, sch
			if T.GetRecipeSchematic then
				local ok, res = pcall(T.GetRecipeSchematic, rid, false)
				if ok and type(res) == "table" then sch = res end
				if sch and sch.outputItemID and sch.outputItemID > 0 then item = sch.outputItemID end
			end
			if not item and T.GetRecipeOutputItemData then
				local ok, out = pcall(T.GetRecipeOutputItemData, rid)
				if ok and type(out) == "table" and out.itemID then item = out.itemID end
			end
			if not item and T.GetRecipeItemLink then
				local kind, id = IdFromLink(T.GetRecipeItemLink(rid))
				if kind == "i" then item = id end
			end
			local key = item and ("i" .. item) or ("s" .. rid)
			all[key] = U.Clean(info.name) or true
			if info.learned then
				if item then found.i[item] = true else found.s[rid] = true end
				colors[key] = ns.Level.Norm(info.relativeDifficulty or info.difficulty)
				mine.rid[key] = rid -- to craft it from our window
				-- reagents
				local list, made = {}, 1
				if sch and type(sch.reagentSlotSchematics) == "table" then
					made = sch.quantityMin or 1
					for _, slot in ipairs(sch.reagentSlotSchematics) do
						local r = slot.reagents and slot.reagents[1]
						if r and r.itemID and (slot.reagentType == nil or slot.reagentType == BASIC) and (slot.quantityRequired or 0) > 0 then
							list[#list + 1] = { r.itemID, slot.quantityRequired }
						end
					end
				elseif T.GetRecipeNumReagents and T.GetRecipeReagentItemLink then
					for i = 1, T.GetRecipeNumReagents(rid) or 0 do
						local _, _, count = T.GetRecipeReagentInfo(rid, i)
						local k, id = IdFromLink(T.GetRecipeReagentItemLink(rid, i))
						if k == "i" and count then list[#list + 1] = { id, count } end
					end
					if T.GetRecipeNumItemsProduced then made = T.GetRecipeNumItemsProduced(rid) or 1 end
				end
				ns.Mats.Learn(key, made, list)
				-- cooldowns (transmutes, Mooncloth...)
				if T.GetRecipeCooldown then
					local ok, cd = pcall(T.GetRecipeCooldown, rid)
					if ok then ns.Cooldowns.Seen(rid, U.Clean(cd) or 0) end
				end
			end
		end
	end
	ns.Missing.LearnAll(prof, all)
	ns.Level.Record(prof, colors)
	return prof, found, "modern"
end

-- Classic API: what the window lists right now (collapsed headers and filters
-- can hide some; we only ever add, so opening it again fills the gaps).
local function ScanClassicTrade(profs)
	if not (GetNumTradeSkills and GetTradeSkillLine and GetTradeSkillInfo) then return nil end
	if IsTradeSkillLinked and IsTradeSkillLinked() then return nil end
	local prof = MatchProf(profs, (GetTradeSkillLine()))
	if not prof then return nil end
	local found = { i = {}, s = {} }
	local colors = {}
	local n = 0
	for i = 1, GetNumTradeSkills() do
		local _, kind = GetTradeSkillInfo(i)
		if kind and kind ~= "header" and kind ~= "subheader" then
			local k, id = IdFromLink(GetTradeSkillItemLink and GetTradeSkillItemLink(i))
			local _, spell = IdFromLink(GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(i))
			if k ~= "i" and spell then k, id = "s", spell end
			if k then
				found[k][id] = true
				n = n + 1
				local list = {}
				for r = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i)) or 0 do
					local _, _, count = GetTradeSkillReagentInfo(i, r)
					local rk, rid = IdFromLink(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, r))
					if rk == "i" and count then list[#list + 1] = { rid, count } end
				end
				colors[k .. id] = ns.Level.Norm(kind)
				local made = GetTradeSkillNumMade and GetTradeSkillNumMade(i)
				ns.Mats.Learn(k .. id, made, list)
				if spell and GetTradeSkillCooldown then ns.Cooldowns.Seen(spell, U.Clean(GetTradeSkillCooldown(i)) or 0) end
			end
		end
	end
	if n == 0 then return nil end
	ns.Level.Record(prof, colors)
	return prof, found, "classic"
end

local function ScanClassicCraft(profs)
	if not (GetNumCrafts and GetCraftInfo) then return nil end
	local line = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()
	local prof = MatchProf(profs, line)
	if not prof then return nil end -- e.g. hunter Beast Training uses this window too
	local found = { i = {}, s = {} }
	local colors = {}
	local n = 0
	for i = 1, GetNumCrafts() do
		local _, _, kind = GetCraftInfo(i)
		if kind and kind ~= "header" then
			local k, id = IdFromLink(GetCraftItemLink and GetCraftItemLink(i))
			if not k and GetCraftRecipeLink then k, id = IdFromLink(GetCraftRecipeLink(i)) end
			if k then
				found[k][id] = true
				n = n + 1
				local list = {}
				for r = 1, (GetCraftNumReagents and GetCraftNumReagents(i)) or 0 do
					local _, _, count = GetCraftReagentInfo(i, r)
					local rk, rid = IdFromLink(GetCraftReagentItemLink and GetCraftReagentItemLink(i, r))
					if rk == "i" and count then list[#list + 1] = { rid, count } end
				end
				ns.Mats.Learn(k .. id, 1, list)
				colors[k .. id] = ns.Level.Norm(kind)
			end
		end
	end
	if n == 0 then return nil end
	ns.Level.Record(prof, colors)
	return prof, found, "craft"
end

-- Called after a profession window opens or updates.
function S.ScanOpen(which)
	local profs = S.Professions()
	local prof, found, api
	if which == "craft" then
		prof, found, api = ScanClassicCraft(profs)
	elseif C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs then
		prof, found, api = ScanModern(profs)
		if not prof then prof, found, api = ScanClassicTrade(profs) end
	else
		prof, found, api = ScanClassicTrade(profs)
	end
	if ns.db then
		local d = ns.db.diag
		d.lastScan = { when = time(), which = which, api = api or "none", prof = prof }
	end
	if prof then
		ns.Data.MergeMine(prof, found)
		if ns.Craft then ns.Craft.Seen(prof) end
	end
	return prof, found
end

local pending = {}
local function Later(which)
	if pending[which] then return end
	pending[which] = true
	U.After(0.5, function()
		pending[which] = nil
		U.Guard("reading your recipes", S.ScanOpen, which)
	end)
end

function S.Init()
	local f = CreateFrame("Frame")
	for e, which in pairs({
		TRADE_SKILL_SHOW = "trade", TRADE_SKILL_LIST_UPDATE = "trade", TRADE_SKILL_UPDATE = "trade",
		TRADE_SKILL_DATA_SOURCE_CHANGED = "trade",
		CRAFT_SHOW = "craft", CRAFT_UPDATE = "craft",
		SKILL_LINES_CHANGED = "skills",
	}) do
		pcall(f.RegisterEvent, f, e) -- not every client knows every event
		f[e] = which
	end
	f:SetScript("OnEvent", function(self, e)
		local which = self[e]
		if which == "skills" then
			U.Guard("reading your professions", ns.Data.RefreshMine)
		else
			Later(which)
		end
	end)
end
