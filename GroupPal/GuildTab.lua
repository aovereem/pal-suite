-- GroupPal's Guild tab: who needs which dungeon or group quest (click = invite),
-- spare gear that's an upgrade for you, your spares a guildie wants, your wish list.
local _, ns = ...
local G = ns.Guild
local GS = ns.Kit.GuildShare
local GT = {}
ns.GuildTab = GT

local GREY, GREEN, GOLD, HINT = "|cff9d9d9d", "|cff1eff00", "|cffffd100", "|cff80ccff"
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local function Name(who, class)
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local name = GS.IsMe(who) and "You" or GS.Short(who)
	return (c and c.colorStr) and ("|c" .. c.colorStr .. name .. "|r") or name
end
local function Who(n)
	local lvl = (n.level and n.level > 0) and (GREY .. " " .. n.level .. "|r") or ""
	return Name(n.who, n.class) .. lvl .. (n.online and (GREEN .. " online|r") or (GREY .. " offline|r"))
end
local function Names(people, limit)
	limit = limit or 3
	local out = {}
	for i, n in ipairs(people) do
		if i > limit then out[#out + 1] = "+" .. (#people - limit) break end
		out[#out + 1] = Name(n.who, n.class) .. (n.online and "" or (GREY .. " (off)|r"))
	end
	return table.concat(out, ", ")
end
local function Header(text, right) return { GOLD .. text .. "|r", right and (GREY .. right .. "|r") or nil } end
local function Item(id)
	local name, link, quality, _, _, _, _, _, _, icon = ns.U.GetItemInfo(id)
	if not name then ns.U.Ask(id) end
	return ns.Kit.ItemText(id, name or ("item " .. id), quality, icon), link
end
local function Invited(done, what)
	if #done == 0 then ns.U.Print("Nobody who needs " .. what .. " is online (or your party is full).")
	else ns.U.Print(("Invited %s for %s."):format(table.concat(done, ", "), what)) end
end

-- the wish list row: pick up an item and click it
function GT.WishClick(which)
	local db = ns.db.guild
	local kind, id
	if GetCursorInfo then kind, id = GetCursorInfo() end
	if kind == "item" and id then
		db.wants[id] = true
		if ClearCursor then ClearCursor() end
		G.Publish()
		ns.U.Print(ns.U.ItemName(id) .. " is on your wish list. Guildies with one spare will see it.")
	elseif which == "RightButton" then
		wipe(db.wants)
		G.Publish()
		ns.U.Print("Wish list cleared.")
	else
		ns.U.Print("Pick up an item first (from your bags, a chat link or the auction house), then click the wish list.")
	end
end

-- lines in the window's format: { left, right, onClick(which), tip, tipTitle, link }
function GT.Lines()
	local lines = {}
	if not GS.GuildKey() then return lines, "You're not in a guild. The Guild tab fills in once you join one." end
	local db = ns.db.guild

	lines[#lines + 1] = Header("Dungeons", "who needs it")
	for _, g in ipairs(G.Groups()) do
		local left = g.name .. (g.level and (GREY .. "  " .. g.level .. "|r") or "")
		if g.meIn then left = ns.Kit.Tex(TICK, 12) .. " " .. left end
		local others = #g.needers - (g.meIn and 1 or 0)
		local right
		if g.open then right = GREY .. "nobody yet|r"
		elseif others == 0 then right = GREY .. "only you so far|r"
		else right = (g.online > 0 and GREEN or GREY) .. g.online .. " online|r" .. GREY .. " of " .. others .. "|r" end
		local tip = {}
		for _, n in ipairs(g.needers) do
			local need = G.NeedText(n)
			tip[#tip + 1] = Who(n) .. (need ~= "" and (GREY .. ": " .. need .. "|r") or "")
			if not n.me then
				local shared = G.SharedQuests(n.who)
				if #shared > 0 then tip[#tip + 1] = GREY .. "   same quests as you: " .. table.concat(shared, ", ") .. "|r" end
			end
		end
		if g.open then tip[#tip + 1] = GREY .. "Nobody in the guild has asked for this one yet.|r" end
		tip[#tip + 1] = HINT .. "Click: invite the guildies online who need it.|r"
		tip[#tip + 1] = HINT .. (db.lfg[g.name] and "Right-click: stop asking for a group." or "Right-click: tell the guild you want a group for it.") .. "|r"
		if g.entrance then tip[#tip + 1] = HINT .. "Alt+click: route to the entrance.|r" end
		local gg = g
		lines[#lines + 1] = { left, right, function(which)
			if IsAltKeyDown and IsAltKeyDown() then
				if not G.RouteTo(gg) then ns.U.Print("No entrance known for " .. gg.name .. ".") end
			elseif which == "RightButton" then
				db.lfg[gg.name] = (not db.lfg[gg.name]) or nil
				G.Publish()
				ns.U.Print(db.lfg[gg.name] and ("The guild will see you want a group for " .. gg.name .. ".") or ("No longer asking for " .. gg.name .. "."))
			else
				Invited(G.Invite(G.Online(gg.needers)), gg.name)
			end
		end, table.concat(tip, "\n"), g.name }
	end

	local quests = G.GroupQuests()
	if #quests > 0 then
		lines[#lines + 1] = Header("Group quests", "who has it")
		for _, q in ipairs(quests) do
			local tip = {}
			for _, h in ipairs(q.holders) do tip[#tip + 1] = Who(h) end
			tip[#tip + 1] = HINT .. "Click: invite the guildies online who have it.|r"
			local qq = q
			lines[#lines + 1] = { (q.meIn and (ns.Kit.Tex(TICK, 12) .. " ") or "") .. q.title, Names(q.holders),
				function() Invited(G.Invite(G.Online(qq.holders)), qq.title) end, table.concat(tip, "\n"), q.title }
		end
	end

	local forMe, theyWant = G.Spares()
	lines[#lines + 1] = Header("Spare gear for you", "who has it")
	for _, s in ipairs(forMe) do
		local left, link = Item(s.id)
		local ss = s
		lines[#lines + 1] = { left, Who(s), function()
			G.Whisper(ss.who, ("Hi! Could I have your spare %s? It's an upgrade for me."):format(link or ns.U.ItemName(ss.id)))
		end, GREEN .. "For you: " .. s.why .. "|r\n" .. HINT .. "Click: whisper " .. GS.Short(s.who) .. " to ask for it.|r", nil, link }
	end
	if #forMe == 0 then lines[#lines + 1] = { GREY .. "None right now. Add items to your wish list below.|r" } end
	for _, s in ipairs(theyWant) do
		local left, link = Item(s.id)
		local ss = s
		lines[#lines + 1] = { left, GREY .. "wanted by|r " .. Who(s), function(which)
			if which == "RightButton" then
				db.keep[ss.id] = true
				G.Publish()
				ns.U.Print((link or ns.U.ItemName(ss.id)) .. " is kept: the guild no longer sees it as spare.")
			else
				G.Whisper(ss.who, ("Hi! I have a spare %s you're after. Want it?"):format(link or ns.U.ItemName(ss.id)))
			end
		end, "Your spare, and " .. GS.Short(s.who) .. " wants it.\n" .. HINT .. "Click: whisper to offer it. Right-click: keep it.|r", nil, link }
	end

	local n, k = 0, 0
	for _ in pairs(db.wants) do n = n + 1 end
	for _ in pairs(db.keep) do k = k + 1 end
	local wishTip = { "Pick up an item (bags, a chat link or the auction house) and click here. Guildies with one spare see that you want it." }
	for id in pairs(db.wants) do wishTip[#wishTip + 1] = (Item(id)) end
	if n > 0 then wishTip[#wishTip + 1] = HINT .. "Right-click: clear the wish list.|r" end
	lines[#lines + 1] = { ns.Kit.Tex("Interface\\PaperDoll\\UI-Backpack-EmptySlot", 14) .. (" Wish list: %d item%s"):format(n, n == 1 and "" or "s"),
		HINT .. "pick up an item, click here|r", GT.WishClick, table.concat(wishTip, "\n"), "Wish list" }

	local members = G.MemberCount()
	local summary
	if ns.db.settings.guildShare == false then summary = "Guild sharing is off (settings). You still see what guildies share."
	elseif members == 0 then summary = "No guildies with GroupPal yet. Their dungeons, quests and spare gear show up here once they have it."
	else summary = ("%d guildie%s share%s. Click to invite, right-click to ask for a group."):format(members, members == 1 and "" or "s", members == 1 and "s" or "") end
	return lines, summary
end
