-- The GroupPal window: Party, Prep, Dungeons, Run and Loot tabs along the bottom.
local _, ns = ...
local W = {}
ns.Window = W
local D = ns.Data
local P = ns.Party

local GREY = "|cff9d9d9d"
local STATE_ICON = {
	ok = "Interface\\RaidFrame\\ReadyCheck-Ready",
	warn = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	info = "Interface\\RaidFrame\\ReadyCheck-Waiting",
}
local ROWS, ROW_H = 22, 17

local win
local tab = "party"

local function Row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win)
	r:SetSize(380, ROW_H)
	r:SetPoint("TOPLEFT", 18, -64 - (i - 1) * ROW_H)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 0.82, 0, 0.12)
	r.hl = hl
	r.left = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.left:SetPoint("LEFT", 4, 0)
	r.left:SetJustifyH("LEFT")
	r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.right:SetPoint("RIGHT", -4, 0)
	r.right:SetJustifyH("RIGHT")
	r.left:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
	if r.left.SetWordWrap then r.left:SetWordWrap(false) end
	r:SetScript("OnClick", function(self, which) if self.onClick then ns.U.Guard("the window", self.onClick, which); W.Refresh() end end)
	r:SetScript("OnEnter", function(self)
		if self.link then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
			GameTooltip:Show()
		elseif self.tip then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tipTitle or "", 1, 1, 1)
			GameTooltip:AddLine(self.tip, nil, nil, nil, true)
			GameTooltip:Show()
		end
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	win.rows[i] = r
	return r
end

-- lines: { left, right, onClick, tip, tipTitle, link }; the mouse wheel scrolls when there are more than fit
local function Show(lines, summary)
	win.summary:SetText(summary or "")
	local maxOff = math.max(0, #lines - ROWS)
	win.offset = math.min(win.offset or 0, maxOff)
	win.maxOff = maxOff
	for i = 1, ROWS do
		local l = lines[i + win.offset]
		local r = Row(i)
		if l then
			r.left:SetText(l[1] or "")
			r.right:SetText(l[2] or "")
			r.onClick, r.tip, r.tipTitle, r.link = l[3], l[4], l[5], l[6]
			r:Show()
		else
			r:Hide()
		end
	end
end

function W.PartyLines()
	local g = P.Read()
	local lines = {}
	for _, m in ipairs(g.members) do
		local role = m.role and P.ROLE_TEXT[m.role] or (GREY .. "role?|r")
		local status = m.offline and "|cffff7070offline|r" or m.dead and "|cffff7070dead|r" or m.far and (GREY .. "far away|r") or ""
		local who = D.ClassText(m.name, m.class) .. GREY .. "  " .. tostring(m.level or "?") .. "|r"
		local name = m.name
		lines[#lines + 1] = { role .. "   " .. who, status,
			(not m.roleFromGame) and function() P.CycleRole(name) end or nil,
			m.roleFromGame and "Role set by the game's role check." or "Click to set the role: Tank, Healer, Damage, none. GroupPal remembers it for this player.",
			m.name }
		local buffs
		if not m.buffs then buffs = GREY .. "      buffs hidden|r"
		elseif #m.missing > 0 then buffs = "      |cffffd100Missing:|r " .. table.concat(m.missing, ", ")
		else buffs = GREY .. "      has every group buff|r" end
		lines[#lines + 1] = { buffs }
	end
	local c = g.counts
	local need = {}
	if #g.members >= 3 then
		if c.TANK == 0 then need[#need + 1] = "tank" end
		if c.HEALER == 0 then need[#need + 1] = "healer" end
	end
	if g.warlock then
		lines[#lines + 1] = { "" }
		lines[#lines + 1] = { g.soulstone and ("|cff55ff55Soulstone on|r " .. g.soulstone) or "|cffffd100No Soulstone on anyone|r",
			nil, nil, "A warlock is in the group. Soulstone the healer before the first pull.", "Soulstone" }
	end
	local summary
	if #g.members <= 1 then summary = "You're not in a group. Join one to see your party here."
	else
		summary = ("%d tank, %d healer, %d damage"):format(c.TANK, c.HEALER, c.DAMAGER)
		if #need > 0 then summary = summary .. "  |cffffd100(no " .. table.concat(need, " or ") .. " set)|r" end
	end
	return lines, summary
end

function W.PrepLines()
	local lines, warns = {}, 0
	for _, c in ipairs(ns.Prep.Checks()) do
		if c.state == "warn" then warns = warns + 1 end
		lines[#lines + 1] = { ns.Kit.Tex(STATE_ICON[c.state], 14) .. " " .. c.text, nil, nil, c.tip, c.text }
	end
	local summary = warns == 0 and "|cff55ff55Ready for a dungeon.|r" or ("|cffffd100%d thing%s to sort before you pull.|r"):format(warns, warns == 1 and "" or "s")
	return lines, summary
end

function W.LootLines()
	local lines = {}
	for _, h in ipairs(ns.db.history) do
		if #lines >= ROWS then break end
		local ago = ns.U.Ago(time() - (h.t or time()))
		lines[#lines + 1] = { ns.Kit.ItemText(nil, h.name, h.quality, h.icon) .. "  " .. (h.advice or ""), GREY .. ago .. "|r",
			nil, nil, nil, h.link }
	end
	local summary = #lines == 0 and "No loot rolls yet. When a roll starts in a group, advice shows up here and in a small panel."
		or "Recent rolls and the advice given. Hover an item for its tooltip."
	return lines, summary
end

function W.DungeonLines()
	local list, hasBis, hasQuests = ns.Dungeons.Ranked()
	local lines = {}
	for _, d in ipairs(list) do
		if #lines >= ROWS - 1 then break end
		local left = d.name
		if #d.items > 0 then left = left .. ("  |cffffd100%d upgrade%s|r"):format(#d.items, #d.items == 1 and "" or "s") end
		local q = d.quests
		local right = q and (GREY .. ("%d in log, %d to pick up"):format(#q.inLog, #q.ready) .. "|r") or ""
		local tip = {}
		for _, it in ipairs(d.items) do
			tip[#tip + 1] = ("%s (%s, BiS #%d): +%d%% over yours, %s"):format(it.name, it.slot, it.rank, math.floor((it.pct or 0) + 0.5), it.source or "")
		end
		for _, x in ipairs(q and q.ready or {}) do tip[#tip + 1] = "Pick up: " .. x.name .. (x.giver and (" from " .. x.giver) or "") end
		for _, x in ipairs(q and q.inLog or {}) do tip[#tip + 1] = "In your log: " .. x.name end
		tip[#tip + 1] = "|cff80ccffClick: route to the entrance. Alt+click: add it to NotePal.|r"
		local dd = d
		lines[#lines + 1] = { left, right, function()
			if IsAltKeyDown and IsAltKeyDown() then
				if ns.Dungeons.ToNotePal(dd) then ns.U.Print(dd.name .. " added to NotePal.") else ns.U.Print("NotePal isn't loaded.") end
			else
				ns.Dungeons.RouteTo(dd)
			end
		end, table.concat(tip, "\n"), d.name }
	end
	local warns = #ns.Auto.Warnings()
	local ready = warns == 0 and "|cff55ff55You're ready.|r" or ("|cffffd100%d thing%s to sort first (Prep tab).|r"):format(warns, warns == 1 and "" or "s")
	local summary
	if #lines == 0 then
		summary = (hasBis or hasQuests) and "No dungeon has an upgrade or a quest for you right now. " .. ready
			or "Add WarlockPal (best-in-slot list) or QuestPal (dungeon quests) to rank dungeons for you. " .. ready
	else
		summary = (hasBis and "Best first, by upgrades for you. " or "By quests (add WarlockPal to count upgrades). ") .. ready
	end
	return lines, summary
end

function W.RunLines() return ns.Coach.Lines() end

local PAINT = { party = W.PartyLines, prep = W.PrepLines, dungeons = W.DungeonLines, run = W.RunLines, loot = W.LootLines, guild = function() return ns.GuildTab.Lines() end }

function W.Refresh()
	if not (win and win:IsShown()) then return end
	local lines, summary = PAINT[tab]()
	Show(lines, summary)
	win:SelectTab(tab)
end

local function Build()
	win = ns.Kit.Window({ name = "GroupPalFrame", title = "GroupPal", width = 420, height = 470,
		pos = function() return ns.db end,
		tabs = { { "party", "Party" }, { "prep", "Prep" }, { "dungeons", "Dungeons" }, { "run", "Run" }, { "loot", "Loot" }, { "guild", "Guild" } },
		onTab = function(k) tab = k; ns.db.tab = k; win.offset = 0; W.Refresh() end })
	win.rows = {}
	win.summary = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	win.summary:SetPoint("TOPLEFT", 22, -36)
	win.summary:SetWidth(376)
	win.summary:SetJustifyH("LEFT")
	win:SetScript("OnShow", function() W.Refresh() end)
	if win.EnableMouseWheel then win:EnableMouseWheel(true) end
	win:SetScript("OnMouseWheel", function(_, delta)
		win.offset = math.max(0, math.min(win.maxOff or 0, (win.offset or 0) - delta * 3))
		W.Refresh()
	end)
	win:Hide()
end

function W.Open(which)
	if not win then Build() end
	tab = which or ns.db.tab or "party"
	win.offset = 0
	win:Show()
	W.Refresh()
end

function W.Toggle()
	if win and win:IsShown() then win:Hide() else W.Open() end
end

local queued
function W.RefreshSoon()
	if queued or not (win and win:IsShown()) then return end
	queued = true
	C_Timer.After(0.5, function() queued = nil; W.Refresh() end)
end

function W.Init()
	local ev = CreateFrame("Frame")
	for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UNIT_CONNECTION", "UNIT_AURA",
		"BAG_UPDATE_DELAYED", "UPDATE_INVENTORY_DURABILITY", "QUEST_LOG_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED" }) do
		pcall(ev.RegisterEvent, ev, e)
	end
	-- which tabs each event changes; the others don't redraw (auras fire many times a second in a group)
	local FOR = { UNIT_AURA = { party = true }, UNIT_CONNECTION = { party = true }, PLAYER_ROLES_ASSIGNED = { party = true },
		BAG_UPDATE_DELAYED = { prep = true, dungeons = true, guild = true }, UPDATE_INVENTORY_DURABILITY = { prep = true, dungeons = true },
		QUEST_LOG_UPDATE = { prep = true, dungeons = true, run = true, guild = true }, PLAYER_EQUIPMENT_CHANGED = { dungeons = true, run = true } }
	ev:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_ENTERING_WORLD" then
			ns.Prep.Dirty()
			C_Timer.After(3, function()
				if ns.Prep.CurrentDungeon() then ns.U.Guard("the prep check", ns.Prep.Announce) end
			end)
		end
		if event == "BAG_UPDATE_DELAYED" or event == "UPDATE_INVENTORY_DURABILITY" or event == "QUEST_LOG_UPDATE" then ns.Prep.Dirty() end
		if event == "QUEST_LOG_UPDATE" or event == "PLAYER_EQUIPMENT_CHANGED" then ns.Dungeons.Dirty() end
		local only = FOR[event]
		if only and not only[tab] then return end
		W.RefreshSoon()
	end)
end
