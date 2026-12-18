-- The Guild tab's data: what you're after and what you can give, shared with
-- guildies who run GroupPal (PalKit's guild share, prefix "GroupPalG"), and the
-- matches: who needs which dungeon or group quest, spare gear someone wants.
-- Profile: { lvl, cls, n = { [dungeon] = { q = quests in log, u = upgrades there, l = asked for a group } },
--            q = { [questID] = { t = title, d = dungeon quest } }, w = { [itemID] = true } wanted,
--            s = { [itemID] = true } spare (tradeable gear in bags or bank) }
-- Works alone; WarlockPal adds your best-in-slot upgrades, MapPal routes to the door.
local _, ns = ...
local GS = ns.Kit.GuildShare
local G = {}
ns.Guild = G

local function Safe(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
	if ok then return a, b, c, d, e, f, g, h end
end
local function Global(name) local t = rawget(_G, name); return type(t) == "table" and t or nil end
local function Clean(v) if type(issecretvalue) == "function" and issecretvalue(v) then return nil end return v end
local function Field(s) return (tostring(s or ""):gsub("[;|,~%^:]", "")) end

local function DB() return ns.db.guild end
local function S() return ns.db.settings end

-- ---------------------------------------------------------------- wire format
-- L<lvl>;C<class>;N<dungeon>|<q>|<u>|<asked>,...;Q<id>|<title>|<dungeon>,...;W<id>.<id>;S<id>.<id>
local function SortedKeys(t)
	local out = {}
	for k in pairs(t or {}) do out[#out + 1] = k end
	table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
	return out
end
local function Ids(set)
	local out = {}
	for _, id in ipairs(SortedKeys(set)) do out[#out + 1] = GS.Enc(id) end
	return table.concat(out, ".")
end
local function Split(s, sep)
	local out = {}
	for piece in ((s or "") .. sep):gmatch("([^" .. sep .. "]*)" .. sep) do out[#out + 1] = piece end
	return out
end

function G.Serialize(p)
	local parts = { "L" .. GS.Enc(p.lvl or 0), "C" .. Field(p.cls) }
	local n = {}
	for _, name in ipairs(SortedKeys(p.n)) do
		local e = p.n[name]
		n[#n + 1] = table.concat({ Field(name), GS.Enc(e.q or 0), GS.Enc(e.u or 0), e.l and "1" or "0" }, "|")
	end
	parts[#parts + 1] = "N" .. table.concat(n, ",")
	local q = {}
	for _, id in ipairs(SortedKeys(p.q)) do
		local e = p.q[id]
		q[#q + 1] = table.concat({ GS.Enc(id), Field(e.t):sub(1, 40), e.d and "1" or "0" }, "|")
	end
	parts[#parts + 1] = "Q" .. table.concat(q, ",")
	parts[#parts + 1] = "W" .. Ids(p.w)
	parts[#parts + 1] = "S" .. Ids(p.s)
	return table.concat(parts, ";")
end

function G.Parse(payload)
	local p = { lvl = 0, n = {}, q = {}, w = {}, s = {} }
	for _, field in ipairs(Split(payload, ";")) do
		local k, v = field:sub(1, 1), field:sub(2)
		if k == "L" then p.lvl = GS.Dec(v) or 0
		elseif k == "C" then p.cls = v ~= "" and v or nil
		elseif k == "N" then
			for _, e in ipairs(Split(v, ",")) do
				local f = Split(e, "|")
				if f[1] ~= "" then p.n[f[1]] = { q = GS.Dec(f[2]) or 0, u = GS.Dec(f[3]) or 0, l = f[4] == "1" or nil } end
			end
		elseif k == "Q" then
			for _, e in ipairs(Split(v, ",")) do
				local f = Split(e, "|")
				local id = GS.Dec(f[1])
				if id then p.q[id] = { t = f[2] ~= "" and f[2] or nil, d = f[3] == "1" or nil } end
			end
		elseif k == "W" or k == "S" then
			local set = k == "W" and p.w or p.s
			for _, tok in ipairs(Split(v, ".")) do
				local id = GS.Dec(tok)
				if id then set[id] = true end
			end
		end
	end
	return p
end

-- ---------------------------------------------------------------- your profile
-- Dungeon quests sit under the dungeon's name in the quest log; group quests carry a group size.
function G.Quests()
	local dungeons, quests, header = {}, {}, nil
	local function Add(title, isHeader, id, group)
		title = Clean(title)
		if isHeader then
			local d = ns.Data.Dungeon(title)
			header = d and d.name or nil
			return
		end
		id = Clean(id)
		if header then dungeons[header] = (dungeons[header] or 0) + 1 end
		group = tonumber(Clean(group)) or 0
		if type(id) == "number" and id > 0 and (header or group >= 2) then quests[id] = { t = title, d = header and true or nil } end
	end
	local QL = C_QuestLog
	if QL and QL.GetNumQuestLogEntries and QL.GetInfo then
		for i = 1, Safe(QL.GetNumQuestLogEntries) or 0 do
			local info = Safe(QL.GetInfo, i)
			if type(info) == "table" then Add(info.title, info.isHeader, info.questID, info.suggestedGroup) end
		end
	elseif GetNumQuestLogEntries and GetQuestLogTitle then
		for i = 1, Safe(GetNumQuestLogEntries) or 0 do
			local title, _, group, isHeader, _, _, _, id = Safe(GetQuestLogTitle, i)
			Add(title, isHeader, id, group)
		end
	end
	return dungeons, quests
end

local NOT_GEAR = { INVTYPE_BAG = true, INVTYPE_AMMO = true, INVTYPE_QUIVER = true, INVTYPE_TABARD = true,
	INVTYPE_BODY = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true, [""] = true }

local function Bound(bag, slot, info)
	if info and info.isBound ~= nil then return Clean(info.isBound) end
	if C_Item and C_Item.IsBound and ItemLocation and ItemLocation.CreateFromBagAndSlot then
		local loc = Safe(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
		if loc then return Safe(C_Item.IsBound, loc) end
	end
	return nil -- unknown: never offer it
end

-- tradeable gear, uncommon or better, not bound -> { [itemID] = true }
function G.ScanBags(bags)
	local found = {}
	local C = C_Container
	local num, get = C and C.GetContainerNumSlots, C and C.GetContainerItemInfo
	if not (num and get) then return found end
	for _, bag in ipairs(bags) do
		for slot = 1, Safe(num, bag) or 0 do
			local info = Safe(get, bag, slot)
			local id = type(info) == "table" and Clean(info.itemID)
			if id then
				local _, _, _, equipLoc = Safe(GetItemInfoInstant, id)
				if equipLoc and not NOT_GEAR[equipLoc] and (Clean(info.quality) or 0) >= 2 and Bound(bag, slot, info) == false then
					found[id] = true
				end
			end
		end
	end
	return found
end
function G.BagIDs() local t = {}; for b = 0, (NUM_BAG_SLOTS or 4) do t[#t + 1] = b end; return t end
function G.BankIDs()
	local t, first = { BANK_CONTAINER or -1 }, (NUM_BAG_SLOTS or 4) + 1
	for b = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do t[#t + 1] = b end
	return t
end
-- the bank only answers while it's open: keep what it held
function G.ScanBank() DB().bank[GS.Full(UnitName("player"))] = G.ScanBags(G.BankIDs()) end

local MAX_WANTS, MAX_SPARES = 20, 30
function G.Profile()
	local db = DB()
	local _, cls = Safe(UnitClass, "player")
	local p = { lvl = Safe(UnitLevel, "player") or 0, cls = Clean(cls), n = {}, q = {}, w = {}, s = {} }
	local dq, quests = G.Quests()
	p.q = quests
	for name, count in pairs(dq) do p.n[name] = { q = count, u = 0 } end
	local wl = Global("WarlockPalAPI")
	if wl and type(wl.Places) == "function" then
		for _, pl in ipairs(Safe(wl.Places) or {}) do
			local d = ns.Data.Dungeon(pl.place)
			if d then
				local e = p.n[d.name] or { q = 0, u = 0 }
				e.u = e.u + #(pl.items or {})
				p.n[d.name] = e
			end
		end
	end
	for name in pairs(db.lfg) do
		local e = p.n[name] or { q = 0, u = 0 }
		e.l = true
		p.n[name] = e
	end
	local n = 0
	for id in pairs(db.wants) do if n < MAX_WANTS then p.w[id] = true; n = n + 1 end end
	if wl and type(wl.Upgrades) == "function" then
		for _, u in ipairs(Safe(wl.Upgrades) or {}) do
			if n >= MAX_WANTS then break end
			if u.id and not p.w[u.id] then p.w[u.id] = true; n = n + 1 end
		end
	end
	if S().guildSpares ~= false then
		local spare = G.ScanBags(G.BagIDs())
		for id in pairs(db.bank[GS.Full(UnitName("player"))] or {}) do spare[id] = true end
		local ids = {}
		for id in pairs(spare) do ids[#ids + 1] = id end
		table.sort(ids)
		n = 0
		for _, id in ipairs(ids) do
			if n >= MAX_SPARES then break end
			if not db.keep[id] and not p.w[id] then p.s[id] = true; n = n + 1 end
		end
	end
	return p
end

-- ---------------------------------------------------------------- sharing
local share
function G.Init()
	local db = ns.db
	db.guild = db.guild or {}
	local g = db.guild
	g.wants, g.keep, g.lfg, g.bank = g.wants or {}, g.keep or {}, g.lfg or {}, g.bank or {}
	share = GS.New({
		prefix = "GroupPalG", version = ns.VERSION or "0",
		root = function() return ns.db.guild end,
		enabled = function() return S().guildShare ~= false end,
		build = function() return G.Serialize(G.Profile()) end,
		parse = G.Parse,
		changed = function() if ns.Window and ns.Window.RefreshSoon then ns.Window.RefreshSoon() end end,
	})
	G.share = share
	share:Init()
	local f = CreateFrame("Frame")
	for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP",
		"BANKFRAME_OPENED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_EQUIPMENT_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
	local pending = false
	f:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_LOGIN" then
			C_Timer.After(8, function() ns.U.Guard("saying hello to the guild", function() share:Hello() end) end)
			C_Timer.After(60, function() ns.U.Guard("the guild note", G.LoginNote) end)
			return
		end
		if event == "BANKFRAME_OPENED" or event == "PLAYERBANKSLOTS_CHANGED" then ns.U.Guard("reading your bank", G.ScanBank) end
		if pending or not share.ready then return end
		pending = true
		C_Timer.After(10, function() pending = false; ns.U.Guard("updating what you share", G.Publish) end)
	end)
end

function G.Publish() if share then share:Publish() end end
function G.Members() return share and share:Members() or {} end
function G.Mine() return (share and share:Mine()) or G.Profile() end
function G.MemberCount() local n = 0; for _, x in ipairs(G.Members()) do if not x.me then n = n + 1 end end; return n end
function G.Forget() if share then share:Forget() end end

-- ---------------------------------------------------------------- matches
local function ByPeople(a, b)
	if a.me ~= b.me then return a.me end
	if a.online ~= b.online then return a.online end
	return a.who < b.who
end

function G.Entrance(name)
	for _, e in ipairs(ns.Places and ns.Places.entrances or {}) do if e[1] == name then return e end end
end

-- { { name, level, needers = { {who, me, online, level, class, q, u, l} }, meIn, online, entrance, open } }
function G.Groups()
	local by, out = {}, {}
	for _, x in ipairs(G.Members()) do
		for name, e in pairs(x.p.n or {}) do
			local g = by[name]
			if not g then
				local d = ns.Data.Dungeon(name)
				g = { name = name, level = d and d.level, needers = {}, online = 0, entrance = G.Entrance(name) }
				by[name] = g; out[#out + 1] = g
			end
			g.needers[#g.needers + 1] = { who = x.who, me = x.me, online = x.online, level = x.level, class = x.class, q = e.q or 0, u = e.u or 0, l = e.l }
			if x.me then g.meIn = true elseif x.online then g.online = g.online + 1 end
		end
	end
	for _, g in ipairs(out) do table.sort(g.needers, ByPeople) end
	table.sort(out, function(a, b)
		if (a.meIn or false) ~= (b.meIn or false) then return a.meIn or false end
		if a.online ~= b.online then return a.online > b.online end
		if #a.needers ~= #b.needers then return #a.needers > #b.needers end
		return a.name < b.name
	end)
	-- your level's dungeons nobody has asked for yet, so you can ask
	local mine = Safe(UnitLevel, "player") or 0
	local horde = (Safe(UnitFactionGroup, "player")) ~= "Alliance"
	local extra = {}
	ns.Data.Dungeon("") -- builds ns.Data.DUNGEONS
	for _, d in ipairs(ns.Data.DUNGEONS or {}) do
		local fits = d.faction == nil or d.faction == -1 or (d.faction == 0 and horde) or (d.faction == 1 and not horde)
		if not by[d.name] and fits and d.level and d.level >= mine - 4 and d.level <= mine + 3 then
			extra[#extra + 1] = { name = d.name, level = d.level, needers = {}, online = 0, entrance = G.Entrance(d.name), open = true }
		end
	end
	table.sort(extra, function(a, b) return a.level < b.level end)
	for _, g in ipairs(extra) do out[#out + 1] = g end
	return out
end

function G.Online(people)
	local out = {}
	for _, n in ipairs(people) do if n.online and not n.me then out[#out + 1] = n end end
	return out
end

function G.NeedText(n)
	local bits = {}
	if n.q > 0 then bits[#bits + 1] = ("%d quest%s"):format(n.q, n.q == 1 and "" or "s") end
	if n.u > 0 then bits[#bits + 1] = ("%d upgrade%s"):format(n.u, n.u == 1 and "" or "s") end
	if n.l then bits[#bits + 1] = "wants a group" end
	return table.concat(bits, ", ")
end

-- elite/group quests (not dungeon ones) two or more of you have
function G.GroupQuests()
	local by, out = {}, {}
	for _, x in ipairs(G.Members()) do
		for id, e in pairs(x.p.q or {}) do
			if not e.d then
				local q = by[id]
				if not q then q = { id = id, holders = {}, online = 0 }; by[id] = q; out[#out + 1] = q end
				q.title = q.title or e.t
				q.holders[#q.holders + 1] = { who = x.who, me = x.me, online = x.online, level = x.level, class = x.class }
				if x.me then q.meIn = true elseif x.online then q.online = q.online + 1 end
			end
		end
	end
	local keep = {}
	for _, q in ipairs(out) do
		if #q.holders >= 2 then
			table.sort(q.holders, ByPeople)
			q.title = q.title or ("quest " .. q.id)
			keep[#keep + 1] = q
		end
	end
	table.sort(keep, function(a, b)
		if (a.meIn or false) ~= (b.meIn or false) then return a.meIn or false end
		if a.online ~= b.online then return a.online > b.online end
		return a.title < b.title
	end)
	return keep
end

-- dungeon quests a guildie has that you have too
function G.SharedQuests(who)
	local mine, out = G.Mine(), {}
	for _, x in ipairs(G.Members()) do
		if x.who == who then
			for id, e in pairs(x.p.q or {}) do if mine.q and mine.q[id] then out[#out + 1] = e.t or ("quest " .. id) end end
		end
	end
	table.sort(out)
	return out
end

-- Is this item good for you? -> reason or nil
function G.WantsItem(id)
	if DB().wants[id] then return "on your wish list" end
	local wl = Global("WarlockPalAPI")
	if wl and type(wl.BisFor) == "function" then
		local b = Safe(wl.BisFor, id)
		if type(b) == "table" and (b.gain or 0) > 0 and not b.worn then
			return ("best-in-slot #%d for %s, +%d%%"):format(b.rank or 0, b.slot or "?", math.floor((b.pct or 0) + 0.5))
		end
	end
end

-- forMe: guildies' spares good for you; theyWant: your spares a guildie wants; others: the rest
function G.Spares()
	local forMe, theyWant, others = {}, {}, {}
	local mine = G.Mine()
	for _, x in ipairs(G.Members()) do
		if not x.me then
			for id in pairs(x.p.s or {}) do
				local why = G.WantsItem(id)
				local row = { id = id, who = x.who, online = x.online, level = x.level, class = x.class, why = why }
				if why then forMe[#forMe + 1] = row else others[#others + 1] = row end
			end
			for id in pairs(x.p.w or {}) do
				if mine.s and mine.s[id] then theyWant[#theyWant + 1] = { id = id, who = x.who, online = x.online, level = x.level, class = x.class } end
			end
		end
	end
	local function sort(a, b)
		if a.online ~= b.online then return a.online end
		local na, nb = ns.U.ItemName(a.id), ns.U.ItemName(b.id)
		if na ~= nb then return na < nb end
		return a.who < b.who
	end
	table.sort(forMe, sort); table.sort(theyWant, sort); table.sort(others, sort)
	return forMe, theyWant, others
end

function G.ItemPeople(id)
	local has, wants = {}, {}
	for _, x in ipairs(G.Members()) do
		if not x.me then
			if x.p.s and x.p.s[id] then has[#has + 1] = x end
			if x.p.w and x.p.w[id] then wants[#wants + 1] = x end
		end
	end
	return has, wants
end

-- ---------------------------------------------------------------- actions
function G.TellName(who) return GS.Short(GS.RosterName(who) or who) end

-- Open a whisper with the text ready; you press Enter (Forever refuses addon-sent chat lines).
function G.Whisper(who, msg)
	local to = G.TellName(who)
	local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
	if tell then
		tell(to)
		local box = (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
			or (ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow())
		if box and msg then box:Insert(msg) end
		return true
	end
	local open = (ChatFrameUtil and ChatFrameUtil.OpenChat) or ChatFrame_OpenChat
	if open then open(("/w %s %s"):format(to, msg or "")); return true end
	return false
end

-- Invite these guildies (online ones only), as many as fit. -> names invited
function G.Invite(people)
	local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
	if not invite then return {} end
	local inGroup = Safe(GetNumGroupMembers) or 0
	local room = (Safe(IsInRaid) and (40 - inGroup)) or (5 - math.max(1, inGroup))
	local done = {}
	for _, n in ipairs(people) do
		if #done >= room then break end
		if n.online and not n.me and not (UnitInParty and UnitInParty(GS.Short(n.who))) then
			local name = G.TellName(n.who)
			if pcall(invite, name) then done[#done + 1] = name end
		end
	end
	return done
end

function G.RouteTo(g)
	local e = g.entrance
	if not e then return false end
	return ns.Dungeons.RouteTo({ name = g.name, entrance = e })
end

-- One chat line at login when the guild can help you right now.
function G.LoginNote()
	if S().guildShare == false then return end
	local bits = {}
	for _, g in ipairs(G.Groups()) do
		if g.meIn and g.online > 0 then
			bits[#bits + 1] = ("%d online for %s"):format(g.online, g.name)
			if #bits >= 2 then break end
		end
	end
	local forMe = G.Spares()
	if #forMe > 0 then bits[#bits + 1] = ("%d spare upgrade%s for you"):format(#forMe, #forMe == 1 and "" or "s") end
	if #bits > 0 then ns.U.Print("Guild: " .. table.concat(bits, "; ") .. ". See GroupPal's Guild tab.") end
end

-- ---------------------------------------------------------------- item tooltips
-- "Spare with Bob" / "Wanted by Ann" on items.
local function List(people)
	table.sort(people, function(a, b) if a.online ~= b.online then return a.online end return a.who < b.who end)
	local names = {}
	for i, x in ipairs(people) do
		if i > 3 then names[#names + 1] = "+" .. (#people - 3) break end
		names[#names + 1] = (x.online and "|cff55ff55" or "|cff999999") .. GS.Short(x.who) .. "|r"
	end
	return table.concat(names, ", ")
end

function G.Fill(tip, id)
	if not id or not ns.db or tip.groupPalGuildFor == id then return end
	tip.groupPalGuildFor = id
	local has, wants = G.ItemPeople(id)
	if #has == 0 and #wants == 0 then return end
	ns.Kit.TipHead(tip, "GroupPal")
	if #has > 0 then
		if G.WantsItem(id) then tip:AddDoubleLine("   Guild spare, upgrade for you", List(has), 0.3, 1, 0.3, 1, 1, 1)
		else tip:AddDoubleLine("   Guild spare with", List(has), 0.85, 0.85, 0.85, 1, 1, 1) end
	end
	if #wants > 0 then tip:AddDoubleLine("   Wanted by", List(wants), 0.85, 0.85, 0.85, 1, 1, 1) end
	tip:Show()
end

function G.InitTooltip()
	local function OnItem(tip, data)
		local id = data and Clean(data.id)
		if not id and tip.GetItem then
			local _, link = tip:GetItem()
			link = Clean(link)
			id = link and tonumber(link:match("item:(%d+)"))
		end
		ns.U.Guard("the item tooltip", G.Fill, tip, id)
	end
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
	else
		for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
			if tip and tip.HookScript then tip:HookScript("OnTooltipSetItem", function(self) OnItem(self, nil) end) end
		end
	end
	for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
		if tip and tip.HookScript then tip:HookScript("OnTooltipCleared", function(self) self.groupPalGuildFor = nil end) end
	end
end
